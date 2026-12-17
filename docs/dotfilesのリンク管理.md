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

`home/` から `~` へのシンボリックリンクは [mise の dotfiles 機能](https://mise.jdx.dev/dotfiles.html)（`symlink-each`）を使い、実行箇所を [mise.toml](../mise.toml) の `[tasks.link]` 1 箇所に絞る（基本ルールは [AGENTS.md](../AGENTS.md) を参照）。

## GNU Stow ではなく mise を使う理由

`symlink-each` はディレクトリをそのまま作り、ファイルだけをリンクする。

- GNU Stow はディレクトリごと 1 本のリンクにまとめるため、外部ツールが書き込んだファイルがリポジトリへ混ざりやすく、事前の `mkdir` や `git restore` による保護が要る
- `mise`（2026.8 以降）ならツール管理と同じ仕組みに寄せられ、`home/` から消したファイルのリンクも次回の適用時に自動で片付く
- `~` に衝突する実ファイルがある場合はリポジトリ側を優先し、`--force` で上書きする
- 例外として `~/.agents/skills` のみ、Codex が個別ファイルリンクを読めない制約に合わせてディレクトリ単位（`mode = "symlink"`）でリンクする
- VS Code の設定を Cursor / Grok Build へ共有するため、`home/Library/Application Support/Code/User` は `~/Library/Application Support/Cursor/User` へも `symlink-each` で展開する

## `[tasks.link]` 1 箇所にまとめる理由

複数箇所に別コマンドが残って片方だけ直す事故を防ぐため、`scripts/toolchains/mise.sh` も `lefthook` の `post-merge` も `[tasks.link]` を呼ぶ。

- worktree を消したときに `~` のリンクが切れないよう、`git rev-parse --git-common-dir` で本体のリポジトリを見つけて `-C` で渡す
  - `mise` の `dotfiles.root` は `source = "home"` を明示している構成では無視されるため使えない

## `[tasks.toolchains]` と分けている理由

ツール更新のつもりで `mise run toolchains` を実行したときに、リンクを張り直さないようにするため。

- `[tasks.toolchains]` に `mise.sh` を入れると、毎回 `--force` で `~` の実ファイルが確認なしに上書きされてしまう
- `mise` 本体の更新は [home/.config/mise/config.toml](../home/.config/mise/config.toml) の `auto_update = true` に任せているため、`mise.sh` は `install.sh` 専用とする

## 注意点

- worktree で編集中の `home/` を手元で試したいときは、merge するか `mise -C <worktree> bootstrap dotfiles apply --force` を直接実行する（`--force` なしだと本体への既存リンクと衝突する）
  - 一時適用したまま worktree を消すと `~` のリンクが切れるため、確認が終わったら `mise run link` で本体の `home/` へ戻す
- `mise` が入っていない環境でリンクを復旧したいときは `bash scripts/toolchains/mise.sh` を実行する
- リンクの記録は各マシンの `~/.local/state/mise/dotfiles` に保存される
  - 記録が壊れたときはこのファイルを消して `mise run link` をやり直すと復旧できるが、管理外になった古いリンクは `~` に残るため手動で消す
- `lefthook` の `post-merge` から呼ぶ `mise run link` は、`mise` の `auto_install` がリポジトリの `mise.toml` にある `node` と `pnpm` を入れようとするため、オフライン環境では失敗することがある
