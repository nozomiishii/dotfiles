# Repository Guidelines

macOS の開発環境セットアップを自動化する dotfiles リポジトリ。`home/` 内の dotfiles は mise の [dotfiles](https://mise.jdx.dev/dotfiles.html)（`symlink-each`）で `~` に、`config/mise/` は `~/.config/mise` にシンボリックリンクされる。

## セットアップ

```sh
mise run setup
```

## ドキュメント

設計判断・リンク管理・パッケージ管理・運用手順は [docs/README.md](docs/README.md) を参照する。

## 設定の更新

- `~/` 配下のファイルを新規作成・編集する前に、まず `home/` または `config/mise/` に対応するソースがないか確認し、あればそちらを編集する。
- シンボリックリンクの反映や `mise run update`（[mise.toml](mise.toml) の `[tasks.update]`）は通常、本体リポジトリで実行する。
  - worktree からリンクを適用したまま worktree を削除すると `~` や `~/.config/mise` のリンクが切れる。
  - worktree の変更を一時確認して戻すコマンドや実行方法の使い分けは [docs/dotfilesのリンク管理.md](docs/dotfilesのリンク管理.md#実行方法の使い分け) を参照する。

## ポータビリティ

- ユーザー名をハードコードしない。
  - dotfiles は複数の Mac で異なるユーザー名で運用されるため、`/Users/<name>/...` と直書きせず `$HOME` または `~` を使う。
  - LaunchAgent は [config/mise/config.toml](config/mise/config.toml) の `[bootstrap.macos.launchd.agents]` で宣言する。`program` などのパス項目には `~`、`args`・`environment` の値には `{{ env.HOME }}` を指定し、plist 生成時に `mise` へ展開させる。
- repo の配置場所をハードコードしない。
  - 別マシンや別 worktree で repo の置き場が変わっても動く必要がある。`$HOME/dotfiles/...` のような repo 実体パスを外から名指ししない。
  - LaunchAgent や VS Code 設定など外部ツールからは `~/.local/bin/<name>.sh` または `$HOME/.local/bin/<name>.sh` 経由で呼ぶ。実体は `home/.local/bin/` に置く。
