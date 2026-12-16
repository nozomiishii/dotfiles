---
name: routine
description: >-
  AI エージェントの定期実行タスク（ルーティン・スケジュール・オートメーション）を追加・変更・削除するとき、または nozomiishii/brain の .routines/ と各アプリの定期実行設定を同期・整合性確認するときに使う。1 回きりのリマインド・一時タイマーや、GitHub Actions・Cloudflare Workers・launchd などインフラ側の cron 設定は対象外。
argument-hint: "[routine-name 概要]（任意）"
---

# /routine

定期実行の本体（プロンプト・手順）を `nozomiishii/brain` の `.routines/` で git 管理し、実行アプリ側にはそのファイルを読む短い指示だけを登録して一致させる。

```mermaid
flowchart LR
  App["1. 実行先アプリを決める"] --> Body["2. .routines/ を PR で更新"]
  Body -->|"main マージ後"| Sync["3. アプリ側の設定を登録・同期"]
  Sync --> Check["4. 差分を一覧で確認"]
```

## アプリ別の対応表

アプリごとに呼び方が異なるため、どの言葉で依頼されても実行先に応じて対応づける。固有ルールがあるアプリは、作業を始める前にリンク先を読む。

| アプリ | 呼び方・機能名 | 実行場所 | 固有ルール |
| --- | --- | --- | --- |
| T3 Code | Scheduled tasks（`schedule_task`） | 常時起動マシン（Mac mini 等） | - |
| Antigravity | Automations / Scheduled Tasks（`/automation`） | ローカル / クラウド | - |
| Claude Code | Scheduled tasks / Routines（RemoteTrigger・`/schedule`） | クラウド / Desktop | [Claude Code](references/claude-code.md) |
| Codex | Automations / Scheduled tasks | クラウド / Desktop | - |
| Grok Bot | ルーティン（Routines） | クラウド | [Grok Bot](references/grok-bot.md) |
| Muse | Scheduled tasks / Routines | クラウド | - |

- 実行先が未指定のときは、ファイルを作る前にユーザーへ確認する。
- 1 回きりのリマインドや一時タイマーは `.routines/` に置かず、アプリ側だけで管理する。

## `.routines/` の置き方

手順の本体は `nozomiishii/brain` に置き、アプリ側の指示欄には手順ファイルを読む 1 文だけを書く（例: `nozomiishii/brain の <手順ファイルのパス> を読み、そのとおりに実行する。`）。既存の登録済み指示文も同じ意味の 1 文なら文言差だけで書き直さない。

| 置き場 | 用途 | ルール |
| --- | --- | --- |
| `.routines/<名前>.md` | GitHub issue を作る定期実行（4 型） | `.routines/README.md`・`.routines/docs/ルーティンの編集方針.md` に従い、`scripts/schemas/routines/routines.ts` で frontmatter を検証 |
| `.routines/<業務>/<名前>.md` | アプリ非依存の業務別手順（`dev/`・`events/`・`finance/`・`journaling/` 等） | frontmatter 不要。本文はゴール・条件・出力で書く |
| `apps/<アプリ>/docs/` | 特定アプリ（`morning-brief`・`food-db` 等）の運用手順 | 該当アプリの docs 規約に従う |

### `.routines/<名前>.md` の条件

直下に置くファイルは `.routines/_templates/` から型を選び、プレースホルダーを残さない。必須セクションを削るときは理由をユーザーと合意する。

- 型: `news`（情報収集）・`watch`（条件監視）・`audit`（定点監査）・`reminder`（手作業の催促）
- frontmatter: `name`・`type`・`repos`・`schedule` の 4 項目だけを書く（strict 検証のため `model`・`connectors`・`tags` 等は書かない）
- ファイル名と `name`: `<頻度>-<対象>`（小文字 kebab-case。頻度は `daily`・`weekly`・`biweekly`・`monthly`・`quarterly`・`biannual`）
  - `monthly` は JST 2〜28 日のうち既存と重ならない最小の日を選び、`monthly-<2桁の日>-<対象>`・`05:00 JST` にする
- `schedule`: UTC の 5 フィールド cron と JST コメント（既定は `05:00 JST`。UTC 換算時の -9 時間の日またぎに注意）
- `repos`: 対象リポジトリと `nozomiishii/brain` を含める

## 運用のルール

- 事前確認: 依頼から読み取れない項目（目的・成果物・実行先・頻度と時刻・対象リポジトリ・既存との重複）だけ確認して合意してから作る。既存を変える前はアプリ側の現行設定と次回実行時刻を取得し、取得できなければ変更しない。
- 片側だけ更新しない: アプリ側を読み書きできないときは作業を止めて報告する。
- 追加・変更は 2 段階: 先に `nozomiishii/brain` へ PR を出して `main` へ反映し、マージ後の別の実行でアプリ側を登録・更新する。同じ実行で続けない。
  - `.routines/<名前>.md` の新規追加 PR タイトルは `feat: add <name> routine prompt`、本文は日本語にする。
  - `main` に無い内容や合意と食い違う内容でアプリ側を触らない。
- 削除は逆順: 先にアプリ側の定期実行を消してから、`.routines/` のファイルを消す PR を出す。削除 PR マージ前はその項目を差分に含めない。
  - アプリ側をエージェントから消せない場合は、対象名と管理画面を案内してユーザーに削除してもらう。
- 最後は一覧で確認: 対象アプリの登録内容と `main` の `.routines/`（名前・スケジュール・参照パス・対象リポジトリ）を照合して表で示す。差分があれば勝手に上書きせず確認する。
