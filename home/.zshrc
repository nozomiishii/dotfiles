# 非ログインシェルでも mise 管理の starship / carapace / fzf を引けるよう先に通す
export PATH="$HOME/.local/share/mise/shims:${XDG_BIN_HOME:-$HOME/.local/bin}:$PATH"

# starship
export STARSHIP_CONFIG="$HOME/.config/starship/starship.toml"
if command -v starship >/dev/null; then
  eval "$(starship init zsh)"
fi

# zsh の補完システムを初期化する
if [[ -d /opt/homebrew/share/zsh/site-functions ]]; then
  fpath=("/opt/homebrew/share/zsh/site-functions" $fpath)
fi
autoload -Uz compinit
zmodload -i zsh/complist
compinit

# carapace（複数シェル対応の補完エンジン）
export CARAPACE_BRIDGES='zsh,fish,bash,inshellisense'
export CARAPACE_EXCLUDES='make'
zstyle ':completion:*:*:make:*' tag-order targets
if command -v carapace >/dev/null; then
  # shellcheck source=/dev/null
  source <(carapace _carapace zsh)
fi

# fzf-tab（zsh のタブ補完を fzf プレビュー付きメニューに置き換える）
# compinit の後、zsh-syntax-highlighting より前に読み込む必要がある
brew_prefix="/opt/homebrew"
if [[ -d "$brew_prefix" ]]; then
  fzf_tab_path="$brew_prefix/share/fzf-tab/fzf-tab.zsh"

  # shellcheck source=/dev/null
  [[ -r "$fzf_tab_path" ]] && source "$fzf_tab_path"

  if command -v eza >/dev/null; then
    zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza -1 --color=always $realpath'
  fi
fi

# fzf のキーバインドとファジー補完を有効にする
if command -v fzf >/dev/null; then
  # shellcheck source=/dev/null
  source <(fzf --zsh)
fi

# シンタックスハイライト（他の補完プラグインより後に読み込む）
if [[ -n "$brew_prefix" ]]; then
  zsh_syntax_highlighting_path="$brew_prefix/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
  if [[ -r "$zsh_syntax_highlighting_path" ]]; then
    # shellcheck source=/dev/null
    source "$zsh_syntax_highlighting_path"
  fi
fi
unset brew_prefix fzf_tab_path zsh_syntax_highlighting_path

# Config
source "$HOME/.zsh/config.zsh"

# Aliases
# oh-my-zsh の git プラグイン（config/mise/config.toml の [bootstrap.repos] で取得）
if [[ -r "$HOME/.local/share/ohmyzsh/lib/git.zsh" && -r "$HOME/.local/share/ohmyzsh/plugins/git/git.plugin.zsh" ]]; then
  # プロンプトは starship を使うため、oh-my-zsh 側の非同期プロンプトフックを無効化する
  zstyle ':omz:alpha:lib:git' async-prompt no
  # 上流スクリプト内のトップレベル local 変数がシェルへ漏れないよう無名関数内で読み込む
  () {
    source "$HOME/.local/share/ohmyzsh/lib/git.zsh"
    source "$HOME/.local/share/ohmyzsh/plugins/git/git.plugin.zsh"
  }
fi
source "$HOME/.zsh/alias/git.zsh"
source "$HOME/.zsh/alias/alias.zsh"

# Functions
source "$HOME/.zsh/functions.zsh"

# Ghostty シェル統合
if [[ -n "$GHOSTTY_RESOURCES_DIR" ]]; then
  builtin source "/Applications/Ghostty.app/Contents/Resources/ghostty/shell-integration/zsh/ghostty-integration"
fi

# mise
if command -v mise >/dev/null; then
  eval "$(mise activate zsh)"
  # https://mise.jdx.dev/installing-mise.html#autocompletion
  # shellcheck source=/dev/null
  source <(mise completion zsh)
fi

# pm（VS Code Project Manager のプロジェクトへ移動する CLI）
export PM_CONFIG="$HOME/Code/nozomiishii/infra/projects.json"
if (( $+commands[pm] )); then
  eval "$(command pm init zsh)"
  # Option+j (ESC+j / ∆)
  bindkey -s '^[j' 'pm^M'
  bindkey -s '∆' 'pm^M'
fi
