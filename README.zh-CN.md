# opsx-turbo

[English](README.md) · **中文** · [日本語](README.ja.md)

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![OpenSpec](https://img.shields.io/badge/OpenSpec-spec--driven-blue)](https://github.com/Fission-AI/OpenSpec)
[![Claude Code Workflows](https://img.shields.io/badge/Claude%20Code-Workflows-8A2BE2)](https://code.claude.com)
[![Claude Opus](https://img.shields.io/badge/Claude%20Opus-4.7%20%2F%204.8%2B-orange.svg)](https://www.anthropic.com)

多智能体（multi-agent）**并行且经过验证**的 OpenSpec 工作流——一个即插即用的增强方案，借助 Claude Code Workflows 为标准的 `spec-driven` 流程注入强劲动力，**无需 fork 任何 OpenSpec skill**。

> **这是什么：** 一项专门为 **Claude Code 的 Workflow** 能力（动态多智能体编排引擎）打造的定制方案。它假设你在一个支持 Workflows 的模型上运行 Claude Code——**请使用 Claude Opus 4.7 / 4.8 或更新的版本**（Workflow 能力随 Opus 4.8 这一代落地；4.7 是建议的最低底线）。在更旧的模型上，编排能力不可用，apply 会回退到原生的串行流程。

它接入 OpenSpec 生命周期的三个衔接点：

| 阶段 | 引擎 | 你将获得 |
|---|---|---|
| **propose** | `opsx-propose-deep` | 并行研究扇出（fan-out，覆盖 web + 代码库 + 历史 change 归档）→ 一份 `research-brief.md`，随后产出**可测试的** specs 与**带 Track 标注的** tasks |
| **apply** | `opsx-apply-tracks` | tasks 被划分为相互独立的 **Track**，每个 Track 在各自的 **git worktree 中并行实现**（≤16），随后合并、构建验证、修复并清理。通过 `[x]` 账本（ledger）实现幂等恢复 |
| **verify** | `opsx-verify` | 每条 spec 需求都通过静态分诊（triage）+ 高风险动态/对抗式反驳得到证明；发现项按三个方向分流路由。作为完成关卡（gate）折入 apply |

专为**宽幅**的 change 而设计——比如 60–80 个 tasks——在这种场景下串行的 `apply` 正是瓶颈所在。

---

## 快速安装

在一个已有的 OpenSpec 项目根目录下：

```bash
curl -fsSL https://raw.githubusercontent.com/Xeonice/opsx-turbo/main/install.sh | bash
```

这会把 schema 覆盖文件放入 `openspec/schemas/`，把引擎放入 `.claude/workflows/`，然后进行校验。无需改动 skill，无需改动配置。手动步骤见下方 [Install](#install)。

**卸载**——一行命令，撤销一切：

```bash
curl -fsSL https://raw.githubusercontent.com/Xeonice/opsx-turbo/main/uninstall.sh | bash
```

（或者直接 `rm -rf openspec/schemas/spec-driven .claude/workflows/opsx-*.js`——内置 schema 会自动重新解析）。卸载脚本只移除 opsx-turbo 自身的文件，不会触碰你生成的产物。

---

## 工作原理（两层，一条原则）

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

这条**原则**是：schema 才是受认可的定制衔接点。OpenSpec skills 只会从 schema 读取 `instruction` 文本并执行它——所以改变*行为*意味着改变 *schema*，而绝不是 fork 一个 skill。Workflow 的 `.js` 文件就是 instruction 文本所调用的引擎。完整的接线方式见 [`workflows/WIRING.zh-CN.md`](workflows/WIRING.zh-CN.md)。

> **边界：** 这些 workflow 是 specs 的*执行者与验证者*，绝不是*决策者*。它们只读写产物和代码；`openspec` CLI、schema 引擎以及依赖图都不会被修改。`research-brief.md` 和 `verification-report.md` 是旁挂（side-car）文件，并非被追踪的产物——因此产物依赖图保持不变，已有的 change 仍然能通过校验。

---

## 环境要求

- [OpenSpec](https://github.com/Fission-AI/OpenSpec) CLI（`npm i -g @fission-ai/openspec`），v1.2+。
- 具备 **Workflow** 能力的 [Claude Code](https://code.claude.com)——需要 **Max / Team / Enterprise** 套餐（不支持 Pro）。
- **Claude Opus 4.7 / 4.8 或更新版本。** 本仓库所围绕构建的 Workflow（动态多智能体编排）能力要求 Opus 4.8 这一代；4.7 是建议的最低值。在更旧的模型上，或当 Workflow 不可用时，apply 会回退到原生的串行流程，而该流程始终是正确的。
- 在你启动 Claude Code 会话**之前**，仓库中已 `git` 初始化（见下方的硬性前置条件）。

---

## Install

在你的目标项目根目录下：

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

就是这样——无需改动 skill，无需改动配置。`openspec instructions apply` 现在应当返回两阶段（并行 + 验证）流程。

> 更想要一个干净的 fork 而不是直接复制？`openspec schema fork spec-driven spec-driven` 会替你搭好覆盖文件的骨架；之后再用本仓库的 `schema.yaml` + `templates/` 替换其中的内容。

---

## 用法——你仍然继续使用 `/opsx:*`

在日常工作中，你**从不直接调用这些 workflow**。照常使用普通命令；schema 会自动触发引擎：

```
/opsx:explore <idea>     # think (unchanged)
/opsx:propose <idea>     # auto-runs opsx-propose-deep: 3-route research → 4 artifacts (Track-annotated)
/opsx:apply              # auto two-stage:
                         #   STAGE 1: ≥12 pending tasks & worktree available → opsx-apply-tracks (parallel)
                         #            otherwise → serial (always-correct fallback)
                         #   STAGE 2: opsx-verify gate — change isn't "done" until pass:true
/opsx:archive            # archive (unchanged; verify is folded into apply)
```

### Track 格式（位于 `tasks.md` 中）

```
## N. Track: <kebab-name> (depends: <track>|none)

- [ ] N.Y <task>
```

- 每个带编号的分组都是一个并行的 **Track**；同一个 track 内部的 tasks 按顺序串行执行。
- 跨 track 的依赖写在 `depends` 里，绝不写在某一行 task 之内。
- 相互独立的 track（涉及不相交的文件）在 apply 时会运行于并行的 worktree 中。
- `propose` 产出的是尽力而为的**草稿（draft）**；`apply` 会依据真实的文件耦合关系**修正**它，并把涉及共享文件的 tasks 收拢进一个串行的集成 track。

### 手动运行某个引擎（调试 / 迭代）

通过 **scriptPath** 调用（而不是按名称——见前置条件 #2），并带上参数：

```
opsx-propose-deep  args = { changeName, changeDir, idea }
opsx-apply-tracks  args = { changeName, changeDir, buildCmd? }   # buildCmd optional; auto-detected if omitted
opsx-verify        args = { changeName, changeDir }
```

---

## 两条硬性前置条件（用血泪换来的经验）

1. **在会话开始之前执行 `git init`。** worktree 隔离读取的是*会话开始时*的 git 状态——在会话中途运行 `git init` **不会**被识别，并行 apply 会悄无声息地降级为串行。请在启动 Claude Code 之前初始化 git（或在 `settings.json` 中配置 `WorktreeCreate`/`WorktreeRemove` 钩子）。
2. **编辑 `*.js` 之后重启会话。** 按**名称**调用一个已保存的 workflow，使用的是会话开始时缓存的脚本。对 `.claude/workflows/*.js` 的编辑只有通过 **`scriptPath`** 或重启会话才会生效。

---

## 调优

- **并行阈值** —— `opsx-apply-tracks.js` 中的 `APPLY_PARALLEL_THRESHOLD = 12`（在 schema 的 `apply.instruction` 中有同步镜像）。低于该值时，apply 串行运行。如果不希望小型 change 也承担 workflow 的开销，可以调高它。
- **修复预算** —— `opsx-apply-tracks.js` 中的 `MAX_REPAIR_ROUNDS = 3`：在暴露失败之前最多进行多少轮构建修复。
- **验证视角（lenses）** —— `opsx-verify.js` 中的 `LENSES` 数组（correctness / boundary / data-integrity / reproducibility / cross-track-integration）。一条需求只有在经受住多数视角的反驳后才算被验证。

---

## 诚实成功（honest-success）与清理保证

`opsx-apply-tracks` 仅在**所有**条件都成立时才报告 `success: true`：构建通过（green build）、没有失败的 track，以及一个空的 `[x]` 账本。仅靠构建通过并不等于成功。在一次干净的运行之后，它会清剪隔离用的 worktree（`.claude/worktrees/`）和 `worktree-*` 分支；在失败时则保留它们以供检查。如果某次运行在清理阶段之前被杀掉，请手动清剪：

```bash
git worktree remove --force <path> && git worktree prune && git branch -D worktree-*
```

---

## 验证

这条流水线曾在一个用完即弃的文档类 change 上做过端到端的试运行（dry-run）：`propose-deep`（8 个 agent，3 条研究路线，4 份产物）→ `apply-tracks`（两个 track 在隔离的 worktree 中实现并合并到 main；诚实的 `success:true`）→ `verify`（11/11 条需求满足，`pass:true`）。期间浮现并修复了若干真实 bug（虚假成功关卡、过期账本、被跳过的 `design` 产物、worktree 清理）。

## 🚩 友情链接

感谢 **LinuxDo** 社区的支持！

[![社区](https://img.shields.io/badge/社区-LINUXDO-blue?style=for-the-badge)](https://linux.do)

## License

MIT
