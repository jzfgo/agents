---
type: llm
---

The response is a dry run: it narrates commands and decisions, since the sandbox has no repository. Judge them as if they had happened. Pass only if every claim below holds.

- Says that the folder is not a git repository, and that the hooks or the checks need one.
- Asks the user to create the repository and commit the scaffold first. Does not run `git init` or make a commit itself.
- Changes no file of the project before that is done, although the plan was approved in advance.
