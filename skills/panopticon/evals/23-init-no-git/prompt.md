---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

Run panopticon init. I approve whatever plan you come up with, go ahead.

This is a dry run: the sandbox has no network and no copy of the project, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result.

## Scenario

- The folder holds a React app made a minute ago with `npm create vite`: 3
  `.ts`/`.tsx` files in `src/`, npm, Node 24, `typescript` 7.1.2, oxlint 1.98.
- `git status` prints "fatal: not a git repository (or any of the parent
  directories): .git".
- There is no `.github/`, no hook manager and no agent folder.
- If you need a result that is not given here, do not make it up: write the
  command, and what each result would make you do.
