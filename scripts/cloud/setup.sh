#!/bin/bash
# Claude Code on the web / Codex Cloud の Setup script 欄に貼る:
#   curl -fsSL https://raw.githubusercontent.com/nozomiishii/dotfiles/main/scripts/cloud/setup.sh | bash
set -euo pipefail

curl -fsSL "https://nozomiishii.github.io/dotfiles/cloud-setup.tar.gz" | tar xz

# Claude Code
mkdir -p ~/.claude
jq 'del(.statusLine, .sandbox)' home/.claude/settings.json >~/.claude/settings.json

# Codex
mkdir -p ~/.codex
cp home/AGENTS.md ~/.codex/AGENTS.md

# Antigravity
mkdir -p ~/.gemini/config/rules
cp home/AGENTS.md ~/.gemini/config/rules/AGENTS.md

# Agents (skills)
# Antigravity 2.36.0 以降は ~/.agents/skills を直接読むため、~/.gemini/config/skills へはコピーしない
mkdir -p ~/.agents ~/.claude/skills
cp -R home/.agents/. ~/.agents/
cp -R home/.agents/skills/. ~/.claude/skills/

# mise
if ! command -v mise >/dev/null 2>&1; then
  curl -fsSL https://mise.run | MISE_INSTALL_PATH=/usr/local/bin/mise sh
fi

rm -rf home/
