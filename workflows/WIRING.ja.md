# OpenSpec × Claude Code Workflows

[English](WIRING.md) · [中文](WIRING.zh-CN.md) · **日本語**

このリポジトリは、標準の OpenSpec フローを 3 つの接続点でマルチエージェントの Workflow オーケストレーションにより強化します。**いずれの OpenSpec スキルもフォークすることなく**実現しています。すべての挙動の変更はプロジェクトローカルの schema オーバーライド内に存在し、ここにある 3 つの `.js` ファイルが、それが呼び出すエンジンです。

## どのように接続されているか（2 層構成）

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

schema オーバーライドは `openspec schema fork spec-driven spec-driven` で作成されました。ロールバック = `openspec/schemas/spec-driven/` を削除する（built-in が再解決されます）＋これらのファイルを削除する。

## 3 つの workflow

| ファイル | スラッシュコマンド | フェーズ | 何をするか |
|---|---|---|---|
| `opsx-propose-deep.js` | `/opsx-propose-deep` | propose | 並列リサーチのファンアウト（web ＋ コードベース ＋ archive）→ `research-brief.md`、続いてテスト可能な spec ＋ Track 注釈付き tasks |
| `opsx-apply-tracks.js` | `/opsx-apply-tracks` | apply | 正しい track 分割 → worktree で隔離された並列 track（≤16）→ 統合マージ → build verify ＋ 範囲を限定した修復 → クリーンアップ（マージ済み worktree を整理）。`[x]` 台帳による冪等な再開。誠実な `success` ゲート（グリーンな build ＋ track 失敗なし ＋ 空の台帳） |
| `opsx-verify.js` | `/opsx-verify` | verify | 要件の列挙 → 静的トリアージ → 高リスク項目の動的検証 ＋ 多様な観点からの反証 → 三方向のルーティング（未充足→tasks、欠陥→design、充足→`verification-report.md`） |

3 つすべては `args: { changeName, changeDir, ... }` で呼び出されます。

## Track format（`tasks.md` 内）

```
## N. Track: <kebab-name> (depends: <track>|none)

- [ ] N.Y <task>
```

- 番号付きの各グループは並列の **Track** です。track 内のタスクは順番どおりに直列で実行されます。
- track をまたぐ依存関係は `depends` に記述し、タスク行の中には決して書きません。
- 独立した track（ファイルが互いに重ならないもの）は、apply 時に並列の worktree で実行されます。
- `propose` はベストエフォートの DRAFT を出力します。`apply` がそれを実際のファイル結合に照らして修正します。

## しきい値とフォールバック

- `APPLY_PARALLEL_THRESHOLD = 12`（`opsx-apply-tracks.js` 内にあり、`apply.instruction` にも反映されています）。
- しきい値を下回る場合、または Workflow 機能が利用できない場合、apply は直列で実行されます。これが常に正しいフォールバックです。Workflow には Max/Team/Enterprise プランが必要です。

## 境界

Workflow は **spec の executor/verifier** であり、決して意思決定者ではありません。アーティファクトとコードの読み書きのみを行います。`openspec` CLI、schema エンジン、依存関係グラフは変更されません。`research-brief.md` と `verification-report.md` はサイドカーファイルであり、追跡対象のアーティファクトではありません。そのため、アーティファクトの依存関係グラフは変更されず、既存の change も引き続き検証に通ります。
