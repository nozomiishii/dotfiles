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

`home/` から `~` へのシンボリックリンクと `config/mise/` から `~/.config/mise` へのリンクは [mise の dotfiles 機能](https://mise.jdx.dev/dotfiles.html)（[mise.toml](../mise.toml) の `[dotfiles]`）で管理する（編集時の基本ルールは [AGENTS.md](../AGENTS.md) を参照）。

## リンク構成

基本はファイル単位（`symlink-each`）で展開し、制約がある `~/.config/mise` だけディレクトリ単位（`symlink`）でリンクする。

| 対象 | リンク方式 | 理由 |
| --- | --- | --- |
| `home/` → `~`（既定） | `symlink-each`（ファイル単位） | 外部ツールがディレクトリ内へ書き込んだファイルがリポジトリへ混ざるのを防ぐ |
| `~/.config/mise`（ソース: `config/mise/`） | `symlink`（ディレクトリ単位） | `install.sh` の `--config-dir config/mise` と揃え、`mise bootstrap --update` でグローバル設定経由の pull を使えるようにする。`home/` 外に置くことで `symlink-each` のリンク掃除対象から外し、`mise/` や `.config/mise/` と違ってプロジェクト設定として二重読み込みされるのも防ぐ |
| `~/Library/Application Support/Cursor/User` | `symlink-each`（ファイル単位） | `home/Library/Application Support/Code/User` を Cursor / Grok Build へ共有する |

- `~` に衝突する実ファイルがある場合はリポジトリ側を優先し、`--force-dotfiles`（`dotfiles apply` 実行時は `--force`）で上書きする
- グローバルスキル（`~/.agents/skills`・`~/.claude/skills`）のリンク管理は [brain のグローバルスキルの管理](https://github.com/nozomiishii/brain/blob/main/docs/%E3%82%B0%E3%83%AD%E3%83%BC%E3%83%90%E3%83%AB%E3%82%B9%E3%82%AD%E3%83%AB%E3%81%AE%E7%AE%A1%E7%90%86.md) に任せる

## GNU Stow ではなく mise を使う理由

ツール管理と同じ仕組みに寄せられ、ディレクトリ内へのファイル混入とリンク切れ掃除の両方を自動処理できるため。

| 選択肢 | メリット | トレードオフ |
| --- | --- | --- |
| `mise`（`symlink-each`・採用） | ツール管理と統一できる。`home/` から消したファイルのリンクも次回適用時に自動で片付く | 状態ファイル（`~/.local/state/mise/dotfiles`）の管理が必要 |
| GNU Stow（不採用） | 仕組みが単純 | ディレクトリごと 1 本のリンクになりやすく、外部ツールの書き込み混入を防ぐ事前 `mkdir` や `git restore` が要る |

## 実行方法の使い分け

初期セットアップは `install.sh`、日常の更新は [mise.toml](../mise.toml) の `[tasks.update]`、worktree の一時確認は `dotfiles apply` を使い分ける。

| 場面 | コマンド | 挙動 |
| --- | --- | --- |
| 初期セットアップ | [install.sh](../install.sh) | `mise bootstrap --from ... --from-dir ... --config-dir config/mise --force-dotfiles` で `~/.config/mise` と `home/` をまとめて展開 |
| 日常の更新 | 本体リポジトリで `mise run update` | `mise bootstrap --update --yes --force-dotfiles --skip task` で本体リポジトリの pull と差分適用をまとめて実行 |
| worktree の変更を一時確認 | `mise -C <worktree> bootstrap dotfiles apply --force` | 対象 worktree の `home/`・`config/mise/` へ一時的に切り替える（確認後は本体リポジトリで `mise bootstrap dotfiles apply --yes --force` を実行して戻す） |

- `--skip task` により、日常の更新で毎回 `[tasks.bootstrap]`（`sudo nvram` 等）が走らないようにしている

## `[tasks.toolchains]` と分けている理由

ツール更新のつもりで `mise run toolchains` を実行したときに、リンクを張り直さないようにするため。

- `[tasks.toolchains]` に dotfiles 適用を入れると、毎回 `--force-dotfiles`（または `dotfiles apply --force`）で `~` の実ファイルが確認なしに上書きされてしまう

## 注意点

運用時の制約とトラブル時の復旧手順をまとめる。

### 運用時の制約

- worktree を一時適用したまま消すと `~` と `~/.config/mise` のリンクが切れるため、確認後は本体リポジトリで `mise bootstrap dotfiles apply --yes --force` を実行して戻す
- `--update` は本体リポジトリの作業ツリーがクリーンかつ upstream が設定されていることを前提とし、未コミットの変更や分岐があると適用前に停止する
- `[bootstrap.hooks]` の `post-defaults`（`Dock` / `Finder` / `SystemUIServer` / `ControlCenter` の再起動）は設定に差分がなくても毎回走る
- `--config-dir config/mise` は `~/.config/mise` が未作成・空ディレクトリ・同一リンク先のいずれかである必要があり、`mise run update` は `~/.config/mise` が本体リポジトリの `config/mise` へのディレクトリリンクであることを前提とする
  - 既存の実ディレクトリがある環境では本体リポジトリで `mise bootstrap dotfiles apply --yes --force` を 1 回実行して切り替える
- `~/.config/mise` がディレクトリリンクのため、マシン固有ファイル（`*.local.toml` 等）を置くと `config/mise/` に現れる（必要になったら `.gitignore` で除外する）

### 復旧手順

- `mise` 未導入の環境では [公式手順](https://mise.jdx.dev/installing-mise.html) で `mise` を入れ、`mise trust` 後に本体リポジトリで `mise bootstrap dotfiles apply --yes --force` を実行する
- 状態ファイル（`~/.local/state/mise/dotfiles`）が壊れたときは削除して本体リポジトリで `mise run update`（または `mise bootstrap dotfiles apply --yes --force`）をやり直す（管理外になった古いリンクは手動で消す）
