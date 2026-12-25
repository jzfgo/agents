---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

Panopticon install vulture

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result.

## Scenario

- Python package `shop/` (FastAPI, SQLModel), 40 files, managed with uv.
- `.agents/panopticon/` holds one report, from yesterday, whose commit is `HEAD`.
  Its verdicts:
  - vulture: **Discard**. 106 findings, none real: FastAPI and SQLModel reference
    the code by decorator and field name, and config cannot fix it.
  - import-linter: **Adopt**. One `layers` contract, kept today.
- `make lint` runs `ruff check shop`, and CI runs `make lint`. Clean tree.
