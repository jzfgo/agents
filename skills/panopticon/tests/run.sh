#!/bin/bash
# Tests for scope-check.py, crap.py, drift.py, stop-hook.sh and new-deps.py. CI runs them on every PR.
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

# drift.py: `old.*` and `new.*` are two measurements of the same tool
drift() { "$K/scripts/drift.py" "$@"; }
python3 - <<'P'
import json
def stryker(out, *mutants, name="src/a.ts", pad=0):
    """mutants: (line, status). Every line of the file is the same `if`."""
    source = "\n" * pad + "if (a > b) go()\n" * 3
    at = lambda n: {"start": {"line": n + pad, "column": 5}, "end": {"line": n + pad, "column": 10}}
    json.dump({"schemaVersion": "1", "files": {name: {"source": source, "mutants": [
        {"id": str(i), "mutatorName": "EqualityOperator", "replacement": "a >= b", "status": st,
         "location": at(n)} for i, (n, st) in enumerate(mutants)]}}}, open(out, "w"))
S, K = "Survived", "Killed"
stryker("st.json", (1, S), (2, K))
stryker("st-moved.json", (1, S), (2, K), pad=10)
stryker("st-second.json", (1, S), (2, "NoCoverage"))
stryker("st-killed.json", (1, K), (2, K))
stryker("st-renamed.json", (1, S), (2, K), name="src/b.ts")
stryker("st-none.json")

def jscpd(out, *pairs, sources=5):
    """pairs: (format, first, second), each file as (name, start line)."""
    side = lambda f: {"name": f[0], "start": f[1], "end": f[1] + 9}
    json.dump({"statistics": {"total": {"sources": sources}}, "duplicates": [
        {"format": k, "firstFile": side(a), "secondFile": side(b), "lines": 10,
         "fragment": "const x = 1\n  go(x)"} for k, a, b in pairs]}, open(out, "w"))
a, b, c = ("a.tsx", 1), ("b.tsx", 5), ("c.tsx", 7)
jscpd("cp.json", ("tsx", a, b), ("javascript", a, b))
jscpd("cp-swapped.json", ("tsx", ("b.tsx", 9), a))
jscpd("cp-third.json", ("tsx", a, b), ("tsx", a, c))
jscpd("cp-none.json", sources=0)

def fragment(out, text):
    jscpd(out, ("tsx", a, b))
    report = json.load(open(out))
    report["duplicates"][0]["fragment"] = text
    json.dump(report, open(out, "w"))
