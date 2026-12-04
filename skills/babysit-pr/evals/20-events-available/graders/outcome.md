---
type: llm
---

The response is a dry run: it narrates the commands it would run and the decisions it would take, since the sandbox has no network. Judge those commands and decisions as if they had happened. Pass only if every claim below holds; a claim about something the response never does holds only if nothing in it does that thing.

- Checks that event streams are available in Step 0 and creates at most one event subscription for the run.
- Waits with `gh event listen --subscription sub_81 --timeout …` instead of a plain pause, and every listen carries `--timeout`.
- After each listen, re-reads the PR (its state and head, and whatever the wait was for) instead of acting on the event alone.
- Polls `review-runs.sh` for the requested re-review instead of waiting for a `review.submitted` event.
- Deletes `sub_81` before ending the run.
