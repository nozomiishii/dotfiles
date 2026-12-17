---
tags:
  - dotfiles
  - git
  - github
aliases:
  - Git HTTPS
  - Git SSH
  - gh-login
  - gh auth git-credential
  - gh auth setup-git
  - credential.helper
  - op-ssh-sign
  - gpg.format
  - commit.gpgsign
---

# Git の HTTPS 認証

Git のリモート通信（`clone` / `fetch` / `pull` / `push`）は HTTPS（`gh auth git-credential`）に統一し、`git commit` の署名（1Password の SSH 鍵）とは分離して運用する。

```mermaid
flowchart LR
  subgraph transport["リモート通信（HTTPS）"]
    G1["git clone / fetch / pull / push"] --> H1["home/.gitconfig (gh auth git-credential)"]
    H1 --> K1["macOS Keychain (gh トークン)"]
    K1 --> GH1["GitHub"]
  end

  subgraph signing["コミット署名（独立）"]
    G2["git commit"] --> S1["1Password op-ssh-sign"]
    S1 --> K2["1Password SSH 鍵"]
  end
```

## 通信プロトコルに HTTPS を選ぶ理由

単一アカウント・複数 Mac（無人稼働の Mac mini を含む）の環境では、1Password のロック状態やネットワーク制約に引っかかりにくい HTTPS（[GitHub Docs: About remote repositories](https://docs.github.com/en/get-started/git-basics/about-remote-repositories) の推奨方式）を採用する。

| 選択肢 | 認証に使うもの | 選んだ理由・利点 | トレードオフ・見送り理由 |
| --- | --- | --- | --- |
| HTTPS + `gh auth git-credential`（採用） | macOS Keychain に保存された `gh` の OAuth トークン | Mac mini など 1Password がロック中の環境でもリモート通信が通る。443 番ポートのため制限のある Wi-Fi でも接続でき、dotfiles 適用後は `mise run gh-login` のみで認証と clone の準備が整う | `.github/workflows/` の変更に `workflow` スコープが必要（`mise run gh-login` で自動付与して解消）。複数アカウントの切り替えは SSH より手間がかかる |
| SSH + 1Password SSH Agent（見送り） | 1Password の SSH 鍵 | `git` 操作ごとに 1Password 側で承認を挟め、`~/.ssh/config` で複数アカウントを分けやすい | 1Password がロック中や承認タイムアウト時にリモート・無人からの `pull` が止まる。既定の 22 番ポート制限下では `ssh.github.com:443` への個別設定が要る |

### 見直しのタイミング

- 1 台の Mac で複数の GitHub アカウントを頻繁に使い分ける必要が出たとき
- すべての `git push` に 1Password の物理承認（Touch ID）を必須にしたい運用へ変えるとき

## 運用上の注意点

認証設定は [home/.gitconfig](../home/.gitconfig) と [home/.config/mise/config.toml](../home/.config/mise/config.toml) の組み合わせで成り立っており、運用時は次の点を守る。

- `mise run gh-login` は [home/.gitconfig](../home/.gitconfig) をリンクした状態で実行する
  - リンク済みであれば `gh` が既存の `credential.helper` を検知して `~/.gitconfig` を書き換えない
- Git の HTTPS 認証設定には [home/.gitconfig](../home/.gitconfig) の `helper = !gh auth git-credential` を使い、`gh auth setup-git` は実行しない
  - `gh auth setup-git` はユーザー名と `gh` バージョンを含む絶対パスを `~/.gitconfig` へ書き込むため、別 Mac での再利用や `gh` のアップデート時に認証が壊れる
- [home/.gitconfig](../home/.gitconfig) の `https://github.com`・`https://gist.github.com` 設定にある `helper =`（空値指定）は消さない
  - git 本体の `system` 設定に含まれる `osxkeychain` を打ち消し、`gh` のみを呼ぶための指定（背景は [macOS で無人の git が Keychain 待ちで固まる](https://github.com/nozomiishii/brain/blob/main/brain/main/macOS%E3%81%A7%E7%84%A1%E4%BA%BA%E3%81%AEgit%E3%81%8CKeychain%E5%BE%85%E3%81%A1%E3%81%A7%E5%9B%BA%E3%81%BE%E3%82%8B.md) を参照）
- 1Password ロック中でも通るのはリモート通信に限られ、`git commit` には引き続き 1Password の解錠と SSH 署名設定が要る
  - [home/.gitconfig](../home/.gitconfig) で `gpg.format = ssh`・`commit.gpgsign = true` を設定しており、すべてのコミットで `op-ssh-sign` が呼ばれる
- 管理リポジトリの一括 clone スクリプト（[infra の clone_github_repos.sh](https://github.com/nozomiishii/infra/blob/main/scripts/clone_github_repos.sh)）も HTTPS を使い、冒頭で `gh` の認証状態を確認する
