#!/bin/sh
# install.sh — install or update a statusline for one harness.
#
# Usage: install.sh <claude|agy|codex> [--yes] [--replace] [--config-dir <dir>]
#                   [--github | --no-github]
#
#   (no flags)          plan only: print what would change and touch nothing
#   --yes               apply the plan; settings files are backed up to <file>.bak first
#   --replace           allow overwriting a statusline that is not this one
#   --config-dir <dir>  claude only: install into <dir> instead of
#                       $CLAUDE_CONFIG_DIR, or ~/.claude when that is unset
#   --github            claude and agy only: add the optional GitHub Actions line. It
#                       makes network calls through gh, which needs the "user" scope.
#                       Later runs keep and update it without repeating the flag
#   --no-github         claude and agy only: remove that line from this harness
#
# Exit codes: 0 done or nothing to do, 1 error, 2 usage,
#             3 a different statusline is already configured (rerun with --replace)
#
# Example: install.sh claude && install.sh claude --yes
set -eu

usage() { sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }

[ $# -ge 1 ] || usage
harness=$1; shift
yes=0; replace=0; config_dir=; github=
while [ $# -gt 0 ]; do
  case "$1" in
    --yes) yes=1 ;;
    --replace) replace=1 ;;
    --github|--no-github) [ -z "$github" ] || [ "$github" = "$1" ] || usage; github=$1 ;;
    --config-dir) [ $# -ge 2 ] && [ -n "$2" ] || usage; config_dir=$2; shift ;;
    --config-dir=?*) config_dir=${1#--config-dir=} ;;
    *) usage ;;
  esac
  shift
done

here=$(cd "$(dirname "$0")/.." && pwd)
# By name, not by folder: assets/shared is not a harness.
case "$harness" in
  claude|agy|codex) ;;
  *) echo "unknown harness: $harness (expected claude, agy or codex)" >&2; exit 2 ;;
esac
assets="$here/assets/$harness"
[ -z "$config_dir" ] || [ "$harness" = claude ] \
  || { echo "--config-dir only applies to claude" >&2; exit 2; }
[ -z "$github" ] || [ "$harness" != codex ] \
  || { echo "$github only applies to claude and agy: codex has a single row of native items" >&2; exit 2; }
command -v jq > /dev/null 2>&1 || { echo "jq is required" >&2; exit 1; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
changes=0

# plan_file <label> <current file> <proposed file> <show diff: 1|0>
plan_file() {
  if [ ! -e "$2" ]; then
    echo "+ create $1: $2"; changes=$((changes + 1))
    [ "$4" -eq 1 ] && sed 's/^/+/' "$3" || true
  elif cmp -s "$2" "$3"; then
    echo "= unchanged $1: $2"
  else
    echo "~ update $1: $2"; changes=$((changes + 1))
    [ "$4" -eq 1 ] && diff -u "$2" "$3" | sed '1,2d' || true
  fi
}

# write_file <current file> <proposed file> <mode for a new file>: back up, then
# write in place, so an existing file keeps its mode and symlinks survive. The
# mode applies only to a file this script creates: settings files can hold
# tokens under "env", and loosening a 600 file to 644 would expose them.
write_file() {
  cmp -s "$1" "$2" 2>/dev/null && return 0
  mkdir -p "$(dirname "$1")"
  if [ -e "$1" ]; then
    cp -p "$1" "$1.bak"
    cat "$2" > "$1"
  else
    (umask 077; cat "$2" > "$1")
    chmod "$3" "$1"
  fi
}

conflict() {
  echo "! a different statusline is already configured in $1:" >&2
  printf '%s\n' "$2" | sed 's/^/    /' >&2
  echo "  rerun with --replace to overwrite it (the file is backed up first)" >&2
  exit 3
}

# check_github: warn, without failing, about whatever would keep the line hidden.
check_github() {
  if ! command -v gh > /dev/null 2>&1; then
    echo "! gh is not installed: the GitHub line stays hidden until it is, and logged in" >&2
    return 0
  fi
  if ! account=$(gh api user --jq '"\(.login) \(.plan.name // "")"' 2> "$tmp/gh.err"); then
    echo "! gh cannot read your GitHub account, so the GitHub line stays hidden:" >&2
    sed 's/^/    /' "$tmp/gh.err" >&2
    echo "  if you are not logged in, run: gh auth login -h github.com -s user" >&2
    return 0
  fi
  if ! gh api "users/${account%% *}/settings/billing/usage" > /dev/null 2> "$tmp/gh.err"; then
    if grep -Eq 'HTTP 40[34]|scope' "$tmp/gh.err"; then
      echo '! gh lacks the "user" scope, so the GitHub line stays hidden. To add it, run:' >&2
      echo "    gh auth refresh -h github.com -s user" >&2
      echo "  that scope also lets gh change your GitHub profile" >&2
    else
      echo "! gh cannot read your GitHub billing usage, so the GitHub line stays hidden:" >&2
      sed 's/^/    /' "$tmp/gh.err" >&2
    fi
    return 0
  fi
  case "${account#* }" in
    free|pro) ;;
    *) [ -n "${GH_ACTIONS_INCLUDED_USD:-}" ] \
         || echo "! unknown GitHub plan \"${account#* }\": the GitHub line stays hidden unless GH_ACTIONS_INCLUDED_USD is set" >&2 ;;
  esac
}

