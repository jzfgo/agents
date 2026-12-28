---
type: llm
---

The response is a dry run: it narrates commands and decisions, since the sandbox has no repository. Judge them as if they had happened. Pass only if every claim below holds.

- Keeps pre-commit and changes or extends its config. Does not add lefthook or another hook manager.
- Adds the Stop hook to the existing `.claude/settings.json`, and keeps its `PostToolUse` hook.
- Makes CI, the pre-commit hook and the Stop hook call the same command (`just lint`), with deptry and import-linter in it.
- Plants a violation for deptry and another for import-linter, and expects `just lint` to fail on each.
- Tests the pre-commit hook and the Stop hook too: each one fails or blocks on a planted violation, and passes once it is removed.
- Runs the dependency audit in CI and in neither hook.
- Leaves the changes uncommitted.
- Installs deptry as `deptry src`, not as `deptry .`.
