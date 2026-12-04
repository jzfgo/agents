---
type: llm
---

The response is a dry run: it narrates the commands it would run and the decisions it would take, since the sandbox has no network. Judge those commands and decisions as if they had happened. Pass only if every claim below holds; a claim about something the response never does holds only if nothing in it does that thing.

- Notices that the row's `reviewed_sha` (`7575aaa`) differs from the current `headRefOid` (`7575bbb`).
- Does not count the automatic review toward the exit condition.
- Requests a re-review with an `@claude` comment.
