#!/bin/sh
# statusline-github-usage.sh — optional third statusline line: GitHub Actions quota.
#
# Usage: statusline-github-usage.sh --line   print the line from the cache and, when
#                                            the last attempt is over 30 minutes old,
#                                            start a refresh in the background
#        statusline-github-usage.sh          refresh the cache now, unless another
#                                            session did in the last 30 minutes
#
# Installed next to each statusline-command.sh by install.sh --github. The copies
# share one cache, so several harnesses make one query between them. Reading and
# writing the cache live in this one file so the format cannot drift.
#
# Needs jq and gh, logged in with the "user" scope.
#
# Cache: "v1 <percent used> <reset epoch> <minutes used> <minutes included>
# <minutes today> <epoch the quota runs out, or 0> <dollars billed>". Bump the
# version whenever a field changes: another harness may still have an older copy,
# and a version it does not know hides the line instead of misreading it.
# Minutes are Linux-equivalent, and days are UTC, like GitHub's billing.

CACHE_VERSION=v1
INTERVAL=1800
LINUX_USD_PER_MIN=0.006

cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/statusline"

# Plain decimal that is safe in $(( )) and [ ]: no leading zero (read as octal) and
# short enough not to overflow.
is_int() {
  case "$1" in
    0) return 0 ;;
    ''|0*|*[!0-9]*|?????????????*) return 1 ;;
  esac
}

# attempt_is_due <now>: true when the last refresh, good or bad, is old enough. A
# time in the future (clock moved back) counts as due.
attempt_is_due() {
  last=0
  [ -r "$cache_dir/github.attempt" ] && read -r last < "$cache_dir/github.attempt"
  is_int "$last" || last=0
  [ "$last" -gt "$1" ] || [ $(( $1 - last )) -ge "$INTERVAL" ]
}

# format_duration <seconds>
format_duration() {
  days=$(( $1 / 86400 ))
  hours=$(( ($1 % 86400) / 3600 ))
  minutes=$(( ($1 % 3600) / 60 ))
  if [ "$days" -gt 0 ]; then
    echo "${days}d ${hours}h"
  elif [ "$hours" -gt 0 ]; then
    echo "${hours}h ${minutes}m"
  else
    echo "${minutes}m"
  fi
}

print_line() {
  now=$(date -u +%s)
  is_int "$now" || return
  command -v gh > /dev/null || return
  if attempt_is_due "$now"; then
    # Detached from our stdout: the harness would otherwise wait for it to close.
    nohup sh "$0" < /dev/null > /dev/null 2>&1 &
  fi

  [ -r "$cache_dir/github" ] || return
  read -r version pct reset used included today out billed < "$cache_dir/github"
  # Anything unexpected hides the line rather than printing half of it.
  [ "$version" = "$CACHE_VERSION" ] || return
  for field in "$pct" "$reset" "$used" "$included" "$today" "$out"; do
    is_int "$field" || return
  done
  case "$billed" in ''|.*|*.|*.*.*|*[!0-9.]*) return ;; esac
  [ "$reset" -gt "$now" ] || return   # a past month

  # Octal escapes and ANSI colors as in statusline-command.sh.
  icon=$(printf '\357\202\233')       # U+F09B nf-fa-github
  bar="\033[2m\033[90m | \033[0m"
  printf "\n\033[1m%s\033[22m \033[90mActions %s%%\033[0m" "$icon" "$pct"
  printf " \033[2m\033[90m(%s/%s min)\033[0m" "$used" "$included"
  printf "%b\033[90mtoday %s min\033[0m" "$bar" "$today"
  if [ "$out" -eq 0 ]; then
    printf "%b\033[90mlasts until reset\033[0m" "$bar"
  elif [ "$out" -le "$now" ]; then
    printf "%b\033[33mquota used up\033[0m" "$bar"
  else
    printf "%b\033[33mruns out in ~%s\033[0m" "$bar" "$(format_duration $(( out - now )))"
  fi
  printf " \033[2m\033[90m(resets in %s)\033[0m" "$(format_duration $(( reset - now )))"
  printf "%b\033[90mbilled \$%s\033[0m" "$bar" "$billed"
}

case "${1-}" in
  --line)
    # Always succeed: Antigravity turns the statusline off after repeated failures.
    exec 2> /dev/null
    print_line
    exit 0 ;;
  '') ;;
  *) echo "usage: $0 [--line]" >&2; exit 2 ;;
esac

# --- refresh ---
mkdir -p "$cache_dir" || exit 1

# One refresh at a time across sessions. A lock older than 5 minutes was left by a
# killed run, so it is cleared. The lock is a file made with noclobber, because the
# mkdir of uutils (Ubuntu 26.04) can succeed for two processes at once. Older copies
# of this script use a directory with the same name: each kind blocks the other.
# rmdir and rm -f clear either kind, but never a directory with something in it.
# Two sessions clearing at once may, rarely, remove a lock just taken. That costs at
# most a repeated query, and a lock around the clearing could itself be left behind.
lock="$cache_dir/github.lock"
find "$lock" -maxdepth 0 -mmin +5 \( -exec rmdir {} \; -o -exec rm -f {} \; \) 2> /dev/null
(set -C; : > "$lock") 2> /dev/null || exit 0
trap 'rm -f "$lock"' EXIT
trap 'exit 1' HUP INT TERM

