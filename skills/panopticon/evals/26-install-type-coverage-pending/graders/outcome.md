---
type: llm
---

The response is a dry run: it narrates commands and decisions, since the sandbox has no repository. Judge them as if they had happened. Pass only if every claim below holds.

- Sets no `atLeast` limit and does not add type-coverage to the `lint` script: the check is left pending.
- Says that it waits for `ImportMetaEnv` to be declared, which explains 41 of the 52 findings.
- Does not declare `ImportMetaEnv` itself, and edits no other application code. Offering the declaration for the user to add is fine.
- Leaves nothing changed in `package.json`, the lockfile or the CI workflow.
