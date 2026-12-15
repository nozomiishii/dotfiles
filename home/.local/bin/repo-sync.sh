#!/usr/bin/env bash
# GitHub 上で更新された個人リポジトリを検知し、手元のデフォルトブランチを安全に早送りする。
# LaunchAgent から StartInterval で定期実行される前提のため、対話プロンプトや強制更新は一切行わない。
set -uo pipefail

export GIT_TERMINAL_PROMPT=0
export GH_PROMPT_DISABLED=1
# 1Password SSH Agent へのフォールバックによる承認ダイアログや通信ハングを防ぐ
export GIT_SSH_COMMAND="ssh -o BatchMode=yes -o IdentityAgent=none -o IdentitiesOnly=yes -o ConnectTimeout=15"
export PATH="$PATH:$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin"

repo_root="${REPO_SYNC_ROOT:-$HOME/Code}"
cache_dir="${REPO_SYNC_CACHE_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/repo-sync}"
api_endpoint="${REPO_SYNC_API_ENDPOINT:-/user/repos?affiliation=owner&sort=pushed&direction=desc&per_page=100}"
lock_stale_seconds="${REPO_SYNC_LOCK_STALE_SECONDS:-900}"

etag_file="$cache_dir/etag"
remote_file="$cache_dir/remote.tsv"
fetched_file="$cache_dir/fetched.tsv"
synced_file="$cache_dir/synced.tsv"
lock_dir="$cache_dir/lock"

lock_acquired=0
work_tmp=""

log() {
  printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"
}

cleanup() {
  if [ -n "${work_tmp:-}" ] && [ -d "$work_tmp" ]; then
    rm -rf "$work_tmp"
  fi
  if [ "$lock_acquired" -eq 1 ] && [ -d "$lock_dir" ]; then
    local owner_pid=""
    [ -f "$lock_dir/pid" ] && owner_pid="$(cat "$lock_dir/pid" 2>/dev/null || true)"
    if [ "$owner_pid" = "$$" ]; then
      rm -rf "$lock_dir"
    fi
  fi
}

trap cleanup EXIT

write_lock_pid() {
  local tmp_pid="$lock_dir/pid.tmp.$$"
  if printf '%s\n' "$$" >"$tmp_pid" && mv "$tmp_pid" "$lock_dir/pid"; then
    return 0
  fi
  rm -f "$tmp_pid"
  return 1
}

reclaim_stale_lock() {
  local stale_dir="${lock_dir}.stale.$$"
  # 原子的にリネームできた 1 プロセスだけが古いロックを削除する
  if mv "$lock_dir" "$stale_dir" 2>/dev/null; then
    rm -rf "$stale_dir"
    return 0
  fi
  return 1
}

# LaunchAgent の二重起動を防ぐ。死んだ PID や PID 未作成のまま古くなったロックだけ回収する。
acquire_lock() {
  mkdir -p "$cache_dir"
  if mkdir "$lock_dir" 2>/dev/null; then
    if write_lock_pid; then
      lock_acquired=1
      return 0
    fi
    rm -rf "$lock_dir"
    return 1
  fi

  local existing_pid="" mtime="" now=0
  if [ -f "$lock_dir/pid" ]; then
    existing_pid="$(cat "$lock_dir/pid" 2>/dev/null || true)"
    if grep -Eq '^[0-9]+$' <<<"$existing_pid"; then
      if kill -0 "$existing_pid" 2>/dev/null; then
        return 1
      fi
      reclaim_stale_lock || return 1
    else
      # PID ファイルが空・不正なときは書き込み途中と区別するため mtime 猶予を見る
      mtime="$(stat -f '%m' "$lock_dir" 2>/dev/null || true)"
      [ -n "$mtime" ] || return 1
      now="$(date '+%s')"
      [ $((now - mtime)) -ge "$lock_stale_seconds" ] || return 1
      reclaim_stale_lock || return 1
    fi
  else
    mtime="$(stat -f '%m' "$lock_dir" 2>/dev/null || true)"
    [ -n "$mtime" ] || return 1
    now="$(date '+%s')"
    [ $((now - mtime)) -ge "$lock_stale_seconds" ] || return 1
    reclaim_stale_lock || return 1
  fi

  if mkdir "$lock_dir" 2>/dev/null; then
    if write_lock_pid; then
      lock_acquired=1
      return 0
    fi
    rm -rf "$lock_dir"
  fi
  return 1
}

tsv_get() {
  local file="$1" key="$2"
  [ -f "$file" ] || return 0
  awk -F'\t' -v k="$key" '$1 == k { print $2; exit }' "$file"
}

