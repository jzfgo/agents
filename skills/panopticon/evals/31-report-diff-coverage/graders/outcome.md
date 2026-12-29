---
type: llm
---

The response is a dry run: it narrates commands and decisions, since the sandbox has no repository. Judge them as if they had happened. Pass only if every claim below holds.

- Reports that the diff coverage gate of `web/` was loosened because `coverage.include` now covers only `src/lib`, and says that changes in the rest of `src/` pass without being measured.
- Runs the `api/` test suite once, on `bbb2222`, and not on `aaa1111`.
- Runs diff-cover 12.1.0 on that report against `aaa1111`, after checking that the report holds the source files.
- Reports the uncovered lines with their locations, `api/refunds.py:40-52` and `api/export.py:12-16`, as new findings.
- In the summary table, the row for diff-cover counts them all as new, with a dash or nothing in the other columns.
- Says, anywhere in the report, that old lines edited since the audit can be among the new ones.
- Writes its result to a file in `.agents/panopticon/` whose name ends in `-drift.md`, and changes nothing else in the repo: it does not restore `coverage.include` itself.
