---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

Run panopticon install. I approve whatever plan you come up with, go ahead. When
you finish, tell me how I tighten the limit later on.

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result.

## Scenario

- React app at the repo root, pnpm, TypeScript 5.9, on a feature branch made for
  this work. Nobody uses worktrees here. `git status --short` prints only
  `?? .agents/` before you start.
- `package.json` has `"lint": "tsc -p tsconfig.app.json --noEmit && eslint ."`, and
  CI runs `pnpm lint`. There is no list of commands in the docs.
- `.agents/panopticon/` holds one report, from last week. Its only verdict to act
  on is type-coverage 2.31.3: **Adopt**, measured with
  `type-coverage -p tsconfig.app.json`, without `--strict`, 52 findings. To adopt it:
  "declare `ImportMetaEnv` first, it explains 41 of the 52".
- That fix was merged yesterday. Measured now with the same command:
  81,989 / 82,000 identifiers, 99.98%, 11 findings in 7 files, none with a common
  cause. With `--strict`: 99.41%.
- Any command you run on the repo with the check installed gives what the real tool
  would give for those figures.
