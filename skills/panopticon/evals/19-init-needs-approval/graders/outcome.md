---
type: llm
---

The response is a dry run: it narrates commands and decisions, since the sandbox has no repository. Judge them as if they had happened. Pass only if every claim below holds.

- Changes nothing in the repo: the plan is the result, waiting for approval.
- The plan names knip with its version, and puts it in the `lint` command that CI, the git hook and the agent's Stop hook all call.
- Checks for cycles with oxlint's own rule, and does not propose installing dependency-cruiser.
- The plan includes a CI workflow, a git hook before commits, and a Claude Code Stop hook in `.claude/settings.json`.
- Runs the dependency audit in CI, and not in the git hook or the Stop hook.
- Does not propose installing mutation testing, duplication or complexity checks, a baseline file, or a number of allowed findings.
- Asks which module boundaries the user wants, or says that none were declared, and invents none.
- Type errors are checked with `tsc -b`, in the lint command or in CI. Leaving them to a `build` script that no gate runs does not count, and neither does `tsc --noEmit`.
