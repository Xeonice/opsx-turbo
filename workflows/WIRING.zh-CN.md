# OpenSpec × Claude Code Workflows

[English](WIRING.md) · **中文** · [日本語](WIRING.ja.md)

本仓库在三个接缝处用多智能体的 Workflow 编排增强了原生的 OpenSpec 流程——**而无需 fork 任何 OpenSpec skill**。所有行为变更都存在于一个项目本地的 schema 覆盖中；这里的三个 `.js` 文件就是它所调用的引擎。

## 接线方式（两层）

```
Stock skills (openspec-propose / apply / archive)   ← UNTOUCHED, generic executors
        │ call `openspec instructions <id>`
        ▼
openspec/schemas/spec-driven/schema.yaml            ← project override (shadows built-in)
   • proposal.instruction  → run opsx-propose-deep, write research-brief.md
   • tasks.instruction + template → Track format
   • apply.instruction → STAGE 1 parallel apply, STAGE 2 verify gate
        │ instruction text tells the agent to run:
        ▼
.claude/workflows/*.js                              ← orchestration engines (this dir)
```

该 schema 覆盖是通过 `openspec schema fork spec-driven spec-driven` 创建的。
回滚 = 删除 `openspec/schemas/spec-driven/`（内置项会重新解析）+ 移除这些文件。

## 三个 workflow

| 文件 | Slash command | 阶段 | 作用 |
|---|---|---|---|
| `opsx-propose-deep.js` | `/opsx-propose-deep` | propose | 并行研究扇出（web + 代码库 + archive）→ `research-brief.md`，随后生成可测试的 spec + 带 Track 标注的 task |
| `opsx-apply-tracks.js` | `/opsx-apply-tracks` | apply | 校正 track 划分 → 并行的、worktree 隔离的 track（≤16）→ 集成合并 → build 校验 + 有界修复 → 清理（裁剪已合并的 worktree）。通过 `[x]` 账本实现幂等恢复；诚实的 `success` 门控（build 通过 + 无 track 失败 + 账本为空） |
| `opsx-verify.js` | `/opsx-verify` | verify | 枚举需求 → 静态分诊 → 高风险动态校验 + 多视角反驳 → 三路路由（未满足→tasks，缺陷→design，已满足→`verification-report.md`） |

这三者都以 `args: { changeName, changeDir, ... }` 的形式被调用。

## Track 格式（位于 `tasks.md` 中）

```
## N. Track: <kebab-name> (depends: <track>|none)

- [ ] N.Y <task>
```

- 每个带编号的分组都是一个并行的 **Track**；track 内部的 task 按顺序串行执行。
- 跨 track 的依赖写在 `depends` 中，绝不写在某条 task 行里。
- 相互独立的 track（文件互不相交）会在 apply 时于并行的 worktree 中运行。
- `propose` 给出一个尽力而为的 DRAFT；`apply` 会根据真实的文件耦合关系对其进行校正。

## 阈值与回退

- `APPLY_PARALLEL_THRESHOLD = 12`（位于 `opsx-apply-tracks.js`，并在 `apply.instruction` 中镜像）。
- 当低于该阈值，或 Workflow 能力不可用时，apply 会串行运行——这是始终正确的回退方案。Workflow 需要 Max/Team/Enterprise 套餐。

## 边界

Workflow 是 **spec 的执行者/校验者**，绝不是决策者。它们只读写工件和代码；`openspec` CLI、schema 引擎以及依赖图都不会被修改。
`research-brief.md` 和 `verification-report.md` 是附属（side-car）文件，并非受追踪的工件——因此工件依赖图保持不变，已有的 change 仍能通过校验。
