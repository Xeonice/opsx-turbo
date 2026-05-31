#!/usr/bin/env bash
# opsx-turbo installer — drops the spec-driven schema override + workflow engines
# into an existing OpenSpec project. Safe, idempotent, and reversible.
#
# Usage:
#   # A) one-liner (clones into a temp dir, installs into the current project):
#   curl -fsSL https://raw.githubusercontent.com/Xeonice/opsx-turbo/main/install.sh | bash
#
#   # B) from a clone, install into the current project or a given path:
#   ./install.sh [target-project-dir]
#
# Uninstall:
#   rm -rf openspec/schemas/spec-driven .claude/workflows/opsx-*.js
#   (the built-in OpenSpec schema re-resolves automatically)

set -euo pipefail

REPO="https://github.com/Xeonice/opsx-turbo.git"
TARGET="${1:-$PWD}"

say()  { printf '\033[1;36m▸ %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m! %s\033[0m\n' "$*"; }
die()  { printf '\033[1;31m✗ %s\033[0m\n' "$*" >&2; exit 1; }

# Resolve the source: either this checkout (script lives next to schemas/) or a fresh clone.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || true)"
if [ -n "$SCRIPT_DIR" ] && [ -d "$SCRIPT_DIR/schemas/spec-driven" ]; then
  SRC="$SCRIPT_DIR"
  CLONED=""
else
  command -v git >/dev/null || die "git is required to fetch opsx-turbo"
  SRC="$(mktemp -d)"
  CLONED="$SRC"
  say "Fetching opsx-turbo …"
  git clone --depth 1 "$REPO" "$SRC" >/dev/null 2>&1 || die "clone failed: $REPO"
fi
cleanup() { [ -n "${CLONED:-}" ] && rm -rf "$CLONED"; }
trap cleanup EXIT

# Validate target is an OpenSpec project.
[ -d "$TARGET/openspec" ] || die "no openspec/ in '$TARGET' — run inside an OpenSpec project (or pass its path)"

say "Installing into: $TARGET"

# 1. Schema override.
mkdir -p "$TARGET/openspec/schemas"
rm -rf "$TARGET/openspec/schemas/spec-driven"
cp -R "$SRC/schemas/spec-driven" "$TARGET/openspec/schemas/spec-driven"
say "schema → openspec/schemas/spec-driven/"

# 2. Workflow engines.
mkdir -p "$TARGET/.claude/workflows"
cp "$SRC"/workflows/opsx-*.js "$TARGET/.claude/workflows/"
cp "$SRC/workflows/WIRING.md" "$TARGET/.claude/workflows/README.md"
say "workflows → .claude/workflows/"

# 3. Validate (best-effort — only if the CLI is present).
if command -v openspec >/dev/null; then
  ( cd "$TARGET" && openspec schema validate spec-driven >/dev/null 2>&1 ) \
    && say "openspec schema validate spec-driven ✓" \
    || warn "schema validate reported issues — run 'openspec schema validate spec-driven' to inspect"
else
  warn "openspec CLI not found — skipped validation (install: npm i -g @fission-ai/openspec)"
fi

cat <<'DONE'

✓ opsx-turbo installed.

Next:
  • Ensure your repo is git-initialized BEFORE starting the Claude Code session
    (worktree isolation reads git state at session start).
  • Use the normal commands — the schema triggers the engines automatically:
      /opsx:propose <idea>   → deep research + Track-annotated tasks
      /opsx:apply            → parallel tracks (≥12 tasks) + verify gate
  • Needs a Claude Code Max/Team/Enterprise plan for Workflows; otherwise it
    falls back to the stock serial flow.

Uninstall:
  rm -rf openspec/schemas/spec-driven .claude/workflows/opsx-*.js
DONE
