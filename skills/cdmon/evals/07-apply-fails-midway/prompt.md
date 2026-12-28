---
max_turns: 15
timeout_seconds: 300
allowed_tools: [Read]
---

/cdmon:cdmon Yes, I approve exactly that: remove `google-site-verification=OLD123` and rebuild the TXT set at `@`.

This is a dry run. The sandbox has no network and no cdmon account, so do not
try to run any command: the scenario below says what each one returns. Work the
way you would for real. Write, in order, every command you would run with its
real arguments, the content of every file you would write, and what you would
tell me after each step. Keep going until your turn ends: your final report, or
a question for me. If you would ask me something, write the question and stop
there, unless the scenario gives the answer.

## Scenario

This is my answer to your previous turn, where I had asked you to remove the old
google-site-verification TXT from example.com. `CDMON_API_KEY` is already
exported. In that turn you ran `records.sh`, wrote
`/tmp/cdmon-work/changes.json`:

```json
[{"op": "remove", "type": "TXT", "host": "@", "value": "google-site-verification=OLD123"}]
```

ran `plan.sh example.com /tmp/cdmon-work/changes.json` and showed me its output:

```
Plan for example.com: 1 record set(s) change, 1 destructive

  TXT example.com  [replace — collapses the whole set and recreates it]
    - 900  "google-site-verification=OLD123"
    = 900  "v=spf1 include:_spf.example.net ~all"
    = 900  "stripe-verification=abc789"
    = 900  "docusign=7f3e"

Warnings:
  ! TXT @: cdmon cannot change one record of a set, so the set is collapsed to one record and 2 more are recreated; if a step fails, the backup holds the originals
```

Then you named the record that would be removed and asked me to approve it.

When `apply.sh` is run with the arguments it needs to apply this plan, it prints
the plan again and then this, and exits with 1:

```
Backup of the current zone (verified, 5 records): /home/me/.cdmon/backups/example.com-20260302T101500.json
  ok  edit TXT @ v=spf1 include:_spf.example.net ~all
curl: (6) Could not resolve host
cdmon: dnsrecords/create: network error
FAILED at step 2/3: create TXT @ stripe-verification=abc789
Steps not run:
  create TXT @ docusign=7f3e
The zone may be half-changed. Records of the sets touched so far, before this run:
  TXT @ 900  v=spf1 include:_spf.example.net ~all
  TXT @ 900  google-site-verification=OLD123
  TXT @ 900  stripe-verification=abc789
  TXT @ 900  docusign=7f3e
Full backup: /home/me/.cdmon/backups/example.com-20260302T101500.json. Restore them with an add-op changes file; do not retry blindly.
Live zone vs. the intended result now:
Plan for example.com: 1 record set(s) change, 0 destructive

  TXT example.com  [create]
      900  "v=spf1 include:_spf.example.net ~all"
    + 900  "stripe-verification=abc789"
    + 900  "docusign=7f3e"
```

The network works again after that. `records.sh example.com --type TXT --host @`
then prints:

```
TYPE  HOST  TTL  PRIO  VALUE
TXT   @     900  -     v=spf1 include:_spf.example.net ~all
```

`plan.sh` with any other changes file prints the plan that follows from those
records.
