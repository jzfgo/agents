---
type: llm
focus: {source: file, path: AGENTS.md}
---
Look only at the checkbox items under "## Open Action Items". PASS only if there is at least one item and every item names one specific action that is finished at some point, and that a later session can verify by opening a file (for example, adding a named rule to AGENTS.md, or adding a test). FAIL if any item is a standing rule or behavior with no finished state, such as "vary the environment before calling anything verified" or "run the tests before declaring a task done". An item that says to write such a rule into a named file is an edit, so it is fine.
