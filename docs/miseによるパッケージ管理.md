---
tags:
  - dotfiles
  - mise
  - macos
aliases:
  - bootstrap.packages
  - mise run packages
  - brew
  - brew-cask
  - mas
  - Mac App Store
---

# mise によるパッケージ管理

日常使う CLI ツール・システム向け formula・macOS GUI アプリは [config/mise/config.toml](../config/mise/config.toml) にまとめ、リポジトリ固有の開発 CLI は各リポジトリの `mise.toml` に分けて [mise](https://mise.jdx.dev/) で導入から更新までを管理する。

## 宣言先の使い分け

言語ランタイムや配布バイナリがある CLI は `[tools]`、OS の依存ライブラリ・シェルプラグイン・GUI アプリは `[bootstrap.packages]`（[mise bootstrap packages](https://mise.jdx.dev/bootstrap/packages/)）に置く。

| 選択肢 | 対象 | 選んだ理由 | トレードオフ |
| --- | --- | --- | --- |
| `[tools]` | 言語・バイナリ配布 CLI（`node`・`gh`・`fzf`・`starship` 等） | バージョン固定と Renovate による自動更新が効き、プロジェクト間の切り替えにも対応する | macOS 専用 formula や GUI アプリは扱えない |
| `[bootstrap.packages]`（`brew:` / `brew-cask:`） | `/opt/homebrew` に置く formula・cask（採用） | Homebrew 本体なしで公式ボトルや cask を直接取得でき、宣言を `mise` に統一できる | バージョン固定は不可。既存 Homebrew 導入済み cask と `.pkg` 形式 cask は `prune` で自動削除されない |
| Homebrew（`Brewfile` + `brew bundle`） | formula / cask の一括管理（不採用） | `--force-cleanup` で未宣言 cask も含めて一括削除できる | `mise` とは別に Ruby 製 CLI の導入・管理が必要になる |

- 認証や日常操作でリポジトリ外からも使う CLI（`op`・`gh`・`awscli`・`gcloud-cli` 等）はグローバル設定に置き、リポジトリ固有の開発・検証 CLI（`hadolint`・`shellcheck`・`stripe` 等）は使うリポジトリ側の `mise.toml` に宣言する

## 1 ファイルにまとめる理由

すべての `[bootstrap.packages]` は環境ごとにファイルを分けず、[config/mise/config.toml](../config/mise/config.toml) の 1 ファイルにまとめる。

- `mise bootstrap packages prune` は読み込まれた設定に載っていないパッケージを削除対象にするため、ファイルを分けると読み込み条件次第で別ファイル側のアプリが誤って削除対象になる危険がある
- 1 ファイルに集約すれば、[install.sh](../install.sh) でも日常の `mise run packages`・`prune` でも常に同じパッケージ一覧を参照できる

## Mac App Store アプリを手動導入にする理由

Mac App Store アプリは `mas:` バックエンド（[mise mas](https://mise.jdx.dev/bootstrap/packages/mas.html)）を使わず、App Store から手動でインストールする。

- `mas` は App Store へのサインイン・認証・Spotlight インデックスを前提とするため、無人の初期セットアップ（`install.sh`）では完了しない
- Xcode などの導入後もライセンス同意や初回起動設定が手動で残り、自動削除（`prune`）にも非対応のため宣言管理の利点が薄い
- Safari 拡張は Safari 設定の「デバイス間で共有」から必要に応じて有効化する

## 運用上の注意点

通常の導入・更新・整理は [mise.toml](../mise.toml) の `[tasks.update]`・`[tasks.packages]` と `mise bootstrap` サブコマンドで行う。

- `mise install` は `[bootstrap.packages]` を処理しないため、システムパッケージの差分導入は `mise run update`、全パッケージの更新は `mise run packages` で実行する
  - `mise run update -- --upgrade` を使うとリポジトリ同期と各 bootstrap フェーズに加えて `[bootstrap.packages]` もまとめて更新できる。固定バージョンの `[tools]` は `--bump` されない
- `mise` の `brew:` / `brew-cask:` は Homebrew 本体（`brew` コマンド）を使わず `/opt/homebrew` に直接展開するため、ログインシェル（[home/.zprofile](../home/.zprofile)）と LaunchAgent（[config/mise/config.toml](../config/mise/config.toml) の `environment.PATH`）で `/opt/homebrew/bin` を `PATH` に通している
- Homebrew が導入した cask（`/opt/homebrew/Caskroom/<token>/.metadata` を持つもの）は `installed and managed by Homebrew` と判定されて `apply` / `upgrade` / `prune` の対象外になる。`mise` 管理（`.mise-cask.toml`）へ揃える場合は、対象の Caskroom ディレクトリ（`/opt/homebrew/Caskroom/<token>`）とアプリを取り除いたうえで `mise run packages` を実行する
- `brew-cask` の `prune` は `mise` 自身が導入した未変更 cask のみを対象にし、自動更新アプリや `.pkg` 形式の cask（例: `zoom`）は自動削除しない
  - 導入している cask の一覧は [config/mise/config.toml](../config/mise/config.toml) を参照する
- `brew:` のバージョン指定はバージョン付き formula 名（例: `postgresql@17`）のみ対応し、通常の formula と `brew-cask:` は常に実行時の最新版が入る
