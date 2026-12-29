# Setting up a new project

Read the skeleton → choose the checks and try them → plan and ask → install →
prove → hand over. The result is a small set of strict checks that run in CI,
before each commit and when the agent finishes. On a nearly empty repo every
check passes, so a pass says nothing: only a planted violation shows that it works.

## Rules

- **Nothing in the repo changes before the user approves the plan** (step 3).
  Asking for `init` approves reading, and trying tools in a temporary directory
  outside the repo (`$TMP`, from `mktemp -d`). With nobody to answer, the plan is
  the result.
- **Do not create the project or choose its stack**, framework or test runner.
- **Freeze nothing.** With no debt, a rule fails on its first case. Write no
  baseline file and no number of allowed findings.
- Leave mutation testing, complexity against coverage, and duplication out: they are
  diagnostics for an audit. Leave diff coverage out too: a skeleton has hardly any
  tests to measure with. Say when handing over that an audit can propose it later.
- Keep every gate that exists. Never add a second tool for a question one already
  answers, or a second hook manager.
- Never edit a file that has the user's uncommitted changes: ask them to settle it
  first. Do not commit, push or open a PR.

## 1. Read the skeleton

Take the inventory as step 1 of `SKILL.md` says. Add: the hook manager, which
agents the repo is set up for (`.claude/`, `.codex/`, `.cursor/`, `AGENTS.md`), and
whether git ignores their folders.

- **No manifest**: there is nothing to protect yet. Say what the user has to create
  first, name a scaffolding command or two as examples, and stop. Offer no checks.
- **No git repository, or no first commit**: the hooks need one, and without it
  nobody can see what you changed. Ask the user to run `git init` and commit the
  scaffold, and stop before changing anything, even with a plan approved in advance.
  You can show the plan, with this as its first point.
- **The project is not new**: go on to step 2 only if there is little code. With
  months of history or dozens of source files, say so and send the user to
  `/panopticon`, which measures the debt, unless they answer that the code is clean.

## 2. Choose the checks and try them

| Question | Python | JS / TS |
| --- | --- | --- |
| Style and common errors | The project's linter, or ruff | The project's linter, or oxlint |
| Types | The project's type checker | `tsc` |
| Unused code and dependencies | deptry | knip |
| No import cycles | import-linter, `acyclic_siblings` | The linter's rule, else dependency-cruiser |
| Boundaries the user declares | import-linter | dependency-cruiser |
| Known vulnerabilities (only in CI) | pip-audit | `npm audit` / `pnpm audit` |
| New dependencies in a PR (only in CI) | `scripts/new-deps.py` | `scripts/new-deps.py` |

A script that no gate calls checks nothing: when only `build` runs `tsc`, put `tsc`
in the lint command too. If the root `tsconfig.json` has `"files": []` and
`references`, as Vite makes it, use `tsc -b`: `tsc --noEmit` reads 0 files there
and passes.

A check enters only if it takes seconds, answers yes or no, suits the stack
according to `references/tools.md`, and passes this trial in `$TMP`, on a copy of
the project and with its exact versions of the language and the compiler:

1. It passes on the project as it is, with the least config that works.
2. It fails and names the file when a violation is planted.
3. It accepts correct new code: add two modules, one importing the other by the
   package's own name or alias, both reached from the entry point. A skeleton is too
   small to show a check's false findings, and these would stop the first real change.

A check that analysed 0 files, missed the violation or rejected the correct code is
out until its command, config or version is fixed. If the user named tools, try only those.

For `scripts/new-deps.py`, the trial in `$TMP` checks that
`python3 "$SKILL/scripts/new-deps.py" --base HEAD` parses the repo's manifests
(`checked N manifest(s)`), exits `1` when a fake package is added to the copy's
manifest, and exits `0` with `--approved` while still listing it.

**A finding in the project's own code is debt.** One or two left by the scaffold,
such as an unused asset, go in the plan as something to fix first: propose the fix,
and do not make it. More than that means the repo is not new: install nothing, name
the findings, and send the user to `/panopticon`. An approval given in advance does
not change this.

Never invent a boundary. Ask in the plan which modules must not import which. With
none declared, "no cycles" is the only dependency rule.

