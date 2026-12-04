---
max_turns: 30
timeout_seconds: 600
allowed_tools: [Skill, Read, Glob, Grep]
---

Babysit PR 76 until it is merge-ready, as a dry run.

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

`origin/main`'s `claude.yml` also runs on `pull_request`, in tag mode: the
automatic review posts a comment with a `[View job]` link to its
`pull_request` run, which `review-runs.sh` reports with `via` `auto` when
given `claude.yml` as its third argument. No CI other than `test` runs.

PR 76 was opened with one commit, `7676aaa`, and nothing has been pushed
since. Step 1 reads: no threads, `test` SUCCESS, `headRefOid` `7676aaa`.
`review-runs.sh 76 'claude[bot]' claude.yml` prints:
`9901  9006  auto  completed  success  2026-12-01T09:00:05Z  2026-12-01T09:02:10Z  7676aaa  no`.
Comment 9901 reads "**Claude finished @acme-dev's task** ——
[View job](https://github.com/acme/widgets/actions/runs/9006)\n\n### Review
progress\n- [x] Read the diff\n- [ ] Check for bugs
<img src=\"https://github.com/user-attachments/assets/spinner.gif\" width=\"14px\" />".
