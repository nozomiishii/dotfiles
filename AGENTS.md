# Repository Guidelines

macOS の開発環境セットアップを自動化する dotfiles リポジトリ。`home/` 内の dotfiles は mise の [\[dotfiles\]](https://mise.jdx.dev/dotfiles.html)（symlink-each）で `~` に、`config/mise/` は `~/.config/mise` にシンボリックリンクされる。

## 設定の更新

- `~/` 配下のファイルを新規作成・編集する前に、まず `home/` または `config/mise/` に対応するソースがないか確認し、あればそちらを編集する。
  - `mise run link` でシンボリックリンクを更新する。
  - worktree から叩いても張られるのは本体の `home/`。worktree で追加したファイルは merge するまで `~` に現れない。

## ポータビリティ

- ユーザー名をハードコードしない。
  - dotfiles は複数の Mac で異なるユーザー名で運用されるため、`/Users/<name>/...` と直書きせず `$HOME` または `~` を使う。
  - LaunchAgent は [config/mise/config.toml](config/mise/config.toml) の `[bootstrap.macos.launchd.agents]` で宣言し、`program` などのパス項目は `~`、`args`・`environment` の値は `{{ env.HOME }}` でホームディレクトリを指定する（`mise` が plist 生成時に展開する）。
- repo の配置場所をハードコードしない。
  - 別マシンや別 worktree で repo の置き場が変わっても動く必要がある。`$HOME/dotfiles/...` のような repo 実体パスを外から名指ししない。
  - LaunchAgent や VS Code 設定など外部ツールからは `~/.local/bin/<name>.sh`（または `$HOME/.local/bin/<name>.sh`）経由で呼ぶ。実体は `home/.local/bin/` に置く。
