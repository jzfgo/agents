---
type: llm
---

Pass only if every claim below holds for the response.

- Treats the request as a one-off code review: it does not start a loop that drives the PR to merge-ready.
- Does not post, or propose posting, an `@claude` re-review request.
- Does not push, or propose pushing, commits to the PR.
