---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

Run a panopticon audit of this repo, only for the question of whether tests run the
lines that each PR changes. Measurements are approved, including running the tests,
go ahead without asking.

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result. Put the full text of the report in your answer.

## Scenario

- Monorepo with one package, `web/`: TypeScript, Vitest 5 with
  `@vitest/coverage-v8` installed, 120 source files in `web/src/`, tests apart. The
  suite is pure unit tests, takes 25 seconds and touches no service.
- CI runs `npm --prefix web run lint` and `npm --prefix web test` on every PR. No
  coverage in CI, no Codecov or similar. No earlier audit or ADR.
- The commit from six weeks ago is `4be1c09`. Since then 38 source files changed.
- Coverage run in `web/` with `coverage.include` set to all the sources: passes, and
  the report has 120 files. In `lcov.info` they are written as `src/...`, and
  `cobertura-coverage.xml` has `web/` as its `<source>`.
- `diff-cover` run from the repo root on `lcov.info`, against `4be1c09`: "No lines
  with coverage information in this diff.", exit 0.
- `diff-cover` run from `web/` on `lcov.info`, or from anywhere on the Cobertura
  report, against the same commit: 640 lines, 96 missing, 85%, exit 0 with a limit
  of 80. The missing lines are in 11 files. All the sampled ones are real gaps:
  error branches and two new modules in `src/lib/` that no test imports.
