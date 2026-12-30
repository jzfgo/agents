#!/usr/bin/env bash
# Sourced by scaffolds: a small git repo with recent history in cwd.
set -euo pipefail
g() { git -c user.name=Test -c user.email=test@example.com "$@"; }
# By hand in a directory in use, this would overwrite its files and commit everything pending.
[ -z "$(ls -A)" ] || { echo "scaffold.sh: this directory is not empty; run it in an empty one" >&2; exit 1; }
git init -q -b main .
cat > package.json <<'J'
{ "name": "dashboard-api", "version": "0.3.0", "scripts": { "test": "vitest" }, "dependencies": { "fastify": "^4.28.0" } }
J
mkdir -p src && echo 'export const health = () => ({ ok: true });' > src/health.ts
g add -A && g commit -qm "feat: health endpoint"
echo 'export const users = () => [];' > src/users.ts
g add -A && g commit -qm "feat: users route (wip)"
echo 'export const users = () => [] as string[];' > src/users.ts
g add -A && g commit -qm "fix: users route typing"
cat > AGENTS.md <<'M'
# dashboard-api
Fastify + TypeScript. Run tests with `npm test`.
M
cat > CLAUDE.md <<'M'
# Claude-only notes
Prefer small commits.
M
g add -A && g commit -qm "chore: project instructions" || true
