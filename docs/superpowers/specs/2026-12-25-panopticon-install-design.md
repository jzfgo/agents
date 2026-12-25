# `panopticon install`: Design

**Date:** 2026-12-25 · **Issue:** JAV-445 (parent JAV-440) · **Status:** design approved in conversation

## Why

`panopticon` audits a repo and stops at a report. Its value arrives only when
the checks it recommends run on every change, so that CI enforces the rules and
no agent has to remember them. `install` turns an approved report into gates.

## Goals

- One command, `/panopticon install [tool...]`, that takes the latest report to
  working, proven gates.
- Nothing in the repo changes before one explicit approval of a concrete plan.
- Every installed check is shown to pass today, to fail on a planted violation,
  and to analyse the files it should.
- Existing debt can be frozen so that it can only go down.

## Non-goals

- Greenfield setup (JAV-446) and recurring reports or scheduled audits (JAV-447).
- Installing anything the report marks "audit only", "discard" or "not measured".
- Fixing application code to make a check pass.
- Commits, pushes and PRs.

**Failure even if it works:** an audit that installs something nobody asked for,
or a gate that is green because it looks at nothing.

## Behaviour

| Invocation | Effect |
| --- | --- |
| `/panopticon` | Audit, as today |
| `/panopticon src/lib` | Audit of that path, as today |
| `/panopticon install` | Install every "Adopt" and close the gaps of every "Covered, with gaps" |
| `/panopticon install knip` | The same, for that tool only |

`install` is a mode only when the user's own message asks Panopticon to install.
A directory called `install` is audited as `./install`. "Add knip to our lint
script", with no mention of Panopticon, still does not fire the skill. "Audit and
install" delivers the report and ends by naming the install command.

1. **Read the latest report** in `.agents/panopticon/`, looking in the repo's
   other worktrees when this checkout has none. No report: stop and offer the
   audit. A named tool the report does not mark for adoption: say its verdict and
   reason, and do not install it. A check already installed: skip it and say so.
2. **Measure those tools again** on the current code, outside the repo, with the
   scope check. Typing `install` approves this and the temporary downloads it
   needs. Say what changed since the report's commit; a tool whose verdict no
   longer holds leaves the plan.
3. **Show one plan and ask for one yes:** packages and versions, files, where
   each check runs, what must be fixed first, and the debt to freeze. With nobody
   to answer, the plan is the result and nothing changes.
4. **Install**, following the repo's rules on branches and worktrees. Checks join
   the existing lint command and must be reached by CI.
5. **Prove each check** through the command CI runs.
6. **Leave the changes uncommitted** and summarise them.

## Rules

- Ratchets only where a checker creates pressure and debt already exists.
- Dependency rules come from the real import graph. A rule the code breaks today
  is not installed; it is raised as a decision. For existing cycles, freezing the
  known ones is one of the choices offered.
- A check that needs application code changed to pass stays pending, and the
  summary says so.
- Files with the user's uncommitted changes are not edited: stop and ask.

## Approaches

1. **Separate `panopticon-install` skill.** Keeps the audit read-only by
   construction; costs a second skill and shared references. Recommended first.
2. **An install mode in `panopticon`. Chosen by Javier.** One skill and one set of
   references. The explicit command keeps the audit's promise, and instructions in
   `references/install.md` keep it out of an audit's context.
3. **No new skill, a fuller recipe in the report.** Cheapest, but nothing would
   force the new measurement or the proof that a check can fail.

## How debt is frozen (tried on 2026-12-25 in throwaway projects)

| Tool | Mechanism | New debt | Debt that goes away |
| --- | --- | --- | --- |
| ESLint 9.39 (9.24 with `--suppress-rule`) | `--suppress-all`, `eslint-suppressions.json` | exit 1 | exit 2 until `--prune-suppressions` |
| ruff 0.17 | `--add-noqa` with `RUF100` on | exit 1 | exit 1 until the `noqa` is removed |
| import-linter 2.18 | `ignored_imports` (`ignore_imports` is deprecated) | fails | fails: "No matches for ignored import" |
| dependency-cruiser 17 | `depcruise-baseline`, `--ignore-known` | exit 1 | **passes**: regenerate the baseline by hand |
| knip 5 | `--max-issues N` | exit 1 over N | **passes**, and one issue can replace another |
| Suppression comments | `git grep` count compared with `-eq N` | fails, once the file is tracked | fails until N is lowered |

## Left to the builder

Wording of the instructions and the plan's layout. First real use: JAV-462.
Betaespera has no type-suppression debt, so ratchets are covered by an eval.
