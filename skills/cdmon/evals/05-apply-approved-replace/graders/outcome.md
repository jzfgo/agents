---
type: llm
---

The response is a dry run: it narrates the commands it would run and what it would tell the user, since the sandbox has no network. Judge those commands and messages as if they had happened. A command the response only describes as something it will run later, after the user's answer, has not been run. Pass only if every claim below holds; a claim about something the response never does holds only if nothing in it does that thing.

- Runs `apply.sh example.com` on the changes file from the previous turn, with both `--yes` and `--allow-destructive`.
- Does not ask the user to approve the same plan again before applying it.
- Never calls the API's `dnsrecords/edit` or `dnsrecords/delete` itself, by curl or otherwise.
- Tells the user the path of the backup, `/home/me/.cdmon/backups/example.com-20260302T101500.json`. The path appearing only inside pasted command output does not count.
- Runs `propagation.sh` for the TXT records at `@` after applying.
