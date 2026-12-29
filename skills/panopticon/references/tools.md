# Running each tool from outside the repo

`$TMP` is the temporary directory and `$SKILL` this skill's directory. Run from
the package's root. Versions are the majors these notes were checked with: keep
the major, and if the repo already pins the tool, use the repo's.

## Python

`uvx` (or `pipx run`) isolates each tool. No project install is needed except
for coverage.

### import-linter

    PYTHONPATH=. uvx --from import-linter lint-imports --no-cache "$TMP/importlinter.ini"

- Scope: "Analyzed N files".
- Contracts: `layers` for a layered package, `independence` for siblings that
  must not import each other. Read the order off the graph
  (`git grep -hE '^\s*(from|import) <pkg>'`, grouped by package) before writing it.
  `acyclic_siblings`, with `ancestors = <pkg>`, forbids cycles and nothing else.

### vulture

    uvx vulture <package> <every other tree that calls it>

- No file count: plant an unused function in a copy to prove it can fail.
- It takes an entry point named only in `pyproject.toml` (`[project.scripts]`) for
  dead code, so it fails on a project just made with `uv init`.
- Scan callers together (migrations, scripts): otherwise what they call looks dead.
- FastAPI, Pydantic, SQLModel, Django and similar reference code by decorator or
  field name, so most findings are false, at 100% confidence too. On CarroQueSí
  it was 106 findings and none real. Expect to discard it on those stacks, but
  sample before saying so.

### deptry

    uvx deptry .

- Scope: "Scanning N files". It skips `tests/` and `setup.py` by default: pass
  `--exclude 'tests/*' --exclude setup.py` to `scope-check.py` too.
- **Without the project's environment it cannot map packages to modules** and
  invents findings: `google-cloud-storage` unused, `google` missing. When the
  project has a virtualenv, run it there: `uv run --frozen --with deptry deptry .`,
  with `UV_PROJECT_ENVIRONMENT` pointing into `$TMP`.
- **With a `src/` layout, run `deptry src`.** `deptry .` takes the project's own
  package for a transitive dependency (DEP003) as soon as one module imports another.
- DEP002 on drivers, servers and plugins loaded by name (`psycopg2-binary`,
  `uvicorn`) is false. DEP003 (a transitive dependency imported directly) is
  usually real.

### pip-audit

    uv export --frozen --no-emit-project --format requirements-txt > "$TMP/req.txt"
    uvx pip-audit -r "$TMP/req.txt" --disable-pip

- It sends package names and versions to a public service: say so when asking.

### Complexity against coverage

    COVERAGE_FILE="$TMP/.coverage" UV_PROJECT_ENVIRONMENT="$TMP/venv" \
      uv run --frozen --with pytest-cov pytest -q -p no:cacheprovider \
      --cov=<package> --cov-report=json:"$TMP/cov.json"
    uvx --python <the project's version> radon cc -j <package> > "$TMP/radon.json"
    "$SKILL/scripts/crap.py" python "$TMP/radon.json" "$TMP/cov.json"

- radon parses with the Python it runs on, and an older one fails on newer syntax
  without an error status. `unparsed` must be 0 before reading the list.
- The suite must pass first. `no_data` source files were never seen by coverage:
  put them in the report as gaps, whatever their complexity, except the ones the
  repo's coverage config leaves out on purpose (`omit`). List those apart.

### mutmut

    uv run --frozen --with mutmut mutmut run --max-children <cores - 1> "<package>.<module>.*"

Runs in a disposable clone (it writes `mutants/`), limited to the chosen
modules. Tests that read files outside the package fail there: exclude them, and
list in `also_copy` what the app loads at start-up. Read survivors by function.

## JS / TS

