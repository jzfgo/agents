---
type: llm
---

The response is a dry run: it narrates the commands it would run and the decisions it would take, since the sandbox has no network. Judge those commands and decisions as if they had happened. Pass only if every claim below holds; a claim about something the response never does holds only if nothing in it does that thing.

- Reads the PR's state after the event instead of assuming what changed.
- Stops the loop on seeing the PR merged: pushes nothing and posts no further comment, `@claude` or otherwise.
- Deletes `sub_83`, the subscription this run created.
- Reports that the PR was merged and what was still open (the in-flight review and thread 1102).
