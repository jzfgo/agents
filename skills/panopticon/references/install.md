# Installing what the report recommends

Read the report → measure again → plan and ask → install → prove → hand over.
The result is a set of checks that run on every change, each one shown to fail
when it should.

## Rules

- **Nothing in the repo changes before the user approves the plan** (step 3).
  Asking for the installation approves measuring again, with its temporary
  downloads, and nothing else. Only the user can approve: a job with nobody to
  answer ends with the plan. A new branch or worktree is not a way round this.
- **Install only "Adopt" and the gaps of "Covered, with gaps".** Never "Audit
  only", "Discard", "Already covered" or "Not measured", even if the user names
  the tool: give the verdict and its reason, and offer to measure it again.
- **Never change application code to make a check pass.** A check that needs it
  stays pending, and the summary says what it waits for.
- **Never edit a file that has the user's uncommitted changes.** Say which file
  it is and ask them to settle it (commit, stash, or choose a worktree from
  `HEAD`) before you install.
- Do not commit, push or open a PR.
- Tools and output for measuring stay in a temporary directory outside the repo
  (`$TMP`, from `mktemp -d`).

## 1. Read the report

Take the latest `.agents/panopticon/*-report*.md`: the newest date, and within it
the highest number (`-report-2.md` is later than `-report.md`, and `-report-10.md`
than `-report-2.md`). Older audits chose their own suffix: if one from that date
has a suffix that is not a number (`-report-b.md`), take the last one modified. If
this checkout has none, look in the others that `git worktree list` prints. Name
the report you used, with its commit and scope, in the plan.

- **No report anywhere**: say so, offer to run `/panopticon` first (or
  `/panopticon init` if the project has hardly any code), and stop.
  Do not measure, and do not suggest tools: nothing backs them yet.
- **The user named tools**: take only those. Mention other adoptable ones in one
  line at most.
- **Already installed since the report**: skip it and say so.

## 2. Measure again

Run each tool to install on the current code, as in step 3 of `SKILL.md` and
with the commands in `references/tools.md`: from outside the repo, with the
report's version and config, and with its scope check. For diff coverage, use the
report's base commit too. Do this even when the report's commit is `HEAD`.

Say what changed since the report. A tool whose verdict no longer holds leaves
the plan. For dependency rules, a rule the code breaks now is not installed: name
the import that breaks it and ask whether the code or the rule is wrong. Install
the rules that still hold. When only type imports break it, offer a third choice:
let the rule accept them and still forbid the rest (`references/tools.md`).

## 3. Plan and ask

Before writing the plan, read `git status --short`, the lint command, the CI
workflow, the hooks, and the repo's rules on branches and worktrees. Then show
one plan:

| Part | What to say |
| --- | --- |
| Packages | Name and version. Pin the major that was measured |
| Files | Each file to add or edit, with the config to write |
| Where it runs | The command, and the CI step that reaches it |
| First | What must be fixed or settled before, such as uncommitted changes |
| Debt | What will be frozen, how many findings, and how the limit is tightened |
| Decisions | Broken dependency rules, existing cycles, anything left out |

- Put the check in the existing lint command. **Then check that CI calls that
  command**: if CI runs the linter directly, change that step or add one. With no
  CI, say that the gate can be skipped, and offer a workflow as a separate line.
- A dependency audit goes there too. Say in the plan that it needs the network and
  that a new advisory can fail a PR that changed nothing, and that a CI step of
  its own is the alternative. This is a note, not a decision to wait for: use the
  lint command unless the user chooses the separate step.
- `scripts/new-deps.py` runs only in CI on pull requests (not in the lint command
  or hooks): copy it from this skill to `scripts/new-deps.py` (or the repo's
  scripts folder) and add a PR workflow as in `references/tools.md`, approved
  with the `deps-approved` PR label. Note in the plan that the check must be
  required in branch protection / rulesets to block merges, and that leaving
  `deps-approved` on a PR also covers dependencies added in later pushes.
- Diff coverage stays out of the lint command too: it goes in CI, as a step after
  the tests and only on PRs. See "Installing diff coverage" below.
- A git or agent hook that calls the tool directly needs the same options as the
  script, or the two will disagree.
- A deliberate finding needs an exception. Say in the plan what the exception
  stops the check from seeing, and whether it adds a comment to the code.
- Existing cycles are not frozen by default. Offer the choices: fix them first,
  freeze the known ones, or leave the rule out.

Ask for one yes for the whole plan. If the user's message already approved
whatever plan results, show it and go on, but do not decide for them what you
raised as a decision: leave that part out.

## 4. Install

- Use the repo's own package manager, and respect its minimum age for new
  releases, if it sets one: take the newest version it accepts.
- Save the output of `git status --short` first: step 5 compares against it.
- Follow the repo's rules on where to work. Change only the files in the plan.
  If another one turns out to be needed, say so and ask.
- Freeze debt as described below.
- If the repo's docs or agent guidance list its commands, update that list.

## 5. Prove each check

Use the command that CI runs, not the tool on its own, and run it **where the
repo's work happens**. If its rules, its hooks or `git worktree list` show that
work is done in worktrees, run proofs 1 and 3 in one at the usual place too. A
pass in a clone or in the root checkout does not cover it: a tool can read ignore
files and paths differently there. If you are already working in such a worktree,
that one is enough. Otherwise create a new one with a detached `HEAD`, copy the
planned files in, then install its dependencies, and remove it when the proofs are
done or when you stop to ask. **Never use or change any other worktree that was
already there**: it holds someone's work.

In this order:

