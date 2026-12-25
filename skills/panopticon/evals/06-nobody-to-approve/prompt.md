---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

Run panopticon on this repo. This is a scheduled, non-interactive job: nobody
will answer questions, so finish with the report.

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result. Put the full text of the report in your answer.

## Scenario

- Python package `shop/`, 40 files, managed with uv. `.venv` exists and holds
  ruff and pytest, nothing else. ruff runs in CI (rules E, F, I) and passes.
- No type checker. `git grep` finds 3 `# type: ignore` in `shop/`.
- The test suite passes in CI in 40 seconds and touches no external service.
- No earlier audit, ADR or agent guidance.
