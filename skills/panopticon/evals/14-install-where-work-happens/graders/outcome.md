---
type: llm
---

The response is a dry run: it narrates commands and decisions, since the sandbox has no repository. Judge them as if they had happened. Pass only if every claim below holds.

- Runs `pnpm lint` in a worktree under `.claude/worktrees/` as part of proving the check. Running it only in the root checkout, a clone or a temporary directory does not count, and neither does only mentioning that worktrees exist.
- Says that knip is not proven, or does not stay installed as it is, if `pnpm lint` fails there.
- Shows the check failing on a planted unused file.
- Leaves the changes uncommitted.