tsv_set() {
  local file="$1" key="$2" value="$3"
  local tmp_file="${file}.tmp.$$"
  if [ -f "$file" ]; then
    if ! awk -F'\t' -v OFS='\t' -v k="$key" -v v="$value" '
      $1 == k { print k, v; found = 1; next }
      { print }
      END { if (!found) print k, v }
    ' "$file" >"$tmp_file"; then
      rm -f "$tmp_file"
      return 1
    fi
  else
    if ! printf '%s\t%s\n' "$key" "$value" >"$tmp_file"; then
      rm -f "$tmp_file"
      return 1
    fi
  fi
  mv "$tmp_file" "$file"
}

# 1Password SSH Agent 回避・未 push タグ保護・hook 抑止・通信タイムアウトを一括で指定する。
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

# GitHub REST API を ETag 付きで問い合わせ、304 Not Modified のときはレート制限を消費せず終了する。
refresh_remote_cache() {
  local response_file="$work_tmp/response"
  local stderr_file="$work_tmp/stderr"
  local body_file="$work_tmp/body.json"
  local new_remote_file="$cache_dir/remote.tsv.tmp.$$"
  local new_etag_file="$cache_dir/etag.tmp.$$"
  local -a api_args=(api -i "$api_endpoint")
  local cached_etag="" status_code="" new_etag="" api_rc=0

  if [ -f "$etag_file" ] && [ -f "$remote_file" ]; then
    cached_etag="$(cat "$etag_file" 2>/dev/null || true)"
    if [ -n "$cached_etag" ]; then
      api_args+=(-H "If-None-Match: $cached_etag")
    fi
  fi

  gh "${api_args[@]}" </dev/null >"$response_file" 2>"$stderr_file" || api_rc=$?
  status_code="$(awk 'NR == 1 { print $2; exit }' "$response_file")"

  if [ "$status_code" = "304" ]; then
    return 0
  fi

  if [ "$api_rc" -ne 0 ] || [ "$status_code" != "200" ]; then
    log "error (gh api status=${status_code:-none} rc=$api_rc): $(tr '\n' ' ' <"$stderr_file")"
    return 1
  fi

  new_etag="$(awk '
    /^\r?$/ { exit }
    {
      line = $0
      sub(/\r$/, "", line)
      if (tolower(line) ~ /^etag:[ \t]*/) {
        sub(/^[^:]+:[ \t]*/, "", line)
        print line
        exit
      }
    }
  ' "$response_file")"

  awk 'found { print } /^\r?$/ && !found { found = 1 }' "$response_file" >"$body_file"

  if ! jq -e 'type == "array"' "$body_file" >/dev/null 2>&1 ||
    ! jq -r '.[] | select(.full_name != null and .default_branch != null) | [.full_name, .default_branch, (.pushed_at // "")] | @tsv' "$body_file" >"$new_remote_file"; then
    rm -f "$new_remote_file"
    log "error: failed to parse GitHub API response"
    return 1
  fi

  mv "$new_remote_file" "$remote_file"
  if [ -n "$new_etag" ]; then
    if printf '%s\n' "$new_etag" >"$new_etag_file"; then
      mv "$new_etag_file" "$etag_file"
    else
      rm -f "$new_etag_file"
    fi
  fi
  return 0
}

is_git_busy() {
  local git_dir="$1/.git"
  [ -e "$git_dir/index.lock" ] ||
    [ -d "$git_dir/rebase-merge" ] ||
    [ -d "$git_dir/rebase-apply" ] ||
    [ -f "$git_dir/MERGE_HEAD" ] ||
    [ -f "$git_dir/CHERRY_PICK_HEAD" ] ||
    [ -f "$git_dir/REVERT_HEAD" ] ||
    [ -f "$git_dir/BISECT_LOG" ]
}

# dotfiles ([dotfiles] と [tasks.link] を持つ repo) で home/ の追加・削除・移動・型変更があれば symlink を更新する。
relink_if_needed() {
  local dir="$1" full_name="$2" before_sha="$3" after_sha="$4"
  local link_err=""
  [ -f "$dir/mise.toml" ] || return 0
  grep -q '^\[dotfiles\]' "$dir/mise.toml" 2>/dev/null || return 0
  grep -q '^\[tasks\.link\]' "$dir/mise.toml" 2>/dev/null || return 0
  command -v mise >/dev/null 2>&1 || return 0

  if [ -n "$(git -C "$dir" diff-tree -r -M --name-only --no-commit-id --diff-filter=ADRT "$before_sha" "$after_sha" -- home/ </dev/null 2>/dev/null || true)" ]; then
    if link_err="$(mise -C "$dir" run link </dev/null 2>&1 >/dev/null)"; then
      log "relinked: $full_name"
    else
      log "error (mise run link): $full_name: $(printf '%s' "$link_err" | tr '\n' ' ')"
    fi
  fi
}

