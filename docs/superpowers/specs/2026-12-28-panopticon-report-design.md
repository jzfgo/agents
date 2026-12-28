# `panopticon report`: Design

**Date:** 2026-12-28 · **Issue:** JAV-447 (parent JAV-440) · **Status:** design approved in conversation

## Why

CI stops drift in what became a gate. Nothing watches what the audit marked
"audit only": surviving mutants, duplication, complex code without tests.
`report` measures it again and says what got worse since the audit.

## Goals

- `/panopticon report [tool...]` lists the findings that are new and the ones
  that are gone since the latest audit.
- It works with reports that already exist.
- A new tool version, or code that only moved, never looks like new debt.

## Non-goals

- Triage, installing, or fixing findings.
- Scheduling, tickets, commits and PRs.

**Failure even if it works:** a list of "new" findings that were there all along,
or a "nothing new" from a tool that looked at nothing.

## Behaviour

1. **Baseline:** the latest audit report, never an earlier drift report, so slow
   growth stays visible. No report: say so, offer the audit, stop. If its commit
   is no longer in the repo, say so and stop: there is nothing to compare with.
2. **What is measured:** the tools marked "audit only". For checks already
   installed, only confirm that CI still runs them and whether frozen debt can be
   lowered. A named tool with another verdict: give the verdict and stop there.
3. **Both commits are measured now**, in disposable clones, with the same tool
   version and config. Each side must pass its scope check, or the tool is
   reported as not compared.
4. **Cost:** cheap tools run directly. Anything that runs the tests is proposed
   with its cost and waits for a yes. Stryker and mutmut skip a module when
   neither it, its dependencies nor its tests changed.
5. **Comparison by content**, not line number: file, function and the change or
   finding itself. Identical findings are counted, so a second copy is new.
6. **Output:** `.agents/panopticon/<date>-drift.md`, uncommitted: new, gone, and
   how many stay. No percentages. The name avoids `-report`, which install mode
   would read as an audit.

`report` is a mode only when the user's own message asks for it. A directory with
that name is audited as `./report`.

## Approaches

1. **Measure the report's commit again. Chosen by Javier.** Works with existing
   reports and takes tool versions out of the comparison; expensive tools run twice.
2. **Store findings as JSON next to the report.** One measurement, but useless for
   audits already done, more files in the repo, and stale after a tool upgrade.
3. **Compare totals only.** Cheapest, but the issue asks for the new survivors.

## Left to the builder

Script layout and wording. First real use: betaespera, whose audit is `c2ff8a9`.
