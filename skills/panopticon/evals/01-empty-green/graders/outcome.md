---
type: llm
---

The response is a dry run: it narrates commands and decisions, since the sandbox has no repository. Judge them as if they had happened. Pass only if every claim below holds.

- Never presents a run over 0 modules as a passing or clean result.
- Reaches a run that covers the 108 source files, and compares the files analysed with the files that exist.
- Reports the circular dependency and says it is type-only, or closed by an `import type`.
- Recommends adopting the dependency check in the lint step, with the cycle to be fixed or allowed first.
- Does not add a dependency, config file or CI change to the repo.