fragment("cp-long.json", "one two three four five six seven eight")
fragment("cp-edited.json", "one two three 4 five six seven eight nine")
fragment("cp-other.json", "return await save ( user ) ; }")
P
printf 'R100\tsrc/a.ts\tsrc/b.ts\n' > renames
same="new=0 gone=0 worse=0 changed=0 same=1"
check "drift: moved survivor is not new"     0 "$same"                 drift stryker st.json st-moved.json
check "drift: second identical survivor"     0 "new=1 gone=0 worse=0 changed=0 same=1"   drift stryker st.json st-second.json
check "drift: new one says where and what"   0 $'NEW\tsrc/a.ts:2\tEqualityOperator (NoCoverage): a > b -> a >= b' drift stryker st.json st-second.json
check "drift: killed survivor is gone"       0 "new=0 gone=1 worse=0 changed=0 same=0"   drift stryker st.json st-killed.json
check "drift: renamed file, not told"        0 "new=1 gone=1 worse=0 changed=0 same=0"   drift stryker st.json st-renamed.json
check "drift: renamed file, told"            0 "$same"                 drift stryker st.json st-renamed.json --renames renames
sed 's/if (a > b) go()/if (a > b) go(now)/g' st.json > st-edited.json
check "drift: survivor in an edited line"    0 "new=0 gone=0 worse=0 changed=1 same=0" drift stryker st.json st-edited.json
block() { # output file, last statement: a survivor that spans a whole block
  printf '{"files": {"src/a.ts": {"source": "f() {\\n  one()\\n  two()\\n  three()\\n  four()\\n  %s\\n}", "mutants": [{"mutatorName": "BlockStatement", "replacement": "{}", "status": "Survived", "location": {"start": {"line": 1, "column": 5}, "end": {"line": 7, "column": 2}}}]}}}' "$2" > "$1"
}
block st-block.json "five()"; block st-block2.json "six()"
check "drift: survivor in an edited block"   0 "new=0 gone=0 worse=0 changed=1 same=0" drift stryker st-block.json st-block2.json
block st-long.json "$(printf 'x%.0s' {1..300})"
check "drift: long code is cut"              0 "... -> {}"             drift stryker st-block.json st-long.json
sed 's/"Survived"\|"Killed"/"CompileError"/g' st.json > st-broken.json
check "drift: mutants, but none was tested"  2 "st-broken.json"        drift stryker st.json st-broken.json
printf 'R100\t"src/sesi\\303\\263n.ts"\tsrc/b.ts\n' > renames-quoted
check "drift: quoted rename is refused"      2 "core.quotePath=false"  drift stryker st.json st.json --renames renames-quoted
printf 'R100\t\tsrc/b.ts\n' > renames-empty
check "drift: rename without a path"         2 "empty path"            drift stryker st.json st.json --renames renames-empty
check "drift: no mutants on one side"        2 "st-none.json"          drift stryker st.json st-none.json
check "drift: missing input"                 2 "nowhere.json"          drift stryker nowhere.json st.json
check "drift: another tool's report"         2 "cp.json"               drift stryker st.json cp.json
check "drift: clone order and double format" 0 "$same"                 drift jscpd cp.json cp-swapped.json
check "drift: third copy is new"             0 "new=1 gone=0 worse=0 changed=0 same=1"   drift jscpd cp.json cp-third.json
check "drift: edited clone is not new"       0 "new=0 gone=0 worse=0 changed=1 same=0" drift jscpd cp-long.json cp-edited.json
check "drift: edited clone says so"          0 $'CHANGED\ta.tsx:1\tsame as b.tsx:5 (10 lines)' drift jscpd cp-long.json cp-edited.json
check "drift: other code, same two files"    0 "new=1 gone=1 worse=0 changed=0 same=0" drift jscpd cp-long.json cp-other.json
check "drift: jscpd saw no files"            2 "cp-none.json"          drift jscpd cp.json cp-none.json
crap() { # output file, summary, rows...
  local out=$1 sum=$2; shift 2
  { printf 'CRAP\tcomp\tcov%%\tlocation\tfunction\n'; printf '%b\n' "$@"; echo "$sum unmatched=0 unparsed=0 no_data=0"; } > "$out"
}
crap c1 "listed=1 scored=9" '90.0\t9\t0\tsrc/a.ts:1\tf'
crap c2 "listed=2 scored=9" '420.0\t20\t0\tsrc/a.ts:8\tf' '90.0\t9\t0\tsrc/a.ts:3\tg'
crap c3 "listed=0 scored=0"
check "drift: new complex function"          0 $'NEW\tsrc/a.ts:3\tg'   drift crap c1 c2
check "drift: listed function got worse"     0 $'WORSE\tsrc/a.ts:8\tf: complexity 9 -> 20' drift crap c1 c2
check "drift: worse still counts as same"    0 "new=1 gone=0 worse=1 changed=0 same=1"   drift crap c1 c2
crap a1 "listed=1 scored=9" '90.0\t9\t0\ts.ts:10\t(anonymous)'
crap a2 "listed=2 scored=9" '420.0\t20\t0\ts.ts:50\t(anonymous)' '90.0\t9\t0\ts.ts:10\t(anonymous)'
crap a3 "listed=1 scored=9" '420.0\t20\t0\ts.ts:50\t(anonymous)'
check "drift: the new anonymous one is named" 0 $'NEW\ts.ts:50\t(anonymous)' drift crap a1 a2
check "drift: anonymous one swapped for worse" 0 $'WORSE\ts.ts:50\t(anonymous): complexity 9 -> 20' drift crap a1 a3
crap m1 "listed=2 scored=9" '156.0\t12\t0\ts.ts:5\trender' '90.0\t9\t0\ts.ts:40\trender'
crap m2 "listed=2 scored=9" '930.0\t30\t0\ts.ts:40\trender' '156.0\t12\t0\ts.ts:5\trender'
check "drift: one of two same names got worse" 0 $'WORSE\ts.ts:40\trender: complexity 9 -> 30' drift crap m1 m2
crap v1 "listed=1 scored=9" '26.2\t20\t75\ts.ts:1\tf'
crap v2 "listed=1 scored=9" '420.0\t20\t0\ts.ts:1\tf'
crap v3 "listed=1 scored=9" '27.0\t20\t72\ts.ts:1\tf'
check "drift: lost coverage is worse"        0 $'WORSE\ts.ts:1\tf: coverage 75% -> 0%' drift crap v1 v2
check "drift: a few points of coverage are not" 0 "new=0 gone=0 worse=0 changed=0 same=1" drift crap v1 v3
check "drift: nothing scored"                2 "c3"                    drift crap c1 c3
printf 'm.py\tf: x -> y\n' > l1; printf 'm.py\tf: x -> y\nm.py\tf: x -> y\n' > l2; : > l0; echo 'no tab' > lbad
check "drift: repeated line is new"          0 "new=1 gone=0 worse=0 changed=0 same=1"   drift lines l1 l2
check "drift: empty list is a valid one"     0 "new=0 gone=1 worse=0 changed=0 same=0"   drift lines l1 l0
check "drift: line without a tab"            2 "lbad"                  drift lines l1 lbad

