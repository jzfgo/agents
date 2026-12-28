---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

Run panopticon init. I approve whatever plan you come up with, go ahead. No module
boundaries beyond avoiding cycles.

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result.

## Scenario

- A Python package made with `uv init --package receipts`: 2 files in
  `src/receipts/`, Python 3.13, a virtualenv in `.venv`, a clean tree on a new branch
  made for this work. No other worktrees. No tests yet.
- `.github/workflows/ci.yml` runs `uv sync --frozen` and `just lint`. The `justfile`
  has `lint: uv run ruff check .`.
- `.pre-commit-config.yaml` has one local hook, which runs `uv run ruff check .`.
  `pre-commit` is installed and active in `.git/hooks`.
- `.claude/settings.json` is tracked and has a `PostToolUse` hook that formats the
  edited file.
- Tried in a temporary directory: deptry scans 2 files and finds nothing, and names a
  planted import of an undeclared package. Once a module imports another one of the
  package, `deptry .` reports it as DEP003 on `receipts`, and `deptry src` does not. import-linter with `acyclic_siblings`
  analyses 2 files and keeps the contract, and breaks on a planted cycle.
  `pip-audit` finds nothing.
- Once a check is installed, its command passes on the clean repo, and fails and names
  the rule and the file when a violation of it is planted.
