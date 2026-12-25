# oh-my-zsh の git プラグイン（~/.local/share/ohmyzsh）に対する独自の上書き・追加

# サブモジュールや入れ子の未追跡リポジトリも含めて完全に初期状態へ戻す（-ff・-x）
alias gpristine='git reset --hard && git clean -dffx'

# 上流の gmtl / gmtlvim より短い別名
alias gmt='git mergetool --no-prompt'
alias gmtvim='git mergetool --no-prompt --tool=vimdiff'

# 上流の gpr / gprv / gpra / gprav の旧名互換
alias gup='git pull --rebase'
alias gupv='git pull --rebase -v'
alias gupa='git pull --rebase --autostash'
alias gupav='git pull --rebase --autostash -v'

# 上流の gwt の短縮形
alias gw='git worktree'

# 直前のコミットだけ取り消し、変更はステージに残す
alias greset='git reset --soft HEAD^'

# 現在のブランチを main 最新へ rebase して同期する
function gmm() {
  git stash push
  git checkout main
  git pull origin main
  git checkout -
  git rebase main

  if git stash list | grep -q 'stash@{0}'; then
    git stash pop
  else
    echo "No stash found, skipping git stash pop."
  fi
}

alias gdd='hunk diff'
