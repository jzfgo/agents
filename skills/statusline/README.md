# statusline

A two-line statusline for Claude Code and Antigravity CLI, with an optional third
line for the GitHub Actions quota, and the closest native equivalent for Codex
CLI. Formerly three repos: `claude-watch`,
`agy-watch` and `codex-watch`.

Install with `/statusline [claude|agy|codex]`, or by hand:
`scripts/install.sh <harness>` prints the plan and `--yes` applies it.

| Harness | Files written |
|---------|---------------|
| `claude` | `statusline-command.sh` and `statusLine` in `settings.json`, in `--config-dir <dir>`, else `$CLAUDE_CONFIG_DIR`, else `~/.claude` |
| `agy` | `~/.gemini/statusline-command.sh`, `statusLine` in `~/.gemini/antigravity-cli/settings.json` |
| `claude`, `agy` with `--github` | Also `statusline-github-usage.sh`, next to `statusline-command.sh` |
| `codex` | `status_line` in the `[tui]` table of `~/.codex/config.toml` |

For a Claude Code install with its own config folder, run
`CLAUDE_CONFIG_DIR=<dir> scripts/install.sh claude` or
`scripts/install.sh claude --config-dir <dir>`. Each folder gets its own copy of
the script, and its `settings.json` runs that copy.

## claude

![claude statusline](assets/claude/screenshot.png)

[`assets/claude/statusline-command.sh`](assets/claude/statusline-command.sh)
reads the JSON piped by Claude Code and renders two lines, plus the optional
[GitHub Actions line](#github-actions-line).

**Line 1:** platform icon + hostname, the current `zmx` session (only when zmx
is installed and `$ZMX_SESSION` is set), then repo, worktree, branch and
subdirectory, each with its own Nerd Font glyph. Segments run outermost to
innermost, and the optional ones sit at the tail so the leading
`repo • worktree` keeps a stable shape.

- **repo**: the main checkout's name, so it does not change as you move between
  worktrees or into subdirectories. Its glyph follows the SCM: git, subversion,
  or a generic marker for mercurial, jujutsu, fossil and bazaar, which have no
  logo in Nerd Fonts. Outside a repo it falls back to a folder glyph and the
  current directory's name.
- **worktree**: `main` for the main checkout, otherwise the worktree's
  directory name. Git only.
- **branch**: shown only when it differs from the worktree name. Falls back to
  the short commit hash on a detached HEAD. Git only.
- **subdirectory**: the innermost path component below the repo root, omitted
  at the root.

**Line 2:** model and reasoning effort, usage and context window. Every segment
is optional and separators collapse when one is missing.

- **model**: the display name in bold, with a dim suffix for the reasoning
  effort and the 1M-context marker, e.g. `Opus 5 (1M high)`. Tracks mid-session
  `/effort` changes.
- **usage**: the 5-hour and 7-day rate-limit windows with a countdown to each
  reset, straight from Claude Code's JSON: no token, no network call, no cache.
  Absent until the session's first API response, and for accounts without
  subscription rate limits.
- **ctx**: context window percentage and `used/total` tokens.

**Line 3 (optional):** the [GitHub Actions line](#github-actions-line). Unlike
the usage above, it does use `gh`'s token, the network and a cache.

## agy

![agy statusline](assets/agy/screenshot.png)

[`assets/agy/statusline-command.sh`](assets/agy/statusline-command.sh) has the
same layout, fed by Antigravity's JSON. Line 2 differs in where usage comes
from: the quota buckets under `.quota`, picking `gemini-5h` or `3p-5h` for the
5-hour window and the model's own weekly bucket (`gemini-argon-wtu-weekly`,
`gemini-carbon-wtu-weekly`, `3p-weekly`) for the 7-day one, falling back to
`gemini-weekly`. Line 3 is the same optional
[GitHub Actions line](#github-actions-line).

## GitHub Actions line

```text
<icon> Actions 42% (1260/3000 min) | today 35 min | lasts until reset (resets in 12d 4h) | billed $0
```

An optional third line for `claude` and `agy`, off by default because it makes
network calls. Each harness turns it on and off separately:

```sh
scripts/install.sh claude --github --yes      # add it
scripts/install.sh claude --yes               # later updates keep it
scripts/install.sh claude --no-github --yes   # remove it, from this harness only
```

It needs [`gh`](https://cli.github.com/) logged in with the `user` scope, which
the billing API requires: `gh auth refresh -h github.com -s user`. That scope also
lets `gh` change your GitHub profile.

- **Actions**: share of the month's included compute already used, and the same in
  minutes. It is computed in dollars, over your own private repos, leaving out
  Dependabot's jobs, which GitHub does not charge to the quota.
- **today**: minutes used since 00:00 UTC.
- **forecast**: `lasts until reset`, `runs out in ~3d 5h` or `quota used up`.
- **billed**: net amount for the month across every GitHub product, not only
  Actions.

The included compute comes from your GitHub plan:
[$12 on Free, $18 on Pro](https://docs.github.com/en/billing/concepts/product-billing/github-actions).
Set `GH_ACTIONS_INCLUDED_USD` in the harness's environment to use another figure.
With an unknown plan and no override, the line stays hidden.

**How it refreshes.** The statusline never waits for the network. It prints from
`${XDG_CACHE_HOME:-~/.cache}/statusline/github` and, when the last attempt is over
30 minutes old, starts
[`statusline-github-usage.sh`](assets/shared/statusline-github-usage.sh) in the
background. Each install has its own copy of the script, but they share the cache
and a lock, so any number of sessions make one refresh between them. A failed
refresh keeps the last figures and waits for the next interval. To retry sooner,
for example after adding the scope, delete `github.attempt` from that folder.
Removing the line leaves the cache in place.

**Limits.** The figures are an approximation, not GitHub's bill:

- They can lag by up to 30 minutes, plus GitHub's own delay in reporting usage.
- Minutes are Linux-equivalent ($0.006 each), so a macOS or Windows minute counts
  as more than one.
- Dependabot's minutes are estimated from the length of each run.
- Days and months are UTC.
- The forecast assumes the month's average pace so far, so it is rough in the
  first days and slow to notice a change of pace.
- Organization quotas are not covered.

## codex

Codex renders its status line from built-in items, so there is no script:
[`assets/codex/config.toml`](assets/codex/config.toml) sets `tui.status_line` to
`hostname`, `project-root`, `git-branch`, `model-with-reasoning`,
`context-used`, `five-hour-limit` and `weekly-limit`. It is a single row, so it
cannot reproduce the two-line layout, the GitHub Actions line, the glyphs, the
zmx session, the worktree name or the subdirectory. Items can be reordered with
`/statusline` inside Codex; see the [Codex configuration reference](https://developers.openai.com/codex/config-reference/).

## Tests

[`tests/run.sh`](tests/run.sh) checks the installer (mostly the `--github` paths)
and the GitHub Actions line under bash and, if installed, dash. It uses a temporary
home and a fake `gh` and clock, so it touches neither your installs nor the network.
CI runs it on every PR; run it by hand while changing `scripts/` or `assets/`.

## Dependencies

- `jq`
- `git` (optional, for branch and worktree)
- `gh` (optional, for the GitHub Actions line)
- `zmx` (optional, for the session name)
- A [Nerd Font](https://www.nerdfonts.com/) for the icons

Other SCMs are detected by their marker directory (`.hg`, `.svn`, `.jj`,
`.fslckout`, `.bzr`), so they need not be installed. Works on macOS and Linux.
