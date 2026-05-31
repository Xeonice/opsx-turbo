# opsx-turbo

[English](README.md) · [中文](README.zh-CN.md) · **日本語**

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![OpenSpec](https://img.shields.io/badge/OpenSpec-spec--driven-blue)](https://github.com/Fission-AI/OpenSpec)
[![Claude Code Workflows](https://img.shields.io/badge/Claude%20Code-Workflows-8A2BE2)](https://code.claude.com)
[![Claude Opus](https://img.shields.io/badge/Claude%20Opus-4.7%20%2F%204.8%2B-orange.svg)](https://www.anthropic.com)

マルチエージェントによる**並列かつ検証済み**の OpenSpec ワークフロー — 標準の `spec-driven` フローを Claude Code Workflows でターボ加速する、差し込み型の拡張機能です。**いかなる OpenSpec skill もフォークすることなく**実現します。

> **これは何か:** Claude Code の **Workflow** 機能（動的なマルチエージェントのオーケストレーションエンジン）専用に作られたカスタマイズです。Workflows をサポートするモデル上で Claude Code を実行していることを前提としています。**Claude Opus 4.7 / 4.8 以降を使用してください**（Workflow 機能は Opus 4.8 世代で登場しました。4.7 が推奨される最低ラインです）。それより古いモデルではオーケストレーションが利用できず、apply は標準のシリアル（逐次）フローにフォールバックします。

これは OpenSpec ライフサイクルの 3 つの接合点（seam）に差し込まれます。

| ステージ | エンジン | 得られるもの |
|---|---|---|
| **propose** | `opsx-propose-deep` | 並列リサーチのファンアウト（web + コードベース + 過去の変更アーカイブ）→ `research-brief.md`、続いて**テスト可能（testable）な**仕様（schema）と **Track 注釈付き**のタスク |
| **apply** | `opsx-apply-tracks` | タスクを独立した **Track** に分割し、それぞれを自身の **git worktree 内で並列**に実装（≤16）した後、マージ、ビルド検証、修復、クリーンアップを行います。`[x]` 台帳（ledger）による冪等な再開（idempotent resume）が可能 |
| **verify** | `opsx-verify` | すべての仕様（schema）要件を、静的トリアージ + 高リスク項目の動的・敵対的（adversarial）反証によって証明します。検出結果は 3 つの経路に振り分けられます。apply に完了ゲートとして組み込まれています |

**幅広い（wide）**変更 — 60〜80 タスクを想定 — のために作られています。そのような場面ではシリアルな `apply` がボトルネックになります。

---

## クイックインストール

既存の OpenSpec プロジェクトのルートから実行します。

```bash
curl -fsSL https://raw.githubusercontent.com/Xeonice/opsx-turbo/main/install.sh | bash
```

これにより schema のオーバーライドが `openspec/schemas/` に、エンジンが `.claude/workflows/` に配置され、その後に検証が行われます。skill の編集も config の変更も不要です。手動での手順は下記の [Install](#install) を参照してください。

**アンインストール** — 1 行で、すべてを元に戻します。

```bash
curl -fsSL https://raw.githubusercontent.com/Xeonice/opsx-turbo/main/uninstall.sh | bash
```

（あるいは単に `rm -rf openspec/schemas/spec-driven .claude/workflows/opsx-*.js` でも構いません — 組み込みの schema が自動的に再解決されます）。アンインストーラーは opsx-turbo 自身のファイルのみを削除し、生成された成果物はそのまま残します。

---

## どのように動くのか（2 つのレイヤー、1 つの原則）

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

**原則**: schema こそが公式に認められたカスタマイズの接合点（seam）です。OpenSpec skill は schema から `instruction` テキストを読み取って実行するだけです。したがって*振る舞い*を変えるとは*schema*を変えることであり、skill をフォークすることは決してありません。Workflow の `.js` ファイルは、instruction テキストが呼び出すエンジンです。配線（wiring）の全体については [`workflows/WIRING.ja.md`](workflows/WIRING.ja.md) を参照してください。

> **境界（Boundary）:** これらの workflow は仕様（schema）の*実行者であり検証者*であって、決して*意思決定者*ではありません。成果物とコードの読み書きのみを行います。`openspec` CLI、schema エンジン、依存グラフは変更しません。`research-brief.md` と `verification-report.md` はサイドカー（side-car）ファイルであり、追跡される成果物ではありません — そのため成果物の依存グラフは変わらず、既存の変更も引き続き検証を通過します。

---

## 要件

- [OpenSpec](https://github.com/Fission-AI/OpenSpec) CLI（`npm i -g @fission-ai/openspec`）、v1.2 以上。
- **Workflow** 機能を備えた [Claude Code](https://code.claude.com) — **Max / Team / Enterprise** プラン（Pro はサポートされていません）。
- **Claude Opus 4.7 / 4.8 以降。** 本リポジトリが前提とする Workflow（動的なマルチエージェントのオーケストレーション）機能は Opus 4.8 世代を必要とします。4.7 が推奨される最低ラインです。それより古いモデルや Workflow が利用できない場合、apply は標準のシリアルフローにフォールバックします。これは常に正しく動作します。
- Claude Code セッションを開始する**前に**、リポジトリで `git` が初期化されていること（下記のハードな前提条件を参照）。

---

## Install

ターゲットとするプロジェクトのルートから実行します。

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

これで完了です — skill の編集も config の変更も不要です。`openspec instructions apply` が、2 段階（並列 + verify）のフローを返すようになっているはずです。

> コピーするのではなく、クリーンなフォークを好みますか？ `openspec schema fork spec-driven spec-driven` がオーバーライドの雛形を作ってくれます。その後、生成された `schema.yaml` と `templates/` を本リポジトリのものに置き換えてください。

---

## 使い方 — あなたは引き続き `/opsx:*` を使う

日々の作業で **workflow を直接呼び出すことは決してありません**。通常のコマンドを使えば、schema が自動的にエンジンをトリガーします。

```
/opsx:explore <idea>     # think (unchanged)
/opsx:propose <idea>     # auto-runs opsx-propose-deep: 3-route research → 4 artifacts (Track-annotated)
/opsx:apply              # auto two-stage:
                         #   STAGE 1: ≥12 pending tasks & worktree available → opsx-apply-tracks (parallel)
                         #            otherwise → serial (always-correct fallback)
                         #   STAGE 2: opsx-verify gate — change isn't "done" until pass:true
/opsx:archive            # archive (unchanged; verify is folded into apply)
```

### Track 形式（`tasks.md` 内）

```
## N. Track: <kebab-name> (depends: <track>|none)

- [ ] N.Y <task>
```

- 番号付きの各グループが並列の **Track** です。track 内のタスクは順序どおりシリアルに実行されます。
- Track をまたぐ依存関係は `depends` に書きます。決してタスク行の中には書きません。
- 独立した track（ファイルが重ならないもの）は、apply 時に並列の worktree で実行されます。
- `propose` はベストエフォートの**ドラフト**を出力します。`apply` はそれを実際のファイル結合に照らして**修正（corrects）**し、共有ファイルのタスクをシリアルな統合 track に引き寄せます。

### エンジンを手動で実行する（デバッグ / イテレーション）

引数を伴い、**scriptPath** で呼び出します（名前ではありません — 前提条件 #2 を参照）。

```
opsx-propose-deep  args = { changeName, changeDir, idea }
opsx-apply-tracks  args = { changeName, changeDir, buildCmd? }   # buildCmd optional; auto-detected if omitted
opsx-verify        args = { changeName, changeDir }
```

---

## 2 つのハードな前提条件（痛い目を見て学んだこと）

1. **セッション開始前に `git init` する。** worktree の分離（isolation）は*セッション開始時点*の git 状態を読み取ります — セッションの途中で `git init` を実行しても**反映されず**、並列 apply は静かにシリアルへ縮退します。Claude Code を起動する前に git を初期化（または `settings.json` で `WorktreeCreate` / `WorktreeRemove` フックを設定）してください。
2. **`*.js` を編集したらセッションを再起動する。** 保存済みの workflow を**名前**で呼び出すと、セッション開始時にキャッシュされたスクリプトが使われます。`.claude/workflows/*.js` への編集は、**`scriptPath`** 経由またはセッションの再起動によってのみ反映されます。

---

## チューニング

- **並列のしきい値（Parallel threshold）** — `opsx-apply-tracks.js` 内の `APPLY_PARALLEL_THRESHOLD = 12`（schema の `apply.instruction` にもミラーされています）。これを下回ると apply はシリアルに実行されます。小さな変更で workflow のオーバーヘッドを払いたくない場合は、この値を上げてください。
- **修復の予算（Repair budget）** — `opsx-apply-tracks.js` 内の `MAX_REPAIR_ROUNDS = 3`: 失敗を表面化させるまでのビルド修正の最大ラウンド数。
- **Verify のレンズ（Verify lenses）** — `opsx-verify.js` 内の `LENSES` 配列（correctness / boundary / data-integrity / reproducibility / cross-track-integration）。要件は、過半数による反証に耐えた場合にのみ検証済みとみなされます。

---

## 正直な成功（Honest-success）とクリーンアップの保証

`opsx-apply-tracks` は、**すべて**が成立したときにのみ `success: true` を報告します。すなわち、グリーンなビルド、失敗した track がないこと、そして空の `[x]` 台帳（ledger）です。グリーンなビルドだけでは成功ではありません。クリーンに実行できた後は、分離用の worktree（`.claude/worktrees/`）と `worktree-*` ブランチを刈り取ります。失敗時は検査のためにそれらを残します。クリーンアップフェーズの前に実行が強制終了された場合は、手動で刈り取ってください。

```bash
git worktree remove --force <path> && git worktree prune && git branch -D worktree-*
```

---

## 検証（Validation）

このパイプラインは、使い捨てのドキュメント変更に対してエンドツーエンドでドライランされました。`propose-deep`（8 エージェント、3 つのリサーチ経路、4 成果物）→ `apply-tracks`（分離された worktree 内の 2 つの track を main にマージ。正直な `success:true`）→ `verify`（11/11 要件を満たし、`pass:true`）。その過程で、いくつかの実際のバグが表面化し修正されました（誤った成功ゲート、古い台帳、スキップされた `design` 成果物、worktree のクリーンアップ）。

## 🚩 コミュニティ

**LinuxDo** コミュニティのご支援に感謝します！

[![Community](https://img.shields.io/badge/Community-LINUXDO-blue?style=for-the-badge)](https://linux.do)

## ライセンス

MIT
