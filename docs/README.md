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
- [Git の HTTPS 認証](GitのHTTPS認証.md): リモート通信を HTTPS（`gh`）に統一する理由と、`gh-login`・コミット署名との運用上の注意点
- [mise によるパッケージ管理](miseによるパッケージ管理.md): `mise` への集約方針、1 ファイルにまとめる理由、運用上の注意点
- [Raycast 設定の自動バックアップ](Raycast設定の自動バックアップ.md): `~/Desktop` を監視先にして自動 PR を作る仕組みと注意点
- [Grok Build を常に IDE View で開く](<Grok Build を常に IDE View で開く.md>): Raycast の Project Manager 拡張から `--classic` で開くためのラッパー `.app` の仕組みと方針

## エージェント

- [外部スキルの管理](外部スキルの管理.md): `vercel-labs/skills` と `home/skills-lock.json` による配布と手動更新の方針
- [Statusline 実装ガイド](statusline.md): Claude Code の statusline を編集・確認するときの手順

## 手順

- [macOS を再インストール](<macOS を再インストール.md>): macOS を入れ直す前に行う準備チェックリスト
