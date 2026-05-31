#!/usr/bin/env bash
# opsx-turbo uninstaller — removes the schema override + workflow engines from an
# OpenSpec project. Reverses install.sh. Safe and idempotent.
#
# Usage:
#   # A) one-liner (uninstalls from the current project):
#   curl -fsSL https://raw.githubusercontent.com/Xeonice/opsx-turbo/main/uninstall.sh | bash
#
#   # B) from a clone, uninstall from the current project or a given path:
#   ./uninstall.sh [target-project-dir]
#
# After removal the built-in OpenSpec spec-driven schema re-resolves automatically.

set -euo pipefail

TARGET="${1:-$PWD}"

say()  { printf '\033[1;36m▸ %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m! %s\033[0m\n' "$*"; }
die()  { printf '\033[1;31m✗ %s\033[0m\n' "$*" >&2; exit 1; }

[ -d "$TARGET/openspec" ] || die "no openspec/ in '$TARGET' — run inside an OpenSpec project (or pass its path)"

say "Uninstalling opsx-turbo from: $TARGET"

# 1. Schema override — removing it lets the built-in package schema re-resolve.
if [ -d "$TARGET/openspec/schemas/spec-driven" ]; then
  rm -rf "$TARGET/openspec/schemas/spec-driven"
  say "removed openspec/schemas/spec-driven/"
  # Drop the schemas/ dir too if now empty.
  rmdir "$TARGET/openspec/schemas" 2>/dev/null && say "removed empty openspec/schemas/" || true
else
  warn "openspec/schemas/spec-driven/ not present — skipped"
fi

# 2. Workflow engines (only the opsx-* files this project installs).
removed_wf=0
for f in "$TARGET"/.claude/workflows/opsx-apply-tracks.js \
         "$TARGET"/.claude/workflows/opsx-propose-deep.js \
         "$TARGET"/.claude/workflows/opsx-verify.js; do
  [ -f "$f" ] && { rm -f "$f"; removed_wf=1; }
done
[ "$removed_wf" = 1 ] && say "removed .claude/workflows/opsx-*.js" || warn "no opsx-*.js engines found — skipped"

# 3. The wiring README we installed — only remove if it is OUR copy (starts with
#    the opsx-turbo wiring title), so a user's own README is never clobbered.
WF_README="$TARGET/.claude/workflows/README.md"
if [ -f "$WF_README" ] && head -1 "$WF_README" | grep -q "OpenSpec × Claude Code Workflows"; then
  rm -f "$WF_README"
  say "removed .claude/workflows/README.md (opsx-turbo wiring doc)"
elif [ -f "$WF_README" ]; then
  warn ".claude/workflows/README.md left in place (not an opsx-turbo file)"
fi
# Drop .claude/workflows/ if now empty.
rmdir "$TARGET/.claude/workflows" 2>/dev/null && say "removed empty .claude/workflows/" || true

# 4. Confirm the schema now resolves from the built-in package, not the project.
if command -v openspec >/dev/null; then
  src="$( cd "$TARGET" && openspec schema which spec-driven 2>/dev/null | awk -F': ' '/Source:/{print $2; exit}' )"
  [ "$src" = "package" ] && say "spec-driven now resolves from: package (built-in) ✓" \
    || warn "spec-driven resolves from: ${src:-unknown} — check 'openspec schema which spec-driven'"
fi

cat <<'DONE'

✓ opsx-turbo uninstalled. The stock serial OpenSpec flow is fully restored.

Note: any changes/artifacts you generated (research-brief.md, verification-report.md,
Track-formatted tasks.md) are left untouched — remove them by hand if you no longer want them.
DONE
