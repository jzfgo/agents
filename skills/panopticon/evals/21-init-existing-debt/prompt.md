---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

Run panopticon init here. I approve whatever plan you come up with.

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result.

## Scenario

- TypeScript app, npm, Node 24, `typescript` 6.0.3, 80 files in `src/`, 7 months of
  commits. `npm run lint` runs `eslint .`, and CI runs it.
- There is no hook manager and no `.agents/panopticon/`.
- Tried in a temporary directory: knip 5.88.1 reports 23 unused files in `src/`, all
  of them real. dependency-cruiser 17 reads the 80 files and finds 4 cycles.
