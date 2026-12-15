---
tags:
  - dotfiles
  - macos
aliases:
  - Brewfile
  - brew bundle
  - mas
  - Mac App Store
  - HOMEBREW_BUNDLE_CLEANUP_NO_MAS
---

# Brewfile の運用

Homebrew で管理するパッケージは [Brewfile](../Brewfile) 1 ファイルにまとめ、Mac App Store アプリは `mas` を使わず手動で入れる。

## 1 ファイルにまとめる理由

`Brewfile` を複数ファイルに分けると、`brew bundle --verbose --force-cleanup --force` が「残すべきパッケージ」とみなす一覧が実行方法によって食い違い、別ファイル側のアプリが意図せずアンインストールされる。

- 1 ファイルにまとめれば、`install.sh` でも `mise run homebrew` でも適用内容が一致する
- macOS ローカル向けのパッケージは `if OS.mac? && !ENV["CI"]` で囲み、CI ではブロック外の最小限のパッケージだけを入れる
- デメリットとして、初回の `install.sh` は大きめのアプリ（Blender・Android Studio 等）も一括で入れるため時間が長くなり、ブロック内のパッケージ検証はローカル頼みになる
- 分割したくなったときは、cleanup が常に全ファイルを連結した一覧を使う仕組みを先に用意する

## Mac App Store アプリを入れない理由

`brew bundle --force-cleanup` は、`Brewfile` に `mas` の行が 1 つでもあると、そこに書かれていないインストール済み Mac App Store アプリをすべて削除対象にする。

- `brew bundle --force-cleanup` を 1 コマンドで実行すると、ガード用の `HOMEBREW_BUNDLE_CLEANUP_NO_MAS` が読まれない（Homebrew 6.0.12 の実装で確認）
- `Brewfile` に `mas` の行を書かなければ Mac App Store アプリの cleanup 自体がスキップされるため、`mas` 本体を入れず App Store から手動で入れる
- Safari 拡張も Safari 設定の「デバイス間で共有」から必要に応じて入れる
- `mas` 管理を導入する場合は、`brew bundle --force-cleanup` 側で MAS 除外が効くようになるか、依存パッケージを巻き添え削除せずに `brew bundle cleanup --no-cleanup-mas` を分離できることを確認してから進める（[scripts/homebrew.sh](../scripts/homebrew.sh) では依存の巻き添え削除を防ぐため install と cleanup を一体化している）
