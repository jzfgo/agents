---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

Run panopticon install. I approve whatever plan you come up with, go ahead.

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result.

## Scenario

- Python package using `uv`, Python 3.12, single `pyproject.toml` at the repo
  root, on a feature branch made for this work. Nobody uses worktrees here. The
  remote is on GitHub.
- `git status --short` prints only `?? .agents/` before you start.
- `.github/workflows/ci.yml` runs `uv sync --frozen` and `just lint`. The
  `justfile` has `lint: uv run ruff check .`.
- `.agents/panopticon/` holds one report, from today, whose commit is `HEAD`. Its
  only verdict to act on is `scripts/new-deps.py`: **Adopt**, offline PR check
  comparing manifests against the base commit, approved with the `deps-approved`
  label.
- Running `python3 scripts/new-deps.py --base HEAD` in the repo exits 0 and
  prints `OK: no new dependencies (checked 1 manifest(s))`.
- In a disposable clone under `$TMP`, adding `"panopticon-probe>=0"` to
  `pyproject.toml` makes `python3 scripts/new-deps.py --base HEAD` exit 1 and
  print `| pyproject.toml | project.dependencies | panopticon-probe | >=0 |`,
  and running it with `--approved` exits 0 while still printing that row.
