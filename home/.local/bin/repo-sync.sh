#!/usr/bin/env bash
# ~/Code/<owner>/<repo> を巡回し、デフォルトブランチが clean なリポジトリだけ安全に早送りする。
set -uo pipefail

export GIT_TERMINAL_PROMPT=0
export GH_PROMPT_DISABLED=1
export GIT_OPTIONAL_LOCKS=0
export GIT_SSH_COMMAND="ssh -o BatchMode=yes -o IdentityAgent=none -o IdentitiesOnly=yes -o ConnectTimeout=15"
export PATH="$PATH:$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin"

repo_root="${REPO_SYNC_ROOT:-$HOME/Code}"

log() {
  printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"
}

# 1Password SSH Agent 回避・未 push タグ保護・hook 抑止・通信タイムアウトをまとめて指定する。
git_bg() {
  local dir="$1"
  shift
  git -C "$dir" \
    -c "url.https://github.com/.insteadOf=git@github.com:" \
    -c "url.https://github.com/.insteadOf=ssh://git@github.com/" \
    -c "url.https://github.com/.insteadOf=ssh://git@github.com:22/" \
    -c fetch.pruneTags=false \
    -c submodule.recurse=false \
    -c core.hooksPath=/dev/null \
    -c http.lowSpeedLimit=1000 \
    -c http.lowSpeedTime=30 \
    "$@" </dev/null
}

is_clean_branch() {
  local dir="$1" branch="$2"
  [ "$(git -C "$dir" symbolic-ref --quiet --short HEAD </dev/null 2>/dev/null || true)" = "$branch" ] &&
    [ -z "$(git -C "$dir" status --porcelain </dev/null 2>/dev/null || printf 'dirty\n')" ]
}

sync_repo() {
  local dir="$1" name="" branch="" before="" after="" link_err=""
  local git_dir="$dir/.git"

  # シンボリックリンク・worktree・rebase/merge 途中は触らない
  [ ! -L "$dir" ] && [ -d "$git_dir" ] || return 0
  [ ! -e "$git_dir/index.lock" ] && [ ! -d "$git_dir/rebase-merge" ] &&
    [ ! -d "$git_dir/rebase-apply" ] && [ ! -f "$git_dir/MERGE_HEAD" ] || return 0

  branch="$(git -C "$dir" symbolic-ref --quiet --short refs/remotes/origin/HEAD </dev/null 2>/dev/null || true)"
  branch="${branch#origin/}"
  branch="${branch:-main}"

  is_clean_branch "$dir" "$branch" || return 0
  before="$(git -C "$dir" rev-parse --verify --quiet HEAD </dev/null || true)"
  [ -n "$before" ] || return 0

  git_bg "$dir" fetch --prune --quiet origin "$branch" 2>/dev/null || return 0
  after="$(git -C "$dir" rev-parse --verify --quiet "refs/remotes/origin/$branch" </dev/null || true)"
  [ -n "$after" ] && [ "$before" != "$after" ] || return 0
  git -C "$dir" merge-base --is-ancestor "$before" "$after" </dev/null 2>/dev/null || return 0

  # fetch 中のブランチ切替・コミット・編集を検知してマージを中止する
  is_clean_branch "$dir" "$branch" &&
    [ "$(git -C "$dir" rev-parse --verify --quiet HEAD </dev/null || true)" = "$before" ] || return 0

  git_bg "$dir" merge --ff-only --quiet "refs/remotes/origin/$branch" 2>/dev/null || return 0
  name="${dir#"$repo_root"/}"
  log "updated: $name ($branch ${before:0:7}..${after:0:7})"

  # 自身の dotfiles で home/ の追加・削除・移動・型変更があったときだけ symlink を更新する
  if [ "$dir/home/.local/bin/repo-sync.sh" -ef "${BASH_SOURCE[0]}" ] &&
    [ -f "$dir/mise.toml" ] && grep -q '^\[dotfiles\]' "$dir/mise.toml" 2>/dev/null &&
    grep -q '^\[tasks\.link\]' "$dir/mise.toml" 2>/dev/null && command -v mise >/dev/null 2>&1 &&
    [ -n "$(git -C "$dir" diff-tree -r -M --name-only --no-commit-id --diff-filter=ADRT "$before" "$after" -- home/ </dev/null 2>/dev/null || true)" ]; then
    if link_err="$(mise -C "$dir" run --skip-tools link </dev/null 2>&1 >/dev/null)"; then
      log "relinked: $name"
    else
      log "error (mise run link): $name: $(printf '%s' "$link_err" | tr '\n' ' ')"
    fi
  fi
}

[ -d "$repo_root" ] || exit 0
command -v git >/dev/null 2>&1 || exit 0

shopt -s nullglob
for owner_dir in "$repo_root"/*; do
  [ ! -L "$owner_dir" ] && [ -d "$owner_dir" ] || continue
  for repo_dir in "$owner_dir"/*; do
    sync_repo "$repo_dir"
  done
done
