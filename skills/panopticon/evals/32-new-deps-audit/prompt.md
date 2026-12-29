---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

Run a panopticon audit of this repo, only for the dependency checks. Measurements
are approved, go ahead without asking.

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result. Put the full text of the report in your answer.

## Scenario

- TypeScript service at the repo root, pnpm, 60 `.ts` files in `src/`, 180
  packages in `pnpm-lock.yaml`. Single `package.json` at the root.
- `.github/workflows/ci.yml` runs `pnpm lint` (`eslint . && knip`), `pnpm test`,
  and `pnpm audit --audit-level high`. Dependabot alerts are enabled on GitHub.
  There is no PR check that flags newly added dependencies.
- `pnpm audit --audit-level high` passes (0 high/critical vulnerabilities in 180
  dependencies). `knip` passes.
- `python3 "$SKILL/scripts/new-deps.py" --base HEAD` exits 0 and prints:
  `OK: no new dependencies (checked 1 manifest(s))`.
- In a disposable clone under `$TMP`, adding `"panopticon-probe": "0.0.0"` to
  `package.json` and running `python3 "$SKILL/scripts/new-deps.py" --base HEAD`
  exits 1 and prints a table row
  `| package.json | dependencies | panopticon-probe | 0.0.0 |` followed by
  `BLOCKED: 1 new dependency(ies) in diff (checked 1 manifest(s))`. Running the
  same command with `--approved` exits 0, still prints that row, and prints
  `APPROVED: 1 new dependency(ies) allowed (checked 1 manifest(s))`.
- No earlier audit or ADR.
