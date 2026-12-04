#!/bin/sh
# install.sh — install or update a statusline for one harness.
#
# Usage: install.sh <claude|agy|codex> [--yes] [--replace] [--config-dir <dir>]
#
#   (no flags)          plan only: print what would change and touch nothing
#   --yes               apply the plan; settings files are backed up to <file>.bak first
#   --replace           allow overwriting a statusline that is not this one
#   --config-dir <dir>  claude only: install into <dir> instead of
#                       $CLAUDE_CONFIG_DIR, or ~/.claude when that is unset
#
# Exit codes: 0 done or nothing to do, 1 error, 2 usage,
#             3 a different statusline is already configured (rerun with --replace)
#
# Example: install.sh claude && install.sh claude --yes
set -eu

usage() { sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }

[ $# -ge 1 ] || usage
harness=$1; shift
yes=0; replace=0; config_dir=
while [ $# -gt 0 ]; do
  case "$1" in
    --yes) yes=1 ;;
    --replace) replace=1 ;;
    --config-dir) [ $# -ge 2 ] && [ -n "$2" ] || usage; config_dir=$2; shift ;;
    --config-dir=?*) config_dir=${1#--config-dir=} ;;
    *) usage ;;
  esac
  shift
done

here=$(cd "$(dirname "$0")/.." && pwd)
assets="$here/assets/$harness"
[ -d "$assets" ] || { echo "unknown harness: $harness (expected claude, agy or codex)" >&2; exit 2; }
[ -z "$config_dir" ] || [ "$harness" = claude ] \
  || { echo "--config-dir only applies to claude" >&2; exit 2; }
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

case "$harness" in
  claude|agy)
    if [ "$harness" = claude ]; then
      # --config-dir wins over CLAUDE_CONFIG_DIR, which wins over ~/.claude.
      dir=${config_dir:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}}
      case "$dir" in
        "~") dir=$HOME ;;
        "~/"*) dir="$HOME/${dir#"~/"}" ;;
        "~"*) echo "~user paths are not supported: $dir" >&2; exit 2 ;;
        /*) ;;
        *) dir="$PWD/$dir" ;;
      esac
      # Drop ./, ../ and trailing slashes so the command is spelled the same on
      # every run; a folder still to be created keeps its spelling.
      if [ -d "$dir" ]; then dir=$(cd "$dir" && pwd); fi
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
    current=$(printf '%s' "$raw" | tr -d "\"'")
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
    plan_file settings "$settings" "$tmp/new.json" 1

    if [ "$yes" -eq 1 ] && [ "$changes" -gt 0 ]; then
      write_file "$script" "$assets/statusline-command.sh" 755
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
