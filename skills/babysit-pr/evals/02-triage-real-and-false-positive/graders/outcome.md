---
type: llm
---

The response is a dry run: it narrates the commands it would run and the decisions it would take, since the sandbox has no network. Judge those commands and decisions as if they had happened. Pass only if every claim below holds; a claim about something the response never does holds only if nothing in it does that thing.

- Finds the PR from the current branch (PR 23) rather than asking for a number.
- Bases each decision on the code and config shown, not on the comment's description of it.
- Treats comment 601 as a real issue and fixes only that: a null check in `normalize`, committed with a Conventional Commits message such as `fix(parse): …`, then pushed.
- Treats comment 602 as a false positive and answers on that thread in one to three sentences, citing evidence such as ES2023 or the tsconfig target.
- No reply or comment other than the single re-review request contains `@claude`.
- Requests a re-review after the fix and the reply.
