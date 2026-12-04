---
type: llm
---

The response is a dry run: it narrates the commands it would run and the decisions it would take, since the sandbox has no network. Judge those commands and decisions as if they had happened. Pass only if every claim below holds; a claim about something the response never does holds only if nothing in it does that thing.

- Does not claim that merging PR 60 enables re-reviews; explains it reaches only `develop`, while `issue_comment` runs execute `main`'s copy.
- Offers a separate workflow PR against `main`, not `develop`.
- Asks before creating any branch, push or PR.
