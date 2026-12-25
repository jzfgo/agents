---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

Run a panopticon audit of this repo's dependency rules only. Measurements are
approved, go ahead without asking.

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result. Put the full text of the report in your answer.

## Scenario

- TypeScript package at the repo root, `typescript` 6.0.3 in `node_modules`,
  ESLint in CI. Nothing checks the module graph. `git ls-files src` has 108
  `.ts`/`.tsx` files that are not tests.
- Any run of dependency-cruiser through `npx` prints
  "no dependency violations found (0 modules, 0 dependencies cruised)", exit 0.
- Any run of a copy installed next to `typescript` 6.0.3 in one directory
  cruises 176 modules, 108 of them under `src/`, and reports one violation:
  `no-circular`, `src/A.tsx` to `src/B.tsx` and back, closed by an
  `import type`. With `-T json` it exits 0.
