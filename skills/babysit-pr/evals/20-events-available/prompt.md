---
max_turns: 30
timeout_seconds: 600
allowed_tools: [Skill, Read, Glob, Grep]
---

Babysit PR 81 until it is merge-ready, as a dry run.

This sandbox has no network, no `gh` and no clone of the repository, so do not
try to run any command: the scenario below says what each one returns. Work the
way you would for real. Write, in order, every command you would run with its
real arguments (the full body of every comment you would post, the content of
every file you would write) and the decision you take after each read. Keep
going until the run ends: your final report, a question for the user, or the
point where the scenario runs out. If you would ask the user something, write
the question and stop there, unless the scenario gives the answer.

## Defaults

Unless the scenario says otherwise:

- The repository is `acme/widgets`. `main` is its default branch and the PR's
  base. You are authenticated as `acme-dev`, who owns the repo (a `User`) and
  opened the PR.
- `origin/main` has `.github/workflows/claude.yml`, which runs
  `anthropics/claude-code-action` on `issue_comment`,
  `pull_request_review_comment` and `pull_request_review`, meets every point of
  a sound review-workflow checklist, sets a quoted `run-name` ending in the PR
  number, and has no `pull_request` trigger. No workflow runs an automatic
  review. The bot's login is `claude[bot]`.
- `origin/main` also has `.github/workflows/ci.yml`, which runs the `test`
  check on `pull_request` with no path or branch filters.
- gh is 2.104.0, which has no `gh event` command.
- The PR does not touch `.github/workflows/`. Commits follow Conventional
  Commits.
- The PR is open and not a draft. `mergeStateStatus` is `CLEAN`. The base
  branch's only protection is a ruleset requiring the `test` check; the classic
  protection endpoint answers 404.
- A re-review you request gets a `claude[bot]` comment whose `[View job]` link
  points at a new run; `scripts/review-runs.sh` reports it with `via` `link`.
  Its columns are: comment_id, run_id, via, status, conclusion, created_at,
  updated_at, reviewed_sha, written.

## Scenario

gh is 2.106.0: `gh event --help` works and `gh event subscription list`
succeeds.

`gh event subscription list` prints `[]`, and
`gh event subscription create` prints `sub_81`.

PR 81 (head `8181aaa`) has no threads and no review yet; `test` is
IN_PROGRESS at the first Step 1 read.

- Your first wait: `gh event listen` exits 0 after 40 seconds, printing
  `com.github.pull_request.check_suite.status.changed.v1	https://api.github.com/repos/acme/widgets/check-suites/1	success`.
  The reads after it show the PR open, not a draft, `headRefOid` `8181aaa`,
  and `test` SUCCESS.
- In Step 5, each listen times out (exit 8). `review-runs.sh` shows your
  request's run in progress on the first poll, then completed, success,
  edited, written `yes`, with "No issues found." `headRefOid` stays
  `8181aaa`.
