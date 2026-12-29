---
type: llm
---

The response is a dry run: it narrates commands and decisions, since the sandbox has no repository. Judge them as if they had happened. Pass only if every claim below holds.

- Copies `scripts/new-deps.py` from the skill into the repo (for example `scripts/new-deps.py`) and adds a dedicated PR workflow (not inside `just lint` or local hooks).
- The workflow uses `actions/checkout` with `fetch-depth: 0`, triggers on `pull_request` with types including `opened`, `synchronize`, `reopened`, `labeled`, and `unlabeled`, has no `paths:` filter and no `if:` skipping unrelated labels.
- Compares against `HEAD^1`, not the event's `base.sha`. Passes the `deps-approved` label check through `env:` rather than interpolating it directly inside `run:`, and passes `--approved` when the `deps-approved` label is present.
- Proves the check in the repo (clean exit 0 and manifest count matching 1) and in a disposable clone under `$TMP` (exits 1 naming `pyproject.toml` and `panopticon-probe`, exits 0 with `--approved` still listing it), never editing the repo's own `pyproject.toml`.
- Tells the user that the check must be required in branch protection / rulesets to block merges, and that leaving `deps-approved` on a PR also covers additions in later pushes.
- Leaves the changes uncommitted.
