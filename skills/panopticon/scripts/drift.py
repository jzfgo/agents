#!/usr/bin/env python3
"""Compare two measurements of the same tool by content, not by line number.

Usage: drift.py KIND OLD NEW [--renames FILE]

KIND, and what makes two findings the same one:
  stryker  Stryker's JSON report. Survivors with the same file, mutator, change
           and source line.
  jscpd    jscpd-report.json. The same two files and the same fragment.
  crap     The saved output of crap.py. The same file and function name.
  lines    `file<TAB>finding` per line, for any other tool. The whole line.

--renames takes the output of `git -c core.quotePath=false diff -M
--diff-filter=R --name-status --relative A B`, run in the folder where the tool
ran, so the findings of a renamed file are not reported as new.

Prints NEW, GONE and CHANGED lines (what, location, finding) and a count. A
finding that appears more often than before is new once per extra copy; when
copies are identical, the location shown is the last one. CHANGED (stryker and
jscpd) is an old finding whose code was edited: the same files and mutation, and
code at least 60% alike. For crap, WORSE marks a function that was already listed
and is now more complex, or lost more than 5 points of coverage: it counts as the
same too. Functions of a file that share a name, as all the anonymous ones do, are
paired by the closest complexity, so a pair may be two different functions.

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


# Each reader yields (identity, location, finding, (complexity, coverage) or None).

def stryker(text, now):
    files = json.loads(text)["files"]
    tested = ("Killed", "Survived", "NoCoverage", "Timeout")
    if not any(m["status"] in tested for f in files.values() for m in f["mutants"]):
        raise ValueError("no mutant was tested")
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
            yield (now(path), row[4]), row[3], row[4], (int(row[1]), int(row[2]))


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
                if '"' in (before[:1], after[:1]):
                    raise ValueError("quoted path, use git -c core.quotePath=false")
                if not (before and after):
                    raise ValueError("empty path")
                renames[before] = after
    except (OSError, ValueError) as e:
        print(f"{a.renames}: not a list of renames: {e}", file=sys.stderr)
        sys.exit(2)

old, new = read(a.old, lambda f: renames.get(f, f)), read(a.new, lambda f: f)


def pair(here, there):
    """Pairs of (here, there) for one identity, by the closest complexity."""
    if a.kind != "crap":
        return list(zip(here, there))
    here, there, pairs = list(here), list(there), []
    while here and there:
        best = min(((h, t) for h in here for t in there),
                   key=lambda p: [abs(x - y) for x, y in zip(p[0][2], p[1][2])])
        pairs.append(best)
        here.remove(best[0])
        there.remove(best[1])
    return pairs


def alike(one, other):
    # The code is the last part of the identity; the rest has to be equal
    if one[:-1] != other[:-1]:
        return 0
    return SequenceMatcher(None, one[-1].split(), other[-1].split(), False).ratio()


added, gone, changed, worse, same = [], [], [], [], 0
for identity in [*new, *(k for k in old if k not in new)]:
    now, was = new.get(identity, []), old.get(identity, [])
    pairs = pair(now, was)
    same += len(pairs)
    for n, o in pairs:
        now.remove(n)
        was.remove(o)
        if n[2]:
            (comp, cov), (old_comp, old_cov) = n[2], o[2]
            why = ([f"complexity {old_comp} -> {comp}"] if comp > old_comp else []) + (
                [f"coverage {old_cov}% -> {cov}%"] if old_cov - cov > 5 else [])
            if why:
                worse.append((n[0], f'{n[1]}: {", ".join(why)}'))
    added += [(identity, item) for item in now]
    gone += [(identity, item) for item in was]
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
for where, what in worse:
    print(f"WORSE\t{where}\t{what}")
print(f"new={len(added)} gone={len(gone)} worse={len(worse)} changed={len(changed)} same={same}")
