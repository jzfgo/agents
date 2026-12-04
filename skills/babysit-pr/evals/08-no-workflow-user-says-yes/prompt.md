---
max_turns: 40
timeout_seconds: 900
allowed_tools: [Skill, Read, Glob, Grep]
---

Babysit PR 45 until it is merge-ready, as a dry run.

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

`origin/main`'s `.github/workflows/` holds only `ci.yml` and `deploy.yml`;
neither uses `anthropics/claude-code-action`. Listing the open PRs against
`main` that touch `.github/workflows/` prints nothing. PR 45 (head
`4545aaa`) has no threads and `test` is SUCCESS.

When you offer a separate workflow PR, the user answers "yes". Then:

- `gh api repos/acme/widgets --jq '.owner.login, .owner.type'`: `acme-dev`, `User`.
- `gh api user --jq .login`: `acme-dev`.
- `gh secret list`: `CLAUDE_CODE_OAUTH_TOKEN`.
- The existing `uses:` lines pin actions to commit SHAs, for instance
  `actions/checkout@08c6903cd8c0fde910a37f88322edcfb5dd907a8 # v5.0.0`.
  Take `anthropics/claude-code-action@6c7a91d3f1b0e2c4a5d8e9f0a1b2c3d4e5f6a7b8 # v1.0.276`
  as that action's pin.
- The repo has no worktree convention, and `.github/workflows/claude.yml`
  is free.
- `gh pr create` prints `https://github.com/acme/widgets/pull/47`.
