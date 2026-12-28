# dotfiles

English | [日本語](README.ja.md)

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

## After installation

Restart

```shell
sudo reboot
```

## Required app setup

- Raycast
  - Set up ⌘ Space first to move smoothly. Handle login and other settings later.

- 1Password
  - Settings > General > Shortcuts > Show Quick Access: ⌥⌘X

- Chrome
- ChatGPT
- Claude Code
- Jump Desktop

- GitHub login and download repositories

```shell
mise run gh-login
mise --cd "$HOME/Code/nozomiishii/dotfiles" run repo
```

- Google Workspace CLI (`gws`) login

```shell
mise --cd "$HOME/Code/nozomiishii/infra" run gws-setup
```

## System Settings

- Screen Saver settings
- Privacy & Security > FileVault > Turn On
- Time Machine settings

## Other app setup

Manual setup notes for optional apps are in [Optional app setup](docs/任意アプリの手動設定.md) (Japanese).

## Documentation

Design decisions, symlink management, package management, and maintenance guides are listed in [Documentation index](docs/README.md) (Japanese).
