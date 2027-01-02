---
tags:
  - dotfiles
  - macos
aliases:
  - Raycast
  - raycast-backup
  - raycast-import
  - raycast_import.swift
  - RAYCAST_EXPORT_DIR
  - .rayconfig
  - Keychain
  - AXUIElement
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
  → PR がマージされたら、Mac mini で mise run raycast-import を実行して報告
```

## 監視先を Desktop にしている理由

[Raycast の import / export](https://manual.raycast.com/import-export) には自動監視ディレクトリが無いため、コミット済みファイルと同居しない場所として `~/Desktop` を選んでいる。

| 選択肢 | 特徴 |
| --- | --- |
| `~/Desktop`（採用） | コミット済みファイルと同居しないためループが起きない。作業待ちのファイルがデスクトップに見えたまま残る運用とも合う |
| `~/.config/raycast/backup/` | リンクされたコミット済みファイルと同居するため、ループ防止の複雑なガードが要る |
| `home/.config/raycast/backup/` | Git の作業ツリー内に未処理ファイルが混ざり、`git clean -fd` で消えるリスクがある |
| `~/Downloads` | `downloads-to-desktop.sh` が全ファイルを `~/Desktop` へ移動するため、処理前に消えてしまう |

## Mac mini への自動インポート

[Raycast の import / export](https://manual.raycast.com/import-export) には `.rayconfig` をコマンドだけで取り込む CLI が無いため、[mise.toml](../mise.toml) の `mise run raycast-import` から [raycast_import.swift](../scripts/darwin/raycast_import.swift) を呼び、ログインキーチェーンからのパスフレーズ取得と `AXUIElement` によるインポート確定までを自動で行う。

- パスフレーズ取得: まずログインキーチェーン（`service: dev.mise.raycast-import`, `account: RAYCAST_EXPORT_PASSPHRASE`）から非対話で取得し、未登録のときだけ `op read` で 1Password から取得してキーチェーンへ保存する
  - 公開リポジトリのため平文ファイルは作らない
- UI 自動操作: `osascript`（System Events）経由では権限が別判定になるため、呼び出し元アプリのアクセシビリティ権限をそのまま使える Swift（`ApplicationServices` / `AXUIElement`）を使う
- フォールバック: アクセシビリティ権限が無い場合や画面ロック等で自動操作に失敗した場合は、パスフレーズをクリップボードへコピーして通知を出し、手動貼り付けへ切り替えられるようにしている

## 注意点

- `launchd` から動くスクリプトが `~/Desktop` へアクセスするとき、macOS のプライバシー許可（TCC）は `ProgramArguments[0]` を判定対象にする
  - 無署名スクリプトを直接起動すると TCC の許可が紐付かず `Operation not permitted` になるため、[config/mise/config.toml](../config/mise/config.toml) では Apple 署名済みの `/bin/bash` を `program` に指定して引数でスクリプトを渡している
  - 環境を切り替えたら一度実際に export して動作を確かめる
- `mise run raycast-import` の自動入力を動かすには、Mac mini の画面がロック解除されていることと、実行元アプリ（T3 Code やターミナル等）に macOS の「アクセシビリティ」権限が許可されていることが必要
- キーチェーンのパスフレーズが古くなって認証に失敗した場合は自動でキーチェーン項目を削除するため、再実行すると 1Password から取得し直せる
- T3 Code が未起動または `t3` CLI が見つからないときはセッション開始だけ失敗し、PR 作成自体は成功したまま PR の URL 付きで失敗通知を出す
- `t3 thread start` は `dotfiles` プロジェクトの既定モデルを使うため、T3 Code 側で `dotfiles` プロジェクトに既定モデルを設定しておく
- `~/Desktop` 全体の変更イベントが届くが、`.rayconfig` 以外のファイルは無視する
- 環境変数 `RAYCAST_EXPORT_DIR` で監視先を実体のあるフォルダへ変えられるため、固定名（`Raycast.rayconfig`）を除外するガードを残している
- `~/.config/raycast/backup/` へのシンボリックリンクは Raycast 本体が読まないため、不要と判断したら外してよい
