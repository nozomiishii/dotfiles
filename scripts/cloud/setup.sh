#!/bin/bash
# Claude Code on the web / Codex Cloud の Setup script 欄に貼る:
#   curl -fsSL https://raw.githubusercontent.com/nozomiishii/dotfiles/main/scripts/cloud/setup.sh | bash
set -euo pipefail

curl -fsSL "https://nozomiishii.github.io/dotfiles/cloud-setup.tar.gz" | tar xz

# Claude Code
mkdir -p ~/.claude
cp home/AGENTS.md ~/AGENTS.md
jq 'del(.statusLine, .sandbox)' home/.claude/settings.json >~/.claude/settings.json

# Codex
mkdir -p ~/.codex
cp home/AGENTS.md ~/.codex/AGENTS.md

# Antigravity / T3 Code
mkdir -p ~/.gemini/config/rules
cp home/AGENTS.md ~/.gemini/config/rules/AGENTS.md
cp home/AGENTS.md ~/.gemini/GEMINI.md

# Grok CLI
mkdir -p ~/.grok
cp home/AGENTS.md ~/.grok/AGENTS.md

# Agents (skills)
mkdir -p ~/.agents ~/.claude/skills
cp -R home/.agents/. ~/.agents/
cp -R home/.agents/skills/. ~/.claude/skills/

# mise
if ! command -v mise >/dev/null 2>&1; then
  curl -fsSL https://mise.run | MISE_INSTALL_PATH=/usr/local/bin/mise sh
fi

rm -rf home/
