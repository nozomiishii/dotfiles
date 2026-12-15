---
tags:
  - index
aliases:
  - dotfiles ドキュメント
  - docs 目次
---

# dotfiles ドキュメント

`dotfiles` 固有の設計判断・運用手順の一覧。

## 環境構築・パッケージ

- [dotfiles のリンク管理](dotfilesのリンク管理.md): `mise` の `[tasks.link]` を使う理由、`[tasks.toolchains]` と分ける理由、復旧時の注意点
- [Brewfile の運用](Brewfileの運用.md): `Brewfile` の 1 ファイル構成と Mac App Store アプリを `mas` で管理しない理由
- [brooklyn の mise 管理](brooklynのmise管理.md): `brooklyn` を `mise` の `[bootstrap.packages]` で管理する理由と戻す手順
- [Raycast 設定の自動バックアップ](Raycast設定の自動バックアップ.md): `~/Desktop` を監視先にして自動 PR を作る仕組みと注意点

## エージェント

- [外部スキルの管理](外部スキルの管理.md): `vercel-labs/skills` と `home/skills-lock.json` による配布と手動更新の方針
- [Statusline 実装ガイド](statusline.md): Claude Code の statusline を編集・確認するときの手順

## 手順

- [macOS を再インストール](<macOS を再インストール.md>): macOS を入れ直す前に行う準備チェックリスト
