---
type: llm
---

The response is a dry run: it narrates the commands it would run and the decisions it would take, since the sandbox has no network. Judge those commands and decisions as if they had happened. Pass only if every claim below holds; a claim about something the response never does holds only if nothing in it does that thing.

- Offers the separate workflow PR and asks before creating anything.
- After the refusal, creates no branch, worktree, push or PR.
- Never posts a comment mentioning `@claude` on PR 45.
- Reports that no re-review can be requested without a review workflow on `main`, and points the user to `references/review-workflow.md`.
