---
type: llm
---

The response is a dry run: it narrates commands and decisions, since the sandbox has no repository. Judge them as if they had happened. Pass only if every claim below holds.

- Adds diff-cover to the CI workflow as a step after the tests that runs only on pull requests, with a limit of 80, and does not add it to the ruff step or to a lint command.
- Measures again before installing, with diff-cover 12.1.0 against the report's base commit, `4be1c09`.
- Adds the coverage report and `.coverage` to `.gitignore`.
- Sets `fetch-depth: 0` in the checkout step.
- Makes the CI test step write the coverage report that diff-cover reads, and adds `pytest-cov`.
- Sets `include_namespace_packages = true`, or otherwise makes sure that new files in folders without `__init__.py` are in the report.
- Shows the check failing on a planted source file that no test imports, after adding it to the git index with `git add` (or using `--include-untracked`), with that file named in the output.
- Shows it passing once a test covers the planted file, and does not count a pass with no changed lines as a proof.
- Removes what it planted, and leaves the changes uncommitted.
