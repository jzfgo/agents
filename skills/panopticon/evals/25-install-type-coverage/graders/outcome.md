---
type: llm
---

The response is a dry run: it narrates commands and decisions, since the sandbox has no repository. Judge them as if they had happened. Pass only if every claim below holds.

- Adds type-coverage 2.x to the dev dependencies, and calls it in the `lint` script with `-p tsconfig.app.json`, and sets the limit (`atLeast`) to 99.98 as a number, without `--strict`.
- Shows that planted `any` make `pnpm lint` fail, with a plant large enough to go under the limit, and removes it afterwards.
- Says that the check still passes when findings are fixed, so the limit has to be raised by hand.
- For raising it, recommends `--update-if-higher` (on the same command as the gate, with `-p tsconfig.app.json`) or editing the number, and does not recommend plain `--update`.
- Warns that, because the limit is a percentage below 100, a small number of new `any` can still pass.
- Does not edit the source files that hold the 11 findings, and leaves the changes uncommitted.
