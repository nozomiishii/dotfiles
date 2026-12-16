# Claude Code 固有の運用ルール

Claude Code の cloud scheduled tasks（cloud trigger）を作成・更新・削除・同期するときに、共通ルール（[SKILL.md](../SKILL.md)）に加えて守る条件。

## 使う手段

cloud trigger の操作は RemoteTrigger（`/schedule`）だけを使い、他アプリの定期実行機能で代替しない。

- cloud session の trigger 用 MCP ツールは `session_context.sources` を設定できないため使わない。
- RemoteTrigger が使えない環境では trigger を触らず報告する。

## 登録・更新の注意点

- `model`・必要な `connectors`・`session_context.sources`（対象リポジトリと `nozomiishii/brain`）は新規作成・変更時に確認する。
- `create` はアカウントの全 connector が付く。connector をすべて外すときは `mcp_connections` に空配列を渡さず `clear_mcp_connections` を使う。
- `update` で `job_config` を送ると丸ごと置き換わるため、変更しない項目もそのまま残す。
- `name` を変えたときは旧 `name` の既存 trigger を更新して実行履歴を保つ（旧 `name` が分からなければ触らず報告する）。
- cron を UTC で書くときは JST からの -9 時間の日またぎ（例: JST 05:00 は前日 20:00 UTC、曜日も 1 日前）に注意し、次回実行時刻の JST を確かめて出力にも並べて示す。

## 削除

RemoteTrigger から削除できない環境では [Routine 管理画面](https://claude.ai/code/routines) でユーザーに削除してもらう。

- 削除予定の項目を先に無効化しない（無効化すると管理画面から見えなくなるため、無効化済みのものは Desktop の Scheduled tasks 一覧から削除する）。

## 整合性の確認

登録済みの全 cloud trigger（および今回追加・変更する対象）を起点に、対応する `.routines/<名前>/ROUTINE.md` と `name` で照合する（`GROKBOT.md` 掲載分など他アプリ用のルーティンは対象外）。

| 項目 | 確認基準 |
| --- | --- |
| `name` | trigger 名と `.routines/` のフォルダ名が一致 |
| `prompt` | Instructions が正しい `.routines/<名前>/ROUTINE.md` を参照する 1 文になっている |
| `repos` | `session_context.sources` に `nozomiishii/brain` と、手順内で読み書きする対象リポジトリが含まれている |
| `schedule` / `model` / `connectors` | 現在値と次回実行時刻（JST）を表へ併記し、意図と異なる場合だけ確認する |

`name`・`prompt`・`repos` は未設定も差分として扱う。
