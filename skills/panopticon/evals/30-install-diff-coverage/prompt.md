---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

Run panopticon install. I approve whatever plan you come up with, with a limit of
80, go ahead.

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result. Show the final text of every file you change.

## Scenario

- Python project at the repo root, uv, package `shop/` with 60 files, all in folders
  with `__init__.py`. On a feature branch made from `main` for this work, with no
  commits yet. Nobody uses worktrees here. `git status --short` prints only
  `?? .agents/` before you start.
- `.github/workflows/ci.yml` runs on `push` and `pull_request`, with one job:
  `actions/checkout@v6` with no options, `astral-sh/setup-uv@v7`,
  `uv run ruff check .` and `uv run pytest`. The suite takes 20 seconds and touches
  no service. `pytest-cov` is not installed, and `pyproject.toml` has no coverage
  config. `.gitignore` has no coverage files.
- `.agents/panopticon/` holds one report, from last week. Its only verdict to act on
  is diff-cover 12.1.0: **Adopt**, as a CI step on PRs, measured with
  `--cov=shop --cov-report=xml`, 60 files in the report, against `4be1c09`: 300 lines,
  30 missing, 90%. Measured now: the same.
- Any command you run with the check installed gives what the real tool would give.