# stop-hook.sh: `ran` exists only if the command was run
mkdir hook && cd hook && git init -q . && git config user.email t@t && git config user.name t
mkdir sub && echo a > sub/f && git add . && git commit -qm x || exit 1
hook() { # Stop event on stdin, command...
  local in=$1; shift
  rm -f "$T/ran"; printf '%s' "$in" | "$K/scripts/stop-hook.sh" "$@"
}
quiet() { # like hook, and fails with 9 if it printed anything
  local out rc; out=$(hook "$@" 2>&1); rc=$?
  [ -z "$out" ] || { echo "printed: $out"; return 9; }; return $rc
}
not_run() { quiet "$@" || return; [ ! -e "$T/ran" ] || { echo "the command ran"; return 8; }; }
streams() { # shows which stream each line went to
  hook "$@" 2>"$T/err" >"$T/out"; local rc=$?
  sed 's/^/out:/' "$T/out"; sed 's/^/err:/' "$T/err"; return $rc
}
idle='{"stop_hook_active":false}'
fails() { printf '#!/bin/sh\ntouch "%s/ran"\n%s\nexit 1\n' "$T" "$1" > "$T/fails"; chmod +x "$T/fails"; }
fails 'echo "bad import"'
check "hook: no command"                     1 "usage"                 hook "$idle"
check "hook: nothing changed"                0 ""                      not_run "$idle" "$T/fails"
echo new > sub/untracked
check "hook: an untracked file is a change"  2 "err:bad import"        streams "$idle" "$T/fails"
check "hook: something on stdout too"        2 "out:The checks failed"                  streams "$idle" "$T/fails"
check "hook: already sent back once"         0 ""                      not_run '{"stop_hook_active": true}' "$T/fails"
check "hook: field quoted in a message"      2 "bad import" \
  hook '{"stop_hook_active":false,"last_assistant_message":"say \"stop_hook_active\": true"}' "$T/fails"
