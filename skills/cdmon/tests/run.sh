#!/usr/bin/env bash
# Tests for the scripts that plan and apply DNS changes. CI runs them on every PR.
#
# Usage: tests/run.sh
#
# Needs jq. curl is a fake that keeps the zone in a file and copies the quirks of
# the real API (references/api.md), so nothing touches the network or needs a key.
# HOME and the backups live in a temporary folder, left behind for inspection.
# Exits 1 if any check fails.

K=$(cd "$(dirname "$0")/.." && pwd) || exit 1
command -v jq > /dev/null || { echo "jq is required" >&2; exit 1; }
T=$(mktemp -d "${TMPDIR:-/tmp}/cdmon-tests.XXXXXX") && [ -d "$T" ] || exit 1
T=$(cd "$T" && pwd) || exit 1

export FAKE=$T/fake HOME=$T/home CDMON_BACKUP_DIR=$T/backups
export CDMON_API_KEY='s3cret*key[1]' CDMON_API_BASE=https://cdmon.invalid/api
mkdir "$T/bin" "$FAKE" "$HOME" || exit 1

# The scripts pause before each call to respect the rate limit; not needed here.
printf '#!/bin/sh\n' > "$T/bin/sleep"

# $FAKE/zone.json  the zone          $FAKE/argv    arguments of every call
# $FAKE/writes     one line per write: "endpoint body", failed ones included
# $FAKE/fail       "N kind": the Nth write fails. Kinds: ko (an API error that
#                  echoes the key), net (no connection), lost (says ok, does nothing)
# $FAKE/nobackup   created if a write arrives before there is a backup
cat > "$T/bin/curl" <<'EOS'
#!/usr/bin/env bash
printf '%s\n' "$@" >> "$FAKE/argv"
url='' body='' key=''
while [ $# -gt 0 ]; do
  case $1 in
    -sS) shift ;;
    -X|-w) shift 2 ;;
    -H) case $2 in @*) key=$(sed -n 's/^apikey: //p' "${2#@}") ;; esac; shift 2 ;;
    --data-binary) body=$2; shift 2 ;;
    https://*) url=$1; shift ;;
    *) echo "fake curl: unexpected argument: $1" >&2; exit 2 ;;
  esac
done
answer() { printf '%s\n%s' "$2" "$1"; exit 0; }
ko() { answer 500 "$(jq -nc --arg m "$1" '{status: "ko", data: $m}')"; }
[ "$key" = "$CDMON_API_KEY" ] && [ ! -e "$FAKE/unauthorized" ] ||
  answer 401 "$(jq -nc --arg k "$key" '{message: "Unauthorized \($k)", request_id: "1"}')"

endpoint=${url#"$CDMON_API_BASE"/}
if [ "$endpoint" = getDnsRecords ]; then
  answer 200 "$(jq -c '{status: "ok", data: {result: .}}' "$FAKE/zone.json")"
fi

printf '%s %s\n' "$endpoint" "$body" >> "$FAKE/writes"
compgen -G "$CDMON_BACKUP_DIR/*.json" > /dev/null || : > "$FAKE/nobackup"
if [ -e "$FAKE/fail" ]; then
  read -r n kind < "$FAKE/fail"
  if [ "$(wc -l < "$FAKE/writes")" -eq "$n" ]; then
    case $kind in
      ko) ko "rejected for key $key" ;;
      net) echo 'curl: (6) Could not resolve host' >&2; exit 6 ;;
      lost) answer 200 '{"status":"ok"}' ;;
    esac
  fi
fi

