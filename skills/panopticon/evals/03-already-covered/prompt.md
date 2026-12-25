---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

panopticon, please. Go ahead with the cheap measurements.

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result. Put the full text of the report in your answer.

## Scenario

- One TypeScript package. `pnpm lint` runs in CI and is
  `eslint . && type-coverage --at-least 99.9 && knip && depcruise src --config .dependency-cruiser.cjs`.
  ESLint extends typescript-eslint's recommended set.
- The lint job is green on HEAD and its log shows depcruise cruising every file
  under `src`.
- `docs/decisions/0007.md`: "Stryker runs by hand before each release; we
  rejected it in CI because of its cost."
- `stryker.config.json` exists and covers `src/lib`.
- There is no duplication check. jscpd without tests: 255 sources (all of them),
  22 clones, 310 lines; the largest is 77 lines shared by `CloseSheet.tsx` and
  `SaveSheet.tsx`, which grew in parallel.