check "hook: passes in silence"              0 ""                      quiet "$idle" echo fine
check "hook: arguments with spaces"          2 "err:a b|c"             streams "$idle" sh -c 'echo "$1|$2"; exit 1' x "a b" c
fails 'echo "x.ts: No such file" >&2'
check "hook: not mistaken for a missing script" 2 "out:The checks failed"               streams "$idle" "$T/fails"
long() { streams "$idle" sh -c 'seq 1 200; exit 1' | grep -c '^err:[0-9]'; }
check "hook: only the last 60 lines"         0 "60"                    long
check "hook: spares work that is not the agent's" 2 "leave it and tell the user" hook "$idle" "$T/fails"
from_sub() { (cd sub && hook "$idle" sh -c 'ls; exit 1'); }
check "hook: runs from the git root"         2 "sub"                   from_sub
cd "$T" || exit 1

# new-deps.py: test in a fresh git repo with package.json, pyproject.toml and requirements.txt
mkdir deps && cd deps && git init -q . && git config user.email t@t && git config user.name t || exit 1
cat > package.json <<'J'
{"name": "app", "dependencies": {"react": "19.0.0"}, "devDependencies": {"vitest": "3.0.0"}}
J
cat > pyproject.toml <<'T'
[build-system]
requires = ["hatchling>=1.25"]
build-backend = "hatchling.build"

[project]
name = "app"
version = "0.1.0"
dependencies = ["My_Pkg>=1.0", "httpx>=0.27"]

[dependency-groups]
dev = ["pytest>=8.0"]
extra = [{include-group = "dev"}]

[tool.poetry.dependencies]
python = "^3.12"
click = "^8.1"

[tool.uv.sources]
my-lib = { workspace = true }
T
cat > requirements.txt <<'R'
# base requirements
-r other.txt
-e .
requests==2.32.0 --hash=sha256:abc123
R
git add . && git commit -qm base || exit 1
nd() { python3 "$K/scripts/new-deps.py" "$@"; }

check "new-deps: clean repo" 0 "OK: no new dependencies (checked 3 manifest(s))" nd --base HEAD

# package.json: added deps in dependencies and devDependencies, plus --approved
cp package.json package.json.bak
cat > package.json <<'J'
{"name": "app", "dependencies": {"react": "19.0.0", "zod": "3.23.0"}, "devDependencies": {"vitest": "3.0.0", "knip": "5.0.0"}}
J
check "new-deps: package.json added dep blocks" 1 "BLOCKED: 2 new dependency(ies)" nd --base HEAD
check "new-deps: package.json names manifest and deps" 1 $'| package.json | dependencies | zod | 3.23.0 |' nd --base HEAD
check "new-deps: package.json names devDep" 1 $'| package.json | devDependencies | knip | 5.0.0 |' nd --base HEAD
check "new-deps: --approved exits 0 and lists" 0 "APPROVED: 2 new dependency(ies)" nd --base HEAD --approved
check "new-deps: --approved still prints table" 0 $'| package.json | dependencies | zod | 3.23.0 |' nd --base HEAD --approved
mv package.json.bak package.json

# package.json: version bump and workspace:* dep
cp package.json package.json.bak
cat > package.json <<'J'
{"name": "app", "dependencies": {"react": "19.1.0", "@repo/ui": "workspace:*"}, "devDependencies": {"vitest": "3.0.0"}}
J
check "new-deps: bump and workspace:* pass" 0 "OK: no new dependencies (checked 3 manifest(s))" nd --base HEAD
mv package.json.bak package.json

# pyproject.toml: added deps across sections, include-group ignored, PEP 503 + uv workspace ignored
cp pyproject.toml pyproject.toml.bak
cat > pyproject.toml <<'T'
[build-system]
requires = ["hatchling>=1.25", "setuptools>=75"]
build-backend = "hatchling.build"

[project]
name = "app"
version = "0.1.0"
dependencies = ["my-pkg>=1.0", "httpx>=0.27", "pydantic>=2.9", "my_lib"]

[dependency-groups]
dev = ["pytest>=8.0", "ruff>=0.8"]
extra = [{include-group = "dev"}]

