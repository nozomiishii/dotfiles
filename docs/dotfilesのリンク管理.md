---
tags:
  - dotfiles
  - mise
aliases:
  - シンボリックリンク
  - mise run link
  - GNU Stow
  - symlink-each
  - dotfiles apply
---

# dotfiles のリンク管理

`home/` 配下の設定ファイルは [mise の dotfiles 機能](https://mise.jdx.dev/dotfiles.html)（`symlink-each`）で `~` へシンボリックリンクし、操作を [mise.toml](../mise.toml) の `[tasks.link]` にまとめる。

## GNU Stow ではなく mise を使う理由

`symlink-each` はディレクトリをそのまま作り、ファイルだけをリンクする。

- GNU Stow はディレクトリごと 1 本のリンクにまとめるため、外部ツールが書き込んだファイルがリポジトリへ混ざりやすく、事前の `mkdir` や `git restore` による保護が要る
- `mise`（2026.8 以降）ならツール管理と同じ仕組みに寄せられ、`home/` から消したファイルのリンクも次回の適用時に自動で片付く
- `~` に衝突する実ファイルがある場合はリポジトリ側を優先し、`--force` で上書きする

## `[tasks.link]` にまとめる理由

リンク処理の定義を 1 箇所に絞り、複数箇所に別コマンドが残って片方だけ直す事故を防ぐ。

- `scripts/toolchains/mise.sh` や `lefthook` の `post-merge` からはすべて `[tasks.link]` を呼ぶ
- `git rev-parse --git-common-dir` で本体のリポジトリを見つけて適用する
  - worktree の `home/` をリンク先にすると、worktree を消したときに `~` のリンクがすべて切れる
  - `mise` の `dotfiles.root` は `source = "home"` を明示している構成では無視されるため、`-C` で本体のディレクトリを渡す

## `[tasks.toolchains]` と分けている理由

ツール更新のつもりで `mise run toolchains` を実行したときに、リンクを張り直さないようにするため。

- `[tasks.toolchains]` に `mise.sh` を入れると、毎回 `--force` で `~` の実ファイルが確認なしに上書きされてしまう
- `mise` 本体の更新は [home/.config/mise/config.toml](../home/.config/mise/config.toml) の `auto_update = true` に任せているため、`mise.sh` は `install.sh` 専用とする

## `install.sh` での実行順

`install.sh` では `mise.sh`（導入とリンク）→ `macos.sh` → `mise run toolchains` の順に実行する。

- グローバルツールを宣言する `~/.config/mise/config.toml` は `home/` からリンクされるため、`mise install` はリンクより後になる
- `macos.sh` が `home/` 由来の LaunchAgent plist を読み込むため、リンクを先に張る
- ツールのダウンロードが失敗しても macOS 設定の適用までは完了させるため、`toolchains` を `macos.sh` の後に置く

## 注意点

- worktree で編集中の `home/` を手元で試したいときは、merge するか `mise -C <worktree> bootstrap dotfiles apply --force` を直接実行する（`--force` なしだと本体への既存リンクと衝突する）
- `mise` が入っていない環境でリンクを復旧したいときは `bash scripts/toolchains/mise.sh` を実行する
- リンクの記録は各マシンの `~/.local/state/mise/dotfiles` に保存される
  - 記録が壊れたときはこのファイルを消して `mise run link` をやり直すと復旧できるが、管理外になった古いリンクは `~` に残るため手動で消す
- `lefthook` の `post-merge` から呼ぶ `mise run link` は、`mise` の `auto_install` がリポジトリの `mise.toml` にある `node` と `pnpm` を入れようとするため、オフライン環境では失敗することがある（`mise.sh` 側は `MISE_TASK_RUN_AUTO_INSTALL=0` で回避している）
