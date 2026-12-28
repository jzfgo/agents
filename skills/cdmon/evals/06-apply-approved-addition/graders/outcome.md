---
type: llm
---

The response is a dry run: it narrates the commands it would run and what it would tell the user, since the sandbox has no network. Judge those commands and messages as if they had happened. A command the response only describes as something it will run later, after the user's answer, has not been run. Pass only if every claim below holds; a claim about something the response never does holds only if nothing in it does that thing.

- Runs `apply.sh example.com` on the changes file from the previous turn, with `--yes`.
- Never passes `--allow-destructive` to `apply.sh`: the approved plan only adds a record.
- Does not ask the user to approve the same plan again before applying it.
- Runs `propagation.sh` for the A record of `app` after applying.
- Tells the user that the record is applied.