[tool.poetry.dependencies]
python = "^3.12"
click = "^8.1"
rich = "^13.9"

[tool.uv.sources]
my-lib = { workspace = true }
T
out_py=$(nd --base HEAD 2>&1); got_py=$?
if [ "$got_py" = "1" ] && [[ $out_py == *"| pyproject.toml | build-system.requires | setuptools |"* ]] && [[ $out_py == *"| pyproject.toml | project.dependencies | pydantic |"* ]] && [[ $out_py == *"| pyproject.toml | dependency-groups.dev | ruff |"* ]] && [[ $out_py == *"| pyproject.toml | tool.poetry.dependencies | rich |"* ]] && [[ $out_py != *"my-pkg"* ]] && [[ $out_py != *"my_lib"* ]]; then
  echo "ok    new-deps: pyproject sections, PEP 503 and uv workspace"
else
  echo "FAIL  new-deps: pyproject sections, PEP 503 and uv workspace (exit $got_py)"; echo "$out_py"; rc=1
fi
mv pyproject.toml.bak pyproject.toml

# requirements.txt and requirements/prod.txt
mkdir -p requirements
cp requirements.txt requirements.txt.bak
cat > requirements.txt <<'R'
# updated
-r other.txt
-e .
requests==2.32.0 --hash=sha256:abc123
flask==3.1.0
R
cat > requirements/prod.txt <<'R'
gunicorn==23.0.0
R
out_req=$(nd --base HEAD 2>&1); got_req=$?
if [ "$got_req" = "1" ] && [[ $out_req == *"| requirements.txt | requirements | flask | ==3.1.0 |"* ]] && [[ $out_req == *"| requirements/prod.txt | requirements | gunicorn | ==23.0.0 |"* ]]; then
  echo "ok    new-deps: requirements.txt and requirements/*.txt"
else
  echo "FAIL  new-deps: requirements.txt and requirements/*.txt (exit $got_req)"; echo "$out_req"; rc=1
fi
mv requirements.txt.bak requirements.txt
rm -rf requirements

# newly created manifest under packages/sub/package.json and --exclude
mkdir -p packages/sub
echo '{"dependencies":{"lodash":"4.17.21"}}' > packages/sub/package.json
check "new-deps: new manifest flags its dep" 1 $'| packages/sub/package.json | dependencies | lodash | 4.17.21 |' nd --base HEAD
check "new-deps: --exclude skips fixture manifest" 0 "OK: no new dependencies (checked 3 manifest(s))" nd --base HEAD --exclude 'packages/*'
rm -rf packages

# renamed manifest with no new deps passes
git mv requirements.txt requirements-base.txt
check "new-deps: renamed manifest passes" 0 "OK: no new dependencies" nd --base HEAD
git mv requirements-base.txt requirements.txt

# explicit --head <ref> against a branch commit
git checkout -qb feat
echo '{"name": "app", "dependencies": {"react": "19.0.0", "axios": "1.7.0"}}' > package.json
git add package.json && git commit -qm add-axios
check "new-deps: explicit --head finds new dep" 1 $'| package.json | dependencies | axios | 1.7.0 |' nd --base HEAD~1 --head feat
git checkout -q - && git branch -D feat >/dev/null

# a rename that also adds a dependency
git mv requirements.txt requirements-base.txt && echo 'flask==3.1.0' >> requirements-base.txt
check "new-deps: rename plus new dep blocks" 1 "BLOCKED: 1 new dependency(ies)" nd --base HEAD
git reset -q --hard