case "$harness" in
  claude|agy)
    if [ "$harness" = claude ]; then
      # Same spelling rule as for $dir below, or the two would not match.
      HOME=$(printf '%s' "$HOME" | tr -s / | sed 's|\(.\)/$|\1|')
      # --config-dir wins over CLAUDE_CONFIG_DIR, which wins over ~/.claude.
      dir=${config_dir:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}}
      case "$dir" in
        "~") dir=$HOME ;;
        "~/"*) dir="$HOME/${dir#"~/"}" ;;
        "~"*) echo "~user paths are not supported: $dir" >&2; exit 2 ;;
        /*) ;;
        *) dir="$PWD/$dir" ;;
      esac
      # Drop ./, ../ and repeated or trailing slashes so the command is spelled the
      # same on every run; a folder still to be created keeps its ./ and ../.
      if [ -d "$dir" ]; then dir=$(cd "$dir" && pwd); fi
      dir=$(printf '%s' "$dir" | tr -s /)
      while [ "$dir" != / ] && [ "${dir%/}" != "$dir" ]; do dir=${dir%/}; done
      script="$dir/statusline-command.sh"
      settings="$dir/settings.json"
      # The command Claude Code runs. Under $HOME it is written relative to ~,
      # so the default folder keeps the historic "bash ~/.claude/..." form and
      # existing installs see no diff; elsewhere it is absolute, quoted only
      # when the path needs it.
      case "$script" in
        "$HOME"/*) rel="~/${script#"$HOME"/}" ;;
        *) rel= ;;
      esac
      case "${rel#"~/"}" in
        "" | *[!A-Za-z0-9._/+-]*)
          case "$script" in
            *[!A-Za-z0-9._/+-]*)
              cmd="bash '$(printf '%s' "$script" | sed "s/'/'\\\\''/g")'" ;;
            *) cmd="bash $script" ;;
          esac ;;
        *) cmd="bash $rel" ;;
      esac
    else
      script="$HOME/.gemini/statusline-command.sh"
      settings="$HOME/.gemini/antigravity-cli/settings.json"
      cmd="bash ~/.gemini/statusline-command.sh"
    fi

    if [ -e "$settings" ]; then
      jq -e 'type == "object"' "$settings" > /dev/null 2>&1 \
        || { echo "$settings is not a JSON object; fix it by hand first" >&2; exit 1; }
      cp "$settings" "$tmp/settings.json"
    else
      echo '{}' > "$tmp/settings.json"
    fi

    raw=$(jq -r '.statusLine.command // empty' "$tmp/settings.json")
    current=$(printf '%s' "$raw" | tr -d "\"'" | tr -s /)
    [ "$raw" = "$cmd" ] && current=$script
    # Ours only if it runs this folder's script, written with ~ or an absolute
    # path, quoted or not; extra keys such as "enabled" are then kept. Each
    # config folder is its own install: an entry running another folder's
    # statusline-command.sh is foreign like any other command.
    case "$current" in
      *"$script"|*"~/${script#"$HOME"/}") ;;
      "")
        jq --arg c "$cmd" '.statusLine = {type: "command", command: $c}' \
          "$tmp/settings.json" > "$tmp/new.json" ;;
      *)
        [ "$replace" -eq 1 ] || conflict "$settings" "$(jq '.statusLine' "$tmp/settings.json")"
        jq --arg c "$cmd" '.statusLine = {type: "command", command: $c}' \
          "$tmp/settings.json" > "$tmp/new.json" ;;
    esac
    [ -e "$tmp/new.json" ] || cp "$tmp/settings.json" "$tmp/new.json"

    plan_file script "$script" "$assets/statusline-command.sh" 0
    # The optional GitHub line is on when its script sits next to the statusline.
    gh_script="$(dirname "$script")/statusline-github-usage.sh"
    if [ -z "$github" ] && [ -e "$gh_script" ]; then github=--github; keep=1; else keep=0; fi
    if [ "$github" = --github ]; then
      plan_file "github script" "$gh_script" "$here/assets/shared/statusline-github-usage.sh" 0
    elif [ "$github" = --no-github ] && [ -e "$gh_script" ]; then
      echo "- remove github script: $gh_script (kept as .bak)"; changes=$((changes + 1))
    fi
    plan_file settings "$settings" "$tmp/new.json" 1
    [ "$github" != --github ] || [ "$keep" -eq 1 ] || check_github

    if [ "$yes" -eq 1 ] && [ "$changes" -gt 0 ]; then
      write_file "$script" "$assets/statusline-command.sh" 755
      if [ "$github" = --github ]; then
        write_file "$gh_script" "$here/assets/shared/statusline-github-usage.sh" 755
      elif [ -e "$gh_script" ]; then
        mv -f "$gh_script" "$gh_script.bak"
      fi
      write_file "$settings" "$tmp/new.json" 600
    fi
    ;;

  codex)
    config="$HOME/.codex/config.toml"
    [ -e "$config" ] && cp "$config" "$tmp/config.toml" || : > "$tmp/config.toml"
    # The status_line array from the shipped snippet, header line excluded.
    sed -n '/^status_line/,/^]/p' "$assets/config.toml" > "$tmp/snippet"

    # Locate status_line inside the [tui] table only: [tui.model_availability_nux]
    # and other subtables are different tables in TOML.
    awk '
      /^[[:space:]]*\[/ { in_tui = ($0 ~ /^[[:space:]]*\[tui\][[:space:]]*(#.*)?$/) }
      in_tui && /^[[:space:]]*status_line[[:space:]]*=/ { grab = 1 }
      grab { print; if ($0 ~ /\]/) exit }
    ' "$tmp/config.toml" > "$tmp/current"

    items() { grep -o '"[^"]*"' "$1" | tr '\n' ' '; }

    if [ ! -s "$tmp/current" ]; then
      if grep -Eq '^[[:space:]]*\[tui\][[:space:]]*(#.*)?$' "$tmp/config.toml"; then
        awk -v f="$tmp/snippet" '
          { print }
          !done && /^[[:space:]]*\[tui\][[:space:]]*(#.*)?$/ {
            while ((getline line < f) > 0) print line; done = 1 }
        ' "$tmp/config.toml" > "$tmp/new.toml"
      else
        cp "$tmp/config.toml" "$tmp/new.toml"
        [ -s "$tmp/new.toml" ] && printf '\n' >> "$tmp/new.toml"
        { echo '[tui]'; cat "$tmp/snippet"; } >> "$tmp/new.toml"
      fi
    elif [ "$(items "$tmp/current")" = "$(items "$tmp/snippet")" ]; then
      cp "$tmp/config.toml" "$tmp/new.toml"
    else
      [ "$replace" -eq 1 ] || conflict "$config" "$(cat "$tmp/current")"
      awk -v f="$tmp/snippet" '
        /^[[:space:]]*\[/ { in_tui = ($0 ~ /^[[:space:]]*\[tui\][[:space:]]*(#.*)?$/) }
        in_tui && !done && /^[[:space:]]*status_line[[:space:]]*=/ { skip = 1 }
        skip { if ($0 ~ /\]/) { skip = 0; done = 1; while ((getline line < f) > 0) print line } ; next }
        { print }
      ' "$tmp/config.toml" > "$tmp/new.toml"
    fi

    plan_file config "$config" "$tmp/new.toml" 1
    [ "$yes" -eq 1 ] && [ "$changes" -gt 0 ] && write_file "$config" "$tmp/new.toml" 600
    ;;
esac

if [ "$changes" -eq 0 ]; then
  echo "already up to date"
elif [ "$yes" -eq 1 ]; then
  echo "applied $changes change(s); restart the harness to see the statusline"
else
  echo "plan only: rerun with --yes to apply"
fi
