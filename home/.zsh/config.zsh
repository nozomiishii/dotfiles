# ディレクトリ名だけで cd できるようにする
setopt autocd

# cd の移動履歴をディレクトリスタックに記録する
DIRSTACKSIZE=8
setopt autopushd

# コマンド履歴の保存先と件数
HISTFILE=$HOME/.zsh_history
HISTSIZE=10000
SAVEHIST=10000

# 重複するコマンド履歴を保存しない
setopt hist_ignore_all_dups

# 先頭がスペースのコマンドは履歴に残さない
setopt hist_ignore_space

# 複数のターミナル間でコマンド履歴を共有する
setopt share_history