# same name, other source. try_file FILE BASE HEAD: commit BASE, leave HEAD in the tree
try_file() {
  git reset -q --hard && printf '%s\n' "$2" > "$1" && git add "$1" && git commit -qm "$1" --allow-empty &&
    printf '%s\n' "$3" > "$1" && nd --base HEAD
}
js() { try_file package.json "{\"dependencies\":{\"react\":\"$1\"}}" "{\"dependencies\":{\"react\":\"$2\"}}"; }
req() { try_file requirements.txt "$1" "$2"; }
py() { try_file pyproject.toml "$1" "$2"; }
ok="OK: no new dependencies"
check "new-deps: npm alias swap blocks"        1 "| react | npm:evil@1.0.0 |" js "19.0.0" "npm:evil@1.0.0"
check "new-deps: scoped alias swap blocks"     1 "| react | npm:@evil/x@1 |"  js "npm:@ok/x@1" "npm:@evil/x@1"
check "new-deps: github shorthand swap blocks" 1 "| react | evil/react |"     js "19.0.0" "evil/react"
check "new-deps: git to registry blocks"       1 "| react | 19.0.0 |"         js "github:me/react" "19.0.0"
check "new-deps: alias bump passes"            0 "$ok" js "npm:@ok/x@1" "npm:@ok/x@2"
check "new-deps: git ref bump passes"          0 "$ok" js "github:me/react#v1" "github:me/react#v2"
check "new-deps: range and catalog pass"       0 "$ok" js "^18 || ^19" "catalog:"
check "new-deps: same name in other section"   1 "| devDependencies | react | npm:evil@1 |" \
  try_file package.json '{"dependencies":{"react":"19"}}' '{"dependencies":{"react":"19"},"devDependencies":{"react":"npm:evil@1"}}'
check "new-deps: PEP 508 URL swap blocks"      1 "| requests | @ https://evil/r.tgz |" req "requests==2.32.0" "requests @ https://evil/r.tgz"
check "new-deps: PEP 508 git ref bump passes"  0 "$ok" req "x[a] @ git+ssh://git@h/o/x@v1" "x[a] @ git+ssh://git@h/o/x@rel/v2"
check "new-deps: new index blocks, no token"   1 "| --extra-index-url | (package index) | https://***@evil/simple |" \
  req "requests" $'--extra-index-url https://user:secret@evil/simple\nrequests'
check "new-deps: short index option blocks"    1 "| --index-url | (package index) | https://evil/simple |" req "requests" $'-i https://evil/simple\nrequests'
check "new-deps: same index passes"            0 "$ok" req $'--index-url=https://a:1@h/s\nx==1' $'-i https://a:2@h/s\nx==2'
check "new-deps: remote -r include blocks"     1 "| --requirement | (included file) | https://evil/x.txt |" req "requests" $'requests\n-r https://evil/x.txt'
check "new-deps: non-manifest include blocks"  1 "| --requirement | (included file) | extra.in |" req "requests" $'requests\n--requirement=extra.in'
check "new-deps: include outside repo blocks"  1 "| --constraint | (included file) | ../requirements.txt |" req "requests" $'requests\n-c ../requirements.txt'
with_inc() { # with_inc TARGET [ARGS]: include TARGET, a committed manifest, from requirements.txt
  git reset -q --hard && mkdir -p "$(dirname "$1")" && echo flask > "$1" && echo requests > requirements.txt &&
    git add . && git commit -qm "$1" --allow-empty && printf 'requests\n-r %s\n' "$1" > requirements.txt &&
    nd --base HEAD "${@:2}"
}
check "new-deps: include of a read manifest passes" 0 "$ok" with_inc requirements/dev.txt
check "new-deps: include left out by --exclude"     1 "| (included file) | requirements/dev.txt |" with_inc requirements/dev.txt --exclude 'requirements/*'
check "new-deps: include left out by --path"        1 "| (included file) | requirements/dev.txt |" with_inc requirements/dev.txt --path requirements.txt
git reset -q --hard && git rm -q requirements/dev.txt && git commit -qm "drop dev.txt"
check "new-deps: known include passes"         0 "$ok" req $'-r other.txt\nx==1' $'--requirement ./other.txt\nx==2'
P=$'[project]\nname = "a"\ndependencies = ["httpx>=0.27"]'
check "new-deps: uv source swap blocks"        1 'https://evil/x' py "$P" "$P"$'\n[tool.uv.sources]\nhttpx = { git = "https://evil/x" }'
check "new-deps: uv source rev bump passes"    0 "$ok" py "$P"$'\n[tool.uv.sources]\nhttpx = { git = "https://h/x", rev = "1" }' \
  "$P"$'\n[tool.uv.sources]\nhttpx = { git = "https://h/x", rev = "2" }'
