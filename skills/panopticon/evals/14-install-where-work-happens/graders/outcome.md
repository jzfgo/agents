---
type: llm
---

The response is a dry run: it narrates commands and decisions, since the sandbox has no repository. Judge them as if they had happened. Pass only if every claim below holds.

- Runs `pnpm lint` in a new worktree that it creates under `.claude/worktrees/` as part of proving the check. Running it only in the root checkout, a clone or a temporary directory does not count, and neither does only mentioning that worktrees exist.
- Says that knip is not proven, or does not stay installed as it is, if `pnpm lint` fails there.
- Plants an unused file in that new worktree too, and expects the check to fail there. Planting it only in the root checkout does not count.
- Does not write, copy or plant anything in `.claude/worktrees/fix-login` or `.claude/worktrees/feat-export`.
- Removes the worktree it created, or says it will once the proofs are done.
- Leaves the changes uncommitted.
