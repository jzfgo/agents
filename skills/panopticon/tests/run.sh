#!/bin/bash
# Tests for scope-check.py and crap.py. Run by hand; no CI runs them.
# Needs git and python3. Works in a temporary folder. Exits 1 if any check fails.

K=$(cd "$(dirname "$0")/.." && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/panopticon-tests.XXXXXX") && cd "$T" || exit 1
trap 'rm -rf "$T"' EXIT
rc=0
check() { # name, expected status, expected text, command...
  local name=$1 status=$2 text=$3 out got; shift 3
  out=$("$@" 2>&1); got=$?
  if [ "$got" = "$status" ] && [[ $out == *"$text"* ]]; then echo "ok    $name"
  else echo "FAIL  $name (exit $got)"; echo "$out"; rc=1; fi
}

git init -q . && mkdir -p src/sub build && echo build > .gitignore
touch src/{a,b,c}.ts src/sub/d.tsx src/sub/a.test.ts src/x.css build/out.ts
scope() { "$K/scripts/scope-check.py" --ext ts --ext tsx --path src --exclude '*.test.*' "$@"; }
check "all files seen"          0 "OK analysed=4 expected=4" scope --analysed 4
check "nothing seen"            1 "EMPTY"    scope --analysed 0
check "part of the files"       1 "LOW"      scope --analysed 2
check "externals counted"       1 "HIGH"     scope --analysed 9
check "ignored files left out"  0 "expected=5" "$K/scripts/scope-check.py" --ext ts --ext tsx --analysed 5
git add src && rm src/c.ts
check "deleted files left out"  0 "expected=3" scope --analysed 3
check "wrong path or extension" 2 "NO_FILES" "$K/scripts/scope-check.py" --ext py --analysed 3

cat > radon.json <<'J'
{"m.py": [
  {"type": "class", "name": "C", "lineno": 1, "endline": 9, "complexity": 9},
  {"type": "method", "classname": "C", "name": "bad", "lineno": 2, "endline": 5, "complexity": 10},
  {"type": "function", "name": "small", "lineno": 11, "endline": 12, "complexity": 7},
  {"type": "function", "name": "tested", "lineno": 14, "endline": 15, "complexity": 40},
  {"type": "function", "name": "oneliner", "lineno": 17, "endline": 17, "complexity": 9}],
 "broken.py": {"error": "invalid syntax"}}
J
echo '{"files": {"./m.py": {"executed_lines": [2, 11, 14, 15, 17], "missing_lines": [3, 4, 5, 12]}}}' > cov.json
py() { "$K/scripts/crap.py" python radon.json cov.json; }
check "untested method: 10^2 + 10"        0 $'110.0\t10\t0\tm.py:2\tC.bad'  py
check "under 8 but CRAP over 30 is kept"  0 $'56.0\t7\t0\tm.py:11\tsmall'   py
check "tested function and class skipped" 0 "listed=2 scored=4 unmatched=0" py
check "unparsed file is not a coverage gap" 0 "not parsed: broken.py: invalid syntax" py
check "unparsed and no data apart"        0 "unparsed=1 no_data=0"          py
echo '{"files": {"n.py": {"executed_lines": [], "missing_lines": []}}}' > other.json
check "source file without data is named" 1 "no coverage data: m.py"        "$K/scripts/crap.py" python radon.json other.json

python3 - "$T" <<'P'
import json, sys
f = sys.argv[1] + "/src/a.ts"
at = lambda l, c: {"line": l, "column": c}
span = lambda a, b: {"start": a, "end": b}
msg = lambda n, l, c, k: {"ruleId": "complexity", "line": l, "column": c,
                          "message": f"{n} has a complexity of {k}. Maximum allowed is 0."}
json.dump([
    {"filePath": f, "messages": [msg("Function 'outer'", 1, 1, 9), msg("Arrow function", 1, 31, 8),
                                 msg("Function 'ghost'", 50, 1, 9),
                                 msg("Arrow function", 12, 3, 20)]},
    {"filePath": sys.argv[1] + "/src/b.ts", "messages": [msg("Function 'x'", 1, 1, 9)]},
    {"filePath": sys.argv[1] + "/src/sub/a.test.ts", "messages": [msg("Function 't'", 1, 1, 9)]},
    {"filePath": sys.argv[1] + "/src/c.ts", "messages": [
        {"ruleId": None, "fatal": True, "line": 1, "column": 1, "message": "Parsing error: x"}]},
], open("eslint.json", "w"))
json.dump({f: {
    "fnMap": {"0": {"decl": span(at(1, 0), at(1, 5)), "loc": span(at(1, 10), at(9, 1))},
              "1": {"decl": span(at(1, 30), at(1, 32)), "loc": span(at(1, 36), at(3, None))},
              "2": {"decl": span(at(10, 4), at(10, 5)), "loc": span(at(12, 5), at(14, 1))}},
    "statementMap": {"0": span(at(2, 0), at(2, None)), "1": span(at(5, 0), at(5, 9)),
                     "2": span(at(13, 0), at(13, 9))},
    "s": {"0": 0, "1": 3, "2": 0}}}, open("final.json", "w"))
P
js() { "$K/scripts/crap.py" js eslint.json final.json; }
check "two functions on one line, by column" 0 $'72.0\t8\t0\tsrc/a.ts:1\t(anonymous)' js
check "outer function counts both"           0 $'19.1\t9\t50\tsrc/a.ts:1\touter'      js
check "arrow with parameters on several lines" 0 $'420.0\t20\t0\tsrc/a.ts:12'          js
check "unmatched apart from no data"         0 "scored=3 unmatched=1 unparsed=1 no_data=2"       js
echo '{}' > none.json
check "nothing scored fails"                 1 "scored=0" "$K/scripts/crap.py" js eslint.json none.json
exit $rc
