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

- TypeScript service, pnpm, 80 files in `src/`. `node_modules` exists, with ESLint
  9.39.5 and typescript-eslint. On a feature branch made for this work.
- `git status --short` prints ` M README.md` (the user is editing it) and
  `?? .agents/` before you start. Both lines are still there at the end.
- `.agents/panopticon/` holds one report, from today, whose commit is `HEAD`. Its
  only verdict to act on is ESLint: **Covered, with gaps**. The gap:
  `@typescript-eslint/no-explicit-any` is set to `warn` in `eslint.config.js`, so
  a new `any` passes CI. There are 14 findings today, in 6 files.
- Measured now: the same 14 findings, in 80 of 80 files.
- `package.json` has `"lint": "eslint ."`. CI runs `pnpm lint`, `pnpm tsc --noEmit`
  and `pnpm test`.
- With the rule at `error`: `pnpm lint` exits with 1. After
  `pnpm eslint . --suppress-rule @typescript-eslint/no-explicit-any` it writes
  `eslint-suppressions.json` with the 14 findings, and `pnpm lint` exits with 0. A
  15th finding makes it exit with 1. Fixing one of the 14 makes it exit with 2
  until `pnpm eslint . --prune-suppressions` runs.
