# Reporting what changed since the audit

Find the baseline → choose what to measure → agree on the cost → measure both
commits → compare → write and answer. The result is a list of findings that are
new since the audit, in the diagnostics that no gate watches.

## Rules

- **The baseline is the latest audit**, never an earlier drift report: compared
  with the last look, debt that grows slowly never shows.
- **Measure both commits now**, with the same tool version and config. The
  audit's own numbers are not a baseline: it lists only the findings worth
  reading, and another version of the tool finds other things.
- **Asking for the report approves cheap tools and their temporary downloads.**
  Anything that runs the tests needs its own yes (step 3).
- **Install nothing, fix nothing, and do not repeat the triage.** The one file you
  write in the repo is the drift report. No commits, tickets or PRs.
- Report lists, not percentages.

## 1. Find the baseline

Take the latest audit as step 1 of `references/install.md` says, including the
other worktrees. Files that end in `-drift.md` are not audits. Then check its
commit with `git cat-file -t <sha>`. If it is missing, recover it in a clone of the
remote under `$TMP`, not in the user's checkout: a full clone (a checkout from a
cloud job is often shallow), and then `git fetch origin <sha>`, which needs the
full SHA. Older audits give a short one, so there the full clone decides.

- **No audit anywhere**: say so, offer to run `/panopticon`, and stop.
- **The commit cannot be recovered**: say that there is nothing to compare with,
  offer a new audit, and stop. Do not take a commit from around that date instead,
  and do not compare with the audit's totals: neither is what the audit measured.
- **The commit is `HEAD`**: nothing can have changed. Say so and stop.

## 2. Choose what to measure

| Verdict in the audit | Do |
| --- | --- |
| **Audit only** | Measure it on both commits, with the audit's scope. Diff coverage: only on the new one (step 4) |
| **Adopt**, or **Covered, with gaps** | If it is installed, treat it as a gate. If not, say so in one line, with `/panopticon install` |
| **Already covered** | Treat it as a gate |
| **Discard**, **Not measured** | Leave it out |

- For a gate, read, do not run: confirm that CI still calls it and that its config
  was not loosened since the audit (`git diff <old> <new>` on the config files). If
  debt was frozen, say whether the limit was tightened. In the tools that still pass
  when debt goes away (see "Freezing debt" in `references/install.md`), say how to
  check whether it can be tightened.
- The limit of `type-coverage` runs the other way: debt paid **raises** `atLeast`. A
  lower one, or `"strict": true` removed, is a loosened gate, never progress. Below
  100, say that some new `any` may have passed without failing it.
- A diff coverage gate is loosened by a lower `--fail-under`, a new
  `--minimum-change`, `--exclude` or `--include`, on the command line or in its
  config file; by a CI step whose `if:` no longer matches PRs, or that gained
  `continue-on-error`; and by a coverage config that measures less: `--cov`,
  `source`, `include`, `omit`, `exclude_lines`, `exclude_also` or a removed
  `include_namespace_packages` in coverage.py; a narrower or removed
  `coverage.include`, or a wider `coverage.exclude`, in Vitest. Look hardest for
  the last kind: the gate still passes, because it skips what is missing from the
  report without a word.
- If the user named tools, take only those. For one that is not **Audit only**,
  give its verdict and what this mode does with it.
- For mutation testing, **skip a module that cannot have changed**: `git diff
  --quiet <old> <new> --` is clean for the module, everything it imports from the
  repo, directly or not, every test file that reaches it (not only its own: a
  weaker integration test lets mutants survive too), what those tests import, the
  test config with the files it loads, and the lockfile. Look for imports and tests
  in both commits: a deleted test is not in the current one. Say which ones you
  skipped. In doubt, measure it.
- A module or folder that no longer exists was removed, not improved. Say so.

## 3. Agree on the cost

Run the cheap tools without asking. For the ones that run the tests, say how many
runs each needs (two per module or suite, one per commit; diff coverage needs only
one) and how long that takes, from the times in the audit, and ask once. Check first
what the tests touch, as in step 2 of `SKILL.md`: they now run on an old commit too.

