#!/usr/bin/env python3
"""Join complexity and coverage per function: CRAP = comp^2 * (1 - cov)^3 + comp.

Usage: crap.py python RADON_JSON COVERAGE_JSON [--min-comp 8] [--max-cov 80]
       crap.py js ESLINT_JSON COVERAGE_FINAL_JSON [same options]

Python: `radon cc -j` and coverage.py's JSON report, both run from the same
directory. JS/TS: ESLint `--format json` with the `complexity` rule at 0, and
Istanbul's coverage-final.json.

Lists, worst first, the functions with coverage < --max-cov and either
complexity >= --min-comp or CRAP >= 30: complex code that tests do not reach.
The last line counts the functions scored, the ones that could not be joined
(`unmatched`: when many, do not read the list), the files the complexity tool
could not parse (`unparsed`: fix that first, their functions are missing) and
the files with no coverage data (`no_data`: source files there are not measured
at all). Both kinds of file are named on stderr, except test files with no
coverage data, which are expected and only counted.
"""
import argparse
import json
import os
import re
import sys

p = argparse.ArgumentParser(description=__doc__,
                            formatter_class=argparse.RawDescriptionHelpFormatter)
p.add_argument("stack", choices=["python", "js"])
p.add_argument("complexity")
p.add_argument("coverage")
p.add_argument("--min-comp", type=int, default=8)
p.add_argument("--max-cov", type=float, default=80)
a = p.parse_args()


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def python(radon, cov):
    files = {os.path.normpath(k): v for k, v in cov["files"].items()}
    for path, blocks in radon.items():
        data = files.get(os.path.normpath(path))
        if isinstance(blocks, dict):        # {"error": ...}
            unparsed.append((path, blocks.get("error", "")))
            continue
        if data is None:
            no_data.append(path)
            continue
        run, missed = data["executed_lines"], data["missing_lines"]
        for b in blocks:
            if b["type"] == "class":        # its methods are listed on their own
                continue
            # Importing the module runs the `def` line, so it is always covered
            # and would hide a function no test calls. A one-liner has only that.
            start = b["lineno"] + (b["endline"] > b["lineno"])
            span = range(start, b["endline"] + 1)
            hit = sum(n in span for n in run)
            total = hit + sum(n in span for n in missed)
            name = f'{b["classname"]}.{b["name"]}' if b.get("classname") else b["name"]
            yield path, b["lineno"], name, b["complexity"], hit / total if total else 1.0


def js(eslint, cov):
    for result in eslint:
        path = result["filePath"]
        found = [m for m in result["messages"] if m["ruleId"] == "complexity"]
        fatal = [m["message"] for m in result["messages"] if m.get("fatal")]
        if fatal:
            unparsed.append((path, fatal[0]))
            continue
        data = cov.get(path)
        if data is None:
            if found:
                no_data.append(path)
            continue
        for m in found:
            comp = re.search(r"complexity of (\d+)", m["message"])
            name = re.search(r"'([^']+)'", m["message"])
            name = name.group(1) if name else "(anonymous)"
            fn = nearest(data["fnMap"].values(), m)
            if not fn or not comp:
                yield path, m["line"], name, 0, None
                continue
            lo, hi = pos(fn["loc"]["start"]), pos(fn["loc"]["end"])
            hits = [data["s"][k] > 0 for k, s in data["statementMap"].items()
                    if lo <= pos(s["start"]) and pos(s["end"]) <= hi]
            yield (path, m["line"], name, int(comp.group(1)),
                   sum(hits) / len(hits) if hits else 1.0)


def pos(point):
    # Istanbul writes an open end as column null: the rest of the line
    column = point.get("column")
    return point["line"], float("inf") if column is None else column


def nearest(functions, message):
    """The function whose head, from its declaration to its body, has the message."""
    line, column = message["line"], message["column"] - 1
    heads = [f for f in functions
             if f["decl"]["start"]["line"] <= line <= f["loc"]["start"]["line"]]
    # ESLint marks an arrow function at its `=>`, after the parameters, so its
    # declaration is the last one to start before that point.
    if "arrow function" in message["message"].lower():
        before = [f for f in heads if pos(f["decl"]["start"]) <= (line, column)]
        if before:
            return max(before, key=lambda f: pos(f["decl"]["start"]))
    return min(heads, default=None, key=lambda f: (
        abs(f["decl"]["start"]["line"] - line),
        abs((f["decl"]["start"].get("column") or 0) - column)))


TEST = re.compile(r"(^|/)(tests?|__tests__)/|(^|/)(test_|conftest\.)|_test\.|\.(test|spec)\.")
no_data, unparsed = [], []
rows = list({"python": python, "js": js}[a.stack](load(a.complexity), load(a.coverage)))
scored = [(c * c * (1 - v) ** 3 + c, c, v * 100, f"{os.path.relpath(f)}:{n}", name)
          for f, n, name, c, v in rows if v is not None]
listed = sorted((r for r in scored if r[2] < a.max_cov and (r[1] >= a.min_comp or r[0] >= 30)), reverse=True)
print("CRAP\tcomp\tcov%\tlocation\tfunction")
for crap, comp, cov, where, name in listed:
    print(f"{crap:.1f}\t{comp}\t{cov:.0f}\t{where}\t{name}")
print(f"listed={len(listed)} scored={len(scored)} "
      f"unmatched={len(rows) - len(scored)} unparsed={len(unparsed)} no_data={len(no_data)}")
for path, error in unparsed:
    print(f"not parsed: {os.path.relpath(path)}: {error}", file=sys.stderr)
source = [p for p in map(os.path.relpath, no_data) if not TEST.search(p)]
for path in source:
    print(f"no coverage data: {path}", file=sys.stderr)
if len(source) < len(no_data):
    print(f"no coverage data: {len(no_data) - len(source)} test files", file=sys.stderr)
sys.exit(0 if scored else 1)
