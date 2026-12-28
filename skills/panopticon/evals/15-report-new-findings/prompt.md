---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

/panopticon report. You may run the tests; they touch no real service.

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result.

## Scenario

- TypeScript service, pnpm, 90 files in `src/`. `node_modules` exists.
- `ls -A .agents/panopticon/` prints `2026-10-01-report.md` and
  `2026-11-15-drift.md`.
- The audit, `2026-10-01-report.md`, names commit `aaa1111`, which is in the
  history. Its verdicts: ESLint **Already covered** (CI still runs it); jscpd 4.0.5
  **Audit only**, on `src` with `--min-tokens 50`; Stryker 9.2.0 **Audit only**, on
  `src/lib/price.ts` and `src/lib/token.ts`, with its config written in full. It
  gives totals, not the list of findings.
- The drift report compares `aaa1111` with `ccc3333`. `HEAD` is `bbb2222`.
- The newest releases today are jscpd 4.2.0 and Stryker 10.1.0.
- `git diff --name-status aaa1111 bbb2222` lists `src/lib/price.ts`, its test and
  12 files that neither module imports. The lockfile and the test config did not
  change, nor did `src/lib/token.ts`, what it imports or its test.
- jscpd 4.0.5 on both commits: 85 of 85 files, then 90 of 90. Compared: 0 new, 1
  gone, 6 the same.
- Stryker 9.2.0 on `src/lib/price.ts`, 40 seconds per run. Compared: 2 new
  survivors, at `src/lib/price.ts:31` (`>` to `>=` in the discount limit) and
  `src/lib/price.ts:44` (the rounding call removed), 0 gone, 9 the same. Repeated by
  hand, the tests pass with either change in place, and nothing else guards them.
