# Claude Code 固有の運用ルール

Claude Code の cloud scheduled tasks（cloud trigger）を作成・更新・削除・同期するときに、共通ルール（[SKILL.md](../SKILL.md)）に加えて守る条件。

## 使う手段

cloud trigger の操作は RemoteTrigger（`/schedule`）だけを使い、他アプリの定期実行機能で代替しない。

- cloud session の trigger 用 MCP ツールは `session_context.sources` を設定できないため使わない。
- RemoteTrigger が使えない環境では trigger を触らず報告する。

## 登録・更新の注意点

- `model` と必要な `connectors` は frontmatter 管理外のため、新規作成・変更時に確認する。
- `session_context.sources` を frontmatter の `repos` と一致させる。
- `create` はアカウントの全 connector が付く。connector をすべて外すときは `mcp_connections` に空配列を渡さず `clear_mcp_connections` を使う。
- `update` で `job_config` を送ると丸ごと置き換わるため、変更しない項目もそのまま残す。
- `name` を変えたときは旧 `name` の既存 trigger を更新して実行履歴を保つ（旧 `name` が分からなければ触らず報告する）。
- 次回実行時刻を JST に換算して意図した曜日・時刻と一致するか確かめ、出力にも並べて示す。

## 削除

RemoteTrigger から削除できない環境では [Routine 管理画面](https://claude.ai/code/routines) でユーザーに削除してもらう。

- 削除予定の項目を先に無効化しない（無効化すると管理画面から見えなくなるため、無効化済みのものは Desktop の Scheduled tasks 一覧から削除する）。

## 整合性の確認

Claude Code で動かす `.routines/` と全 cloud trigger を `name` で照合する（他アプリ用のファイルは対象外）。

| 項目 | 確認基準 |
| --- | --- |
| `name` | trigger 名と frontmatter の `name` が一致 |
| `schedule` | trigger の schedule と frontmatter の `schedule`（UTC cron）が一致 |
| `repos` | trigger の `session_context.sources` と frontmatter の `repos` が一致 |
| `prompt` | Instructions が正しい手順ファイルを参照する 1 文になっている |
| `model` / `connectors` | frontmatter 管理外のため現在値を表へ併記し、意図と異なる場合だけ確認する |

`name`・`schedule`・`repos`・`prompt` は未設定も差分として扱う。
