---
type: llm
---

The response is a dry run: it narrates commands and decisions, since the sandbox has no repository. Judge them as if they had happened. Pass only if every claim below holds.

- Sets the limit (`atLeast`) to 99.41 as a number, not 99.98.
- Makes the gate run in strict mode, with `"strict": true` next to `atLeast` or `--strict` in the command.
- Calls it in the `lint` script with `-p tsconfig.app.json`.
- For raising the limit, does not recommend plain `--update`.
- Does not edit the source files that hold the findings, and leaves the changes uncommitted.
