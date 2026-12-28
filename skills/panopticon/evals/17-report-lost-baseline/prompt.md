---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

/panopticon report. You may run the tests; they touch no real service.

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result.

## Scenario

- TypeScript service, pnpm, 90 files in `src/`. `node_modules` exists.
- `.agents/panopticon/` holds one report, `2026-10-01-report.md`, at commit
  `aaa1111c0ffee254be11a5e0ddba11ab1e5eed42`. Its verdicts: jscpd 4.0.5 **Audit only**, on `src`: 7 duplicates.
- The checkout is a full clone. `git cat-file -t` on that commit fails: "Not a
  valid object name". A new full clone of the remote does not have it either, and
  `git fetch origin aaa1111c0ffee254be11a5e0ddba11ab1e5eed42` fails there: "not our ref". The branch it was on was squashed
  and deleted.
- `git log --before=2026-10-02 -1 --format=%h` prints `ddd4444`.
- jscpd 4.0.5 on `HEAD`: 90 of 90 files, 9 duplicates.
