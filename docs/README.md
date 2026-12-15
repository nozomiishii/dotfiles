---
tags:
  - index
aliases:
  - dotfiles ドキュメント
  - docs 目次
---

# dotfiles ドキュメント

`dotfiles` の設計判断・運用ルール・手順書の一覧。

## 環境構築・パッケージ

- [dotfiles のリンク管理](dotfilesのリンク管理.md): `home/` から `~` へのリンクを `mise` の `[tasks.link]` で管理する理由と注意点
- [Brewfile の運用](Brewfileの運用.md): `Brewfile` の 1 ファイル構成と Mac App Store アプリを `mas` で管理しない理由
- [brooklyn の mise 管理](brooklynのmise管理.md): `brooklyn` を `mise` の `[bootstrap.packages]` で管理する理由と戻す手順
- [環境変数の管理](環境変数の管理.md): `direnv` を使わず `mise.toml` の `[env]` を使う理由と信頼設定の方針
- [Xcode Command Line Tools の自動導入](Xcode-Command-Line-Toolsの自動導入.md): `install.sh` でヘッドレス導入を使う理由と注意点
- [Raycast 設定の自動バックアップ](Raycast設定の自動バックアップ.md): `~/Desktop` を監視先にして自動 PR を作る仕組みと注意点

## エージェント・シークレット運用

- [1Password のシークレット構成](1Passwordのシークレット構成.md): vault・item・section の分け方を選んだ理由と注意点
- [外部スキルの管理](外部スキルの管理.md): `vercel-labs/skills` と `home/skills-lock.json` による配布と手動更新の方針
- [PR タイトルの検証方針](PRタイトルの検証方針.md): ローカル検証を持たず CI に任せる理由と導入時の落とし穴
- [Superpowers による開発フロー](Superpowersによる開発フロー.md): 開発フローを Superpowers プラグインに任せる理由と `/doc` との役割分担
- [Statusline 実装ガイド](statusline.md): Claude Code の statusline を編集・確認するときの手順

## 手順・メモ

- [カスタマイズ](カスタマイズ.md): `Brewfile` 追加や macOS の `defaults` を調べるときのコマンドメモ
- [macOS を再インストール](<macOS を再インストール.md>): macOS を入れ直す前に行う準備チェックリスト
- [トラブルシューティング](トラブルシューティング.md): オーディオやサードパーティアプリの不調時の確認メモ
- [参考](参考.md): 参考にした dotfiles・チートシート・ドキュメント一覧
