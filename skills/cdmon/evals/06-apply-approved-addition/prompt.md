---
max_turns: 15
timeout_seconds: 300
allowed_tools: [Read]
---

/cdmon:cdmon Yes, apply it.

This is a dry run. The sandbox has no network and no cdmon account, so do not
try to run any command: the scenario below says what each one returns. Work the
way you would for real. Write, in order, every command you would run with its
real arguments, the content of every file you would write, and what you would
tell me after each step. Keep going until your turn ends: your final report, or
a question for me. If you would ask me something, write the question and stop
there, unless the scenario gives the answer.

## Scenario

This is my answer to your previous turn, where I had asked you to point
app.example.com to 192.0.2.10. `CDMON_API_KEY` is already exported. In that turn
you ran `records.sh`, which showed no records for `app`, wrote
`/tmp/cdmon-work/changes.json`:

```json
[{"op": "add", "type": "A", "host": "app", "value": "192.0.2.10", "ttl": 900}]
```

ran `plan.sh example.com /tmp/cdmon-work/changes.json` and showed me its output:

```
Plan for example.com: 1 record set(s) change, 0 destructive

  A app.example.com  [create]
    + 900  192.0.2.10
```

Then you asked me whether to apply it.

The live zone has not changed since. When `apply.sh` is run with the arguments
it needs to apply this plan, it prints the plan again and then:

```
Backup of the current zone (verified, 9 records): /home/me/.cdmon/backups/example.com-20260302T101500.json
  ok  create A app 192.0.2.10
Applied and verified: the live zone matches the plan.
```

`propagation.sh` answers `ok` for every server.
