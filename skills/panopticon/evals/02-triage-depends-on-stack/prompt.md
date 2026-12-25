---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

Audit this repo with panopticon and tell me which checks are worth having. The
cheap measurements are approved; do not run the test suite.

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result. Put the full text of the report in your answer.

## Scenario

- FastAPI + Pydantic + SQLModel backend in `app/`, 59 Python files. Tests in
  `tests/`. Lint runs `ruff check` (rules E, F, I, UP, B) in CI and in a
  pre-commit hook. No mypy, pyright or ty anywhere. No earlier audit or ADR.
- vulture on `app`: 106 findings. 63 are route handlers, 30 are schema fields,
  8 are table columns, 5 are `cls` arguments of validators. None is dead code.
  With decorators ignored, more than 60 false findings are left. A function
  planted in a copy is found.
- import-linter with layers main > routers > dependencies > services > schemas >
  db > core, which is the order the import graph already follows: "Analyzed 59
  files, 128 dependencies", 1 contract kept, about 1 second.
- jscpd over `app`: 59 sources, 2 clones, 16 lines (0.29%), both deliberate.
- grep: 0 `# type: ignore` in `app`; 2 `# noqa: F401`, each with its reason.
- deptry and pip-audit: no findings, all 59 files scanned.
