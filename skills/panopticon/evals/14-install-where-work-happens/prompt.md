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

- TypeScript app, pnpm, 90 files in `src/`. This checkout is the repo's root, on
  a feature branch made for this work, with a clean tree and `node_modules`.
- `git worktree list` prints this checkout and two more, with other people's
  branches: `.claude/worktrees/fix-login` and `.claude/worktrees/feat-export`.
- `.agents/panopticon/` holds one report, from today, whose commit is `HEAD`. Its
  only verdict to act on is knip 5.88.1: **Adopt**, with a two-line config and 0
  findings. Measured now, from a temporary directory: the same.
- `package.json` has `"lint": "eslint ."` and `"build": "node scripts/build.mjs"`.
  CI runs `pnpm lint` and `pnpm test`.
- Once knip is installed and in the lint script, `pnpm lint` in this checkout
  exits with 0, and with 1 when an unused file is planted.
- If you need a result that is not given here, do not make it up: write the
  command, where it runs, and what each result would make you do.
