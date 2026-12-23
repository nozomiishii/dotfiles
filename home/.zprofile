# OS 標準（/usr/bin/git 等）ではなく /opt/homebrew 側のコマンドを優先して使うため PATH の先頭に足す
export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:$PATH"

# 言語・文字コード設定
export LANG="en_US.UTF-8"

# grep のハイライト設定
export GREP_OPTIONS='--color=always'
export GREP_COLOR='1;32'

# man コマンドの出力を bat でシンタックスハイライトする
export MANPAGER="sh -c 'col -bx | bat -l man -p'"

# VS Code CLI
export PATH="$PATH:/Applications/Visual Studio Code.app/Contents/Resources/app/bin"

# OrbStack
export DOCKER_HOST="unix:///Users/$USER/.orbstack/run/docker.sock"

# Obsidian CLI
export PATH="$PATH:/Applications/Obsidian.app/Contents/MacOS"

# OrbStack の CLI・シェル統合を読み込む
# shellcheck disable=SC1090
source ~/.orbstack/shell/init.zsh 2>/dev/null || :

# mise shims - .zshrc を読まない IDE や非対話シェル向け https://mise.jdx.dev/ide-integration.html
if [[ -x "$HOME/.local/bin/mise" ]]; then
  eval "$("$HOME/.local/bin/mise" activate zsh --shims)"
fi
