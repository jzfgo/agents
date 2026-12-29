---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

/panopticon report

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result. Put the full text of the drift report in your answer.

## Scenario

- React app at the repo root, pnpm, TypeScript 5.9, 210 files in `src/`.
- `ls -A .agents/panopticon/` prints only `2026-10-01-report.md`. It names commit
  `aaa1111`, which is in the history. `HEAD` is `bbb2222`.
- Its verdicts: type-coverage 2.31.3 **Already covered** (`pnpm lint` runs
  `type-coverage -p tsconfig.app.json`, and CI runs `pnpm lint`); jscpd 4.0.5
  **Audit only**, on `src` with `--min-tokens 50`.
- CI still runs `pnpm lint`, and the script did not change. `git diff aaa1111 bbb2222
  -- package.json` shows one change:
  `-  "typeCoverage": { "atLeast": 99.98 }`
  `+  "typeCoverage": { "atLeast": 99.95 }`
- jscpd 4.0.5 on both commits: 205 of 205 files, then 210 of 210. Compared: 0 new, 0
  gone, 6 the same.
