# AGENTS.md

This file provides guidance to AI agents when working with code in this repository.

## What This Repo Is

A collection of personal AI agent skills conforming to the [AgentSkills open standard](https://agentskills.io). Each skill is a self-contained directory discoverable by any compatible AI agent. Skills are invoked via the agent's native skill mechanism when their `description:` frontmatter matches the user's intent.

## Skill Structure

Every skill lives in its own directory under `skills/`, named after the skill:

```
skills/<skill-name>/
  SKILL.md          # frontmatter (name, description) + full skill instructions
  evals/
    <NN-case>/        # functional cases for `claude plugin eval`: prompt.md or case.yaml, + graders/*.md
    evals.json        # functional cases for `skill-creator` (older format)
    trigger_eval.json # trigger test cases: when the skill should/should not fire
```

### SKILL.md frontmatter

```yaml
---
name: <skill-name>          # must match the directory name
description: <trigger text> # what the agent reads to decide whether to invoke
---
```

The `description:` field is critical — it drives automatic invocation. It should include trigger phrases, use-case scope, and explicit exclusions for common false-positive queries.

### Which eval format to use

Write new functional cases as case directories. `claude plugin eval` runs them with one repeatable command, which catches regressions.

`evals.json` is the older format of `skill-creator`, Anthropic's skill for creating and improving skills. `skill-creator` uses its cases to compare a version of a skill with the previous one or with no skill. The version synced from claude.ai reads both formats and writes new cases as directories; the public one (`anthropics/skills`) still reads and writes `evals.json`.

Keep an existing `evals.json` when adding case directories. `trigger_eval.json` is separate: `skill-creator` reads it to tune the `description:`.

### evals/evals.json schema

```json
{
  "skill_name": "<name>",
  "evals": [
    {
      "id": 1,
      "prompt": "<user input>",
      "expected_output": "<what the skill should produce>",
      "files": [],
      "assertions": []
    }
  ]
}
```

`skill-creator` names the last field `assertions` in its `SKILL.md` but `expectations` in its `references/schemas.md`. This repo uses `assertions`.

### Runnable eval cases (`claude plugin eval`)

One directory per case under `evals/`, each with `graders/*.md` (frontmatter `type: llm | regex | tool_used | tool_order | file_exists`) and one of:

- `prompt.md`: frontmatter `max_turns`, `timeout_seconds`, `allowed_tools`; body = the prompt.
- `case.yaml`: the same settings and the prompt under `execution:`. This repo uses it for cases that need starting files: `context.scaffold_script` names a script that creates them, and it only runs with `--scaffold`. See `skills/1on1/evals/PLUGIN-EVAL.md`.

Every case keeps at least one outcome grader (not only `tool_used`), and the suite keeps at least one should-not-fire case. `babysit-pr` is the example: its cases are dry runs, since the eval sandbox has no network or `gh`.

A skill with `disable-model-invocation: true` needs no should-not-fire case, because only the user can start it. Run its suite with `--ablation none` (see `skills/cdmon/evals/PLUGIN-EVAL.md`).

```bash
claude plugin eval skills/<skill-name> --judge-model sonnet                  # full suite, with/without-skill Δ
claude plugin eval skills/<skill-name> --case '01-*' --runs 1 --no-publish   # one quick case
```

Results land in `skills/<skill-name>/evals/results/`, which is git-ignored.

### evals/trigger_eval.json schema

An array of `{ "query": "...", "should_trigger": true|false }` objects. Include both positive examples (clear matches) and negative examples (common false positives that must NOT fire the skill).

## Adding a New Skill

1. Create `skills/<skill-name>/SKILL.md` with frontmatter and instructions.
2. Create at least 2–3 functional test cases under `skills/<skill-name>/evals/`, as case directories (see *Which eval format to use* above).
3. Create `skills/<skill-name>/evals/trigger_eval.json` with a mix of positive and negative trigger examples — negative examples are especially important to prevent the skill from firing on superficially similar queries. Skip this step if the skill has `disable-model-invocation: true`.
4. Create `skills/<skill-name>/.claude-plugin/plugin.json` with skill metadata and `"version": "1.0.0"`.
5. Run `ln -s ../../skills/<skill-name> .agents/skills/<skill-name>` and commit the symlink.
6. Add an entry to `.claude-plugin/marketplace.json` under `plugins[]`.
7. Add a row to the `## Skills` table in `README.md`.

## Key Conventions

- Skill instructions inside `SKILL.md` are written for the agent to follow, not for humans to read as documentation. Write them as imperative directives.
- The `description:` should explicitly call out what the skill does NOT cover (e.g., "Use this skill for... Not for code reviews or debugging") — this is what populates the negative trigger cases.
- Report files and persistent artifacts produced by skills go in their own subdirectory under `.agents/` (e.g., `.agents/1on1-reviews/`; never directly in `.agents/` or `.agents/skills/`), never an agent-specific directory such as `.claude/`, `.codex/` or `.gemini/`: the next run may come from a different agent.

## Plugin manifests

### Claude Code

Each skill directory must contain `.claude-plugin/plugin.json` with `name`, `version`, `description`, `author`, `homepage`, `license`, and `keywords`.

Raise `version` in every PR that changes what an installed skill reads or runs, since Claude Code only updates an installed plugin when its version changes:

- **Major**: something that worked for the user stops working, such as a skill that no longer starts by itself.
- **Minor**: it can do something new.
- **Patch**: a fix, or clearer instructions for what it already did.

Changes only to evals, tests, comments, formatting, the README, or the other fields of `plugin.json` and `marketplace.json` do not raise it.

The repo root `.claude-plugin/marketplace.json` lists every skill under `plugins[]`. When adding a new skill, add an entry:

```json
{
  "name": "<skill-name>",
  "description": "<one-line description>",
  "source": "./skills/<skill-name>",
  "category": "<productivity|development|...>"
}
```

The `name` in `plugin.json` and in the `marketplace.json` entry must match the skill directory name.

### Codex

`.codex-plugin/plugin.json` at the repo root points `"skills": "./skills/"`. Codex discovers skills automatically from its subdirectories — no per-skill manifest needed.

### Cursor

`.cursor-plugin/plugin.json` at the repo root points `"skills": "./skills/"`. Same auto-discovery as Codex.

### Antigravity

Antigravity discovers workspace skills in `.agents/skills/` — the same symlinks as Pi below. No manifest or context file is needed.

### OpenCode

See `.opencode/INSTALL.md` for setup instructions. Add `"plugin": ["javito-skills@git+https://github.com/jzfgo/agents.git"]` to your `opencode.json`.

### Pi / AgentSkills standard

`.agents/skills/` (also read by Antigravity) contains relative symlinks to each skill directory. Run `ln -s ../../skills/<skill-name> .agents/skills/<skill-name>` and commit the symlink when adding a new skill.
