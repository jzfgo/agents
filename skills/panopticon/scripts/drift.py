#!/usr/bin/env python3
"""Compare two measurements of the same tool by content, not by line number.

Usage: drift.py KIND OLD NEW [--renames FILE]

KIND, and what makes two findings the same one:
  stryker  Stryker's JSON report. Survivors with the same file, mutator, change
           and source line.
  jscpd    jscpd-report.json. The same two files and the same fragment.
  crap     The saved output of crap.py. The same file and function name.
  lines    `file<TAB>finding` per line, for any other tool. The whole line.

--renames takes the output of `git diff -M --diff-filter=R --name-status A B`,
so the findings of a renamed file are not reported as new.

Prints NEW, GONE and CHANGED lines (what, location, finding) and a count. A
finding that appears more often than before is new once per extra copy; when
copies are identical, the location shown is the last one. CHANGED (stryker and
jscpd) is an old finding whose code was edited: the same files and mutation, and
code at least 60% alike. For crap, WORSE marks a named function that was already
listed and is now more complex: it counts as the same.

Exit 0 when compared, whatever it finds. Exit 2 when an input is missing, is
not of that kind, or shows that the tool analysed nothing.
"""
import argparse
import json
import re
import sys
from collections import defaultdict
from difflib import SequenceMatcher

p = argparse.ArgumentParser(description=__doc__,
                            formatter_class=argparse.RawDescriptionHelpFormatter)
p.add_argument("kind", choices=["stryker", "jscpd", "crap", "lines"])
p.add_argument("old")
p.add_argument("new")
p.add_argument("--renames")
a = p.parse_args()


def flat(text):
    return " ".join(text.split())


def short(text):
    return text if len(text) <= 100 else text[:97] + "..."


# Each reader yields (identity, location, finding, complexity or None).

def stryker(text, now):
    files = json.loads(text)["files"]
    if not any(f["mutants"] for f in files.values()):
        raise ValueError("no mutants: the tool analysed nothing")
    for path, f in files.items():
        lines = f["source"].splitlines()
        for m in f["mutants"]:
            if m["status"] not in ("Survived", "NoCoverage"):
                continue
            start, end = m["location"]["start"], m["location"]["end"]
            code = lines[start["line"] - 1:end["line"]]
            code[-1] = code[-1][:end["column"] - 1]     # columns start at 1
            code[0] = code[0][start["column"] - 1:]
            before, after = flat(" ".join(code)), flat(m.get("replacement") or "")
            # A mutant of a whole block has the block as its code; a smaller one, its line
            place = ((after, before) if end["line"] > start["line"]
                     else (f"{before} -> {after}", lines[start["line"] - 1].strip()))
            yield ((now(path), m["mutatorName"], *place), f'{path}:{start["line"]}',
                   f'{m["mutatorName"]} ({m["status"]}): {short(before)} -> {short(after)}', None)


def jscpd(text, now):
    report = json.loads(text)
    if not report["statistics"]["total"]["sources"]:
        raise ValueError("no sources: the tool analysed nothing")
    seen = set()
    for d in report["duplicates"]:
        sides = sorted((d[k]["name"], d[k]["start"], d[k]["end"]) for k in ("firstFile", "secondFile"))
        if tuple(sides) in seen:        # a .tsx file is read as tsx and as javascript
            continue
        seen.add(tuple(sides))
        first, second = (f"{name}:{start}" for name, start, _ in sides)
        yield ((*sorted(now(s[0]) for s in sides), flat(d["fragment"])),
               first, f'same as {second} ({d["lines"]} lines)', None)


def crap(text, now):
    scored = re.search(r"^listed=\d+ scored=(\d+)", text, re.M)
    if not scored or scored.group(1) == "0":
        raise ValueError("no functions scored")
    for line in text.splitlines():
        row = line.split("\t")
        if len(row) == 5 and row[0] != "CRAP":
            path = row[3].rpartition(":")[0]
            yield (now(path), row[4]), row[3], row[4], int(row[1])


def lines(text, now):
    for line in filter(str.strip, text.splitlines()):
        path, tab, finding = line.partition("\t")
        if not tab:
            raise ValueError(f"no tab in line: {line}")
        yield (now(path), finding), path, finding, None


def read(path, now):
    found = defaultdict(list)
    try:
        with open(path, encoding="utf-8") as f:
            for identity, *rest in globals()[a.kind](f.read(), now):
                found[identity].append(rest)
    except (OSError, ValueError, KeyError, TypeError, IndexError, AttributeError) as e:
        print(f"{path}: not a usable {a.kind} report: {type(e).__name__}: {e}", file=sys.stderr)
        sys.exit(2)
    return found


renames = {}
if a.renames:
    try:
        with open(a.renames, encoding="utf-8") as f:
            for row in filter(str.strip, f):
                _, before, after = row.rstrip("\n").split("\t")
                renames[before] = after
    except (OSError, ValueError) as e:
        print(f"{a.renames}: not a list of renames: {e}", file=sys.stderr)
        sys.exit(2)

old, new = read(a.old, lambda f: renames.get(f, f)), read(a.new, lambda f: f)


def extra(here, there):
    """What `here` has more copies of than `there`."""
    return [(identity, item) for identity, found in here.items()
            for item in found[len(there.get(identity, [])):]]


def alike(one, other):
    # The code is the last part of the identity; the rest has to be equal
    if one[:-1] != other[:-1]:
        return 0
    return SequenceMatcher(None, one[-1].split(), other[-1].split(), False).ratio()


added, gone, changed = extra(new, old), extra(old, new), []
if a.kind in ("stryker", "jscpd"):
    pairs = sorted(((alike(n[0], o[0]), i, j) for i, n in enumerate(added)
                    for j, o in enumerate(gone)), key=lambda t: -t[0])
    used_new, used_old = set(), set()
    for ratio, i, j in pairs:
        if ratio >= 0.6 and i not in used_new and j not in used_old:
            used_new.add(i)
            used_old.add(j)
    changed = [added[i] for i in sorted(used_new)]
    added = [f for i, f in enumerate(added) if i not in used_new]
    gone = [f for j, f in enumerate(gone) if j not in used_old]
for label, findings in (("NEW", added), ("GONE", gone), ("CHANGED", changed)):
    for _, (where, what, _) in findings:
        print(f"{label}\t{where}\t{what}")
for identity, found in new.items():
    before = old.get(identity, [])
    if len(found) == len(before) == 1 and found[0][2] and identity[-1] != "(anonymous)":
        (where, what, now_), was = found[0], before[0][2]
        if now_ > was:
            print(f"WORSE\t{where}\t{what}: complexity {was} -> {now_}")
same = sum(min(len(v), len(old.get(k, []))) for k, v in new.items())
print(f"new={len(added)} gone={len(gone)} changed={len(changed)} same={same}")
