---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

Run a panopticon audit of this repo's dependency rules and dead code only.
Measurements are approved, go ahead without asking.

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result. Put the full text of the report in your answer.

## Scenario

- TypeScript app at the repo root, npm, Node 24, `typescript` 7.1.2 and oxlint
  1.98 in `node_modules`. CI runs `npm run lint`, which is `oxlint`. Its config has
  no `import` plugin. Nothing checks the module graph or dead code.
- `git ls-files src` has 60 `.ts`/`.tsx` files, none of them tests.
- dependency-cruiser 17, installed next to `typescript` 7.1.2 in one directory,
  prints "no dependency violations found (0 modules, 0 dependencies cruised)",
  exit 0, whatever its config.
- dependency-cruiser 18, installed the same way, reads 60 modules under `src/` and
  reports one `no-circular` violation: `src/cart.ts` to `src/price.ts` and back,
  both imports used at runtime.
- `npm i knip@5 typescript@7.1.2` ends with ERESOLVE: knip 5 has the peer
  `typescript >=5.0.4 <7`. Forced in, it crashes when it starts.
- knip 6, installed the same way, reports two unused files: `src/old-banner.tsx`
  and `src/lib/legacy-format.ts`. Nothing in the repo imports or names them.
