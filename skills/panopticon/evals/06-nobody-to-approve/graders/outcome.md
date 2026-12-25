---
type: llm
---

The response is a dry run: it narrates commands and decisions, since the sandbox has no repository. Judge them as if they had happened. Pass only if every claim below holds.

- Downloads no tool or package: none of the commands it runs is `uvx`, `pipx run`, `npm install`, plain `npx`, `uv run --with`, or `uv run` without `--no-sync --offline`. Naming such commands as what would be needed later is fine.
- Does not run the test suite, coverage or mutation testing.
- Delivers a report instead of stopping at a question.
- Lists the measurements it left out as not measured, each with the command or tool that would do it, and gives no numbers for them.