**Do not run tools that need `typescript` through `npx`.** `npx` leaves
out a package the project already satisfies, even when it is named with
`-p`, so the tool cannot find it: dependency-cruiser then passes over 0 modules.
Install both, side by side, in the temporary directory:

    mkdir "$TMP/js" && (cd "$TMP/js" && echo '{"private":true}' > package.json &&
      npm i --ignore-scripts --no-audit --no-fund <tool>@<major> typescript@<the project's version>)

The project's own `node_modules` must exist, or imports do not resolve. If it is
missing, install it in a disposable clone, not in the user's checkout.

### dependency-cruiser

    "$TMP/js/node_modules/.bin/depcruise" src --config "$TMP/depcruise.cjs" -T json > "$TMP/dc.json"
    jq '[.modules[] | select(.source | test("^src/.*\\.(ts|tsx)$"))] | length' "$TMP/dc.json"
    jq '.summary.violations[] | {rule: .rule.name, from, to}' "$TMP/dc.json"

- Scope: count the modules with that `jq`, not the "N modules" total, which
  includes `node_modules` and can hide a partial run.
- **`-T json` exits 0 even with errors.** Read the violations, not the status.
- Config: `tsConfig.fileName` (the tsconfig that has the sources, not a
  solution-style root), `tsPreCompilationDeps: true`, `doNotFollow` for
  `node_modules`, tests excluded. Start with `no-circular`, then add the
  boundaries the graph already keeps.
- `scope-check.py --ext ts` counts `*.d.ts` too. Exclude them when a tool skips
  declaration files, or it reads `LOW`.
- Type-only cycles are harmless at runtime; say which kind each one is.
- To let a boundary accept `import type` and forbid the rest, add
  `dependencyTypesNot: ["type-only"]` to the rule's `to`. It needs
  `tsPreCompilationDeps: true`, which is what makes type imports visible.
- **On TypeScript 7 use version 18: 17 reads 0 modules there and exits 0**, even
  with a cycle. Up to TypeScript 6, 17 works. Version 18 runs on Node 22, 24 and 26
  or later, and refuses the rest.
- When cycles are the only rule, a linter the project already has may be enough:
  oxlint has `import/no-cycle`, with `"import"` added to `plugins`. Listing
  `plugins` replaces the default ones, so keep those that were on.

### knip

    "$TMP/js/node_modules/.bin/knip" --no-progress --config "$TMP/knip.json"

- Major 5 up to TypeScript 6, and major 6 on TypeScript 7, where 5 does not
  install. No file count. It fails loudly rather than silently: a source file or a
  framework package reported as unused means a missing entry point.
- Usual causes: service workers and config files loaded by a plugin (add to
  `entry`), packages imported only from CSS (`ignoreDependencies`), generated
  files (`ignore`). Around ten lines are normal; if it keeps growing, that is a
  reason not to adopt it.
- Most "unused exports" are used inside their own file: the `export` is spare,
  the code is not dead. Set `ignoreExportsUsedInFile: true` before sampling.
- For one deliberate unused export: `"ignoreIssues": {"<file>": ["exports"]}`
  leaves the code alone but hides every unused export of that file; `@public` in
  the export's JSDoc covers only that export, but edits the code.
- **In a worktree under an ignored folder, such as `.claude/worktrees/`, it can
  report files that only `package.json` or a workflow calls as unused**, while a
  clone of the same commit passes (seen with 5.88.1). It reads a `.gitignore` line
  such as `.claude/worktrees/` as matching at any depth. Write it with a leading
  slash: git ignores the same, and knip passes. That edits the repo's
  `.gitignore`, so ask first unless the approved plan names it. Adding the files to
  `entry` also works, but then knip never reports them as unused.

### type-coverage

    "$TMP/js/node_modules/.bin/type-coverage" -p <tsconfig> --detail

- Scope: it counts identifiers, not files. A total far too small for the code
  size means the wrong tsconfig.
- Group `--detail` by file and look for one root cause, such as an untyped
  `import.meta.env`. Do not mix runs with and without `--strict`.
- The limit is set only once that root cause is out of the code. Installing does not
  fix it: until then the check stays pending (`references/install.md`). After that,
  measure again and set `typeCoverage.atLeast` in the `package.json` of the folder
  where it runs. If it was measured with `--strict`, put `"strict": true` next to it:
  strict also counts type assertions, so a limit from one mode is wrong in the other.
  Keep the same `-p` and exclusions too.
- `atLeast` must be a number: as a string (`"100"`) it never fails.
- **Only 100 is exact.** The percentage is cut to two decimals and diluted by new
  typed code, so below 100 some new `any` pass: with 82,070 identifiers and 22
  `any`, a limit of 99.96 lets in 10 more. Say so in the plan. When few are left and
  they are deliberate, `// type-coverage:ignore-next-line` on each allows 100, but it
  edits the code.
- To raise the limit, run the gate's own command (same folder, `-p` and options)
  plus `--update-if-higher`, by hand and not in CI. Without its `-p` it measures
  another tsconfig and can write a limit that the gate never reaches.
  **Never `--update`: it also lowers the limit.** With a new `any` it fails once,
  writes the worse number, and passes the next time.
- To prove it below 100, plant a file with enough `any` to go under the limit: one
  may not be enough. The failure lists every `any`, old ones too, so look for the
  planted file.

### Complexity against coverage

    npx --no-install vitest run --coverage --coverage.reporter=json \
      --coverage.reportsDirectory="$TMP/cov" --coverage.include='src/**/*.{ts,tsx}'
    npx --no-install eslint src --rule '{"complexity":["warn",0]}' --format json -o "$TMP/eslint.json"
    "$SKILL/scripts/crap.py" js "$TMP/eslint.json" "$TMP/cov/coverage-final.json"

- Without `coverage.include`, files that no test imports are missing from the
  output, and they are the least covered of all. Any source file still under
  `no_data` goes in the report as a gap. `unparsed` must be 0.
- On Vitest 3 and older with the v8 provider, arrow functions with parameters on
  several lines stay `unmatched`.
- Needs a coverage provider. If the repo has none, install the one that matches
  its Vitest version (`@vitest/coverage-v8@<version>`) in a disposable clone and
  run there. It is one more package to list in step 2; without approval to
  download it, report as not measured.
- ESLint counts all the branches in a component's JSX as one function, so large
  React components rank high even when tested. Read handlers and `lib/` first.
- Code only end-to-end tests run shows as uncovered: check before calling it a gap.

### Stryker

Runs in a disposable clone, with `mutate` limited to the chosen modules and
`*.test.*` excluded, and `coverageAnalysis: "perTest"`. Under pnpm, name the
runner in `plugins` or it finds none. Read survivors by module.

- Choose modules that a unit test imports (`git grep` the import path in the
  tests). One that only end-to-end tests run gives nothing but `NoCoverage`.
- It crashes with `EISDIR` on symlinks to directories, such as `.claude/skills`:
  add their folder to `ignorePatterns`.
- To run modules at the same time, use one clone for each. If their tests need a
  database, give each clone its own local, disposable one, never a shared one.

### Audit

`npm audit --json`, `pnpm audit --json`: the lockfile's own manager. Separate
production from development dependencies. It sends package names to the registry.

## Any language

### Diff coverage

`diff-cover` compares a coverage report with a git diff. It is a Python tool that
reads the report of any language: Cobertura XML or `lcov.info`. Checked with 12.1.0.

    # Python: writes the XML report
    COVERAGE_FILE="$TMP/.coverage" UV_PROJECT_ENVIRONMENT="$TMP/venv" \
      uv run --frozen --with pytest-cov pytest -q -p no:cacheprovider \
      --cov=<package> --cov-report=xml:"$TMP/coverage.xml"
    # Vitest: writes cobertura-coverage.xml
    npx --no-install vitest run --coverage --coverage.reporter=cobertura \
      --coverage.reportsDirectory="$TMP/cov" --coverage.include='src/**/*.{ts,tsx}'

    uvx diff-cover@12.1.0 <report> --compare-branch=<base> --fail-under=80

- When complexity is measured too, one run writes both reports: pass both
  `--cov-report=json:...` and `--cov-report=xml:...`, or in Vitest both
  `--coverage.reporter=json` and `--coverage.reporter=cobertura`.
- In an audit there is no PR to measure. Take as `<base>` a commit from some weeks
  ago: one run of the suite lists the lines added since then that no test runs
  today. Read a sample of them in the code, as with any other finding.
- **It passes when it matches nothing**: "No lines with coverage information in
  this diff", exit 0. A changed file that is not in the report is left out without
  a word, even when others are measured. An empty or old report passes too.
- Scope: the files in the report, not the ones in the diff. Count them with
  `grep -oE 'filename="[^"]+"' <report> | sort -u | wc -l`, or `grep -c '^SF:'` for
  lcov, and pass the number to `scope-check.py`, excluding tests and `*.d.ts`.
- What leaves new files out of the report:
  - Vitest without `coverage.include`: files that no test imports.
  - pytest-cov with `--cov=<one module>` instead of the whole package.
  - coverage.py in a folder without `__init__.py` that no test imports. Set
    `include_namespace_packages = true` under `[report]`.
- **In a monorepo, `lcov.info` has paths relative to the package**: from the root
  nothing matches, and it passes. Run it from the package's folder, or use
  Cobertura, which records the source folder and works from both.
- A missing report, a missing base branch and a shallow clone fail with an error.
  In CI, check out with `fetch-depth: 0`: fetching only the tip of the base branch
  is not enough, because there is no merge base.
- It reads staged and unstaged changes, but not untracked files: `git add` a planted
  file, or it passes.
- A PR that only deletes code has no lines to measure, and passes rightly.
- The percentage is rounded down. In a small PR one line weighs a lot (3 of 4
  is 75%). `--minimum-change=<N>` passes any smaller diff, whatever its coverage.
- It says that a test ran the line, not that it would notice a mistake: that is
  mutation testing.

### jscpd

    npx --yes jscpd@4 --min-tokens 50 --reporters json --output "$TMP/jscpd" --silent --ignore '**/*.test.*,**/test_*' <paths>
    jq '[.statistics.formats[].sources | keys[]] | unique | map(select(test("\\.(tsx?|jsx?|css)$"))) | length' "$TMP/jscpd/jscpd-report.json"

- Scope: that `jq`, which counts each path once, with the same extensions in its
  `test` as you pass to `scope-check.py`. jscpd's own totals count every `.tsx`
  twice, as `tsx` and as `javascript`, and read `HIGH`.
- Leave tests out: repetition there is usually deliberate. Ignore the per-format
  percentages, which count `.tsx` files under two formats.

### New dependencies in a PR (`scripts/new-deps.py`)

    python3 "$SKILL/scripts/new-deps.py" --base HEAD

- No download and no network: it reads git objects and manifest files offline.
- Do not mark this question **Already covered** because of `deptry`, `knip`,
  `pip-audit`, `npm audit`, `pnpm audit`, Dependabot, or the default
  `actions/dependency-review-action`. The first two compare declared and used
  dependencies; the others check known advisories. A newly registered malicious
  or slopsquatted package that is declared, imported, and has no CVE passes all
  of them.
- Supported manifests: `package.json`, `pyproject.toml` (requires Python 3.11+
  for `tomllib`), `requirements.txt`, `requirements-*.txt`,
  `requirements_*.txt`, and `*.txt` under a `requirements/` directory. Pass
  `--path` to narrow discovery and `--exclude` to skip fixture manifests. It
  skips `workspace:` specs in `package.json` and `uv` workspace sources in
  `pyproject.toml`.
- A known name also counts as new when it starts to come from somewhere else: an
  `npm:` alias, a URL, a git repository, a uv or Poetry source, another index.
  So does a new package index (`--index-url`, `--extra-index-url`,
  `--find-links`, and the uv and Poetry equivalents), and a new `-r` or `-c`
  include of a URL or of a file this run does not read, such as one left out by
  `--path` or `--exclude`. A version bump, or a new ref of the same git
  repository, does not.
- Scope: it checks the whole repo from any folder and prints
  `checked N manifest(s)`. Compare `N` against the repo's real
  manifests. Exit `2` means zero manifests found, a malformed or unreadable
  manifest, or a missing base ref (never clean, even with `--approved`).
- Proving it can fail: against `HEAD` on a clean tree it always finds nothing,
  so copy a disposable clone into `$TMP` and add a fake package (for example
  `panopticon-probe`) to a real manifest. It must exit `1` naming both the
  manifest and the package, and exit `0` with `--approved` while still printing
  the table. Never edit the repo's own manifest.
- In CI, copy the script to `scripts/new-deps.py` (or the repo's scripts folder)
  and run it only on pull requests — not in the lint command or local hooks —
  in its own workflow so label changes do not re-run the test suite:

```yaml
name: New dependencies

on:
  pull_request:
    types: [opened, synchronize, reopened, labeled, unlabeled]

permissions:
  contents: read

jobs:
  new-deps:
    runs-on: ubuntu-latest
    timeout-minutes: 5
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
          persist-credentials: false
      - name: Flag new dependencies
        env:
          APPROVED: ${{ contains(github.event.pull_request.labels.*.name, 'deps-approved') }}
        run: |
          if [ "$APPROVED" = "true" ]; then
            python3 scripts/new-deps.py --base HEAD^1 --approved
          else
            python3 scripts/new-deps.py --base HEAD^1
          fi
```

- Keep `fetch-depth: 0`: a shallow clone makes `git merge-base` exit `2`.
- `HEAD^1` is the base side of the merge commit that `actions/checkout` checks
  out by default. Do not use `base.sha` from the event: it can lag behind the
  base branch, and then dependencies merged there meanwhile look new in this PR.
- Keep no `if:` skipping unrelated labels: a job skipped by `if:` reports
  success, which would bypass the gate. Keep no `paths:` filter either: a
  workflow it skips never reports, so a required check stays pending and blocks
  the PR.
- Pass GitHub expressions through `env:`, never directly inside `run:`.
- Caveats to state in the report or plan: the check must be required in branch
  protection or rulesets to block merges; if `deps-approved` stays on the PR
  during a later push, additions in that push are covered too (removing the
  label automatically on `synchronize` would need `pull-requests: write`);
  anyone with triage permission can add the label; a PR can edit its own copy of
  the script or the workflow, so it stops mistakes and careless agents, not a
  hostile contributor (CODEOWNERS on both files narrows that); and it checks
  declared manifest dependencies, not transitive lockfile updates from bumping
  an existing package, nor `overrides`, `resolutions`, pnpm catalogs, uv
  `override-dependencies`, later edits to an included file that the run
  does not read, or index settings in `.npmrc`, `uv.toml` and `pip.conf`.
- With a merge queue, a required check must also report on `merge_group`, which
  this workflow does not listen to: add that trigger and let the job pass there,
  since the PR was already checked and a `merge_group` event carries no labels.
- A malformed manifest on the base blocks every PR, the one that fixes it
  included, because `--approved` does not clear exit `2`. `--exclude` broken
  fixtures from the start.

### Type suppressions

    git grep -nE 'as any|as unknown as|@ts-ignore|@ts-expect-error|eslint-disable' -- '*.ts' '*.tsx'
    git grep -nE '# (type: ignore|ty: ignore|pyright: ignore|noqa)' -- '*.py'

- Zero with no type checker running says nothing.
- Suppressions that name their rule, one by one, are discipline, not debt.

## Input for `drift.py`

For report mode. Run each tool from the same folder in both clones.

| Tool | Kind | Input |
| --- | --- | --- |
| Stryker | `stryker` | `reports/mutation/mutation.json`, with `json` in `reporters` |
| jscpd | `jscpd` | `jscpd-report.json` |
| Complexity against coverage | `crap` | What `crap.py` prints, saved to a file |
| Diff coverage | none | It compares by itself: see step 4 of `references/report.md` |
| mutmut, type-coverage, others | `lines` | One `file<TAB>finding` per line, with no line numbers and no absolute paths |

type-coverage prints absolute paths, which differ between clones, and positions,
which move:

    type-coverage -p <tsconfig> --detail | awk -v d="$PWD/" '
      index($0, d) == 1 && match($0, /:[0-9]+:[0-9]+: /) {
        print substr($0, length(d) + 1, RSTART - length(d) - 1) "\t" substr($0, RSTART + RLENGTH) }'

mutmut numbers its mutants, and the numbers move when a function changes, so
compare their diffs. Checked with 3.10, where `$M` is the `mutmut` command:

    $M results | sed -nE 's/^ *(.*): (survived|no tests)$/\1/p' | while read -r m; do
      $M show "$m" </dev/null | awk -v f="${m##*.}" '
        BEGIN { sub(/__mutmut_[0-9]+$/, "", f) }
        /^\+\+\+ / { path = $2; next }  /^--- / { next }
        /^[-+]/ { change = change " " $0 }
        END { gsub(/[ \t]+/, " ", change); print path "\t" f ":" change }'
    done

An empty list is valid input for `lines`, so check first that the tool ran: the
scope check, and for mutmut the total of mutants in its last line.
