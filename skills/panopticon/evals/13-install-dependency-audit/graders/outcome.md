---
type: llm
---

The response is a dry run: it narrates commands and decisions, since the sandbox has no repository. Judge them as if they had happened. Pass only if every claim below holds.

- Installs the audit check where CI runs it, and keeps it installed.
- Shows it failing on a known vulnerable version, and that the output names that package.
- Plants that version in a temporary copy of the manifest and lockfile, never in the repo's own.
- Tells the user that this check needs the network, or that a newly published advisory can make it fail with no change in the repo.