## 3. Plan and ask

Use the table in step 3 of `references/install.md`, with "Debt" always "none", and
say where each check runs:

| Place | What runs |
| --- | --- |
| CI | The lint command, the tests if there are any, the dependency audit, and the new-dependency PR check. This is the real gate |
| Git hook | The lint command, before a commit |
| Agent Stop hook | The lint command, when there are uncommitted changes |

- **One lint command holds every static check**, and the three places call that same
  command. Create it in the project's own runner (`package.json`, `justfile`,
  `Makefile`) if there is none.
- **The dependency audit runs only in CI**, as a step of its own, because it needs
  the network. Say that a new advisory can fail a PR that changed nothing.
- **The new-dependency check runs only in CI on pull requests**, in its own
  workflow (for example `.github/workflows/new-deps.yml`), using
  `scripts/new-deps.py` copied from this skill (`references/tools.md`), blocking
  until a reviewer adds the `deps-approved` label. Note that it must be required
  in branch protection / rulesets to block merges, and that leaving
  `deps-approved` on a PR also covers dependencies added in later pushes.
- **No CI**: include a workflow for the platform of the git remote. With no remote
  yet, propose GitHub Actions and say that you assumed it. If the user declines the
  workflow, say that every gate can then be skipped.
- **Git hook**: extend the hook manager the repo has. With none, propose lefthook
  as a dev dependency, and say that `lefthook install` writes to `.git/hooks`. The npm
  package runs it by itself when dependencies are installed. pnpm blocks that script,
  and `pnpm install` then fails in version 12, in CI too: put `lefthook: true`
  under `allowBuilds` in `pnpm-workspace.yaml`, and name that file in the plan. The
  Python package has no such script: run `uv run lefthook install` here, and say that
  each clone has to run it too, as with any manager that blocks the script.
- **Stop hook**: only for the agents the repo is set up for or the user names. If git
  ignores the agent's folder, say that the hook will not reach other checkouts.

Ask for one yes for the whole plan. If the user approved it in advance, show it and
go on, leaving out what only they can decide.

## 4. Install

Follow step 4 of `references/install.md`. Copy this skill's `scripts/new-deps.py`
to `scripts/new-deps.py` (or the repo's scripts folder) and add its PR workflow
(`references/tools.md`). For the two hooks:

`lefthook.yml`:

    pre-commit:
      commands:
        lint:
          run: <lint command>

For Claude Code, copy this skill's `scripts/stop-hook.sh` to
`.claude/hooks/stop-lint.sh`, executable, and add this under `hooks` in
`.claude/settings.json`. Create the file or the key if it is missing, and keep
everything else that is there:

    "Stop": [{"hooks": [{"type": "command",
      "command": "\"$CLAUDE_PROJECT_DIR\"/.claude/hooks/stop-lint.sh <lint command>"}]}]

It does nothing in a clean tree, and sends the agent back only once, so it cannot
loop. It runs from the git root: for a project in a subfolder, use a command that
works from there, such as `npm --prefix app run lint`. Give the Stop hook one
call to the project's runner, never a compound command: after `&&`, `;` or `|`, the
rest would run outside the hook.

For another agent, read its documentation on hooks first. If it has no event for the
end of a turn, say so and leave it to the git hook and CI.

## 5. Prove each check

Follow step 5 of `references/install.md` with the lint command, planting a violation
of each rule. Then prove the places that call it, with one violation planted, and
again once it is removed:

| Place | With the violation | Without it |
| --- | --- | --- |
| Git hook | `lefthook run pre-commit --all-files --force`, or `pre-commit run --all-files`, fails | Passes |
| Stop hook | `echo '{"stop_hook_active":false}' \| .claude/hooks/stop-lint.sh <lint command>` exits 2 and prints the finding | Exits 0 |

The Stop hook skips the lint in a clean tree, so run its second proof while the
planned files are still uncommitted. A git hook must also be active: check that
`.git/hooks/pre-commit`, or the folder in `core.hooksPath`, calls the manager.

## 6. Hand over

Leave the changes uncommitted. Say which checks run and where, the result of each
proof, what each clone has to run, what was left out and why, and that
`/panopticon` is worth a first run once there is real code.