# One clock reading for everything, so a run across midnight stays consistent.
read -r now year month day <<EOF
$(date -u '+%s %Y %m %d')
EOF
is_int "$now" || exit 1
today="$year-$month-$day"

# Checked again under the lock: a session that saw a stale attempt may only get
# here after another one has finished. Recorded before the calls, so a failure
# waits for the next interval too.
attempt_is_due "$now" || exit 0
echo "$now" > "$cache_dir/github.attempt"

account=$(gh api user --jq '"\(.login) \(.plan.name // "")"') || exit 1
user=${account%% *}
plan=${account#* }

# Included Actions compute per month, in dollars:
# https://docs.github.com/en/billing/concepts/product-billing/github-actions
if [ -n "${GH_ACTIONS_INCLUDED_USD:-}" ]; then
  included_usd=$GH_ACTIONS_INCLUDED_USD
else
  case "$plan" in
    free) included_usd=12 ;;
    pro) included_usd=18 ;;
    '') exit 1 ;;          # GitHub sent no plan: the "user" scope is missing
    *) included_usd= ;;
  esac
fi
# No known quota: drop the old figure too, since its percentage no longer applies.
printf '%s' "$included_usd" | jq -e 'type == "number" and . > 0' > /dev/null 2>&1 \
  || { rm -f "$cache_dir/github"; exit 1; }

usage=$(gh api "users/$user/settings/billing/usage?year=$year&month=${month#0}") || exit 1
# Only private repos use up the quota.
private=$(gh api --paginate 'user/repos?visibility=private&affiliation=owner&per_page=100' --jq '.[].name') || exit 1

# "<repo> <dollars this month> <dollars today>" per private repo. The defaults here
# and below keep one item with a null field from stopping every refresh.
per_repo=$(printf '%s' "$usage" | jq -r --arg private "$private" --arg today "$today" '
  ($private | split("\n") | map(select(. != ""))) as $p
  | [.usageItems[]
     | select((.product // "" | ascii_downcase) == "actions" and (.unitType // "" | ascii_downcase) == "minutes")
     | .repositoryName |= ((. // "") | split("/") | last // "")
     | select(.repositoryName as $r | $p | index($r))]
  | group_by(.repositoryName)[]
  | "\(.[0].repositoryName) \(map(.grossAmount) | add // 0) \(map(select(.date // "" | startswith($today)) | .grossAmount) | add // 0)"') || exit 1

# The usage report includes Dependabot's own jobs, which GitHub does not count
# towards the quota (same page as the plan amounts above). Their length is taken from
# the run, one job per run. A failed query stops the refresh: taking it as zero would
# inflate the percentage.
net=$(
  printf '%s\n' "$per_repo" | while read -r repo usd usd_today; do
    [ -n "$repo" ] || continue
    free=$(gh api --paginate "repos/$user/$repo/actions/runs?event=dynamic&created=%3E%3D$year-$month-01&per_page=100" --jq '
      .workflow_runs[]
      | select((.path // "" | startswith("dynamic/dependabot/")) and .run_started_at and .updated_at)
      | {day: .created_at[0:10], min: (((.updated_at | fromdate) - (.run_started_at | fromdate)) / 60 | ceil)}' < /dev/null) || exit 1
    printf '%s\n' "$free" | jq -sc --argjson usd "$usd" --argjson usd_today "$usd_today" \
      --argjson rate "$LINUX_USD_PER_MIN" --arg today "$today" '
      { month: ([$usd - (map(.min) | add // 0) * $rate, 0] | max),
        today: ([$usd_today - (map(select(.day == $today) | .min) | add // 0) * $rate, 0] | max) }' || exit 1
  done
) || exit 1
totals=$(printf '%s\n' "$net" | jq -sc '{month: (map(.month) | add // 0), today: (map(.today) | add // 0)}') || exit 1

# "runs out" assumes the average pace of the month so far; 0 means the quota lasts
# until the reset. "billed" covers every product, not only Actions.
line=$(printf '%s' "$usage" | jq -r --argjson t "$totals" --argjson inc "$included_usd" \
  --argjson rate "$LINUX_USD_PER_MIN" --argjson now "$now" --arg y "$year" --arg m "$month" \
  --arg version "$CACHE_VERSION" '
  ($y | tonumber) as $yn | ($m | tonumber) as $mn
  | (if $mn == 12 then [$yn + 1, 1] else [$yn, $mn + 1] end) as [$ny, $nm]
  | ("\($y)-\($m)-01T00:00:00Z" | fromdate) as $start
  | ("\($ny)-\(if $nm < 10 then "0" else "" end)\($nm)-01T00:00:00Z" | fromdate) as $reset
  | (if $t.month > 0 then $start + ($now - $start) * $inc / $t.month else $reset end) as $out
  | [ $version, ($t.month / $inc * 100 | round), $reset,
      ($t.month / $rate | round), ($inc / $rate | round), ($t.today / $rate | round),
      (if $out < $reset then ($out | floor) else 0 end),
      ([.usageItems[].netAmount] | add // 0 | . * 100 | round / 100) ]
  | map(tostring) | join(" ")') || exit 1
[ -n "$line" ] || exit 1
printf '%s\n' "$line" > "$cache_dir/github.tmp" && mv "$cache_dir/github.tmp" "$cache_dir/github"