If the user's request already approved running the tests, go on. With nobody to
answer, compare the cheap tools and list the rest as **not compared**, with their
cost and the approval they wait for.

## 4. Measure both commits

- Make one clone per commit in `$TMP`, from a repo that has both commits, and check
  out each one there. Never
  switch the user's checkout to another commit.
- If a tool needs the project's dependencies, install each clone's from its own
  lockfile.
- Use one copy of each tool, at the version the audit names, for both clones. Take
  its config and scope from the audit too, and for mutation testing the same test
  files: with fewer, more mutants survive. If the audit leaves out a part of the
  config, write it once, use it on both sides, and include it in the drift report.
- Compare the old commit's result with the figures in the audit. They should agree;
  if they do not, find out what differs (usually the scope or the tests) or say so.
- **Diff coverage needs one run, on the new commit**, since it compares by itself.
  Write the coverage report there, check its scope, and run `diff-cover` with
  `--compare-branch=<audited commit> --diff-range-notation=..`. With the default
  `...`, an audited commit that was squashed later also lists lines from before the
  audit. The lines it prints as missing are the result: skip `drift.py`, and read a
  sample of them as step 5 says. In the summary, count them all as **New** and put
  `–` in the other columns. Old lines edited since the audit are among them, and
  `diff-cover` cannot tell them apart: say so, and do not split them out.
- Run as step 3 of `SKILL.md` says, from the same folder in each clone, so that
  paths match. **Each side needs its own scope check.** If one side does not pass,
  the tool is **not compared**.

## 5. Compare

    git -c core.quotePath=false diff -M --diff-filter=R --name-status --relative <old> <new> > "$TMP/renames"
    "$SKILL/scripts/drift.py" <kind> <old output> <new output> --renames "$TMP/renames"

Run the `git diff` in the folder where the tool ran, in a clone with both commits:
from another one the paths do not match, and every renamed file looks new.
`references/tools.md` says which output each tool gives, under "Input for
`drift.py`". Exit status 2 means that one side cannot be read: fix the measurement.
It never means "nothing new".

Then read in the code every finding marked `NEW` or `WORSE`, up to 15, otherwise 15
spread across files, and say how many you read:

- `CHANGED` is an old finding whose code was edited. Count it apart: it
  is not new debt. The script finds most of them; a `NEW` and a `GONE` that you see
  are the same code belong there too. It can also be wrong: new code that looks like
  an old finding that went away, in the same file or pair of files, is paired with
  it. Read up to 15 of these too, and move to new the ones that are.
- A function or block moved to another file shows as `NEW` there and `GONE` here.
  Look for its counterpart before calling either one real.
- Sort the rest into real, false and deliberate, as the audit does.
- Repeat by hand the new survivors you will call gaps, in the clone of the new
  commit (step 3.5 of `SKILL.md`).

## 6. Write and answer

Write `.agents/panopticon/<YYYY-MM-DD>-drift.md`, in the language the user is
speaking, and leave it uncommitted. If one from today exists, number the new one:
`-drift-2.md`, then `-drift-3.md`. The rules of step 5 of `SKILL.md` on repos that
forbid writing in this checkout hold here too. Use this structure:

```markdown
# Panopticon drift: <repo>

Audit <file>, commit <old> → <new> · <date>

## Summary
| Tool | New | Worse | Changed | Gone | Same |

## <tool>
- Command, version, and the scope check of each side
- New: path:line, what it is, and real / false / deliberate
- Worse: path:line, and its complexity or coverage before and after
- Gone: fixed, moved, or removed with its code

## Gates
Any that CI no longer runs or that was loosened, and frozen limits that can be tightened

## Not compared
What, why, and what it would take. Modules skipped because nothing changed
```

Answer in the chat with the summary, the new findings most worth acting on, and
the report's path. "Nothing new" is a complete answer when both scope checks
passed. If most of the code the audit measured is gone or rewritten, suggest a new
audit, which then becomes the baseline.
