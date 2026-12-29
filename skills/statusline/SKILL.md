---
name: statusline
description: >-
  Install or update a two-line statusline (host, zmx session, repo,
  worktree, branch, subdirectory, model and effort, 5h/7d usage with reset
  countdowns, context window) for Claude Code (`claude`), Antigravity CLI
  (`agy`) or Codex CLI (`codex`, native single-row items), with an optional
  third line for the GitHub Actions quota on `claude` and `agy`. Invoke with
  /statusline, optionally naming the harness. Shows a plan and asks before
  writing; never overwrites someone else's statusline without consent. Not for
  designing a new statusline, shell prompts such as starship, tmux/zmx
  status bars, or answering how much GitHub quota is left.
disable-model-invocation: true
---

# Statusline

Install the statusline for one harness with `scripts/install.sh`, run by path
from this skill's directory. It needs `sh` and `jq`; the optional GitHub line
also needs `gh`.

## 1. Pick the harness

- If the user named one (`claude`, `agy`, `codex`), use it.
- Otherwise use the harness you are running in. If you cannot tell, ask; do not
  guess.
- For "all of them", run the steps below once per harness, one plan at a time.
- For `claude`, the installer writes to `$CLAUDE_CONFIG_DIR` when it is set,
  and to `~/.claude` otherwise. A session started with
  `CLAUDE_CONFIG_DIR` passes it on to the script, so the install lands in that
  session's folder. If the user asks for a different folder, add
  `--config-dir <dir>` to every run in steps 2 and 3; it wins over the variable.

### Optional GitHub Actions line (`claude` and `agy`)

Off by default, because it makes network calls and needs `gh` with the `user`
scope. Add it only when the user asks for it, one harness at a time.

- Add: pass `--github` in steps 2 and 3. Later runs keep the line and update its
  script without the flag, so never add the flag "to be safe" on an update.
- Remove: pass `--no-github` in steps 2 and 3. It affects that harness only and
  leaves the shared cache alone.
- `codex` rejects both flags with exit 2: explain that it only has native items
  in a single row.

With `--github` the installer checks `gh` and prints lines starting with `!` when
something would keep the line hidden. They do not block the install. Show them to
the user. When the `user` scope is missing, give them
`gh auth refresh -h github.com -s user` to run themselves, and say that the scope
also lets `gh` change their GitHub profile. Never run it for them.

## 2. Plan

Run `scripts/install.sh <harness>` with no flags. It changes nothing and prints
one line per file (`+ create`, `~ update` with a diff, `= unchanged`,
`- remove`).

- Output `already up to date`: tell the user and stop.
- Exit 3: a different statusline is already configured. Show the user the
  current value the script printed and ask whether to replace it. Only with an
  explicit yes, continue with `--replace` added in step 3.
- Exit 1: report the error verbatim (e.g. a settings file that is not valid
  JSON, or a Codex config that sets `tui` as an inline table) and stop. Never repair a user's settings file by hand to get past it.

Show the plan to the user and ask for confirmation. Do not apply in the same
turn you first show the plan.

## 3. Apply

After a yes, run `scripts/install.sh <harness> --yes` (plus `--replace` if
agreed, and the same `--github` or `--no-github` as in the plan). Settings files
are backed up to `<file>.bak` before being written. Report what changed and tell
the user to restart the harness (or, for Claude Code, that the statusline
refreshes on the next message). After adding the GitHub line, say that it appears
once the first background refresh finishes.

## What each harness gets

| Harness | Files written | Notes |
|---------|---------------|-------|
| `claude` | `statusline-command.sh` and `statusLine` in `settings.json`, both in `--config-dir`, else `$CLAUDE_CONFIG_DIR`, else `~/.claude` | Usage and context come from the JSON Claude Code pipes in |
| `agy` | `~/.gemini/statusline-command.sh`, `statusLine` in `~/.gemini/antigravity-cli/settings.json` | Picks the weekly quota bucket for the active model |
| `claude`, `agy` with `--github` | Also `statusline-github-usage.sh`, next to that harness's `statusline-command.sh` | Third line: Actions quota used, today's minutes, forecast, amount billed. Hidden until the first refresh succeeds |
| `codex` | `status_line` in the `[tui]` table of `~/.codex/config.toml` (as `tui.status_line` when the file sets that table with dotted keys) | Native items only: one row, no glyphs, no zmx/worktree/subdirectory |

An existing entry that already points at this statusline is left as it is,
extra keys (such as Antigravity's `"enabled": true`) included; only the script
is refreshed. Replacing a foreign entry with `--replace` changes its `type` and
`command` and keeps its other keys, such as `padding`; only `"enabled": false`
becomes `true`. For `claude`, each config folder is its own install: the entry
counts as this statusline only when it runs that folder's own
`statusline-command.sh`. One that runs another folder's script exits 3 like any
foreign statusline. The command keeps the `bash ~/.claude/statusline-command.sh`
form in the default folder, is written relative to `~` under the home
directory, and is absolute elsewhere. See `README.md` for what each segment shows.

## Upgrading from claude-watch

Old claude-watch installs may still have `~/.claude/fetch-usage.sh` and a
`hooks` block calling it. If the plan's diff or the settings file shows either,
offer to remove them: `rm -f ~/.claude/fetch-usage.sh /tmp/.claude_usage_cache
/tmp/.claude_token_cache`, and drop that hooks entry, with the same
plan-and-confirm step as above.

## Rules

- Never edit the statusline scripts in the user's home directory; change
  `assets/` in this repo and reinstall.
- Optional runtime dependencies (`git`, `gh`, `zmx`, a Nerd Font) are not installed by
  this skill. Mention a Nerd Font if the user reports boxes instead of icons.
