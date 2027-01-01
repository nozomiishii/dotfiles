---
tags:
  - dotfiles
  - macos
aliases:
  - Raycast
  - raycast-backup
  - raycast-import
  - RAYCAST_EXPORT_DIR
  - .rayconfig
  - T3 Code
  - t3 thread start
  - Desktop
  - TCC
  - Operation not permitted
---

# Raycast 設定の自動バックアップ

Raycast の手動 export ファイルを受け取る監視先を `~/Desktop` にし、[raycast-backup.sh](../home/.local/bin/raycast-backup.sh) が自動で dotfiles の更新 PR を作ったあと、T3 Code のセッションを開始してマージ待ちと Mac mini への設定反映へつなげる。

```text
~/Desktop に .rayconfig を export（~/Downloads へ誤保存しても downloads-to-desktop が移動）
  → raycast-backup.sh が検知
  → 一時 worktree で home/.config/raycast/backup/Raycast.rayconfig を更新して PR 作成
  → 成功したら Desktop のファイルを削除（失敗時は通知が出て Desktop に残る）
  → t3 thread start で dotfiles プロジェクトの T3 Code セッションを開始
  → セッションが PR の CI・マージを監視し、マージ後に各 Mac の main を最新化
  → 作成元が Mac mini 以外なら、Mac mini で mise run raycast-import を実行してインポート画面を開く
```

## 監視先を Desktop にしている理由

[Raycast の import / export](https://manual.raycast.com/import-export) には自動監視ディレクトリが無いため、コミット済みファイルと同居しない場所として `~/Desktop` を選んでいる。

| 選択肢 | 特徴 |
| --- | --- |
| `~/Desktop`（採用） | コミット済みファイルと同居しないためループが起きない。作業待ちのファイルがデスクトップに見えたまま残る運用とも合う |
| `~/.config/raycast/backup/` | リンクされたコミット済みファイルと同居するため、ループ防止の複雑なガードが要る |
| `home/.config/raycast/backup/` | Git の作業ツリー内に未処理ファイルが混ざり、`git clean -fd` で消えるリスクがある |
| `~/Downloads` | `downloads-to-desktop.sh` が全ファイルを `~/Desktop` へ移動するため、処理前に消えてしまう |

## Mac mini への反映を半自動にしている理由

[Raycast の import / export](https://manual.raycast.com/import-export) には `.rayconfig` をコマンドだけで取り込む CLI がなく、復号と反映は Raycast アプリのインポート画面を通す必要がある。そのため、[mise.toml](../mise.toml) の `mise run raycast-import` でパスフレーズのコピーとインポート画面の表示までを行い、貼り付けと確定は手動で行う半自動を選んでいる。

| 選択肢 | 特徴 |
| --- | --- |
| 半自動（採用） | 既存の 1Password アプリ連携をそのまま使え、Raycast の UI 変更や Mac mini の画面ロックに左右されにくい。1Password がロック中で進まない場合はコマンド実行を案内する |
| 完全自動（不採用） | 1Password Service Account やキーチェーンによる非対話取得と、アクセシビリティ権限を使った GUI 自動操作の保守が要る |

## 注意点

- `launchd` から動くスクリプトが `~/Desktop` へアクセスするとき、macOS のプライバシー許可（TCC）は `ProgramArguments[0]` を判定対象にする
  - 無署名スクリプトを直接起動すると TCC の許可が紐付かず `Operation not permitted` になるため、[config/mise/config.toml](../config/mise/config.toml) では Apple 署名済みの `/bin/bash` を `program` に指定して引数でスクリプトを渡している
  - 環境を切り替えたら一度実際に export して動作を確かめる
- T3 Code が未起動または `t3` CLI が見つからないときはセッション開始だけ失敗し、PR 作成自体は成功したまま PR の URL 付きで失敗通知を出す
- `t3 thread start` は `dotfiles` プロジェクトの既定モデルを使うため、T3 Code 側で `dotfiles` プロジェクトに既定モデルを設定しておく
- `~/Desktop` 全体の変更イベントが届くが、`.rayconfig` 以外のファイルは無視する
- 環境変数 `RAYCAST_EXPORT_DIR` で監視先を実体のあるフォルダへ変えられるため、固定名（`Raycast.rayconfig`）を除外するガードを残している
- `~/.config/raycast/backup/` へのシンボリックリンクは Raycast 本体が読まないため、不要と判断したら外してよい
