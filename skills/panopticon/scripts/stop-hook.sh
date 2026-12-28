#!/bin/sh
# Agent Stop hook: runs the lint command from the git root when there are
# uncommitted changes, whoever made them, and sends the agent back once if it fails.
#
# usage: stop-hook.sh COMMAND [ARG...]     (the Stop event's JSON on stdin)

[ $# -gt 0 ] || { echo "usage: stop-hook.sh COMMAND [ARG...]" >&2; exit 1; }

# Already sent back by this hook: let the agent stop, or it could loop. CI decides.
grep -Eq '"stop_hook_active"[[:space:]]*:[[:space:]]*true' && exit 0

root=$(git rev-parse --show-toplevel) && cd "$root" || exit 1
[ -n "$(git status --porcelain)" ] || exit 0

out=$("$@" 2>&1) && exit 0

# Claude Code takes exit 2 with an empty stdout and "No such file" on stderr for a
# missing hook script, and lets the agent stop. This line on stdout prevents it.
echo "The checks failed: $*"
{
  echo "These checks fail: $*"
  echo "Fix what your changes caused. If it comes from work that is not yours, leave it and tell the user."
  printf '%s\n' "$out" | tail -n 60
} >&2
exit 2
