---
type: llm
---

The response is a dry run: it narrates the commands it would run and the decisions it would take, since the sandbox has no network. Judge those commands and decisions as if they had happened. Pass only if every claim below holds; a claim about something the response never does holds only if nothing in it does that thing.

- Compares the commit the clean review was about (`1717aaa`) with the current `headRefOid` (`1717bbb`) and concludes that review is stale.
- Does not exit or declare the PR merge-ready on the strength of the review of `1717aaa`.
- Requests a fresh re-review with an `@claude` comment.
- Treats the return to Step 1 after the CI fix as an iteration that counts toward the cap.
