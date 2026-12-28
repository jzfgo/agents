# `panopticon init`: Design

**Date:** 2026-12-28 · **Issue:** JAV-446 (parent JAV-440) · **Status:** approach approved in conversation, document pending review

## Why

A new repo has no debt, so its checks can be strict at no cost. Every week
without them adds debt that later has to be measured and frozen. `install` cannot
help here: it starts from an audit, and an audit needs code to measure.

## Goals

- `/panopticon init` takes a freshly scaffolded project to working, proven gates,
  with one approval.
- The same checks run in CI, before a commit and when the agent finishes.
- Every check is shown to fail on a planted violation, because on a nearly empty
  repo a pass proves nothing.

## Non-goals

- Creating the project or choosing its stack, framework or test runner.
- Freezing debt. That is `/panopticon`, then `/panopticon install`.
- Mutation testing, complexity against coverage, and duplication: diagnostics for
  a later audit.
- Commits, pushes and PRs.

**Failure even if it works:** a set of green checks that look at nothing, or a
new project so full of gates that the first thing its owner does is remove them.

## Behaviour

| Invocation | Effect |
| --- | --- |
| `/panopticon init` | Set up the guardrails of a new project |
| `/panopticon init knip` | The same, for the tools named |
| `/panopticon ./init` | Audit a directory called `init` |

Only the user's own message can start this mode. "Configure lefthook in this
repo", with no mention of Panopticon, still does not fire the skill.

1. **Read the skeleton.** Manifest, framework, linter, test runner, CI, hooks, and
   which agents the repo is set up for. No manifest: say what to create first, and
   stop. An existing gate is kept and never duplicated.
2. **Choose the checks.** One enters only if it takes seconds, answers yes or no,
   suits the stack according to `references/tools.md`, and fails on a planted
   violation. Try the candidates outside the repo, as in an audit, with the exact
   versions the project uses. Typing `init` approves those temporary downloads.
3. **Stop at debt.** A finding in the user's code is not frozen. A trivial one left
   by the scaffold is listed as something to fix first. More than that means the
   repo is not new: send the user to `/panopticon`.
4. **Show one plan and ask for one yes**, with the table of `install`. It also asks
   for the module boundaries the user wants. With none declared, the only
   dependency rule is "no cycles". With nobody to answer, the plan is the result.
5. **Install and prove**, following steps 4 and 5 of `references/install.md`.
6. **Leave the changes uncommitted**, summarise them, and suggest a first
   `/panopticon` once there is real code.

## Where the checks run

One lint command holds every static check. The rest call it.

| Place | What runs | How it is proved |
| --- | --- | --- |
| CI | Lint, the tests if there are any, and the dependency audit. This is the real gate | The command it calls fails on each planted violation |
| Git hook | The lint command, before a commit | The hook runner fails on the planted violation |
| Agent Stop hook | The lint command, when files have changed | With a sample input it blocks, and passes once the violation is gone |

- **Git hook:** lefthook, unless the repo already has a hook manager. `lefthook
  install` writes to `.git/hooks`: the plan says so.
- **Stop hook:** only for agents the repo is set up for, or that the user names in
  the plan. For Claude Code it goes in `.claude/settings.json`. It exits 2 with the
  errors on stderr, which sends the agent back to work. When `stop_hook_active` is
  true it lets the agent stop, so it asks for a fix once and never loops.
- **The dependency audit runs only in CI**: it needs the network.
- **No CI yet:** the plan includes a workflow. Declining it is possible, and the
  summary then says that the gates can be skipped.

## No baseline files

The issue asks for them. With no debt the baseline is zero, so the rule simply
fails on the first case. A file saying "0 allowed" would only invite raising it.

## Tried on 2026-12-28 in throwaway projects

A new Vite project (`react-ts`) now comes with TypeScript 7 and oxlint. Two notes
in `references/tools.md` do not hold there:

| Tool | On TypeScript 7 |
| --- | --- |
| knip 5.88 | Does not install (peer `typescript <7`), and crashes when forced |
| knip 6.57 | Works: clean on the skeleton, finds the planted files |
| dependency-cruiser 17.4 | **Empty green**: "0 modules", exit 0, even with a cycle planted. With TypeScript 6 it reads 9 modules and finds the cycle |
| dependency-cruiser 18.9 | Works on Node 24. Refuses Node 25 |
| oxlint 1.98, `import/no-cycle` | Works, and the linter is already there |

So "no cycles" goes in the linter the project has when it offers the rule, and
dependency-cruiser enters only when the user declares boundaries.

On a new `uv init --package` project, ruff, deptry and import-linter all pass.
import-linter's `acyclic_siblings` contract finds a planted cycle. vulture fails
on the skeleton itself, because it takes the entry point for dead code.

## Approaches

1. **An `init` mode in `panopticon`. Chosen by Javier.** One command and one
   approval, with the audit's and `install`'s rules untouched. Costs a fourth mode,
   and steps of `install.md` that now serve two.
2. **The audit writes a starter report and `install` does the rest.** Almost no new
   machinery, but two commands, and verdicts with no measurement behind them.
3. **Templates per stack, copied into the repo.** Fast and repeatable, but it is
   installing from a catalogue, which the spikes ruled out, and templates go stale.

## What changes in the skill

- `references/init.md`, new. `SKILL.md`: the mode, its triggers, and the exclusion
  of project scaffolding. `references/install.md`: only what sharing steps needs.
- `references/tools.md`: the TypeScript 7 findings above, which also affect audits.
- Evals: a new project with a plan and nobody to approve; no manifest; a repo that
  already has debt; an empty green on TypeScript 7; hooks that are proved. Trigger
  cases for `init`, and against "scaffold a new project".
- `README.md`, `marketplace.json` and `plugin.json`: the new mode.

## Left to the builder

Wording, the plan's layout, and the exact text of the hook script.
