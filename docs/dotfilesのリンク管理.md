---
tags:
  - dotfiles
  - mise
aliases:
  - シンボリックリンク
  - mise run update
  - mise bootstrap --update
  - GNU Stow
  - symlink-each
  - dotfiles apply
---

# dotfiles のリンク管理

`home/` と `config/` からホームディレクトリへの展開（シンボリックリンク・部分マージ）は [mise の dotfiles 機能](https://mise.jdx.dev/dotfiles.html)（[mise.toml](../mise.toml) の `[dotfiles]`）で管理する。編集時の基本ルールは [AGENTS.md](../AGENTS.md) を参照する。

## リンク構成

基本はファイル単位（`symlink-each`）で展開し、用途に応じてディレクトリ単位のリンク（`symlink`）や部分マージ（`merge = true, prune = true`）を使い分ける。対象一覧は [mise.toml](../mise.toml) の `[dotfiles]` で管理する。

- ファイル単位（`symlink-each`）を基本にする理由
  - 外部ツールがディレクトリ内へ書き込んだファイルがリポジトリへ混ざるのを防ぐため
- `~/.config/mise` だけディレクトリ単位（`symlink`）にする理由
  - [install.sh](../install.sh) の `--config-dir config/mise` と揃え、`mise run update` でグローバル設定経由の pull を使えるようにするため
  - `home/` の外（`config/mise/`）に置くことで `symlink-each` のリンク掃除対象から外し、プロジェクト設定として二重読み込みされるのも防ぐため
- `~/.codex/config.toml` を `merge = true, prune = true` で部分マージする理由
  - Codex がマシン固有の `trust_level` や絶対パスを自動追記するため、シンボリックリンクではなく共有キーだけを同期する（ソースは `symlink-each` 対象外の `config/codex/config.toml` に置く）
- `~` に衝突する実ファイルがある場合はリポジトリ側を優先し、`--force-dotfiles` または `dotfiles apply --force` で `~/.local/state/mise/dotfiles-backups/` へ退避して張り替える
- グローバル設定（`~/.agents`・`~/AGENTS.md` など）のリンク管理は [brain のグローバル設定の管理](https://github.com/nozomiishii/brain/blob/main/docs/%E3%82%B0%E3%83%AD%E3%83%BC%E3%83%90%E3%83%AB%E8%A8%AD%E5%AE%9A%E3%81%AE%E7%AE%A1%E7%90%86.md) に任せる

## GNU Stow ではなく mise を使う理由

ツール管理と同じ仕組みに寄せられ、ディレクトリ内へのファイル混入とリンク切れ掃除の両方を自動処理できるため。

| 選択肢 | メリット | トレードオフ |
| --- | --- | --- |
| `mise`（`symlink-each`・採用） | ツール管理と統一できる。`home/` から消したファイルのリンクも次回適用時に自動で片付く | 状態ファイル（`~/.local/state/mise/dotfiles`）の管理が必要 |
| GNU Stow（不採用） | 仕組みが単純 | ディレクトリごと 1 本のリンクになりやすく、外部ツールの書き込み混入を防ぐ事前 `mkdir` や `git restore` が要る |

## 実行方法の使い分け

初期セットアップは [install.sh](../install.sh)、日常の更新は [mise.toml](../mise.toml) の `[tasks.update]`、worktree の一時確認やリンクのみの反映は `dotfiles apply` を使い分ける。

| 場面 | コマンド | 挙動 |
| --- | --- | --- |
| 初期セットアップ | [install.sh](../install.sh) | `~/.config/mise` のリンク作成と `home/` 展開、パッケージ・macOS 設定の導入をまとめて実行する |
| 日常の更新 | 本体リポジトリで `mise run update` | 本体リポジトリの pull と差分適用をまとめて実行する |
| 作業ツリーが汚れている状態で dotfiles だけ反映 | 本体リポジトリで `mise bootstrap dotfiles apply --yes --force` | git pull や他フェーズを走らせず `[dotfiles]`（リンク・部分マージ）だけ反映する |
| worktree の変更を一時確認 | `mise -C <worktree> bootstrap dotfiles apply --force` | 対象 worktree の `home/`・`config/` を一時的に適用する |
| worktree 確認後に本体へ戻す | 本体リポジトリで `mise bootstrap dotfiles apply --yes --force` | 本体リポジトリの `home/`・`config/` へ戻す |

- `[tasks.update]` では `--skip task` を付けており、日常の更新で毎回 `[tasks.bootstrap]`（`sudo nvram` 等）が走らないようにしている

## 運用時の注意点

- worktree を一時適用したまま削除すると `~` と `~/.config/mise` のリンクが切れるため、確認後は本体リポジトリへ戻す
- `mise run update` が使う `--update` は本体リポジトリの作業ツリーがクリーンかつ upstream が設定されていることを前提とし、未コミットの変更や分岐があると適用前に停止する
- [config/mise/conf.d/macos.toml](../config/mise/conf.d/macos.toml) の `[bootstrap.hooks]`（`post-defaults`）は、macOS 設定に差分がなくても毎回プロセス再起動が走る
- `--config-dir config/mise` は `~/.config/mise` が未作成・空ディレクトリ・同一リンク先のいずれかである必要があり、`mise run update` は `~/.config/mise` が本体リポジトリの `config/mise` へのディレクトリリンクであることを前提とする
  - 既存の実ディレクトリがある環境では本体リポジトリで `mise bootstrap dotfiles apply --yes --force` を 1 回実行して切り替える
- `~/.config/mise` がディレクトリリンクのため、マシン固有ファイル（`*.local.toml` 等）を置くと `config/mise/` に現れる
  - 必要になったら `.gitignore` で除外する

## 復旧手順

- `mise` 未導入の環境では [公式手順](https://mise.jdx.dev/installing-mise.html) で `mise` を入れ、`mise trust` 後に本体リポジトリで `mise bootstrap dotfiles apply --yes --force` を実行する
- 状態ファイル（`~/.local/state/mise/dotfiles`）が壊れたときは削除し、本体リポジトリで `mise run update` または `mise bootstrap dotfiles apply --yes --force` をやり直す
  - 管理外になった古いリンクは手動で消す
