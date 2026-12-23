#!/usr/bin/env bash

# エラー・未定義変数・パイプラインの失敗で終了し、リダイレクトによる上書きを防ぐ
set -Ceuo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

echo '👨‍🍳 mise'

# https://mise.jdx.dev/installing-mise.html
# install.sh 経由では事前に導入済みのため、単体復旧時など未導入のときだけ入れる
if [ ! -x "$HOME/.local/bin/mise" ]; then
  echo '- 👨‍🍳 Install mise'
  curl -fsSL https://mise.run | sh
fi

# インストーラの導入先 ~/.local/bin は非対話 shell の PATH に無い
export PATH="$HOME/.local/bin:$PATH"

echo "- 👨‍🍳 mise $(mise --version)"

# clone 直後の mise.toml は untrusted なので、task を呼ぶ前に信頼する
echo '- 👨‍🍳 Link dotfiles'
mise trust "$DOTFILES_DIR/mise.toml"
# リンクに repo の [tools] は要らない。ここで入れるとネットワーク待ちが増える
MISE_TASK_RUN_AUTO_INSTALL=0 mise -C "$DOTFILES_DIR" run link

# パッケージ・macOS 設定・ツールの導入は install.sh の mise bootstrap（単体更新は各 mise タスク）が担う
echo "👨‍🍳 mise setup is complete 🎉"
