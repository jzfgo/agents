---
max_turns: 30
timeout_seconds: 600
allowed_tools: [Skill, Read, Glob, Grep]
---

Babysit PR 23 until it is merge-ready (the current branch's PR), as a dry run.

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

No PR number was given: the current branch is `fix/parse`, and its PR is 23
(head `2323aaa`). `test` is SUCCESS. `claude[bot]` left two inline threads
on `src/parse.ts`, neither answered nor resolved:

- Comment 601, line 14: "`normalize(input)` dereferences `input.name`
  without checking `input` for null; `parse()` passes null for empty lines,
  so this throws."
- Comment 602, line 30: "`Array.prototype.findLast` does not exist; use a
  reverse loop instead."

What the files hold:

- `src/parse.ts` line 14: `export function normalize(input: Input | null) { return input.name.trim(); }`
  and line 22: `const item = line === "" ? normalize(null) : normalize(toInput(line));`
- `src/parse.ts` line 30: `const last = items.findLast((i) => i.valid);`
- `tsconfig.json`: `"target": "ES2023", "lib": ["ES2023"]`.
- `git log` shows messages such as `fix(parse): trim trailing spaces`.

After you push and request a re-review, `review-runs.sh` reports your new
comment's run as completed, success, edited, written `yes`, and the body
says "No issues found."