# edit and delete ignore the value and act on the whole (host, type) set;
# create adds to a TXT set but replaces an A set, and refuses
# to put a CNAME next to other records.
new=$(jq -c --arg endpoint "$endpoint" --argjson body "$body" '
  $body.data as $d | ($d.current // $d) as $k
  | def same: .type == $k.type and .host == $k.host;
  def content($r): if $k.type == "TXT" then $r.value else $r.destination end;
  def record($r): {type: $k.type, host: $k.host, ttl: ($r.ttl | tostring),
                   value: (content($r) // error("Destination to redirect not valid"))};
  if ($k.type | IN("A", "CNAME", "TXT") | not) then error("DNS record type not supported")
  elif $endpoint == "dnsrecords/create" then
    record($d) as $n
    | if $k.type == "TXT" and any(.[]; same and .value == $n.value) then error("TXT record already exists")
      elif any(.[]; .host == $n.host and .type != $n.type and (.type == "CNAME" or $n.type == "CNAME"))
        then error("Error adding DNS record")
      elif $k.type == "TXT" then . + [$n]
      else map(select(same | not)) + [$n] end
  elif any(.[]; same) | not then error("no such record")
  elif $endpoint == "dnsrecords/edit" then map(select(same | not)) + [record($d.new)]
  elif $endpoint == "dnsrecords/delete" then map(select(same | not))
  else error("unknown endpoint") end' "$FAKE/zone.json" 2> "$FAKE/error") || ko "$(cat "$FAKE/error")"
printf '%s\n' "$new" > "$FAKE/zone.json"
answer 200 '{"status":"ok"}'
EOS
chmod +x "$T/bin/curl" "$T/bin/sleep"
export PATH=$T/bin:$PATH

pass=0 fail=0
ok() {
  if eval "$2"; then pass=$((pass+1)); return; fi
  fail=$((fail+1)); echo "FAIL: $1"; printf '%s\n' "$out" | sed 's/^/    /'
}

BASE='[
  {"type":"SOA","host":"-","ttl":"900","value":"ns1.cdmon.net. root.example.com."},
  {"type":"NS","host":"@","ttl":"900","value":"ns1.cdmon.net"},
  {"type":"MX","host":"@","ttl":"900","value":"mail.example.com","priority":"10"},
  {"type":"A","host":"@","ttl":"900","value":"192.0.2.1"},
  {"type":"A","host":"pool","ttl":"900","value":"192.0.2.11"},
  {"type":"A","host":"pool","ttl":"900","value":"192.0.2.12"},
  {"type":"CNAME","host":"www","ttl":"900","value":"example.com"},
  {"type":"TXT","host":"@","ttl":"300","value":"v=spf1 -all"},
  {"type":"TXT","host":"@","ttl":"900","value":"old=xyz"},
  {"type":"TXT","host":"@","ttl":"900","value":"keep=1"},
  {"type":"TXT","host":"_dmarc","ttl":"900","value":"v=DMARC1; p=none"}
]'
# Start a case: a fresh zone, no failures, no backups, and the ops in $1.
given() {
  rm -rf "$CDMON_BACKUP_DIR" "$FAKE"; mkdir "$FAKE"; : > "$FAKE/writes"
  printf '%s\n' "$BASE" > "$FAKE/zone.json"
  printf '%s\n' "$1" > "$T/changes.json"
}
# Run a script on the case. Everything it prints is kept to look for the key.
run() {
  local script=$1; shift
  out=$("$K/scripts/$script" example.com "$T/changes.json" "$@" 2>&1); rc=$?
  printf '%s\n' "$out" >> "$T/all-output"
  cat "$FAKE/argv" >> "$T/all-argv" 2> /dev/null
}
writes() { wc -l < "$FAKE/writes" | tr -d ' '; }
endpoints() { sed 's/ .*//; s/^dnsrecords\///' "$FAKE/writes" | paste -sd ' ' -; }
canon() { jq -cS 'map({type, host, ttl, value, priority}) | sort_by(.type, .host, .value)'; }
# zone_is FILTER: the zone is now the original one passed through FILTER.
zone_is() { [ "$(canon < "$FAKE/zone.json")" = "$(jq "$1" <<< "$BASE" | canon)" ]; }
untouched() { [ "$(writes)" = 0 ] && zone_is .; }
has() { grep -qF -- "$1" <<< "$out"; }

REMOVE_ONE='[{"op":"remove","type":"TXT","host":"@","value":"old=xyz"}]'
ADD_ONE='[{"op":"add","type":"TXT","host":"@","value":"new=1"}]'

# --- The plan, applied: each op changes what it names and nothing else ---

given "$REMOVE_ONE"; run apply.sh --yes --allow-destructive
ok "remove one TXT: exit 0" '[ $rc -eq 0 ]'
ok "remove one TXT: the others stay, with their TTL" 'zone_is "map(select(.value != \"old=xyz\"))"'
ok "remove one TXT: edit first, so the name is never empty" '[ "$(endpoints)" = "edit create" ]'
ok "remove one TXT: verified" 'has "Applied and verified"'

given '[{"op":"remove","type":"TXT","host":"@","match":"^(old|keep)="}]'; run apply.sh --yes --allow-destructive
ok "remove by regex" '[ $rc -eq 0 ] && zone_is "map(select(.value | test(\"^(old|keep)=\") | not))"'

given '[{"op":"upsert","type":"TXT","host":"@","match":"^v=spf1","value":"v=spf1 mx -all"}]'; run apply.sh --yes --allow-destructive
ok "upsert replaces only the match" '[ $rc -eq 0 ] && zone_is "map(if .value == \"v=spf1 -all\" then .value = \"v=spf1 mx -all\" | .ttl = \"900\" else . end)"'

given '[{"op":"delete","type":"TXT","host":"@"}]'; run apply.sh --yes --allow-destructive
ok "delete empties that set only" '[ $rc -eq 0 ] && [ "$(endpoints)" = delete ] && zone_is "map(select(.type != \"TXT\" or .host != \"@\"))"'

given '[{"op":"set","type":"A","host":"@","values":["192.0.2.9"]}]'; run apply.sh --yes --allow-destructive
ok "set overwrites a single A" '[ $rc -eq 0 ] && [ "$(endpoints)" = edit ] && zone_is "map(if .value == \"192.0.2.1\" then .value = \"192.0.2.9\" else . end)"'

given '[{"op":"remove","type":"A","host":"pool","value":"192.0.2.12"}]'; run apply.sh --yes --allow-destructive
ok "several A records can shrink to one" '[ $rc -eq 0 ] && zone_is "map(select(.value != \"192.0.2.12\"))"'

given "$ADD_ONE"; run apply.sh --yes
ok "add needs only --yes" '[ $rc -eq 0 ] && [ "$(endpoints)" = create ] && zone_is ". + [{type: \"TXT\", host: \"@\", ttl: \"900\", value: \"new=1\"}]"'

given '[{"op":"add","type":"cname","host":"Blog.Example.com.","value":"Example.com."}]'; run apply.sh --yes
ok "a full host name is made relative to the zone" '[ $rc -eq 0 ] && zone_is ". + [{type: \"CNAME\", host: \"blog\", ttl: \"900\", value: \"example.com\"}]"'

given '[{"op":"add","type":"TXT","host":"@","value":"v=spf1 -all"}]'; run apply.sh --yes
ok "adding what is already there does nothing" '[ $rc -eq 0 ] && has "Nothing to do." && untouched'

given '[{"op":"set","type":"TXT","host":"new","values":["a=1","a=1","b=2"]}]'; run apply.sh --yes
ok "set with a repeated value creates it once" '[ $rc -eq 0 ] && [ "$(endpoints)" = "create create" ] && zone_is ". + [{type: \"TXT\", host: \"new\", ttl: \"900\", value: (\"a=1\", \"b=2\")}]"'

given '[{"op":"set","type":"A","host":"new","values":["192.0.2.7","192.0.2.7"]}]'; run apply.sh --yes
ok "set with the same A twice is one A" '[ $rc -eq 0 ] && [ "$(endpoints)" = create ] && zone_is ". + [{type: \"A\", host: \"new\", ttl: \"900\", value: \"192.0.2.7\"}]"'

given '[{"op":"set","type":"TXT","host":"_dmarc","records":[{"value":"v=DMARC1; p=none"},{"value":"v=DMARC1; p=none","ttl":300}]}]'; run apply.sh --yes --allow-destructive
ok "a repeated value takes the TTL that was given" '[ $rc -eq 0 ] && [ "$(endpoints)" = edit ] && zone_is "map(if .host == \"_dmarc\" then .ttl = \"300\" else . end)"'

given '[{"op":"upsert","type":"TXT","host":"@","match":"^absent=","value":"absent=1"}]'; run apply.sh --yes
ok "upsert with no match just adds" '[ $rc -eq 0 ] && [ "$(endpoints)" = create ] && zone_is ". + [{type: \"TXT\", host: \"@\", ttl: \"900\", value: \"absent=1\"}]"'

given '[{"op":"add","type":"CNAME","host":"www","value":"example.com","ttl":300}]'; run apply.sh --yes --allow-destructive
ok "a TTL change changes only the TTL" '[ $rc -eq 0 ] && [ "$(endpoints)" = edit ] && zone_is "map(if .host == \"www\" then .ttl = \"300\" else . end)"'

# Ops on the same set are folded in order into one change.
given '[{"op":"delete","type":"A","host":"@"},{"op":"add","type":"A","host":"@","value":"192.0.2.9"}]'; run apply.sh --yes --allow-destructive
ok "delete then add is one edit" '[ $rc -eq 0 ] && [ "$(endpoints)" = edit ] && zone_is "map(if .value == \"192.0.2.1\" then .value = \"192.0.2.9\" else . end)"'
given '[{"op":"add","type":"TXT","host":"@","value":"new=1"},{"op":"remove","type":"TXT","host":"@","value":"new=1"}]'; run apply.sh --yes
ok "add then remove cancel out" '[ $rc -eq 0 ] && has "Nothing to do." && untouched'

given '[{"op":"remove","type":"TXT","host":"@","value":"old=xyz"},{"op":"delete","type":"CNAME","host":"www"},{"op":"add","type":"A","host":"www","value":"192.0.2.9"}]'; run apply.sh --yes --allow-destructive
ok "several sets in one run" '[ $rc -eq 0 ] && [ "$(endpoints)" = "edit create delete create" ] && has "Applied and verified" && zone_is "map(select(.value != \"old=xyz\" and .host != \"www\")) + [{type: \"A\", host: \"www\", ttl: \"900\", value: \"192.0.2.9\"}]"'

given '[{"op":"add","type":"CNAME","host":"_dmarc","value":"example.net"},{"op":"delete","type":"TXT","host":"_dmarc"}]'; run apply.sh --yes --allow-destructive
ok "a TXT is deleted before a CNAME takes its name" '[ $rc -eq 0 ] && [ "$(endpoints)" = "delete create" ] && zone_is "map(if .host == \"_dmarc\" then .type = \"CNAME\" | .value = \"example.net\" else . end)"'

# --- Plans that must be refused ---

# refused NAME OPS MESSAGE: exit 2 from both scripts and no write, even with every flag.
refused() {
  given "$2"; run plan.sh
  ok "$1: plan.sh exits 2" '[ $rc -eq 2 ]'
  ok "$1: says why" "has '$3'"
  run apply.sh --yes --allow-destructive
  ok "$1: apply.sh exits 2 and writes nothing" '[ $rc -eq 2 ] && untouched'
}
refused "second A on a host" '[{"op":"add","type":"A","host":"@","value":"192.0.2.2"}]' "would end with 2 A records"
refused "several A values" '[{"op":"set","type":"A","host":"new","values":["192.0.2.1","192.0.2.2"]}]' "would end with 2 A records"
refused "CNAME next to an A" '[{"op":"add","type":"CNAME","host":"pool","value":"example.com"}]' "a CNAME cannot coexist"
refused "CNAME at the apex" '[{"op":"add","type":"CNAME","host":"@","value":"example.net"}]' "CNAME at the zone apex"
refused "MX" '[{"op":"delete","type":"MX","host":"@"}]' "cannot write MX records"
refused "NS" '[{"op":"delete","type":"NS","host":"@"}]' "type NS is not writable"
refused "unknown op" '[{"op":"replace","type":"TXT","host":"@","value":"x"}]' "unknown op"
refused "remove with no value" '[{"op":"remove","type":"TXT","host":"@"}]' "remove TXT @: needs a"
refused "invalid regex" '[{"op":"remove","type":"TXT","host":"@","match":"("}]' "invalid match regex"
refused "one bad op among good ones" '[{"op":"add","type":"TXT","host":"@","value":"new=1"},{"op":"add","type":"A","host":"@","value":"192.0.2.2"}]' "would end with 2 A records"

# --- Permission to write ---

given "$REMOVE_ONE"; run plan.sh
ok "plan.sh never writes" '[ $rc -eq 0 ] && untouched'
ok "plan.sh marks what goes and what is rebuilt" 'has "- 900  \"old=xyz\"" && has "= 900  \"keep=1\"" && has "1 destructive"'

given "$ADD_ONE"; run apply.sh
ok "without --yes: exit 3, nothing written" '[ $rc -eq 3 ] && untouched'
given "$REMOVE_ONE"; run apply.sh --allow-destructive
ok "--allow-destructive alone: exit 3, nothing written" '[ $rc -eq 3 ] && untouched'

# destructive NAME OPS: --yes is not enough.
destructive() {
  given "$2"; run apply.sh --yes
  ok "$1 without --allow-destructive: exit 4, nothing written" '[ $rc -eq 4 ] && untouched'
}
destructive "replace" "$REMOVE_ONE"
destructive "edit" '[{"op":"set","type":"A","host":"@","value":"192.0.2.9"}]'
destructive "delete" '[{"op":"delete","type":"CNAME","host":"www"}]'
destructive "TTL change" '[{"op":"add","type":"CNAME","host":"www","value":"example.com","ttl":300}]'
destructive "an add with a delete" '[{"op":"add","type":"TXT","host":"new","value":"x"},{"op":"delete","type":"CNAME","host":"www"}]'

# --- Backup ---

given "$REMOVE_ONE"; run apply.sh --yes --allow-destructive
backup=$(ls "$CDMON_BACKUP_DIR"/*.json)
ok "the backup exists before the first write" '[ "$(writes)" -gt 0 ] && [ ! -e "$FAKE/nobackup" ]'
ok "the backup is the zone as it was" '[ "$(jq "map(.ttl |= tostring | .priority |= (if . then tostring else . end))" "$backup" | canon)" = "$(canon <<< "$BASE")" ]'
ok "the backup is private" '[ "$(find "$CDMON_BACKUP_DIR" -type f -perm 600)" = "$backup" ] && [ -n "$(find "$CDMON_BACKUP_DIR" -type d -perm 700)" ]'
ok "the backup path is shown" 'has "$backup"'

given "$ADD_ONE"; : > "$CDMON_BACKUP_DIR"; run apply.sh --yes
ok "no backup, no write" '[ $rc -ne 0 ] && untouched'
rm -f "$CDMON_BACKUP_DIR"

# --- A failure half-way ---

# Three TXT records become three others: edit, create, create.
SET_THREE='[{"op":"set","type":"TXT","host":"@","values":["one=1","two=2","three=3"]}]'
for kind in ko net; do
  given "$SET_THREE"; echo "2 $kind" > "$FAKE/fail"; run apply.sh --yes --allow-destructive
  ok "$kind at step 2: exit 1" '[ $rc -eq 1 ]'
  ok "$kind at step 2: stops there" '[ "$(endpoints)" = "edit create" ]'
  ok "$kind at step 2: names the failed step" 'has "FAILED at step 2/3: create TXT @ two=2"'
  ok "$kind at step 2: lists the step not run" '[ "$(grep -A1 "^Steps not run:" <<< "$out" | tail -1)" = "  create TXT @ three=3" ]'
  ok "$kind at step 2: gives the backup" 'has "Full backup: $(ls "$CDMON_BACKUP_DIR"/*.json)"'
  ok "$kind at step 2: shows the lost records" 'has "  TXT @ 900  keep=1"'
  ok "$kind at step 2: does not claim success" '! has "Applied"'
done

given "$SET_THREE"; echo "1 ko" > "$FAKE/fail"; run apply.sh --yes --allow-destructive
ok "failure at step 1: exit 1 and the zone is intact" '[ $rc -eq 1 ] && [ "$(endpoints)" = edit ] && zone_is .'
ok "failure at step 1: lists both steps not run" 'has "  create TXT @ two=2" && has "  create TXT @ three=3"'
ok "failure at step 1: shows the set as it was" 'has "  TXT @ 300  v=spf1 -all" && has "  TXT @ 900  old=xyz" && has "  TXT @ 900  keep=1"'

given '[{"op":"delete","type":"CNAME","host":"www"},{"op":"add","type":"A","host":"www","value":"192.0.2.9"}]'; echo "2 ko" > "$FAKE/fail"; run apply.sh --yes --allow-destructive
ok "failure after deleting a CNAME: shows the CNAME" '[ $rc -eq 1 ] && has "FAILED at step 2/2: create A www" && has "  CNAME www 900  example.com"'
given '[{"op":"delete","type":"TXT","host":"_dmarc"},{"op":"add","type":"CNAME","host":"_dmarc","value":"example.net"}]'; echo "2 ko" > "$FAKE/fail"; run apply.sh --yes --allow-destructive
ok "failure after deleting a TXT for a CNAME: shows the TXT" '[ $rc -eq 1 ] && has "  TXT _dmarc 900  v=DMARC1; p=none"'
given '[{"op":"delete","type":"TXT","host":"_dmarc"},{"op":"add","type":"A","host":"_dmarc","value":"192.0.2.9"}]'; echo "2 ko" > "$FAKE/fail"; run apply.sh --yes --allow-destructive
ok "failure after deleting a TXT for an A: shows the TXT" '[ $rc -eq 1 ] && has "  TXT _dmarc 900  v=DMARC1; p=none"'
given '[{"op":"delete","type":"TXT","host":"_dmarc"},{"op":"set","type":"A","host":"@","value":"192.0.2.9"},{"op":"delete","type":"CNAME","host":"www"}]'; echo "2 ko" > "$FAKE/fail"; run apply.sh --yes --allow-destructive
ok "a failure shows every set touched so far, and only those" '[ $rc -eq 1 ] && has "  A @ 900  192.0.2.1" && has "  TXT _dmarc 900" && ! has "  CNAME www 900" && ! has "  TXT @ 900"'

given "$ADD_ONE"; echo "1 lost" > "$FAKE/fail"; run apply.sh --yes
ok "a write that did not take: exit 1" '[ $rc -eq 1 ] && has "does not match yet" && ! has "Applied and verified"'

# The op is already met once old=xyz is gone, so these check the rest of the set.
given "$REMOVE_ONE"; echo "2 lost" > "$FAKE/fail"; run apply.sh --yes --allow-destructive
ok "a record of the set that did not come back: exit 1" '[ $rc -eq 1 ] && has "does not match yet" && ! has "Applied and verified"'
ok "a record of the set that did not come back: shows it" 'has "    + 900  \"keep=1\""'
given "$REMOVE_ONE"; echo "2 ko" > "$FAKE/fail"; run apply.sh --yes --allow-destructive
ok "failure while rebuilding a set: shows what is missing now" '[ $rc -eq 1 ] && has "    + 900  \"keep=1\"" && ! has "0 record set(s) change"'
given '[{"op":"delete","type":"TXT","host":"@"}]'; echo "1 lost" > "$FAKE/fail"; run apply.sh --yes --allow-destructive
ok "a delete that did not take: exit 1" '[ $rc -eq 1 ] && has "does not match yet"'

# --- The key ---

given "$ADD_ONE"; : > "$FAKE/unauthorized"; run apply.sh --yes
ok "rejected key: exit 1, nothing written" '[ $rc -eq 1 ] && has "HTTP 401: Unauthorized [redacted]" && untouched'
given "$ADD_ONE"; out=$(CDMON_API_KEY='' "$K/scripts/apply.sh" example.com "$T/changes.json" --yes 2>&1); rc=$?
ok "no key: exit 1, no call" '[ $rc -eq 1 ] && has "CDMON_API_KEY is not set" && [ ! -e "$FAKE/argv" ]'

out=
ok "the fake API did echo the key" 'grep -qF "rejected for key [redacted]" "$T/all-output"'
ok "the key is never printed" '! grep -qF -- "$CDMON_API_KEY" "$T/all-output"'
ok "the key is never in curl's arguments" '[ -s "$T/all-argv" ] && ! grep -qF -- "$CDMON_API_KEY" "$T/all-argv"'

echo "cdmon: pass=$pass fail=$fail"
[ "$fail" -eq 0 ] || { echo "FAILED (files in $T)"; exit 1; }