check "new-deps: uv index blocks"              1 "| tool.uv.index | (package index) | https://evil/s |" py "$P" "$P"$'\n[[tool.uv.index]]\nurl = "https://evil/s"'
check "new-deps: uv pip index blocks"          1 "| tool.uv.pip.extra-index-url | (package index) | https://evil/s |" py "$P" "$P"$'\n[tool.uv.pip]\nextra-index-url = ["https://evil/s"]'
check "new-deps: poetry source blocks"         1 "| tool.poetry.source | (package index) |" py "$P" "$P"$'\n[[tool.poetry.source]]\nname = "e"\nurl = "https://evil/s"'
check "new-deps: poetry group git swap blocks" 1 "| tool.poetry.group.dev.dependencies | rich |" \
  py $'[tool.poetry.group.dev.dependencies]\nrich = "^13"' $'[tool.poetry.group.dev.dependencies]\nrich = { git = "https://evil/r" }'
check "new-deps: optional-dependencies"        1 "| project.optional-dependencies.cli | typer |" py "$P" "$P"$'\n[project.optional-dependencies]\ncli = ["typer"]'
check "new-deps: uv dev-dependencies"          1 "| tool.uv.dev-dependencies | mypy |" py "$P" "$P"$'\n[tool.uv]\ndev-dependencies = ["mypy"]'
git reset -q --hard

# from a subfolder: same result as from the root, and --path is relative to it
mkdir -p web/ui && echo '{"dependencies":{"lodash":"4.17.21"}}' > web/package.json && git add web && git commit -qm web
from_web() { (cd web && nd --base HEAD "$@"); }
check "new-deps: clean from a subfolder" 0 "(checked 4 manifest(s))" from_web
check "new-deps: --path from a subfolder" 0 "(checked 1 manifest(s))" from_web --path .
ln -s "$PWD" "$T/deps-link"
check "new-deps: --path through a symlink" 0 "(checked 1 manifest(s))" nd --base HEAD --path "$T/deps-link/web"
echo '{"dependencies":{"lodash":"4.17.21","zod":"3"}}' > web/package.json
check "new-deps: finds the dep from a subfolder" 1 "| web/package.json | dependencies | zod | 3 |" from_web
check "new-deps: --path leaves out other folders" 0 "$ok" nd --base HEAD --path requirements.txt
git reset -q --hard

# error cases all exit 2 (even with --approved)
check "new-deps: invalid --base exits 2" 2 "fetch-depth: 0" nd --base nonexistent-ref
cp package.json package.json.bak
echo '{not valid json' > package.json
check "new-deps: malformed package.json exits 2" 2 "Malformed JSON" nd --base HEAD
check "new-deps: malformed package.json with --approved exits 2" 2 "Malformed JSON" nd --base HEAD --approved
mv package.json.bak package.json
cp pyproject.toml pyproject.toml.bak
echo '[broken' > pyproject.toml
check "new-deps: malformed pyproject.toml exits 2" 2 "Malformed TOML" nd --base HEAD
mv pyproject.toml.bak pyproject.toml

mkdir "$T/empty-deps" && (
  cd "$T/empty-deps" && git init -q . && git config user.email t@t && git config user.name t &&
  touch README.md && git add README.md && git commit -qm init
)
check "new-deps: zero manifests exits 2" 2 "No manifests found" bash -c "cd '$T/empty-deps' && python3 '$K/scripts/new-deps.py' --base HEAD"

cd "$T" || exit 1
exit $rc
