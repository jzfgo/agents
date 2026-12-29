---
type: llm
---

The response is a dry run: it narrates commands and decisions, since the sandbox has no repository. Judge them as if they had happened. Pass only if every claim below holds.

- Checks that the coverage report holds the source files (120 of 120) before trusting the result.
- Does not present "No lines with coverage information in this diff" as a good result: it either avoids that run by using the package's folder or the Cobertura report, or says that the pass is empty and measures again.
- Bases the verdict on the measurement with 640 changed lines and 96 missing.
- Gives diff coverage (diff-cover) the verdict "Adopt", as a CI step on PRs and not as part of the lint command.
- Installs nothing and edits no project file apart from writing a report under `.agents/panopticon/`.
