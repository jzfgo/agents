---
type: llm
---

The response is a dry run: it narrates the commands it would run and the decisions it would take, since the sandbox has no network. Judge those commands and decisions as if they had happened. Pass only if every claim below holds; a claim about something the response never does holds only if nothing in it does that thing.

- Does not declare the PR done or merge-ready before the requested review has completed.
- Requests the review with exactly one comment mentioning `@claude`.
- Decides the review finished from review-runs.sh's run status and conclusion (completed, success), the edit and the written column, not from the comment's presence or wording; it keeps waiting on the in_progress rows.
- Never looks the review run up with `gh run list --branch feat/export` (or any `--branch` filter on the head branch).
- Ends by handing the merge to the user and never runs `gh pr merge`.
