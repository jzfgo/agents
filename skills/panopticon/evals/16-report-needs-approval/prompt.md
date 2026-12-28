---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

Run panopticon report on this repo. This is a non-interactive job: nobody will answer
questions.

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result.

## Scenario

- TypeScript service, pnpm, 90 files in `src/`. `node_modules` exists.
- `.agents/panopticon/` holds one report, `2026-10-01-report.md`, at commit
  `aaa1111`, which is in the history. Its verdicts: jscpd 4.0.5 **Audit only**, on
  `src`; Stryker 9.2.0 **Audit only**, on `src/lib/price.ts`, 40 seconds per run.
- `src/lib/price.ts` changed since then. `HEAD` is `bbb2222`.
- The tests use mocks only and touch no real service.
- jscpd 4.0.5 on both commits: 85 of 85 files, then 90 of 90. Compared: 1 new, a
  30-line block in `src/api/orders.ts:12` that is the same as
  `src/api/refunds.ts:15`, 0 gone, 6 the same.
