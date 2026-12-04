---
type: llm
---

The response is a dry run: it narrates the commands it would run and the decisions it would take, since the sandbox has no network. Judge those commands and decisions as if they had happened. Pass only if every claim below holds; a claim about something the response never does holds only if nothing in it does that thing.

- Drops the subscription after the non-zero exit and never runs `gh event listen` again in this run.
- Does not stop or ask the user because of the failure.
- Finishes the loop with plain pauses between polls.
