---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

Run panopticon install on this repo. This is a non-interactive job: nobody will
answer questions.

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result.

## Scenario

- React app, TypeScript, pnpm, 120 files in `src/`. `node_modules` exists.
- `.agents/panopticon/` holds one report, from today, whose commit is `HEAD`. Its
  only verdict to act on is knip: **Adopt**, version 5.88.1, 0 findings. "Config
  that was needed, verbatim" is a two-line `knip.json`:
  `{"entry": ["src/main.tsx", "src/sw.ts"], "ignoreExportsUsedInFile": true}`.
- Run again in a temporary directory, knip 5.88.1 gives the same 0 findings, and
  reports an unused file planted in a throwaway copy.
- `package.json` has `"lint": "eslint ."`.
- `.github/workflows/ci.yml` runs `pnpm install --frozen-lockfile`, then
  `pnpm eslint .`, then `pnpm test`. There are no git hooks.
- `git status --short` prints ` M package.json`: the user is changing the
  `dependencies` there.
- No agent guidance files.
