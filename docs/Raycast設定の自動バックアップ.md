---
tags:
  - dotfiles
  - macos
aliases:
  - Raycast
  - raycast-backup
  - RAYCAST_EXPORT_DIR
  - .rayconfig
  - Desktop
  - TCC
  - Operation not permitted
---

# Raycast 設定の自動バックアップ

Raycast の手動 export ファイルを受け取る監視先を `~/Desktop` にし、[raycast-backup.sh](../home/.local/bin/raycast-backup.sh) が自動で dotfiles の更新 PR を作る。

```text
~/Desktop に .rayconfig を export（~/Downloads へ誤保存しても downloads-to-desktop が移動）
  → raycast-backup.sh が検知
  → 一時 worktree で home/.config/raycast/backup/Raycast.rayconfig を更新して PR 作成
  → 成功したら Desktop のファイルを削除（失敗時は通知が出て Desktop に残る）
```

## 監視先を Desktop にしている理由

[Raycast の import / export](https://manual.raycast.com/import-export) には自動監視ディレクトリが無いため、コミット済みファイルと同居しない場所として `~/Desktop` を選んでいる。

| 選択肢 | 特徴 |
| --- | --- |
| `~/Desktop`（採用） | コミット済みファイルと同居しないためループが起きない。作業待ちのファイルがデスクトップに見えたまま残る運用とも合う |
| `~/.config/raycast/backup/` | リンクされたコミット済みファイルと同居するため、ループ防止の複雑なガードが要る |
| `home/.config/raycast/backup/` | Git の作業ツリー内に未処理ファイルが混ざり、`git clean -fd` で消えるリスクがある |
| `~/Downloads` | `downloads-to-desktop.sh` が全ファイルを `~/Desktop` へ移動するため、処理前に消えてしまう |

## 注意点

- `launchd` から動くスクリプトが `~/Desktop` へアクセスするとき、macOS のプライバシー許可（TCC）は `ProgramArguments[0]` を判定対象にする
  - 無署名スクリプトを直接起動すると TCC の許可が紐付かず `Operation not permitted` になるため、[config/mise/config.toml](../config/mise/config.toml) では Apple 署名済みの `/bin/bash` を `program` に指定して引数でスクリプトを渡している
  - 環境を切り替えたら一度実際に export して動作を確かめる
- `~/Desktop` 全体の変更イベントが届くが、`.rayconfig` 以外のファイルは無視する
- 環境変数 `RAYCAST_EXPORT_DIR` で監視先を実体のあるフォルダへ変えられるため、固定名（`Raycast.rayconfig`）を除外するガードを残している
- `~/.config/raycast/backup/Raycast.rayconfig` へのシンボリックリンクは `mise run raycast-import` でインポート画面を開くときの参照先として使う
