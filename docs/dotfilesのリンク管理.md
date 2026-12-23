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

`home/` から `~` へのシンボリックリンクと `config/mise/` から `~/.config/mise` へのリンクは [mise の dotfiles 機能](https://mise.jdx.dev/dotfiles.html)（[mise.toml](../mise.toml) の `[dotfiles]`）で管理する（編集時の基本ルールは [AGENTS.md](../AGENTS.md) を参照）。

## リンク構成

基本はファイル単位（`symlink-each`）で展開し、制約がある 2 箇所だけディレクトリ単位（`symlink`）でリンクする。

| 対象 | リンク方式 | 理由 |
| --- | --- | --- |
| `home/` → `~`（既定） | `symlink-each`（ファイル単位） | 外部ツールがディレクトリ内へ書き込んだファイルがリポジトリへ混ざるのを防ぐ |
| `~/.agents/skills` | `symlink`（ディレクトリ単位） | Codex が個別ファイルリンクを読めない制約に合わせる |
| `~/.config/mise`（ソース: `config/mise/`） | `symlink`（ディレクトリ単位） | `install.sh` の `--config-dir config/mise` と揃え、`mise bootstrap --update` でグローバル設定経由の pull を使えるようにする。`home/` 外に置くことで `symlink-each` のリンク掃除対象から外し、`mise/` や `.config/mise/` と違ってプロジェクト設定として二重読み込みされるのも防ぐ |
| `~/Library/Application Support/Cursor/User` | `symlink-each`（ファイル単位） | `home/Library/Application Support/Code/User` を Cursor / Grok Build へ共有する |

- `~` に衝突する実ファイルがある場合はリポジトリ側を優先し、`--force`（`bootstrap` 実行時は `--force-dotfiles`）で上書きする

## GNU Stow ではなく mise を使う理由

ツール管理と同じ仕組みに寄せられ、ディレクトリ内へのファイル混入とリンク切れ掃除の両方を自動処理できるため。

| 選択肢 | メリット | トレードオフ |
| --- | --- | --- |
| `mise`（`symlink-each`・採用） | ツール管理と統一できる。`home/` から消したファイルのリンクも次回適用時に自動で片付く | 状態ファイル（`~/.local/state/mise/dotfiles`）の管理が必要 |
| GNU Stow（不採用） | 仕組みが単純 | ディレクトリごと 1 本のリンクになりやすく、外部ツールの書き込み混入を防ぐ事前 `mkdir` や `git restore` が要る |

## 実行方法の使い分け

初期セットアップは `install.sh`、日常の再適用は `[tasks.link]`、worktree の一時確認は `dotfiles apply` を使い分ける。

| 場面 | コマンド | 挙動 |
| --- | --- | --- |
| 初期セットアップ | [install.sh](../install.sh) | `mise bootstrap --from ... --from-dir ... --config-dir config/mise --force-dotfiles` で `~/.config/mise` と `home/` をまとめて展開 |
| 日常の再適用・`lefthook` `post-merge` | `mise run link` | `git rev-parse --git-common-dir` で本体リポジトリを特定し、worktree から実行しても本体の `home/` を張る |
| worktree の変更を一時確認 | `mise -C <worktree> bootstrap dotfiles apply --force` | 対象 worktree の `home/` へ一時的に切り替える（確認後は `mise run link` で本体へ戻す） |

- `mise` の `dotfiles.root` は `source = "home"` を明示する構成では無視されるため、`[tasks.link]` で本体パスを `-C` に渡している

## `[tasks.toolchains]` と分けている理由

ツール更新のつもりで `mise run toolchains` を実行したときに、リンクを張り直さないようにするため。

- `[tasks.toolchains]` に `[tasks.link]` を入れると、毎回 `--force` で `~` の実ファイルが確認なしに上書きされてしまう

## 注意点

運用時の制約とトラブル時の復旧手順をまとめる。

- **worktree の削除**: worktree を一時適用したまま消すと `~` のリンクが切れるため、確認後は `mise run link` で本体の `home/` へ戻す
- **`~/.config/mise` の切り替え**: `--config-dir config/mise` は `~/.config/mise` が未作成・空ディレクトリ・同一リンク先のいずれかである必要がある
  - 既存の実ディレクトリがある環境では先に `mise run link` でディレクトリリンクへ切り替える
- **マシン固有設定の置き場**: `~/.config/mise` がディレクトリリンクのため、`*.local.toml` 等を置くと `config/mise/` に現れる（必要になったら `.gitignore` で除外する）
- **オフライン環境での `post-merge`**: `lefthook` から呼ぶ `mise run link` は、`mise` の `auto_install` が `mise.toml` の `[tools]`（`node`・`pnpm` 等）を入れようとするため失敗することがある
- **復旧手順**:
  - `mise` 未導入の環境: [公式手順](https://mise.jdx.dev/installing-mise.html) で `mise` を入れ、`mise trust` 後に `mise run link` を実行する
  - 状態ファイル（`~/.local/state/mise/dotfiles`）が壊れたとき: 削除して `mise run link` をやり直す（管理外になった古いリンクは手動で消す）
