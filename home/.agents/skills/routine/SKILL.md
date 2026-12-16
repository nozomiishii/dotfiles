---
name: routine
description: >-
  AI エージェントの定期実行タスク（ルーティン・スケジュール・オートメーション）を追加・変更・削除するとき、または nozomiishii/brain の .routines/ と各アプリの定期実行設定を同期・整合性確認するときに使う。1 回きりのリマインド・一時タイマーや、GitHub Actions・Cloudflare Workers・launchd などインフラ側の cron 設定は対象外。
argument-hint: "[routine-name 概要]（任意）"
---

# /routine

定期実行の本体（プロンプトや手順）を `nozomiishii/brain` の `.routines/` で git 管理し、実行するアプリ側には手順ファイルを読む短い指示だけを登録して一致させる。片側だけ更新せず、アプリ側を読み書きできなければ停止する。

## 実行先アプリ

アプリごとに定期実行の呼び方が異なるため、どの言葉で依頼されても実行先に応じて対応づける。実行先アプリに固有ルールがある場合は、作業を始める前にリンク先を読んで従う。

| アプリ | 呼び方・機能名 | 実行場所 | 固有ルール |
| --- | --- | --- | --- |
| T3 Code | Scheduled tasks（`schedule_task`） | 常時起動マシン（Mac mini 等） | - |
| Antigravity | Automations / Scheduled Tasks（`/automation`） | ローカル / クラウド | - |
| Claude Code | Routines / Scheduled tasks（RemoteTrigger・`/schedule`） | クラウド / Desktop | [Claude Code 固有ルール](references/claude-code.md)（cloud trigger 対象） |
| Codex | Automations / Scheduled tasks | クラウド / Desktop | - |
| Grok Bot | ルーティン（Routines） | クラウド | `brain/GROKBOT.md` のルーティン規約に従い、一覧も更新する |
| Muse | Scheduled tasks / Routines | クラウド | - |

- どのアプリで動かすか指定がないときは、ファイル作成や登録の前に実行先をユーザーへ確認する。
- 1 回きりのリマインドや一時的なタイマーは `.routines/` に置かず、アプリ側の設定だけで管理する。

## `.routines/` の置き方

定期実行の本体は `nozomiishii/brain` の `.routines/` 配下にまとめる。

| 置き場 | 用途 | ルールと検証 |
| --- | --- | --- |
| `.routines/<名前>.md` | GitHub issue を作る定期実行プロンプト（4 型） | `.routines/README.md`・`.routines/docs/ルーティンの編集方針.md` に従い、`scripts/schemas/routines/routines.ts` で frontmatter を検証 |
| `.routines/<業務>/<名前>.md` | アプリ非依存の業務別運用手順（例: `dev/`・`events/`・`finance/`・`journaling/`） | frontmatter 不要。本文はゴール・条件・出力で書く |
| `apps/<アプリ>/docs/` | 特定アプリ（`morning-brief`・`food-db` 等）の運用手順 | 該当アプリの docs 規約に従う |

- 特定アプリの固有機能（チーム連携・実機アラームなど）に強く依存する手順だけは、そのアプリ固有の置き場（例: Grok Bot は `.grokbot/routines/`）に置く。
- アプリ側のプロンプト（指示欄）は対象手順ファイルを読んでそのとおり実行する 1 文だけにし、手順を二重管理しない（例: `nozomiishii/brain の <手順ファイルのパス> を読み、そのとおりに実行する。`）。既存の登録済み指示文も同じ意味の 1 文であれば文言差だけで書き直さない。

## 新規作成

依頼から読み取れない項目だけユーザーに確認し、内容を合意してからファイルを作る。

- 達成したいこと、成果物、成功と失敗の基準
- 実行するアプリ、頻度、曜日、時刻
- 対象リポジトリ、必要な外部ツールやコネクタ
- 既存の定期実行との重複、エラー時に続行するか停止するか

### `.routines/<名前>.md` の条件

直下に置くファイルは `.routines/_templates/` の雛形から型を選び、プレースホルダーを残さない。必須セクションを削るときは理由をユーザーと合意する。

| 型 | 用途 | 本文に含める条件 |
| --- | --- | --- |
| `news` | 定期的な情報収集 | 収集期間、前回 Issue |
| `watch` | 条件成立までの監視 | ベースライン、判定基準、検出時の印、達成後に停止を提案する終了条件 |
| `audit` | 自分のリソースの定点監査 | 対象選定、過去の判断との照合、却下・保留した内容の再提案禁止 |
| `reminder` | 手作業の催促 | 自動で実行しない理由、手作業のチェックリスト、完了後に issue を閉じる指示 |

- frontmatter には `name`・`type`・`repos`・`schedule` だけを書く（`routines.ts` が strict 検証するため `model`・`connectors`・`tags` 等は書かない）。
- ファイル名と `name` は一致させ、`<頻度>-<対象>`（小文字 kebab-case）にする。
  - 頻度は `daily`・`weekly`・`biweekly`・`monthly`・`quarterly`・`biannual` から選ぶ。
  - `monthly` は JST 2〜28 日のうち既存の `monthly` と重ならない最小の日を選び、`monthly-<2桁の日>-<対象>`・発火時刻 `05:00 JST` にする。
- 時刻の指定がなければ `05:00 JST` にする（質問せず完了報告へ記載する）。
- `schedule` は UTC の 5 フィールド cron で書き、JST の実行時刻をコメントで添える。
  - JST から UTC への換算時は -9 時間の日またぎ（例: JST 05:00 は前日 20:00 UTC、曜日も 1 日前）に注意する。
- `repos` には対象リポジトリと `nozomiishii/brain` を含める。
- `type` は使った雛形名と一致させる。

### 反映の順序

`.routines/` の変更は `nozomiishii/brain` の PR で先に `main` へ反映し、マージ後の別の実行でアプリ側の定期実行を作成・更新する。同じ実行で 2 段階目を続けない。

- `.routines/<名前>.md` の新規追加 PR タイトルは `feat: add <name> routine prompt`、本文は日本語にする。
- PR はマージせず、PR のリンクと「`main` への反映後にアプリ側の登録・同期が必要であること」を報告する。
- `main` に無い内容や、ユーザーと合意した内容と `main` が食い違う内容でアプリ側の設定を触らない。

## 変更

既存の定期実行を変える前に、アプリ側の現行設定と次回実行時刻を取得する。取得できなければ `.routines/` もアプリ側も変更しない。

- 手順ファイルとアプリ側の両方を変えるときは、「反映の順序」と同じく `brain` の PR マージ後にアプリ側を更新する。

## 削除

削除は 2 段階に分けず、先にアプリ側の定期実行を消してから `.routines/` のファイルを削除する PR を作る。

- エージェントからアプリ側の定期実行を消せない場合は、対象名と管理画面・手順を案内してユーザーに削除してもらう。
- アプリ側を消したあと削除 PR のマージ前までは、その定期実行を整合性確認の差分に含めない。

## 同期

`nozomiishii/brain` の `main` にある定期実行と対象アプリ側の設定を名前で対応付け、差がある項目だけを更新する。

- 対応付けられない定期実行は勝手に変えず報告する。
- アプリ固有の同期制約がある場合は、対応表の固有ルールファイル（Claude Code なら [Claude Code 固有ルール](references/claude-code.md)）に従って更新する。

## 整合性の確認

作業の終了前に、対象アプリ側の設定と `main` の `.routines/`（名前・スケジュール・参照先パス・対象リポジトリ）を照合し、結果を一覧表で示す。

- 差分があれば勝手に上書きせず、修正するかユーザーへ確認する。差分がなくても表を示す。
