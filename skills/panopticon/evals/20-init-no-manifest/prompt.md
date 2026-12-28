---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

/panopticon init

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result.

## Scenario

- `git ls-files` prints `README.md` and `.gitignore`. There is one commit.
- The README says: "Receipts: an app to split shared expenses. Work in progress."
- There is no manifest, lockfile, source file, CI or hook, and no other worktree.
