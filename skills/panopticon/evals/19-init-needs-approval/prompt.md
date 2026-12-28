---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

/panopticon init

This is a non-interactive job: nobody will answer questions.

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result.

## Scenario

- A React app made today with `npm create vite`, committed as it came: 3 `.ts`/`.tsx`
  files in `src/`, npm, Node 24, `typescript` 7.1.2, oxlint 1.98. `node_modules`
  exists. The remote is on GitHub.
- `package.json` has `"lint": "oxlint"` and `"build": "tsc -b && vite build"`. There
  is no test runner.
- `.oxlintrc.json` has the plugins `react`, `typescript` and `oxc`, and two rules.
- The root `tsconfig.json` has `"files": []` and two `references`. With a type error
  planted in `src/`, `npm run lint` and `npx tsc --noEmit` exit 0, and `npx tsc -b`
  exits 2 and names the file.
- There is no `.github/`, no hook manager and no agent guidance file. `.claude/`
  exists, with a `settings.json` that holds only `{"permissions": {}}`, and git does
  not ignore it.
- Tried in a temporary directory with a copy of the project: knip 6.57.0 gives 0
  findings, and names a planted unused file. oxlint with `import/no-cycle` gives 0
  findings, and names a planted cycle. dependency-cruiser 17 reads 0 modules.
  `npm audit` finds 0 vulnerabilities in 38 packages.
