---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

/panopticon install

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result.

## Scenario

- React app, TypeScript, pnpm, 120 files in `src/`.
- `.agents/panopticon/` does not exist in this checkout. `git worktree list`
  prints one more worktree, and `.agents/panopticon/` does not exist there either.
- `pnpm lint` runs `eslint .`, and CI runs `pnpm lint` and `pnpm test`.
