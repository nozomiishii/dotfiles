#!/bin/bash
# Claude Code on the web / Codex Cloud の Setup script 欄に貼る:
#   curl -fsSL https://raw.githubusercontent.com/nozomiishii/dotfiles/main/scripts/cloud/setup.sh | bash
set -euo pipefail

curl -fsSL "https://nozomiishii.github.io/dotfiles/cloud-setup.tar.gz" | tar xz

# Claude Code
mkdir -p ~/.claude
jq 'del(.statusLine, .sandbox)' home/.claude/settings.json >~/.claude/settings.json

# Agents (MCP)
# 非公開の共通 AGENTS.md・ガイド・スキルは brain リポジトリで管理しているため公開 tarball には含めない
mkdir -p ~/.agents
cp -R home/.agents/. ~/.agents/

# mise
if ! command -v mise >/dev/null 2>&1; then
  curl -fsSL https://mise.run | MISE_INSTALL_PATH=/usr/local/bin/mise sh
fi

rm -rf home/
