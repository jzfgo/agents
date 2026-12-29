#!/bin/bash
# Tests for install.sh and the GitHub Actions line. CI runs them on every PR.
#
# Usage: tests/run.sh                                       everything, in parallel (~15 s)
#        tests/run.sh installer                             one part
#        tests/run.sh both <bash|dash>                      two harnesses sharing a cache
#        tests/run.sh line <bash|dash> <claude|agy|space>   the line and its refresh
#
# Needs jq. HOME, the cache, gh and the clock are all fakes inside a temporary
# folder, so nothing touches the real installs or the network. The folder is left
# behind for inspection; the system clears it with the rest of its temporary files.
# Exits 1 if any check fails.

K=$(cd "$(dirname "$0")/.." && pwd) || exit 1
command -v jq > /dev/null || { echo "jq is required" >&2; exit 1; }
T=$(mktemp -d "${TMPDIR:-/tmp}/statusline-tests.XXXXXX") && [ -d "$T" ] || exit 1
T=$(cd "$T" && pwd) || exit 1      # macOS ends TMPDIR in a slash; drop the double one

if [ $# -eq 0 ]; then
  shells=bash
  if command -v dash > /dev/null; then shells='bash dash'; else echo "dash not found: only bash is tested"; fi
  pids=()
  start() { "$0" "$@" > "$T/$(echo "$*" | tr ' ' -).log" 2>&1 < /dev/null & pids+=($!); }
  start installer
  for shell in $shells; do
    start both "$shell"
    for where in claude agy space; do start line "$shell" "$where"; done
  done
  rc=0
  for pid in "${pids[@]}"; do wait "$pid" || rc=1; done
  cat "$T"/*.log
  [ "$rc" -eq 0 ] && echo "all passed" || echo "FAILED (logs in $T)"
  exit "$rc"
fi

case "$*" in
  installer|'both bash'|'both dash') ;;
  'line bash claude'|'line bash agy'|'line bash space') ;;
  'line dash claude'|'line dash agy'|'line dash space') ;;
  *) sed -n '4,7s/^# \{0,1\}//p' "$0" >&2; exit 2 ;;
esac
s=${2-}
export HOME=$T/home; mkdir "$HOME" || exit 1     # never the real one, from here on
unset CLAUDE_CONFIG_DIR GH_ACTIONS_INCLUDED_USD GH_TOKEN XDG_CACHE_HOME
pass=0; fail=0
ok() { if eval "$2"; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL: $1"; fi; }
finish() { echo "$*: pass=$pass fail=$fail"; [ "$fail" -eq 0 ]; exit; }

mkdir "$T/bin"
cat > "$T/bin/gh" <<'G'
#!/bin/sh
echo "$*" >> "$FAKE/log"
[ -s "$FAKE/slow" ] && sleep 1
[ -s "$FAKE/fail" ] && { echo "HTTP 500" >&2; exit 1; }
q=; j=; for a; do [ -n "$q" ] && { j=$a; q=; }; [ "$a" = --jq ] && q=1; done
out() { if [ -n "$j" ]; then jq -r "$j"; else cat; fi; }
case "$*" in
  "api user "*) if [ -s "$FAKE/noscope" ]; then echo '{"login":"octo"}'; else echo "{\"login\":\"octo\",\"plan\":{\"name\":\"$(cat "$FAKE/plan")\"}}"; fi | out ;;
  *billing/usage*) [ -s "$FAKE/noscope" ] && { echo 'gh: Not Found (HTTP 404)' >&2; exit 1; }; out < "$FAKE/usage" ;;
  *user/repos*) out < "$FAKE/repos" ;;
  *actions/runs*) [ -s "$FAKE/depfail" ] && exit 1; out < "$FAKE/runs" ;;
esac
G
# The clock is the epoch in $FAKE/now. GNU and BSD date take it differently.
if /bin/date -u -d @0 +%s > /dev/null 2>&1; then
  at() { /bin/date -u -d "${1}Z" +%s > "$FAKE/now"; }; epoch_flag='-d @'
else
  at() { /bin/date -j -u -f %Y-%m-%dT%H:%M:%S "$1" +%s > "$FAKE/now"; }; epoch_flag='-r '
fi
cat > "$T/bin/date" <<G
#!/bin/sh
for a; do :; done
exec /bin/date -u $epoch_flag"\$(cat "\$FAKE/now")" "\$a"
G
chmod +x "$T/bin/gh" "$T/bin/date"; export PATH=$T/bin:$PATH FAKE=$T/fake; mkdir "$FAKE"
on() { echo 1 > "$FAKE/$1"; }; off() { : > "$FAKE/$1"; }
off log; off slow; off fail; off noscope; off depfail; echo pro > $FAKE/plan
item() { echo "{\"date\":\"$1T00:00:00Z\",\"product\":\"$2\",\"unitType\":\"$3\",\"repositoryName\":\"$4\",\"grossAmount\":$5,\"netAmount\":$6}"; }
usage() { local IFS=,; echo "{\"usageItems\":[$*]}" > $FAKE/usage; }
REPOS='[{"name":"alpha"},{"name":"beta"}]'; echo "$REPOS" > $FAKE/repos; echo '{"workflow_runs":[]}' > $FAKE/runs
at 2026-11-16T00:00:00; usage "$(item 2026-11-02 actions Minutes alpha 6 0)"
IN='{"model":{"display_name":"M"},"cwd":"/","context_window":{"used_percentage":5}}'
inst() { sh "$K/scripts/install.sh" "$@"; }
N=$K/assets/shared/statusline-github-usage.sh

if [ "$1" = installer ]; then
for h in claude agy; do
  export HOME=$T/home-$h; mkdir $HOME; D=$HOME/.claude; [ $h = agy ] && D=$HOME/.gemini; G=$D/statusline-github-usage.sh
  o=$(inst $h); ok "$h plan writes nothing" '[ -z "$(ls -A $HOME)" ]'; ok "$h off by default" '! echo "$o" | grep -q github'
  inst $h --yes >/dev/null; ok "$h clean without" '[ -f $D/statusline-command.sh ] && [ ! -e $G ]'
  ok "$h uptodate" 'inst $h --yes | grep -q "already up to date"'
  o=$(inst $h --github 2>&1); ok "$h plan github" 'echo "$o" | grep -q "+ create github script: $G" && [ ! -e $G ]'
  inst $h --github --yes >/dev/null; ok "$h installed" 'cmp -s $G $N && [ -x $G ]'
  ok "$h second run" 'inst $h --yes | grep -q "already up to date" && inst $h --github | grep -q "already up to date"'
  echo '# old' >> $G; o=$(inst $h); ok "$h update without flag" 'echo "$o" | grep -q "~ update github script"'
  inst $h --yes >/dev/null; ok "$h updated + bak" 'cmp -s $G $N && grep -q "# old" $G.bak'
  mkdir -p $HOME/.cache/statusline; echo x > $HOME/.cache/statusline/github
  o=$(inst $h --no-github); ok "$h remove plan" 'echo "$o" | grep -q -- "- remove github script" && [ -e $G ]'
  inst $h --no-github --yes >/dev/null; ok "$h removed, cache kept" '[ ! -e $G ] && [ -e $G.bak ] && [ -e $HOME/.cache/statusline/github ]'
  ok "$h stays removed" 'inst $h | grep -q "already up to date" && inst $h --no-github | grep -q "already up to date"'
  export HOME=$T/clean-$h; mkdir $HOME; inst $h --github --yes >/dev/null; ok "$h clean with" '[ $(find $HOME -type f | wc -l) -eq 3 ]'
done
export HOME=$T/two; mkdir $HOME; for h in claude agy; do inst $h --github --yes >/dev/null; done
inst claude --no-github --yes >/dev/null; ok "removal leaves agy" '[ -e $HOME/.gemini/statusline-github-usage.sh ] && [ ! -e $HOME/.claude/statusline-github-usage.sh ]'
P="$T/with space/cfg"; inst claude --config-dir "$P" --github --yes >/dev/null; ok "space dir" '[ -e "$P/statusline-github-usage.sh" ] && inst claude --config-dir "$P" | grep -q "already up"'
inst claude --config-dir "$P" --no-github --yes >/dev/null; ok "space dir removal" '[ ! -e "$P/statusline-github-usage.sh" ]'
# The first run sees no folder and the second one does: both must spell it the same.
for d in "$T//slash-a/cfg" "$T/slash-b//cfg/"; do inst claude --config-dir "$d" --yes >/dev/null; ok "double slash in $d" 'inst claude --config-dir "$d" 2>&1 | grep -q "already up"'; done
for h in "$T//home-c" "$T/home-d/"; do mkdir "$h"; HOME=$h inst claude --yes >/dev/null; ok "HOME=$h" 'HOME=$h inst claude 2>&1 | grep -q "already up" && grep -q "bash ~/.claude/statusline-command.sh" "$h/.claude/settings.json"'; done
mkdir "$T/slash-e"; echo "{\"statusLine\":{\"command\":\"bash $T//slash-e/statusline-command.sh\"}}" > "$T/slash-e/settings.json"; ok "entry written with a double slash" 'inst claude --config-dir "$T/slash-e" >/dev/null 2>&1'
CLAUDE_CONFIG_DIR=$T/env inst claude --github --yes >/dev/null; ok "CLAUDE_CONFIG_DIR" '[ -e $T/env/statusline-github-usage.sh ]'
for a in "codex --github" "codex --no-github" "shared" "claude --github --no-github" "nope"; do o=$(inst $a 2>&1 >/dev/null); rc=$?; ok "rc2 + message: $a" '[ $rc -eq 2 ] && [ -n "$o" ]'; done
inst codex --yes >/dev/null; ok "codex still installs" 'grep -q status_line $HOME/.codex/config.toml'
export HOME=$T/foreign; mkdir -p $HOME/.claude; echo '{"statusLine":{"command":"other"}}' > $HOME/.claude/settings.json; inst claude --github >/dev/null 2>&1; rc=$?; ok "foreign rc3" '[ $rc -eq 3 ]'
# --replace swaps only the command: every other key, "padding" included, keeps its value and order.
for h in claude agy; do
  export HOME=$T/replace-$h; S=$HOME/.claude/settings.json; c='bash ~/.claude/statusline-command.sh'
  [ $h = agy ] && { S=$HOME/.gemini/antigravity-cli/settings.json; c='bash ~/.gemini/statusline-command.sh'; }
  mkdir -p "$(dirname $S)"; echo '{"env":{"TOKEN":"x"},"statusLine":{"type":"command","command":"other","padding":2},"permissions":{"allow":["Bash(ls)"]}}' > $S; cp $S $T/before
  inst $h --yes >/dev/null 2>&1; rc=$?; ok "$h --yes alone does not replace" '[ $rc -eq 3 ] && cmp -s $S $T/before'
  o=$(inst $h --replace); ok "$h replace plan writes nothing" 'echo "$o" | grep -q "~ update settings" && cmp -s $S $T/before && [ ! -e $S.bak ]'
  inst $h --replace --yes >/dev/null
  ok "$h replaced" '[ "$(jq -c .statusLine $S)" = "{\"type\":\"command\",\"command\":\"$c\",\"padding\":2}" ]'
  ok "$h replace keeps the other keys" '[ "$(jq -c "del(.statusLine)" $S)" = "$(jq -c "del(.statusLine)" $T/before)" ]'
  ok "$h replace backs up" 'cmp -s $S.bak $T/before'
  ok "$h uptodate after replace" 'inst $h --yes | grep -q "already up to date"'
  echo '{"statusLine":{"command":"other","enabled":false}}' > $S; inst $h --replace --yes >/dev/null; ok "$h replace turns it on" 'jq -e ".statusLine.enabled == true" $S >/dev/null'
  for v in '"other"' "\"$c\"" '[]' false; do
    echo "{\"statusLine\":$v,\"a\":1}" > $S; cp $S $T/before
    inst $h --yes >/dev/null 2>&1; rc=$?; ok "$h statusLine $v is foreign" '[ $rc -eq 3 ] && cmp -s $S $T/before'
    inst $h --replace --yes >/dev/null 2>&1; ok "$h replaces statusLine $v" '[ "$(jq -c . $S)" = "{\"statusLine\":{\"type\":\"command\",\"command\":\"$c\"},\"a\":1}" ]'
  done
  echo '{"statusLine":{"padding":2}}' > $S; inst $h --yes >/dev/null; ok "$h keeps padding without a command" '[ "$(jq -c .statusLine $S)" = "{\"padding\":2,\"type\":\"command\",\"command\":\"$c\"}" ]'
done
# codex: status_line belongs in [tui]. The subtables around it are other tables, and one
# holds a status_line of its own that must be left alone. $1 is what [tui] holds.
export HOME=$T/codex; X=$HOME/.codex/config.toml; mkdir -p $HOME/.codex; ours=$(sed 1d $K/assets/codex/config.toml)
toml() { printf '%s\n' 'model = "m"  # mine' '' '[tui.before]' 'status_line = ["decoy"]' '' '[tui] # look' ${1:+"$1"} 'theme = "dark"' '' '[tui.after]' '"m" = 1' '' '[projects."/x"]' 'trust_level = "trusted"'; }
toml > $X; toml > $T/before; toml "$ours" > $T/want
o=$(inst codex); ok "codex plan writes nothing" 'echo "$o" | grep -q "~ update config" && cmp -s $X $T/before'
inst codex --yes >/dev/null; ok "codex adds status_line to [tui] only" 'cmp -s $X $T/want'; ok "codex backs up" 'cmp -s $X.bak $T/before'
ok "codex uptodate" 'inst codex --yes | grep -q "already up to date" && cmp -s $X $T/want'
toml $'status_line = [\n  "other",\n]' > $X; cp $X $T/before
inst codex --yes >/dev/null 2>&1; rc=$?; ok "codex foreign rc3" '[ $rc -eq 3 ] && cmp -s $X $T/before'
o=$(inst codex --replace); ok "codex replace plan writes nothing" 'echo "$o" | grep -q "~ update config" && cmp -s $X $T/before'
inst codex --replace --yes >/dev/null; ok "codex replaces status_line in [tui] only" 'cmp -s $X $T/want'; ok "codex replace backs up" 'cmp -s $X.bak $T/before'
printf '[tui.after]\nx = 1\n' > $X; inst codex --yes >/dev/null; ok "codex adds a missing [tui]" '{ printf "[tui.after]\nx = 1\n\n"; cat $K/assets/codex/config.toml; } | cmp -s - $X'
ok "codex uptodate after adding [tui]" 'inst codex --yes | grep -q "already up to date"'
# Other valid spellings. $1 name, $2 the config, $3 what it must become: @ is where
# status_line goes (with $4 in front of it). A second run must find nothing to do.
spelling() {
  printf '%s\n' "$2" > $X; printf '%s\n' "${3%%@*}$4$ours${3#*@}" > $T/want
  inst codex --replace --yes >/dev/null; ok "codex $1" 'cmp -s $X $T/want'
  ok "codex $1: uptodate" 'inst codex --yes | grep -q "already up to date"'
}
for t in '[ tui ]' '["tui"]' "[ 'tui' ] # x"; do
  spelling "$t" "$t"$'\ntheme = "dark"' "$t"$'\n@\ntheme = "dark"' ''
  spelling "$t replaced" "$t"$'\n"status_line" = ["other"]\ntheme = "dark"' "$t"$'\n@\ntheme = "dark"' ''
done
spelling 'tui.status_line' $'a = 1\ntui.status_line = ["other"]\n[z]\nb = 2' $'a = 1\n@\n[z]\nb = 2' 'tui.'
spelling 'tui.<key> only' $'a = 1\ntui.theme = "dark"\n[z]\nb = 2' $'a = 1\n@\ntui.theme = "dark"\n[z]\nb = 2' 'tui.'
spelling 'tui.status_line in another table' $'[z]\ntui.status_line = ["decoy"]' $'[z]\ntui.status_line = ["decoy"]\n\n[tui]\n@' ''
spelling '] in a string and a comment' $'[tui]\nstatus_line = [ # ]\n  "a]", # "b"]\n  \'c]\',\n]\nx = 1' $'[tui]\n@\nx = 1' ''
spelling 'nested array before it' $'[tui]\nm = [\n  ["a"],\n]\nstatus_line = ["other"]\nx = 1' $'[tui]\nm = [\n  ["a"],\n]\n@\nx = 1' ''
spelling 'header inside a string' $'s = """\n[tui]\nstatus_line = ["decoy"]\n"""\nx = 1' $'s = """\n[tui]\nstatus_line = ["decoy"]\n"""\nx = 1\n\n[tui]\n@' ''
# Already ours, in another spelling: nothing to do, even without --replace.
a=${ours#*=}
for c in "[tui]"$'\n'"\"status_line\" =$a" "tui.\"status_line\" =$a" "[tui]"$'\n'"status_line =${a//\"/\'}"; do
  printf '%s\n' "$c" > $X; ok "codex already ours: ${c%%=*}" 'inst codex --yes 2>&1 | grep -q "already up to date"'
done
# Close to ours but not ours: two names in one string, plain or with quotes inside, and one item more.
for c in "$(echo $ours | sed 's/", "/ /')" "$(echo $ours | sed "s/\"hostname\", \"project-root\"/'hostname\" \"project-root'/")" "${ours%]*}"$'"""extra"""]'; do
  printf '[tui]\n%s\n' "$c" > $X; cp $X $T/before; inst codex --yes >/dev/null 2>&1; rc=$?; ok "codex not ours: $c" '[ $rc -eq 3 ] && cmp -s $X $T/before'
done
printf 'x = 1\n[tui]' > $X; inst codex --yes >/dev/null; ok "codex no final newline" '{ printf "x = 1\n[tui]\n"; printf "%s\n" "$ours"; } | cmp -s - $X'
for c in 'tui = { theme = "dark" }' $'[tui]\nstatus_line = [\n  "a",' $'s = """\nopen'; do
  printf '%s\n' "$c" > $X; cp $X $T/before; o=$(inst codex --replace --yes 2>&1); rc=$?; ok "codex refuses: $c" '[ $rc -eq 1 ] && [ -n "$o" ] && cmp -s $X $T/before'
done
export HOME=$T/ns
on noscope; o=$(inst claude --github 2>&1); rc=$?; off noscope; ok "scope warning rc0" '[ $rc -eq 0 ] && echo "$o" | grep -q "gh auth refresh -h github.com -s user" && echo "$o" | grep -q "change your GitHub profile"'
on fail; o=$(inst claude --github 2>&1); off fail; ok "gh failure shown" 'echo "$o" | grep -q "HTTP 500"'
echo mystery > $FAKE/plan; o=$(inst claude --github 2>&1); ok "unknown plan warned" 'echo "$o" | grep -q "unknown GitHub plan"'
# gh often sits in /usr/bin beside the tools the installer needs: link everything but gh.
# jq may live elsewhere (Homebrew), so link the one in use.
mkdir $T/nogh; ln -s /usr/bin/* /bin/* $T/nogh 2>/dev/null; rm -f $T/nogh/gh; ln -sf "$(command -v jq)" $T/nogh/jq
o=$(PATH=$T/nogh inst claude --github 2>&1); rc=$?; ok "no gh warning" '[ $rc -eq 0 ] && echo "$o" | grep -q "gh is not installed"'
finish installer
fi

for h in claude agy; do inst $h --github --yes >/dev/null; done
P="$T/with space/cfg"; inst claude --config-dir "$P" --github --yes >/dev/null
# a refresh is over once the attempt has the current fake time and the lock is gone
wait_idle() { for i in $(seq 200); do [ "$(cat $C/statusline/github.attempt 2>/dev/null)" = "$(cat $FAKE/now)" ] && [ ! -e $C/statusline/github.lock ] && return; sleep .05; done; echo "TIMEOUT refresh"; fail=$((fail+1)); }
fresh() { C=$(mktemp -d "$T/cache.XXXXXX") || exit 1; export XDG_CACHE_HOME=$C; off log; }
r() { printf %s "$IN" | $s "$1" 2>$T/err | sed $'s/\033\\[[0-9;]*m//g' | sed -n 3p; }
q() { grep -c billing/usage $FAKE/log; }
run() { fresh; r "$f" >/dev/null; wait_idle; o=$(r "$f"); }
later() { echo $(( $(cat $FAKE/now) + 1801 )) > $FAKE/now; }
again() { later; r "$f" >/dev/null; wait_idle; o=$(r "$f"); }
who="$s ${3-}"
chk() { if [ "${o#* }" = "$2" ] && [ ! -s $T/err ]; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL $who $1: [$o] $(cat $T/err)"; fi; }

if [ "$1" = both ]; then
  A=$HOME/.claude/statusline-command.sh; B=$HOME/.gemini/statusline-command.sh
  # Like the mkdir of uutils (Ubuntu 26.04): two at once can both succeed. The lock
  # must not depend on it.
  cat > "$T/bin/mkdir" <<'M'
#!/bin/sh
[ "$1" = -p ] && exec /bin/mkdir "$@"
[ -e "$1" ] && exit 1
sleep .3; /bin/mkdir "$1" 2>/dev/null || [ -d "$1" ]
M
  chmod +x "$T/bin/mkdir"
  fresh; on slow
  for i in 1 2 3 4 5; do for d in $A $B; do printf %s "$IN" | $s $d >/dev/null & done; done; wait
  wait_idle; off slow; ok "one refresh for 10 renders ($(q))" '[ $(q) -eq 1 ]'
  a=$(r $A); b=$(r $B); ok "same data" '[ -n "$a" ] && [ "$a" = "$b" ]'
  for i in 1 2 3 4 5 6; do $s $HOME/.gemini/statusline-github-usage.sh & done; wait; ok "late arrivals skip" '[ $(q) -eq 1 ]'
  fresh; on slow; r $A >/dev/null
  ok "render does not wait" '[ ! -e $C/statusline/github ]'; wait_idle; off slow
  rm "$T/bin/mkdir"     # the checks below use the real one
  # A lock may be a file, or a directory from an older copy: a recent one blocks, an old one is cleared.
  for make in touch mkdir; do
    fresh; mkdir -p $C/statusline; L=$C/statusline/github.lock; $make $L
    $s $HOME/.gemini/statusline-github-usage.sh; ok "recent lock blocks ($make)" '[ $(q) -eq 0 ] && [ -e $L ]'
    touch -t 202001010000 $L
    $s $HOME/.gemini/statusline-github-usage.sh; ok "old lock is cleared ($make)" '[ $(q) -eq 1 ] && [ ! -e $L ]'
  done
  fresh; L=$C/statusline/github.lock; mkdir -p $L; touch $L/keep; touch -t 202001010000 $L
  $s $HOME/.gemini/statusline-github-usage.sh; ok "old lock with contents is kept" '[ $(q) -eq 0 ] && [ -e $L/keep ]'
  inst agy --no-github --yes >/dev/null; ok "after removal: two lines" '[ "$(printf %s "$IN" | $s $B | wc -l | tr -d " ")" = 1 ]'
  finish both $s
fi

case $3 in claude) f=$HOME/.claude ;; agy) f=$HOME/.gemini ;; space) f=$P ;; esac; f=$f/statusline-command.sh
usage "$(item 2026-11-02 actions Minutes alpha 6 0)" "$(item 2026-11-16 Actions minutes octo/beta 0.6 0)" "$(item 2026-11-03 actions Minutes publicrepo 9 0)" "$(item 2026-11-03 copilot Requests '' 3 1.25)"
run; chk lasts "Actions 37% (1100/3000 min) | today 100 min | lasts until reset (resets in 15d 0h) | billed \$1.25"
usage "$(item 2026-11-02 actions Minutes alpha 12 0)"; run; chk "runs out" "Actions 67% (2000/3000 min) | today 0 min | runs out in ~7d 12h (resets in 15d 0h) | billed \$0"
echo free > $FAKE/plan; run; chk "free plan, used up" "Actions 100% (2000/2000 min) | today 0 min | quota used up (resets in 15d 0h) | billed \$0"
echo mystery > $FAKE/plan; again; chk "unknown plan hides old figure" ""
at 2026-11-16T00:00:00; export GH_ACTIONS_INCLUDED_USD=24; run; chk override "Actions 50% (2000/4000 min) | today 0 min | lasts until reset (resets in 15d 0h) | billed \$0"
export GH_ACTIONS_INCLUDED_USD=junk; run; chk "bad override" ""; unset GH_ACTIONS_INCLUDED_USD; echo pro > $FAKE/plan
usage "$(item 2026-11-02 actions Minutes alpha 20 2)"; run; chk over "Actions 111% (3333/3000 min) | today 0 min | quota used up (resets in 15d 0h) | billed \$2"
echo '{"workflow_runs":[{"path":"dynamic/dependabot/x","created_at":"2026-11-16T01:00:00Z","run_started_at":"2026-11-16T01:00:00Z","updated_at":"2026-11-16T01:49:30Z"},{"path":"dynamic/pages/x","created_at":"2026-11-16T01:00:00Z","run_started_at":"2026-11-16T01:00:00Z","updated_at":"2026-11-16T05:00:00Z"}]}' > $FAKE/runs
usage "$(item 2026-11-16 actions Minutes alpha 6.3 0)"; run; V="Actions 33% (1000/3000 min) | today 1000 min | lasts until reset"; chk dependabot "$V (resets in 15d 0h) | billed \$0"
on depfail; off log; again; chk "dependabot failure keeps old" "$V (resets in 14d 23h) | billed \$0"
r "$f" >/dev/null; sleep .3; ok "$who no retry before interval" '[ $(q) -eq 1 ]'; off depfail
on fail; again; chk "gh failure keeps old" "$V (resets in 14d 22h) | billed \$0"; off fail
echo '{"workflow_runs":[{"path":null,"created_at":"2026-11-16T01:00:00Z","run_started_at":null,"updated_at":null},{"path":"dynamic/dependabot/x","created_at":"2026-11-16T01:00:00Z","run_started_at":null,"updated_at":"2026-11-16T01:49:30Z"}]}' > $FAKE/runs; NOW=$(cat $FAKE/now); at 2026-11-16T00:00:00
usage "$(item 2026-11-02 actions Minutes alpha 6 0)" '{"date":null,"product":null,"unitType":null,"repositoryName":null,"grossAmount":null,"netAmount":null}' '{"date":null,"product":"actions","unitType":"Minutes","repositoryName":"alpha","grossAmount":null,"netAmount":null}'; run; chk "null fields" "Actions 33% (1000/3000 min) | today 0 min | lasts until reset (resets in 15d 0h) | billed \$0"; echo $NOW > $FAKE/now
echo '{"workflow_runs":[]}' > $FAKE/runs; echo '[]' > $FAKE/repos; run; chk "no private repos" "Actions 0% (0/3000 min) | today 0 min | lasts until reset (resets in 14d 22h) | billed \$0"; echo "$REPOS" > $FAKE/repos
at 2026-12-31T12:00:00; usage "$(item 2026-12-02 actions Minutes alpha 6 0)"; run; chk december "Actions 33% (1000/3000 min) | today 0 min | lasts until reset (resets in 12h 0m) | billed \$0"
on fail; at 2027-01-01T00:00:05; o=$(r "$f"); chk "january hides december" ""; wait_idle; o=$(r "$f"); chk "january, gh failing" ""; off fail
usage; again; ok "$who january query" 'grep -q "year=2027&month=1$" $FAKE/log'; chk january "Actions 0% (0/3000 min) | today 0 min | lasts until reset (resets in 30d 23h) | billed \$0"
fresh; on fail; o=$(r "$f"); chk "no cache" ""; wait_idle
now=$(cat $FAKE/now); R=$((now+86400))
while IFS= read -r l; do printf '%s\n' "$l" > $C/statusline/github; o=$(r "$f"); chk "corrupt <$l>" ""; done <<X

garbage
v2 10 $R 10 3000 1 0 0
10 $R 10 3000 1 0 0
v1 10 $R 10 3000 1 0
v1 10 $R 10 3000 1 0 0 9
v1 10 $R 010 3000 08 0 0
v1 10 99999999999999999999 10 3000 1 0 0
v1 a[\$(touch $T/evaluated)] $R 10 3000 1 0 0
v1 10 $R 10 3000 1 0 \$(id)
v1 10 $now 10 3000 1 0 0
X
head -c 200 /dev/urandom > $C/statusline/github; o=$(r "$f"); chk binary ""
printf 'v1 10 %s 10 3000 1 0 0\n' $R > $C/statusline/github; V="Actions 10% (10/3000 min) | today 1 min | lasts until reset (resets in 1d 0h) | billed \$0"; o=$(r "$f"); chk "valid control" "$V"
echo garbage08 > $C/statusline/github.attempt; o=$(r "$f"); chk "bad attempt" "$V"; wait_idle
ok "$who value never evaluated" '[ ! -e $T/evaluated ]'; echo x > $C/statusline/github; printf %s "$IN" | $s "$f" >/dev/null 2>&1; rc=$?; ok "$who exit 0 when hidden" '[ $rc -eq 0 ]'
finish line $s $3
