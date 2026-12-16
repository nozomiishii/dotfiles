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
  - miserc.toml
---

# mise によるパッケージ管理

CLI ツール・システム向け formula・macOS GUI アプリはすべて [home/.config/mise/config.toml](../home/.config/mise/config.toml) に集約し、[mise](https://mise.jdx.dev/) 単体で導入から更新までを完結させる。

## 宣言先の使い分け

言語ランタイムや配布バイナリがある CLI は `[tools]`、OS の依存ライブラリ・シェルプラグイン・GUI アプリは `[bootstrap.packages]`（[mise bootstrap packages](https://mise.jdx.dev/bootstrap/packages/)）に置く。

| 選択肢 | 対象 | 選んだ理由 | トレードオフ |
| --- | --- | --- | --- |
| `[tools]` | 言語・バイナリ配布 CLI（`node`・`stripe`・`nightlight` 等） | バージョン固定と Renovate による自動更新が効き、プロジェクト間の切り替えにも対応する | macOS 専用 formula や GUI アプリは扱えない |
| `[bootstrap.packages]`（`brew:` / `brew-cask:`） | `/opt/homebrew` に置く formula・cask（採用） | Homebrew 本体なしで公式ボトルや cask を直接取得でき、宣言を `mise` に統一できる | バージョン固定は不可。既存 Homebrew 導入済み cask と `.pkg` 形式 cask は `prune` で自動削除されない |
| Homebrew（`Brewfile` + `brew bundle`） | formula / cask の一括管理（不採用） | `--force-cleanup` で未宣言 cask も含めて一括削除できる | `mise` とは別に Ruby 製 CLI の導入・管理が必要になる |

## 1 ファイルでの環境出し分け

すべての `[bootstrap.packages]` は [home/.config/mise/config.toml](../home/.config/mise/config.toml) の 1 ファイルにまとめ、[home/.config/mise/miserc.toml](../home/.config/mise/miserc.toml) と環境変数で適用範囲を切り替える。

- **1 ファイルにまとめる理由**: `mise bootstrap packages prune` は読み込まれた設定に載っていないパッケージを削除対象にするため、環境ごとにファイルを分けるとローカル実行時に別ファイル側のアプリが誤って削除対象になる危険がある
- **ローカルの既定**: `home/.config/mise/miserc.toml` で `env = ["desktop"]` を設定し、通常コマンド（`mise run packages` や `prune`）が常に全パッケージを認識する
- **CI での絞り込み**: [install.sh](../install.sh) は `CI=true` のときに `MISE_ENV=ci` を設定して `miserc.toml` を上書きし、`env = "desktop"` が付いた `[bootstrap.packages]` をスキップして最小構成だけを検証する（`[tools]` は通常どおり `os` 指定に従って処理される。[mise 環境設定](https://mise.jdx.dev/configuration/environments.html)）
  - デメリットとして、`env = "desktop"` のパッケージやアプリはローカル Mac でのみ検証される

## Mac App Store アプリを手動導入にする理由

Mac App Store アプリは `mas:` バックエンド（[mise mas](https://mise.jdx.dev/bootstrap/packages/mas.html)）を使わず、App Store から手動でインストールする。

- `mas` は App Store へのサインイン・認証・Spotlight インデックスを前提とするため、無人の初期セットアップ（`install.sh`）では完了しない
- Xcode などの導入後もライセンス同意や初回起動設定が手動で残り、自動削除（`prune`）にも非対応のため宣言管理の利点が薄い
- Safari 拡張は Safari 設定の「デバイス間で共有」から必要に応じて有効化する

## 運用上の注意点

通常の導入・更新・整理は [mise.toml](../mise.toml) の `[tasks.packages]` と `mise bootstrap` サブコマンドで行う。

- **更新手順**: `mise install` は `[bootstrap.packages]` を処理しないため、システムパッケージと `/etc/paths.d/homebrew` の適用・更新は `mise run packages`（および `lefthook` の `post-merge`）で実行する
- **`launchd` での PATH 解決**: Homebrew 本体を使わない環境でも `launchd` エージェント（`bash -l`）から `/opt/homebrew/bin` を引けるよう、`[bootstrap.files."/etc/paths.d/homebrew"]` でパス定義を管理している
- **Homebrew 導入済み cask との共存**: Homebrew が導入した既存 cask は `installed and managed by Homebrew` と認識され、`mise run packages` の `apply` / `upgrade` ではエラーにならずスキップされる
  - `mise` 管理へ切り替えたい場合は `brew uninstall --cask <token>` のあとに `mise run packages` を実行する
- **削除（`prune`）の制約**:
  - `MISE_ENV` 環境変数を指定すると `miserc.toml` の `env = ["desktop"]` が上書きされるため、`mise bootstrap packages prune` は別の `MISE_ENV` を設定していない状態で実行する
  - `brew-cask` の `prune` は `mise` 自身が導入した未変更 cask のみを対象にし、Homebrew が入れた cask・自動更新アプリ・`.pkg` 形式の cask（`tailscale-app`・`google-drive`・`nordvpn`・`zoom`・`jump-desktop-connect`）は自動削除しない
  - `brooklyn` などの mise 管理 cask に `brew reinstall --cask` を実行すると Caskroom のリンクが競合するため、再導入や更新は `mise run packages` を使う
- **バージョン固定**: `brew:` はバージョン付き formula 名（例: `postgresql@17`）のみ対応し、`brew-cask:` は常に実行時の最新版が入る
