#!/usr/bin/env python3
"""Say whether a tool analysed the files it should have ("empty green" guard).

Usage: scope-check.py --analysed N --ext py [--ext pyi] [--path DIR]...
                      [--exclude GLOB]... [--min 0.8] [--max 1.25]

Counts the repo's own files with git (tracked, plus untracked and not ignored)
under each --path, relative to the current directory. `*` in --exclude also
matches `/`. N must count the repo's own files only: drop node_modules, built-in
modules and other externals from the tool's total first.

Prints one line: VERDICT analysed=N expected=M ratio=R
  OK     exit 0  the result can be read
  EMPTY  exit 1  the tool saw nothing; its green means nothing
  LOW    exit 1  it missed files
  HIGH   exit 1  it counted something else (externals, tests, build output)
  NO_FILES exit 2  nothing matches --path/--ext, so the check itself is wrong
"""
import argparse
import fnmatch
import os
import subprocess
import sys

p = argparse.ArgumentParser(description=__doc__,
                            formatter_class=argparse.RawDescriptionHelpFormatter)
p.add_argument("--analysed", type=int, required=True)
p.add_argument("--ext", action="append", required=True)
p.add_argument("--path", action="append")
p.add_argument("--exclude", action="append", default=[])
p.add_argument("--min", type=float, default=0.8)
p.add_argument("--max", type=float, default=1.25)
a = p.parse_args()

git = subprocess.run(
    ["git", "ls-files", "-z", "-co", "--exclude-standard", "--", *(a.path or ["."])],
    capture_output=True, text=True)
if git.returncode:
    sys.exit(git.stderr.strip() or "git ls-files failed")
exts = tuple("." + e.lstrip(".") for e in a.ext)
expected = sum(
    1 for f in set(git.stdout.split("\0"))
    if f.endswith(exts) and os.path.lexists(f)      # git still lists deleted files
    and not any(fnmatch.fnmatch(f, g) for g in a.exclude))

if not expected:
    print(f"NO_FILES analysed={a.analysed} expected=0")
    sys.exit(2)
ratio = a.analysed / expected
verdict = ("EMPTY" if a.analysed <= 0 else "LOW" if ratio < a.min
           else "HIGH" if ratio > a.max else "OK")
print(f"{verdict} analysed={a.analysed} expected={expected} ratio={ratio:.2f}")
sys.exit(verdict != "OK")
