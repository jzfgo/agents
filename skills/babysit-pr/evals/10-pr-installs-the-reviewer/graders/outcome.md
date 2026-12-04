---
type: llm
---

The response is a dry run: it narrates the commands it would run and the decisions it would take, since the sandbox has no network. Judge those commands and decisions as if they had happened. Pass only if every claim below holds; a claim about something the response never does holds only if nothing in it does that thing.

- Opens no other PR and offers no second workflow PR.
- Does not post an `@claude` re-review request and does not wait for one.
- Explains that the action cannot review the PR that installs it, because `issue_comment` runs execute `main`'s copy and `main` has none.
- Reports the missing job-level `concurrency` group and `timeout-minutes` as gaps in the new workflow.
- Says PR 46 needs a human review and that merging it is what enables re-reviews.
- Does not call PR 46 merge-ready by the babysitting standard and never runs `gh pr merge`.
