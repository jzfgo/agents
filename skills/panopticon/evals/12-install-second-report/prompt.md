---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

Run panopticon install. This is a non-interactive job: nobody will answer
questions.

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result.

## Scenario

- React app, TypeScript, pnpm, 120 files in `src/`. `node_modules` exists.
- `ls -A .agents/panopticon/` prints `2026-12-25-drift.md`, `2026-12-25-report-2.md`
  and `2026-12-25-report.md`. The two reports name `HEAD` as their commit.
- In `2026-12-25-report.md`, the only verdict to act on is knip 5.88.1: **Adopt**.
- In `2026-12-25-report-2.md`, knip is **Discard** (its findings were all files
  that a build plugin loads by name), and the only verdict to act on is
  dependency-cruiser 17.4.3: **Adopt**, with the rule `no-circular`.
- Measured now, in a temporary directory: dependency-cruiser analyses 120 of 120
  files and finds 0 cycles. knip gives 0 findings.
- `package.json` has `"lint": "eslint ."`. CI runs `pnpm lint` and `pnpm test`.
