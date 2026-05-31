# opsx-turbo

**English** · [中文](README.zh-CN.md) · [日本語](README.ja.md)

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![OpenSpec](https://img.shields.io/badge/OpenSpec-spec--driven-blue)](https://github.com/Fission-AI/OpenSpec)
[![Claude Code Workflows](https://img.shields.io/badge/Claude%20Code-Workflows-8A2BE2)](https://code.claude.com)
[![Claude Opus](https://img.shields.io/badge/Claude%20Opus-4.7%20%2F%204.8%2B-orange.svg)](https://www.anthropic.com)

Multi-agent **parallel & verified** OpenSpec workflow — a drop-in enhancement that turbocharges the standard `spec-driven` flow with Claude Code Workflows, **without forking any OpenSpec skill**.

> **What this is:** a customization built specifically for **Claude Code's Workflow** capability (the dynamic multi-agent orchestration engine). It assumes you run Claude Code on a model that supports Workflows — **use Claude Opus 4.7 / 4.8 or newer** (the Workflow capability landed with the Opus 4.8 generation; 4.7 is the minimum recommended floor). On older models the orchestration is unavailable and apply falls back to the stock serial flow.

It plugs into three seams of the OpenSpec lifecycle:

| Stage | Engine | What you get |
|---|---|---|
| **propose** | `opsx-propose-deep` | Parallel research fan-out (web + codebase + prior-change archive) → a `research-brief.md`, then **testable** specs and **Track-annotated** tasks |
| **apply** | `opsx-apply-tracks` | Tasks partitioned into independent **Tracks**, each implemented in its own **git worktree in parallel** (≤16), then merged, build-verified, repaired, and cleaned up. Idempotent resume via the `[x]` ledger |
| **verify** | `opsx-verify` | Every spec requirement proved via static triage + high-risk dynamic/adversarial refutation; findings routed three ways. Folded into apply as a completion gate |

Built for changes that are **wide** — think 60–80 tasks — where serial `apply` is the bottleneck.

---

## Quick install

From the root of an existing OpenSpec project:

```bash
curl -fsSL https://raw.githubusercontent.com/Xeonice/opsx-turbo/main/install.sh | bash
```

That drops the schema override into `openspec/schemas/` and the engines into `.claude/workflows/`, then validates. No skill edits, no config changes. Manual steps are in [Install](#install) below.

**Uninstall** — one line, reverses everything:

```bash
curl -fsSL https://raw.githubusercontent.com/Xeonice/opsx-turbo/main/uninstall.sh | bash
```

(or just `rm -rf openspec/schemas/spec-driven .claude/workflows/opsx-*.js` — the built-in schema re-resolves automatically). The uninstaller only removes opsx-turbo's own files and leaves your generated artifacts untouched.

---

## How it works (two layers, one principle)

```
Stock OpenSpec skills (propose / apply / archive)   ← UNTOUCHED, generic executors
        │ call `openspec instructions <id>`
        ▼
openspec/schemas/spec-driven/schema.yaml            ← THIS repo's schema override
   • proposal.instruction  → run opsx-propose-deep, write research-brief.md
   • tasks.instruction + template → Track format
   • apply.instruction → STAGE 1 parallel apply, STAGE 2 verify gate
        │ instruction text tells the agent to run:
        ▼
.claude/workflows/*.js                              ← THIS repo's orchestration engines
```

The **principle**: the schema is the sanctioned customization seam. OpenSpec skills only read `instruction` text from the schema and execute it — so changing *behavior* means changing the *schema*, never forking a skill. The Workflow `.js` files are the engines the instruction text invokes. See [`workflows/WIRING.md`](workflows/WIRING.md) for the full wiring.

> **Boundary:** these workflows are *executors and verifiers* of specs, never *decision-makers*. They read/write artifacts and code only; the `openspec` CLI, schema engine, and dependency graph are not modified. `research-brief.md` and `verification-report.md` are side-car files, not tracked artifacts — so the artifact dependency graph is unchanged and existing changes still validate.

---

## Requirements

- [OpenSpec](https://github.com/Fission-AI/OpenSpec) CLI (`npm i -g @fission-ai/openspec`), v1.2+.
- [Claude Code](https://code.claude.com) with the **Workflow** capability — a **Max / Team / Enterprise** plan (Pro is not supported).
- **Claude Opus 4.7 / 4.8 or newer.** The Workflow (dynamic multi-agent orchestration) capability this repo is built around requires the Opus 4.8 generation; 4.7 is the recommended minimum. On older models or when Workflow is unavailable, apply falls back to the stock serial flow, which is always correct.
- `git` initialized in your repo **before** you start the Claude Code session (see the hard prerequisites below).

---

## Install

From your target project root:

```bash
# 1. Schema override — shadows the built-in spec-driven schema project-locally
mkdir -p openspec/schemas
cp -R /path/to/opsx-turbo/schemas/spec-driven openspec/schemas/spec-driven

# 2. Workflow engines
mkdir -p .claude/workflows
cp /path/to/opsx-turbo/workflows/opsx-*.js .claude/workflows/
cp /path/to/opsx-turbo/workflows/WIRING.md .claude/workflows/README.md

# 3. Verify the schema resolves from your project and is valid
openspec schema which spec-driven      # Source should be: project
openspec schema validate spec-driven   # ✓ Schema 'spec-driven' is valid
```

That's it — no skill edits, no config changes. `openspec instructions apply` should now return the two-stage (parallel + verify) flow.

> Prefer a clean fork instead of copying? `openspec schema fork spec-driven spec-driven` scaffolds the override for you; then replace its `schema.yaml` + `templates/` with this repo's.

---

## Usage — you keep using `/opsx:*`

You **never call the workflows directly** in day-to-day work. Use the normal commands; the schema triggers the engines automatically:

```
/opsx:explore <idea>     # think (unchanged)
/opsx:propose <idea>     # auto-runs opsx-propose-deep: 3-route research → 4 artifacts (Track-annotated)
/opsx:apply              # auto two-stage:
                         #   STAGE 1: ≥12 pending tasks & worktree available → opsx-apply-tracks (parallel)
                         #            otherwise → serial (always-correct fallback)
                         #   STAGE 2: opsx-verify gate — change isn't "done" until pass:true
/opsx:archive            # archive (unchanged; verify is folded into apply)
```

### The Track format (in `tasks.md`)

```
## N. Track: <kebab-name> (depends: <track>|none)

- [ ] N.Y <task>
```

- Each numbered group is a parallel **Track**; tasks within a track run serially in order.
- Cross-track dependencies go in `depends`, never inside a task line.
- Independent tracks (disjoint files) run in parallel worktrees at apply time.
- `propose` emits a best-effort **draft**; `apply` **corrects** it against real file coupling and pulls shared-file tasks into a serial integration track.

### Running an engine manually (debugging / iteration)

Invoke by **scriptPath** (not by name — see prerequisite #2) with args:

```
opsx-propose-deep  args = { changeName, changeDir, idea }
opsx-apply-tracks  args = { changeName, changeDir, buildCmd? }   # buildCmd optional; auto-detected if omitted
opsx-verify        args = { changeName, changeDir }
```

---

## Two hard prerequisites (learned the hard way)

1. **`git init` before the session starts.** Worktree isolation reads the git state at *session start* — running `git init` mid-session is **not** picked up, and parallel apply silently degrades to serial. Initialize git (or configure `WorktreeCreate`/`WorktreeRemove` hooks in `settings.json`) before launching Claude Code.
2. **Restart the session after editing `*.js`.** Invoking a saved workflow by **name** uses the script cached at session start. Edits to `.claude/workflows/*.js` only take effect via **`scriptPath`** or a session restart.

---

## Tuning

- **Parallel threshold** — `APPLY_PARALLEL_THRESHOLD = 12` in `opsx-apply-tracks.js` (mirrored in the schema's `apply.instruction`). Below it, apply runs serially. Raise it if small changes shouldn't pay workflow overhead.
- **Repair budget** — `MAX_REPAIR_ROUNDS = 3` in `opsx-apply-tracks.js`: max build-fix rounds before surfacing failure.
- **Verify lenses** — the `LENSES` array in `opsx-verify.js` (correctness / boundary / data-integrity / reproducibility / cross-track-integration). A requirement is verified only if it survives refutation by a majority.

---

## Honest-success & cleanup guarantees

`opsx-apply-tracks` reports `success: true` only when **all** hold: green build, no failed tracks, and an empty `[x]` ledger. A green build alone is not success. After a clean run it prunes the isolation worktrees (`.claude/worktrees/`) and `worktree-*` branches; on failure it leaves them for inspection. If a run is killed before the cleanup phase, prune manually:

```bash
git worktree remove --force <path> && git worktree prune && git branch -D worktree-*
```

---

## Validation

This pipeline was dry-run end-to-end on a throwaway documentation change: `propose-deep` (8 agents, 3 research routes, 4 artifacts) → `apply-tracks` (two tracks in isolated worktrees merged to main; honest `success:true`) → `verify` (11/11 requirements met, `pass:true`). Several real bugs surfaced and were fixed in the process (false-success gate, stale ledger, skipped `design` artifact, worktree cleanup).

## 🚩 Community

Thanks to the **LinuxDo** community for the support!

[![Community](https://img.shields.io/badge/Community-LINUXDO-blue?style=for-the-badge)](https://linux.do)

## License

MIT
