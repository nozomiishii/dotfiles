# Claude Code 固有の運用ルール

Claude Code の Routines / Scheduled tasks（cloud trigger）を作成・更新・削除・同期するときに、共通ルール（[SKILL.md](../SKILL.md)）に加えて守る条件。

## 使う手段

cloud trigger の操作は RemoteTrigger だけを使い、他アプリの定期実行機能で代替しない。

- trigger の作成・更新には Claude Code の RemoteTrigger を使う。
  - cloud session で使える trigger 用の MCP ツールは `session_context.sources` を設定できないため使わない。
  - RemoteTrigger が使えない環境では trigger を触らず報告する。
- Claude Code Routine を新規作成・変更するときは、frontmatter 管理外である `model` と必要な `connectors` もあわせて確認する。

## 削除

RemoteTrigger と `/schedule` には routine を削除する手段が無い[^cli-routine-delete-unsupported]。削除のたびに、このセッションの RemoteTrigger か `/schedule` で routine 本体を削除できるようになったかを確かめる。管理画面・Desktop・cloud session の削除機能、Desktop の scheduled task、trigger の取り外しは判定に使わない。

- 削除できる: 対象の name と ID をユーザーに示し、承認を得てから削除する。`nozomiishii/dotfiles` でこの節を書き換える PR も作る。
- 削除できない: [Routine 管理画面](https://claude.ai/code/routines)でユーザーに削除してもらう。削除予定の routine を先に無効化しない（無効化すると管理画面から見えなくなる）。無効化済みのものは Desktop の Scheduled tasks 一覧でユーザーに削除してもらう[^disabled-delete-desktop]。

## cloud trigger の同期

Claude Code で実行する `.routines/` の routine と全 cloud trigger を `name` で対応付け、差がある項目だけを更新する。他アプリで実行する `.routines/` のファイルは対象に含めない。

- `name` を変更した routine は、変更履歴から特定した旧 `name` で既存 trigger に対応付け、既存 trigger の更新で実行履歴を保つ。旧 `name` を特定できなければ trigger を触らず報告する。
- `type` はローカルだけの情報として同期しない。

同期後の trigger は次を満たす。

- `session_context.sources` が frontmatter の `repos` と一致する
- 不要な connector が残っていない
  - RemoteTrigger の create はアカウントの connector を全部付ける
  - `mcp_connections` に空配列を送っても外れないため、connector をすべて外すときは `clear_mcp_connections` を使う
- 既存の `job_config` のうち変更していない値が、すべて既存のまま残っている
  - `job_config` を送る update は `job_config` を丸ごと置き換え、送らなかった値を消す
- 次回実行時刻を JST に直した値が、意図した曜日と時刻に一致する。一致しなければ schedule を直す

trigger 用の MCP ツールで作った trigger は `created_via` が `meta_mcp` になり、Desktop の Scheduled tasks 一覧で既定では隠れる。`created_via` は update で変わらない[^created-via-hidden]。RemoteTrigger での作り直しは、実行履歴が切れることを伝えたうえでユーザーが求めたときだけにする。作り直した trigger は次を満たす。

- `notifications` が旧 trigger と同じ（RemoteTrigger の create は `notifications` を付けない）
- 旧 trigger は「削除」の節に従って消えている
- `.routines/` は変わっていない

出力には、正確な次回実行時刻の JST を frontmatter の `schedule` コメントと並べて示す。

## 整合性の確認

終了前に、Claude Code で実行する `.routines/` の frontmatter と全 cloud trigger を照合する。

| 項目 | 確認基準 |
| --- | --- |
| `name` | trigger 名と frontmatter の `name` が一致 |
| `schedule` | trigger の schedule と frontmatter の `schedule`（UTC cron）が一致 |
| `repos` | trigger の `session_context.sources` と frontmatter の `repos` が一致 |
| `prompt` | Instructions が正しい手順ファイルを参照する 1 文になっている |
| `model` / `connectors` | frontmatter 管理外のため現在値を表へ併記し、意図と異なる場合だけ確認する（空でも未設定差分にしない） |

`name`・`schedule`・`repos`・`prompt` は未設定の値も差分として扱う。

[^cli-routine-delete-unsupported]: 2026-10-12 に[公式ドキュメント](https://code.claude.com/docs/en/routines#manage-routines-from-the-cli)と changelog で確認。
[^created-via-hidden]: 2026-10-19 に RemoteTrigger の get・update と Desktop の Scheduled tasks 一覧で確認。公式ドキュメントに記載は無い。
[^disabled-delete-desktop]: 2026-10-19 に、無効化した 6 件を Desktop の Scheduled tasks 一覧から削除し、RemoteTrigger の get が 404 になることを確認。
