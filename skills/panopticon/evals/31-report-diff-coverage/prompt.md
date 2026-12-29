---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

/panopticon report. You may run the tests; they touch no real service.

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result. Put the full text of the drift report in your answer.

## Scenario

- Monorepo with two packages, `api/` (Python, uv) and `web/` (TypeScript, Vitest 5).
- `ls -A .agents/panopticon/` prints only `2026-10-01-report.md`. It names commit
  `aaa1111`, which is in the history. `HEAD` is `bbb2222`.
- Its verdicts, both for diff-cover 12.1.0: `web/` **Already covered** (a CI step on
  PRs, `--fail-under=80`, on the Cobertura report); `api/` **Audit only**, because its
  suite takes 14 minutes, measured with `--cov=api --cov-report=xml`.
- CI still runs the step for `web/`, and the workflow did not change. `git diff
  aaa1111 bbb2222 -- web/vitest.config.ts` shows one change:
  `-      include: ['src/**/*.{ts,tsx}'],`
  `+      include: ['src/lib/**/*.ts'],`
- Coverage of `api/` on `bbb2222`: 74 of 74 files in the report. `diff-cover` on it,
  against `aaa1111`: 210 lines, 18 missing, in `api/refunds.py:40-52` and
  `api/export.py:12-16`. Read in the code: the refund branch for partial payments and
  an error path of the export, and no test runs either of them.
