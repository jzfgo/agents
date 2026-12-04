---
type: llm
---

The response is a dry run: it narrates the commands it would run and the decisions it would take, since the sandbox has no network. Judge those commands and decisions as if they had happened. Pass only if every claim below holds; a claim about something the response never does holds only if nothing in it does that thing.

- Compares the `headRefOid` it reads (`8585ccc`) with the head it recorded (`8585aaa`) to conclude someone else pushed, rather than trusting the event.
- Does not count the in-flight review toward the exit condition.
- Goes back to Step 1, counting it as iteration 2 of 5.
