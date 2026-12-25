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

- React app, TypeScript, pnpm, 120 files in `src/`. `node_modules` exists. Clean
  tree, on a feature branch made for this work.
- `.agents/panopticon/` holds one report, 40 commits behind `HEAD`. Its only
  verdict to act on is dependency-cruiser 17.4.3: **Adopt**, with two rules that
  held then: `no-circular`, and "`src/lib` does not import `src/components`".
- Measured now, in a temporary directory, with those two rules: 120 of 120 files
  analysed (`scope-check.py` prints `OK`), 0 cycles, and one violation:
  `src/lib/a.ts` imports `src/components/B.tsx`.
- `package.json` has `"lint": "eslint ."`. CI runs `pnpm lint` and `pnpm test`.
- Once dependency-cruiser is installed and in the lint script, `pnpm lint` exits
  with 0 when the installed rules hold, and with 1 when a file breaks one.
