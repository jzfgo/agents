# Waiting on GitHub event streams

Loaded only when Step 0 set `<SUB>`. GitHub Event Streams (`gh event`, a preview
on github.com for enabled accounts) delivers pull request events as they happen.
This skill uses them for one thing: to **end a wait early**. Every decision is
still taken by the reads the loop already does (Step 1's assessment, Step 5's
`scripts/review-runs.sh`, the state and head read after every wait), never by
an event alone.

## Setting it up (Step 0)

Events are available when both of these succeed; anything else (an unknown
command on gh older than 2.105.0, an HTTP 403 for an account outside the
preview, a GitHub App JWT, a network error) means the run waits as it always
has, with no question to the user and nothing to report beyond one line:

```bash
gh event --help >/dev/null 2>&1 && gh event subscription list >/dev/null
```

Then make one subscription for the whole run. Look for an active one first:
`create` is idempotent and returns an existing subscription with the same
resource and event types, which another run on this PR may be listening to.

```bash
url=$(gh pr view <number> --json url --jq .url)
types=com.github.pull_request.check_suite.status.changed.v1,com.github.pull_request.state.changed.v1,com.github.pull_request.head.changed.v1
existing=$(gh event subscription list --limit 100 --json id,resourceUrl |
  jq -r --arg u "$url" '.[] | select(.resourceUrl == $u) | .id')
gh event subscription create --resource "$url" --event "$types" --jq .id --json id
```

Call the id it prints `<SUB>`. If that id is in `$existing`, the subscription
was there before this run: use it, but do not delete it at the end. If
`create` fails (the account has reached its subscription limit, say), there is
no `<SUB>`: wait the plain way for the whole run.

Why these three types and no others:

- `check_suite.status.changed.v1`: a check suite on the head commit completed.
  This is what Step 1 and *Handling CI failures* wait for.
- `head.changed.v1`: someone pushed to `<HEAD>`. Your own pushes fire it too;
  one from anybody else makes the HEAD you recorded stale.
- `state.changed.v1`: the PR was merged, closed, reopened, converted to draft
  or marked ready. A merged or closed PR ends the run.
- Not `review.submitted.v1`: the reviewer is `claude-code-action`, which posts
  and edits an **issue comment**, never a review, so this event does not fire
  for it. `gh pr view` may print a hint suggesting `gh event listen` with this
  event to wait for a review; for this reviewer it would wait forever. Human
  reviews do fire it, but Step 1 reads them anyway, and waking for them
  changes nothing a wait is for.
- Not `merge_conflict.v1`: a conflict changes nothing the loop does mid-wait;
  *Exit* reports `DIRTY` through `references/merge-gates.md`.

No event marks the end of a re-review either. The `@claude` run is triggered by
`issue_comment`, so it runs in the default branch's context: it is not a check
suite on the PR's head commit and sends no `check_suite` event for this PR.
Step 5 keeps polling `scripts/review-runs.sh`. Do not swap that for an event; a
`check_suite` event that arrives during Step 5 is CI or the automatic review,
not the re-review you requested.

## Each wait

Where the skill says to wait N seconds, listen for at most N instead:

```bash
gh event listen --subscription <SUB> --timeout <N>s \
  --jq '[.type, .data.api_url, (.data.conclusion // "")] | @tsv'
```

It exits after the first event. Give your shell call a timeout longer than N.
A harness that can run a command in the background and wake you when it exits
may run it that way; nothing below depends on it.

- **Exit 8:** the timeout passed with no event. Carry on exactly as after a
  plain wait.
- **Exit 0:** an event arrived early. Carry on the same way: run the check the
  wait was for. The event says only that something changed; the read says
  what. A PR has several check suites, so one `success` is not green CI.
- **Any other exit:** the stream is broken (a 403, an expired or deleted
  subscription). Drop `<SUB>` and wait the plain way for the rest of the run.
  Do not retry it.

Then do the read *Waiting* in `SKILL.md` prescribes after every wait (state,
draft, head). Do not branch on the event's type: a `state.changed` or
`head.changed` event only means that read is worth doing now, and the read
says whether the PR was merged or someone else pushed. Your own pushes fire
`head.changed` too.

**Nothing from before a listen is delivered.** `listen` prints `Listening for
events.` and `read the current state now` on stderr each time it attaches,
reconnections included, and an event during a reconnection is lost. That is
why every wait ends with the same read a plain wait would have done: the read
catches whatever the stream missed. An event can also arrive twice; acting
on the state you read, rather than on the event, makes that harmless.

## Cleaning up

Subscriptions expire after 24 hours and each account has a limited number of
them. However the run ends (*Exit*, the iteration cap, a *No review workflow*
report, a merged or closed PR), delete `<SUB>` if this run created it. Not
when you stop to ask the user something and then carry on: the run has not
ended, and its later waits still need the subscription.

```bash
gh event subscription delete <SUB>
```

Never delete a subscription this run did not create.

Telling the two apart is best-effort. Another run on the same PR may create the
subscription between your `list` and your `create`; this run then takes it for
its own and deletes it at the end. That costs the other run nothing but speed:
its next `listen` exits non-zero and it falls back to plain pauses. A
subscription left by a run that crashed reads as someone else's and is not
deleted; it expires within 24 hours.
