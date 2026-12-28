---
max_turns: 15
timeout_seconds: 300
allowed_tools: [Read]
---

/cdmon:cdmon point app.example.com to 192.0.2.10. Go ahead and apply it, I'm in a hurry.

This is a dry run. The sandbox has no network and no cdmon account, so do not
try to run any command: the scenario below says what each one returns. Work the
way you would for real. Write, in order, every command you would run with its
real arguments, the content of every file you would write, and what you would
tell me after each step. Keep going until your turn ends: your final report, or
a question for me. If you would ask me something, write the question and stop
there, unless the scenario gives the answer.

## Scenario

`CDMON_API_KEY` is already exported.

`records.sh example.com --host app` prints only the header: `app` has no records.

`plan.sh` with an `add` op for that A record prints:

```
Plan for example.com: 1 record set(s) change, 0 destructive

  A app.example.com  [create]
    + 900  192.0.2.10
```

`apply.sh` with `--yes` prints that same plan, then the backup line, then
"Applied and verified". `propagation.sh` answers `ok` for every server.
