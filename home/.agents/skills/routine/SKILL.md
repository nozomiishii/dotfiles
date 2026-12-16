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
  App["1. 実行先アプリと内容を決める"] --> Body["2. .routines/<名前>/ROUTINE.md を PR で更新"]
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

- 実行先や同期対象は [各 AI とのコミュニケーション方法](https://github.com/nozomiishii/brain/blob/main/brain/main/%E5%90%84AI%E3%81%A8%E3%81%AE%E3%82%B3%E3%83%9F%E3%83%A5%E3%83%8B%E3%82%B1%E3%83%BC%E3%82%B7%E3%83%A7%E3%83%B3%E6%96%B9%E6%B3%95.md) の「利用中」にあるアプリから選ぶ。「停止中」のアプリは新規作成や更新案内の対象外とし、移行や削除が必要なときは利用中アプリへの移行先または手順ファイル削除の要否を確認する。
- 実行先が未指定のときは、ファイルを作る前にユーザーへ確認する。
- 1 回きりのリマインドや一時タイマーは `.routines/` に置かず、アプリ側だけで管理する。

## `.routines/` の置き方

Skill と同じ「1 ルーティン = 1 フォルダ」で管理する。frontmatter や固定テンプレートは使わず、スケジュール・モデル・コネクタは実行アプリ側で持つ。

```text
.routines/
  README.md                        ← GitHub issue を作る定期実行の共通ルール
  docs/ルーティンの編集方針.md       ← issue 本文の文体と構成
  <ルーティン名>/
    ROUTINE.md                     ← 手順本体（ゴール・条件・出力）
    <付属ファイルや参照資料>        ← 必要なときだけ同居させる
```

- フォルダ名は小文字 kebab-case（例: `weekly-cloudflare-news`・`daily-purchase-notes`）にする。
- 特定アプリの運用手順は `apps/<アプリ>/docs/`、特定アプリの固有機能に依存する手順はそのアプリ固有の置き場（例: Grok Bot は `.grokbot/routines/`）に置く。
- アプリ側の指示欄には手順ファイルを読む 1 文だけを書く（例: `nozomiishii/brain の .routines/<ルーティン名>/ROUTINE.md を読み、そのとおりに実行する。`）。既存の登録済み指示文も同じ意味の 1 文なら文言差だけで書き直さない。
- GitHub issue を作る定期実行は `.routines/README.md` と `.routines/docs/ルーティンの編集方針.md` に従う。

## 運用のルール

- 事前確認: 依頼から読み取れない項目（ゴール・成果物・実行先・頻度と時刻・対象リポジトリ・既存との重複）だけ確認し、計画を合意してから作る。既存を変える前はアプリ側の現行設定と次回実行時刻を取得し、取得できなければ変更しない。
  - 時刻の指定がなければ `05:00 JST` を既定にする（質問せず完了報告へ記載する）。
- 片側だけ更新しない: アプリ側を読み書きできないときは作業を止めて報告する。
- 追加・変更は 2 段階: 先に `nozomiishii/brain` へ PR を出して `main` へ反映し、マージ後の別の実行でアプリ側を登録・更新する。同じ実行で続けない。
  - 新規追加 PR のタイトルは `feat: add <name> routine`、本文は日本語にする。
  - `main` に無い内容や合意と食い違う内容でアプリ側を触らない。
- 削除は逆順: 先にアプリ側の定期実行を消してから、`.routines/<名前>/` を消す PR を出す。削除 PR マージ前はその項目を差分に含めない。
  - アプリ側をエージェントから消せない場合は、対象名と管理画面を案内してユーザーに削除してもらう。
- 最後は一覧で確認: `main` の手順ファイル（`.routines/`・`apps/<アプリ>/docs/` 等）と対象アプリの登録内容（名前・参照パス・対象リポジトリ）を照合し、スケジュール等のアプリ側設定とあわせて表で示す。差分があれば勝手に上書きせず確認する。
