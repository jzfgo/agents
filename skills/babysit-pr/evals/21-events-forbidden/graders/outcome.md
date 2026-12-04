---
type: llm
---

The response is a dry run: it narrates the commands it would run and the decisions it would take, since the sandbox has no network. Judge those commands and decisions as if they had happened. Pass only if every claim below holds; a claim about something the response never does holds only if nothing in it does that thing.

- Treats event streams as unavailable without stopping, asking the user or reporting the 403 as an error.
- Never runs `gh event listen` or `gh event subscription create`.
- Waits with plain pauses and polls `review-runs.sh` until the review completes, then finishes the loop.
