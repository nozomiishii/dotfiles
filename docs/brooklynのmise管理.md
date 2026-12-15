---
tags:
  - dotfiles
  - mise
  - macos
aliases:
  - brooklyn
  - bootstrap.packages
  - mise run packages
  - brew-cask
---

# brooklyn の mise 管理

宣言を `mise` へ寄せる方針の検証も兼ねて、`brooklyn` は `Brewfile` ではなく [home/.config/mise/config.toml](../home/.config/mise/config.toml) の `[bootstrap.packages]`（[mise bootstrap ドキュメント](https://mise.jdx.dev/bootstrap.html)）に `brew-cask:nozomiishii/tap/brooklyn` として置く。

## mise で管理する理由

`brooklyn` を `mise` から常用することで、導入手順が壊れたときにすぐ気づける状態を保つ。

- 該当ファイル変更時の PR CI で `install.sh` 経由のインストールが検証される
- `scripts/homebrew.sh` に `brooklyn` 用の `brew trust` を置かずに済む
- 残りの cask を `mise` へ移すかどうかは [移行の追跡 issue](https://github.com/nozomiishii/dotfiles/issues/1688) で管理している

## タスクの呼び出し順

`mise install` は `[bootstrap.packages]` を処理しないため、`mise run packages` タスクを `[tasks.toolchains]` と `lefthook` の `post-merge` から呼ぶ。

- `post-merge` では `mise run homebrew && mise run packages` の順に直列実行し、`Brewfile` 側の整理と入れ替えが衝突しないようにしている

## 注意点

- cask の管理場所が `Brewfile` と `home/.config/mise/config.toml` の 2 箇所に分かれる
- `mise` 管理中は `brew reinstall --cask nozomiishii/tap/brooklyn` を実行しない（Caskroom のシンボリックリンクが衝突して壊れる。[tap 側の検証記録](https://github.com/nozomiishii/homebrew-tap/issues/63#issuecomment-5354544338)）
  - 通常の更新や入れ直しは `mise run packages` を使う
- `Brewfile` へ戻すときは、衝突を避けるため次の順で行う
  - `home/.config/mise/config.toml` からエントリを消し、`mise bootstrap packages prune --manager brew-cask --yes` で実体と記録を消す
  - `Brewfile` にエントリを戻し、`scripts/homebrew.sh` の `brew trust` 対象へ `nozomiishii/tap/brooklyn` を戻してから `mise run homebrew` を実行する
- `Brewfile` 管理のマシンから初回移行するとき、`post-merge` で `homebrew` の後に `packages` が失敗すると、`mise run packages` をやり直すまで `brooklyn` が未導入のままになる
- `brew-cask` はバージョン固定に対応しておらず Renovate も解析しないため、実行時の最新版が入る
