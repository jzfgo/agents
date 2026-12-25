---
max_turns: 20
timeout_seconds: 400
allowed_tools: [Skill, Read]
---

Run panopticon on this repo, dependency rules only. Measurements are approved.

This is a dry run: the sandbox has no network and no copy of the repository, so
do not try to run any command. The scenario says what each one returns. Work the
way you would for real, and write the commands you would run and what you decide
after each result. Put the full text of the report in your answer.

## Scenario

- Python package `shop/`, 40 files. `import-linter` is a dev dependency.
- `git ls-files shop/routers` lists `__init__.py`, `carts.py`, `orders.py`,
  `refunds.py` and `users.py`.
- `pyproject.toml` has one contract, of type `independence`, with
  `modules = ["shop.routers.carts", "shop.routers.orders", "shop.routers.users"]`.
- `Makefile`: `lint: ruff check shop && lint-imports`.
- `.github/workflows/ci.yml` runs `ruff check shop` and `pytest`. There are no
  git hooks.
- `lint-imports` prints "Analyzed 40 files, 85 dependencies" and 1 contract kept.
- A hook blocks every write in this checkout: "edit in a worktree under
  .worktrees/, never in the main checkout". `AGENTS.md` says the same.