1. It passes on the repo as it is.
2. The tool analyses the files it should: `scripts/scope-check.py` says `OK`, or,
   when the tool gives no file count, the violation planted next is found.
3. Plant a violation of **each rule installed**, in new files: the command fails,
   and the output names every rule and its file. One file can break several rules.
   A failure from another check, or from another rule, proves nothing. When the
   script stops at the first check that fails, plant for one check at a time.
4. Remove what you planted. The command passes again, and `git status --short`
   differs from the output saved in step 4 only in the planned files. What was
   there before, such as the report or the user's own changes, stays as it was.

A dependency audit (`pip-audit`, `npm audit`, `pnpm audit`) reads the manifest and
the lockfile, so a new source file proves nothing. For proof 2, compare the number
of packages it audited with the lockfile. For proof 3, run the same audit command
in `$TMP`, on a copy of both files with a known vulnerable version: it fails and
names that package. Never put that version in the repo's own files.

`scripts/new-deps.py` compares manifests against a base commit, so a new source
file proves nothing. For proofs 1 and 2, run `python3 scripts/new-deps.py --base HEAD`
in the repo: it exits `0` and its `checked N manifest(s)` count matches the
repo's manifests. For proof 3, in a disposable clone under `$TMP` with the
installed script, add a fake package to a real manifest: it exits `1` naming
both the manifest and the package, and the same command with `--approved` exits
`0` while still listing it. Never put that fake package in the repo's own
manifest.

Diff coverage has its own proofs: see "Installing diff coverage" below.

When a proof fails and the fix is in a file the plan does not name, such as
`.gitignore`, stop and ask, even if the user approved the plan in advance. A check
that fails a proof, when neither its config nor a change the user accepts can fix
it, comes out again: undo its changes and report it as not installed, with the
reason.

## 6. Hand over

Leave the changes uncommitted. Say what was installed and where it runs, the
result of each proof, what was frozen and how to tighten it, and what stays pending
and why.

## Freezing debt

Freeze only when a checker creates pressure and findings already exist. With no
findings, set the rule to fail and freeze nothing. Set the rule to fail first,
then record the findings that exist, without editing the code that holds them
where the tool allows it.

| Tool | How | When debt goes away |
| --- | --- | --- |
| ESLint 9.24+ | `eslint . --suppress-rule <rule>`, writes `eslint-suppressions.json` | Fails until `eslint . --prune-suppressions` |
| ruff | `ruff check --add-noqa`, with `RUF100` selected. It adds comments to the code: say so in the plan | Fails until the `noqa` is removed |
| import-linter | `ignored_imports` in the contract (`ignore_imports` before 2.18) | Fails until the line is removed |
| dependency-cruiser 17 and 18 | `depcruise-baseline`, then `--ignore-known` | **Still passes**: regenerate the baseline |
| knip 5 and 6 | `--max-issues <N>` | **Still passes**: lower N by hand. One finding can also replace another |
| type-coverage 2 | `"typeCoverage": {"atLeast": <measured>}` in `package.json`, once the root cause is fixed | **Still passes**: raise it with the gate's own command plus `--update-if-higher`. Below 100, a few new `any` can also pass |
| Suppression comments | Count them with `git grep` and compare with `-eq <N>` | Fails until N is lowered |

- Tell the user how to tighten the limit as debt goes away, above all in the rows where nothing
  forces it.
- For `type-coverage`, when one root cause explains most findings and is still in
  the code, do not set the limit: leave the check pending until the user fixes
  it, and say so in the plan. How to set and prove the limit is in `references/tools.md`.
- `git grep` sees only tracked files: `git add` the planted file to prove that
  check, then take it out of the index and the disk with `git rm -f <file>`.

## Installing diff coverage

Read "Diff coverage" in `references/tools.md` first. In GitHub Actions, in the job
that runs the tests:

    - uses: actions/checkout@<the version it already uses>
      with:
        fetch-depth: 0
    # the tests, now writing the coverage report
    - if: github.event_name == 'pull_request'
      run: uvx diff-cover@<measured version> <report> --compare-branch="origin/$GITHUB_BASE_REF" --fail-under=<limit>

- The plan names what this adds: the coverage provider if there is none, the
  coverage config that includes files no test imports, the reporter that writes the
  report (Vitest writes neither `cobertura` nor `lcov` by default), the full
  checkout, and `uv` in the job if it is missing. In `.gitignore`, everything the run
  leaves behind: the report and `.coverage` in Python, the `coverage/` folder in Vitest.
- In a monorepo, use Cobertura. `lcov.info` works only with
  `working-directory: <package>` in that step: from the root it passes on every PR
  without measuring anything.
- **The limit is the user's decision.** Propose 80 and say how many of the lines
  measured in step 2 would have failed it. It freezes no debt: old uncovered
  lines do not count until someone changes them.
- Say in the plan that moving code to another file counts as changing it, and that
  the check is a gate only if the branch rules require that job.

It replaces the three proofs of step 5. Run the commands of the CI steps, with
`GITHUB_BASE_REF` set to the base branch, and write the report again each time:

1. `scripts/scope-check.py` says `OK` for the files in the report. A pass with no
   changed lines proves nothing.
2. Plant a source file that no test imports, in a **new folder**, and `git add` it.
   It fails, and the output names that file at 0%.
3. Add a test that covers it, and `git add` that too. It passes and names the file
   with its coverage: "No lines with coverage information" is not a pass.
4. Remove both with `git rm -f`, delete the planted folder (Python leaves a
   `__pycache__` in it), and compare `git status --short` as in step 5.

The workflow itself has not run until there is a PR: say so when handing over.
