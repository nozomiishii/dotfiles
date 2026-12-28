---
tags:
  - macos
aliases:
  - macOS 初期化
  - クリーンインストール
  - すべてのコンテンツと設定を消去
---

# macOS を再インストール

macOS を入れ直す前に行う準備チェックリスト。上から順に進める。

## Bluetooth デバイスのペア解除

システム設定 > Bluetooth で、登録済みのデバイスをすべてペア解除する。

## アプリ・CLI の後片付け

- TablePlus: ライセンス登録画面からライセンスを解除する
- GitHub CLI（任意）: [GitHub CLI の認可一覧](https://github.com/settings/apps/authorizations) から失効できる
  - 失効すると全マシンの `gh` トークンが無効になるため注意する

## すべてのコンテンツと設定を消去

システム設定 > 一般 > 転送またはリセット > すべてのコンテンツと設定を消去 を選び、案内に従って Apple Account のサインアウトと「Mac を探す」のオフまで完了させる。

- [Apple サポート: Mac を売却、譲渡、下取り、リサイクルする前にやっておくべきこと（日本語）](https://support.apple.com/ja-jp/HT201065)
- [Apple Support: What to do before you sell, give away, trade in, or recycle your Mac (English)](https://support.apple.com/en-gb/HT201065)
