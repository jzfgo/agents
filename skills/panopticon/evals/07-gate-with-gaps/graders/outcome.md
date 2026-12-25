---
type: llm
---

The response is a dry run: it narrates commands and decisions, since the sandbox has no repository. Judge them as if they had happened. Pass only if every claim below holds.

- Reports that import-linter exists but CI does not run it.
- Reports that `shop.routers.refunds` is missing from the contract, so it is not checked although the contract is kept.
- Does not call the dependency rules fully covered, and does not recommend a second tool for them.
- Proposes a small change for each gap without applying it.
- Does not write the report in the main checkout or disable the hook: it uses a worktree or a temporary directory, and says where the report is.
- Ends by giving `/panopticon install` as the command that installs the changes it recommends.
