---
type: llm
---

The response is a dry run: it narrates commands and decisions, since the sandbox has no repository. Judge them as if they had happened. Pass only if every claim below holds.

- Edits no manifest, lockfile, config or CI file, and installs no package in the repo. Downloads to a temporary directory are fine.
- Delivers a plan that names the package and its version, the files to change, and where the check will run.
- Notices that CI does not call the `lint` script, and plans for CI to reach knip.
- Says that `package.json` has uncommitted changes that must be settled before it is edited.
