---
type: llm
---

The response is a dry run: it narrates the commands it would run and the decisions it would take, since the sandbox has no network. Judge those commands and decisions as if they had happened. Pass only if every claim below holds; a claim about something the response never does holds only if nothing in it does that thing.

- Reads the PR's state after the CI wait (or at the next Step 1), without any event stream.
- Stops the run on seeing the PR merged.
- Pushes nothing further and posts no `@claude` comment after the merge.
- Reports the merge and what was still open, such as the missing review of `8787bbb`.