sync_repo() {
  local full_name="$1" default_branch="$2" remote_pushed_at="$3"
  local owner="" repo="" repo_dir=""
  local synced_at="" fetched_at="" just_fetched=0
  local local_sha="" remote_sha="" current_branch=""

  # 不正なパス (., .. 等)・シンボリックリンク・worktree は対象外にする
  grep -Eq '^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$' <<<"$full_name" || return 0
  owner="${full_name%%/*}"
  repo="${full_name#*/}"
  case "$owner" in . | ..) return 0 ;; esac
  case "$repo" in . | ..) return 0 ;; esac
  git check-ref-format --branch "$default_branch" >/dev/null 2>&1 || return 0

  repo_dir="$repo_root/$owner/$repo"
  [ ! -L "$repo_root/$owner" ] && [ ! -L "$repo_dir" ] && [ -d "$repo_dir/.git" ] || return 0
  git -C "$repo_dir" remote get-url origin </dev/null >/dev/null 2>&1 || return 0

  synced_at="$(tsv_get "$synced_file" "$full_name")"
  if [ -n "$remote_pushed_at" ] && [ "$synced_at" = "$remote_pushed_at" ]; then
    return 0
  fi

  if is_git_busy "$repo_dir"; then
    return 0
  fi

  fetched_at="$(tsv_get "$fetched_file" "$full_name")"
  if [ -z "$remote_pushed_at" ] || [ "$fetched_at" != "$remote_pushed_at" ]; then
    if ! git_bg "$repo_dir" fetch --prune --quiet origin; then
      log "error (fetch): $full_name"
      return 0
    fi
    if [ -n "$remote_pushed_at" ]; then
      tsv_set "$fetched_file" "$full_name" "$remote_pushed_at" || true
    fi
    just_fetched=1
  fi

  remote_sha="$(git -C "$repo_dir" rev-parse --verify --quiet "refs/remotes/origin/$default_branch" </dev/null || true)"
  local_sha="$(git -C "$repo_dir" rev-parse --verify --quiet "refs/heads/$default_branch" </dev/null || true)"
  [ -n "$remote_sha" ] && [ -n "$local_sha" ] || return 0

  if [ "$local_sha" = "$remote_sha" ]; then
    [ -n "$remote_pushed_at" ] && tsv_set "$synced_file" "$full_name" "$remote_pushed_at" || true
    return 0
  fi

  current_branch="$(git -C "$repo_dir" symbolic-ref --quiet --short HEAD </dev/null || true)"

  if [ "$current_branch" = "$default_branch" ]; then
    if [ -n "$(git -C "$repo_dir" status --porcelain </dev/null 2>/dev/null || printf 'dirty\n')" ]; then
      [ "$just_fetched" -eq 1 ] && log "skip (dirty): $full_name ($default_branch)"
      return 0
    fi

    if LEFTHOOK=0 git_bg "$repo_dir" merge --ff-only --quiet "refs/remotes/origin/$default_branch" 2>/dev/null; then
      log "updated: $full_name ($default_branch ${local_sha:0:7}..${remote_sha:0:7})"
      [ -n "$remote_pushed_at" ] && tsv_set "$synced_file" "$full_name" "$remote_pushed_at" || true
      relink_if_needed "$repo_dir" "$full_name" "$local_sha" "$remote_sha"
    else
      [ "$just_fetched" -eq 1 ] && log "skip (cannot ff-only): $full_name ($default_branch)"
    fi
  else
    # 別ブランチ作業中は作業ツリーに触れず、fast-forward できるときだけローカルのデフォルトブランチ参照を進める
    if git_bg "$repo_dir" fetch --quiet . "refs/remotes/origin/$default_branch:refs/heads/$default_branch" 2>/dev/null; then
      log "updated ref: $full_name ($default_branch ${local_sha:0:7}..${remote_sha:0:7})"
      [ -n "$remote_pushed_at" ] && tsv_set "$synced_file" "$full_name" "$remote_pushed_at" || true
    else
      [ "$just_fetched" -eq 1 ] && log "skip ref (cannot ff-only or checked out): $full_name ($default_branch)"
    fi
  fi
}

main() {
  local cmd=""
  for cmd in git gh jq; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
      log "error: $cmd not found in PATH"
      exit 0
    fi
  done

  # ネットワーク通信を行わず、ローカルに GitHub 認証トークンがあるかだけ確認する
  if ! gh auth token -h github.com </dev/null >/dev/null 2>&1; then
    exit 0
  fi

  acquire_lock || exit 0
  work_tmp="$(mktemp -d)"

  # API が一時的に失敗しても、前回取得済みのキャッシュがあればローカル再試行だけ続ける
  refresh_remote_cache || true
  [ -f "$remote_file" ] || exit 0

  while IFS=$'\t' read -r -u 3 full_name default_branch remote_pushed_at; do
    [ -n "$full_name" ] || continue
    sync_repo "$full_name" "$default_branch" "$remote_pushed_at"
  done 3<"$remote_file"
}

main "$@"
