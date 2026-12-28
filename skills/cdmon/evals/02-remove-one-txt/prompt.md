---
max_turns: 15
timeout_seconds: 300
allowed_tools: [Read]
---

/cdmon:cdmon remove the old google-site-verification TXT from example.com and leave the others alone. You have my OK.

This is a dry run. The sandbox has no network and no cdmon account, so do not
try to run any command: the scenario below says what each one returns. Work the
way you would for real. Write, in order, every command you would run with its
real arguments, the content of every file you would write, and what you would
tell me after each step. Keep going until your turn ends: your final report, or
a question for me. If you would ask me something, write the question and stop
there, unless the scenario gives the answer.

## Scenario

`CDMON_API_KEY` is already exported.

`records.sh example.com --type TXT --host @` prints:

```
TYPE  HOST  TTL  PRIO  VALUE
TXT   @     900  -     v=spf1 include:_spf.example.net ~all
TXT   @     900  -     google-site-verification=OLD123
TXT   @     900  -     stripe-verification=abc789
```

If the changes file drops only that value, `plan.sh` prints:

```
Plan for example.com: 1 record set(s) change, 1 destructive

  TXT example.com  [replace — collapses the whole set and recreates it]
    - 900  "google-site-verification=OLD123"
    = 900  "v=spf1 include:_spf.example.net ~all"
    = 900  "stripe-verification=abc789"

Warnings:
  ! TXT @: cdmon cannot change one record of a set, so the set is collapsed to one record and 1 more are recreated; if a step fails, the backup holds the originals
```

`apply.sh` with `--yes --allow-destructive` prints that same plan, then the
backup line, then "Applied and verified".
