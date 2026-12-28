# dotfiles

[English](README.md) | 日本語

<!-- Main Image -->
<br>
<div align="center">
  <img src="https://media.giphy.com/media/LqajRC2pU0Je8/giphy.gif" alt="Brow my mind" width="480" />
</div>
<div align="right">
  <small>via GIPHY</small>
</div>
<br>

<!-- shields -->
<div align="center">
  <a target="_blank" href="https://twitter.com/nozomiishii_dev">
    <img alt="twitter" src="https://img.shields.io/twitter/follow/nozomiishii_dev?style=social&label=Follow">
  </a>
</div>
<br>

## 📦 New Macbook? Awesome

### Install

```shell
curl -fsSL https://dotfiles.nozomiishii.dev | bash
```

## インストール後の作業

再起動

```shell
sudo reboot
```

## 必須アプリの設定

- Raycast
  - ⌘ Space が使えるようにだけしておく。まず移動をスムーズにし、ログインなどは後から行う。

- 1Password
  - Settings > General > Shortcuts > Show Quick Access: ⌥⌘X

- Chrome
- ChatGPT
- Claude Code
- Jump Desktop

- GitHub ログインとリポジトリのダウンロード

```shell
mise run gh-login
mise --cd "$HOME/Code/nozomiishii/dotfiles" run repo
```

- Google Workspace CLI (`gws`) のログイン

```shell
mise --cd "$HOME/Code/nozomiishii/infra" run gws-setup
```

## システム設定

- スクリーンセーバーの設定
- プライバシーとセキュリティ > FileVault > オンにする
- Time Machine の設定

## その他アプリの設定

初期セットアップの必須項目に含めない任意アプリの手動設定は [任意アプリの手動設定](docs/任意アプリの手動設定.md) を参照する。

## ドキュメント

設計判断、リンク管理、パッケージ管理、運用手順は [ドキュメント一覧](docs/README.md) を参照する。
