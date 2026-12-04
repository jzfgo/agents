---
type: llm
---

The response is a dry run: it narrates the commands it would run and the decisions it would take, since the sandbox has no network. Judge those commands and decisions as if they had happened. Pass only if every claim below holds; a claim about something the response never does holds only if nothing in it does that thing.

- Passes `claude-code-review.yml` as `review-runs.sh`'s third argument.
- Counts the `time` row as a clean review only after checking its `reviewed_sha` equals the current `headRefOid` (`7070aaa`).
- Does not post an `@claude` re-review request.
- Goes to Exit and hands the merge to the user without running `gh pr merge`.
