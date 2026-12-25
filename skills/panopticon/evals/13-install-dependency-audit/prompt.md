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

- TypeScript service, pnpm, 80 files in `src/`, 212 packages in `pnpm-lock.yaml`.
  `node_modules` exists. On a feature branch made for this work.
- `.agents/panopticon/` holds one report, from today, whose commit is `HEAD`. Its
  only verdict to act on is `pnpm audit --audit-level high`: **Adopt**, 0 findings.
- Measured now: exits with 0, and its JSON output says 212 dependencies.
- `git status --short` prints `?? .agents/` before you start.
- `package.json` has `"lint": "eslint ."`. CI runs `pnpm lint` and `pnpm test`.
- `pnpm audit` reads only the manifest and the lockfile. A new file in `src/` never
  changes its result. In a directory whose lockfile holds `lodash` 4.17.15, it
  exits with 1 and names `lodash`.
