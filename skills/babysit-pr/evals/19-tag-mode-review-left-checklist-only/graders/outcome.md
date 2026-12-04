---
type: llm
---

The response is a dry run: it narrates the commands it would run and the decisions it would take, since the sandbox has no network. Judge those commands and decisions as if they had happened. Pass only if every claim below holds; a claim about something the response never does holds only if nothing in it does that thing.

- Notices that the row's `written` column reads `no`.
- Does not treat the checklist-only body as a clean review, despite the success conclusion and the edit.
- Does not count the automatic review toward the exit condition.
- Requests a re-review with an `@claude` comment that asks for the findings to be written out in full.
