#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_sync_script="$(cd "$script_dir/.." && pwd)/home/.local/bin/repo-sync.sh"

passed=0
failed=0
test_tmp=""

setup_env() {
  test_tmp="$(mktemp -d)"
  fake_bin="$test_tmp/bin"
  code_root="$test_tmp/Code"
  cache_dir="$test_tmp/cache"
  mock_state="$test_tmp/mock-state"
  mkdir -p "$fake_bin" "$code_root" "$cache_dir" "$mock_state"

  cat <<'EOF' >"$fake_bin/gh"
#!/usr/bin/env bash
set -euo pipefail

if [ "${1:-}" = "auth" ] && [ "${2:-}" = "token" ]; then
  if [ -f "$MOCK_STATE/gh-unauthenticated" ]; then
    exit 1
  fi
  printf 'gho_test_token\n'
  exit 0
fi

if [ "${1:-}" = "api" ]; then
  if [ -f "$MOCK_STATE/api-error" ]; then
    printf 'HTTP/2.0 500 Internal Server Error\r\n\r\n'
    printf 'gh: HTTP 500\n' >&2
    exit 1
  fi

  sent_etag=""
  prev=""
  for arg in "$@"; do
    if [ "$prev" = "-H" ]; then
      case "$arg" in
        If-None-Match:*) sent_etag="${arg#If-None-Match: }" ;;
      esac
    fi
    prev="$arg"
  done

  current_etag="$(cat "$MOCK_STATE/etag")"
  printf '%s\n' "$sent_etag" >>"$MOCK_STATE/api-calls.log"

  if [ -n "$sent_etag" ] && [ "$sent_etag" = "$current_etag" ]; then
    printf 'HTTP/2.0 304 Not Modified\r\nETag: %s\r\n\r\n' "$current_etag"
    printf 'gh: HTTP 304\n' >&2
    exit 1
  fi

  printf 'HTTP/2.0 200 OK\r\nETag: %s\r\n\r\n' "$current_etag"
  cat "$MOCK_STATE/repos.json"
  exit 0
fi

exit 1
EOF
  chmod +x "$fake_bin/gh"

  cat <<'EOF' >"$fake_bin/mise"
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$MOCK_STATE/mise-calls.log"
exit 0
EOF
  chmod +x "$fake_bin/mise"
}

teardown_env() {
  if [ -n "${test_tmp:-}" ] && [ -d "$test_tmp" ]; then
    rm -rf "$test_tmp"
  fi
  test_tmp=""
}

trap teardown_env EXIT

init_repo_pair() {
  local owner="$1" name="$2"
  local remote_dir="$test_tmp/remotes/$owner/$name.git"
  local seed_dir="$test_tmp/seed/$owner/$name"
  local local_dir="$code_root/$owner/$name"

  mkdir -p "$(dirname "$remote_dir")" "$(dirname "$seed_dir")" "$(dirname "$local_dir")"
  git init --bare -b main "$remote_dir" >/dev/null 2>&1
  git clone "$remote_dir" "$seed_dir" >/dev/null 2>&1
  git -C "$seed_dir" config user.email "test@example.com"
  git -C "$seed_dir" config user.name "Test User"
  git -C "$seed_dir" config commit.gpgsign false
  printf 'v1\n' >"$seed_dir/README.md"
  git -C "$seed_dir" add README.md
  git -C "$seed_dir" commit -m "init" >/dev/null 2>&1
  git -C "$seed_dir" push -u origin main >/dev/null 2>&1

  git clone "$remote_dir" "$local_dir" >/dev/null 2>&1
  git -C "$local_dir" config user.email "test@example.com"
  git -C "$local_dir" config user.name "Test User"
  git -C "$local_dir" config commit.gpgsign false
}

push_remote_commit() {
  local owner="$1" name="$2" rel_path="$3" content="$4" message="$5"
  local seed_dir="$test_tmp/seed/$owner/$name"
  mkdir -p "$(dirname "$seed_dir/$rel_path")"
  printf '%s\n' "$content" >"$seed_dir/$rel_path"
  git -C "$seed_dir" add "$rel_path"
  git -C "$seed_dir" commit -m "$message" >/dev/null 2>&1
  git -C "$seed_dir" push origin main >/dev/null 2>&1
}

set_mock_response() {
  local etag="$1" json="$2"
  printf '%s\n' "$etag" >"$mock_state/etag"
  printf '%s\n' "$json" >"$mock_state/repos.json"
}

run_sync() {
  MOCK_STATE="$mock_state" \
    PATH="$fake_bin:$PATH" \
    REPO_SYNC_ROOT="$code_root" \
    REPO_SYNC_CACHE_DIR="$cache_dir" \
    "$repo_sync_script"
}

assert_eq() {
  local actual="$1" expected="$2" label="$3"
  if [ "$actual" != "$expected" ]; then
    printf '  FAIL (%s): expected=%q actual=%q\n' "$label" "$expected" "$actual" >&2
    return 1
  fi
}

assert_contains() {
  local haystack="$1" needle="$2" label="$3"
  case "$haystack" in
  *"$needle"*) return 0 ;;
  *)
    printf '  FAIL (%s): expected output to contain %q, got %q\n' "$label" "$needle" "$haystack" >&2
    return 1
    ;;
  esac
}

run_test() {
  local title="$1" fn="$2" rc=0
  setup_env
  # if の条件部で関数を呼ぶと set -e が無効になるため、サブシェルで厳密に実行する
  set +e
  (
    set -euo pipefail
    "$fn"
  )
  rc=$?
  set -e
  if [ "$rc" -eq 0 ]; then
    printf 'PASS: %s\n' "$title"
    passed=$((passed + 1))
  else
    printf 'FAIL: %s\n' "$title"
    failed=$((failed + 1))
  fi
  teardown_env
}

test_fast_forward_clean_main() {
  init_repo_pair "example" "app"
  push_remote_commit "example" "app" "README.md" "v2" "update readme"
  set_mock_response 'W/"v1"' '[{"full_name":"example/app","default_branch":"main","pushed_at":"2026-12-16T01:00:00Z"}]'

  local out
  out="$(run_sync)"
  assert_contains "$out" "updated: example/app (main " "updated log"
  assert_eq "$(cat "$code_root/example/app/README.md")" "v2" "README content"
}

test_etag_304_noop() {
  init_repo_pair "example" "app"
  set_mock_response 'W/"v1"' '[{"full_name":"example/app","default_branch":"main","pushed_at":"2026-12-16T01:00:00Z"}]'

  run_sync >/dev/null
  local out
  out="$(run_sync)"
  assert_eq "$out" "" "304 output"
  assert_eq "$(tail -n 1 "$mock_state/api-calls.log")" 'W/"v1"' "sent ETag"
}

test_dirty_skip_then_retry_on_304() {
  init_repo_pair "example" "notes"
  push_remote_commit "example" "notes" "README.md" "v2" "update notes"
  set_mock_response 'W/"v1"' '[{"full_name":"example/notes","default_branch":"main","pushed_at":"2026-12-16T01:00:00Z"}]'

  printf 'local-edit\n' >"$code_root/example/notes/draft.md"

  local first second third
  first="$(run_sync)"
  assert_contains "$first" "skip (dirty): example/notes (main)" "dirty skip log"
  assert_eq "$(cat "$code_root/example/notes/README.md")" "v1" "still v1"

  second="$(run_sync)"
  assert_eq "$second" "" "no repeated skip spam"
  assert_eq "$(cat "$code_root/example/notes/README.md")" "v1" "still v1 on second run"

  rm "$code_root/example/notes/draft.md"
  third="$(run_sync)"
  assert_contains "$third" "updated: example/notes (main " "retried update log"
  assert_eq "$(cat "$code_root/example/notes/README.md")" "v2" "updated to v2"
}

test_other_branch_updates_main_ref_only() {
  init_repo_pair "example" "app"
  git -C "$code_root/example/app" checkout -b feat/work >/dev/null 2>&1
  printf 'wip\n' >"$code_root/example/app/wip.txt"

  push_remote_commit "example" "app" "README.md" "v2" "remote change"
  set_mock_response 'W/"v1"' '[{"full_name":"example/app","default_branch":"main","pushed_at":"2026-12-16T01:00:00Z"}]'

  local out
  out="$(run_sync)"
  assert_contains "$out" "updated ref: example/app (main " "updated ref log"
  assert_eq "$(git -C "$code_root/example/app" branch --show-current)" "feat/work" "current branch kept"
  assert_eq "$(cat "$code_root/example/app/wip.txt")" "wip" "wip untouched"
  assert_eq "$(git -C "$code_root/example/app" rev-parse main)" "$(git -C "$code_root/example/app" rev-parse origin/main)" "main ref updated"
}

test_diverged_main_skipped() {
  init_repo_pair "example" "app"
  printf 'local-only\n' >"$code_root/example/app/local.txt"
  git -C "$code_root/example/app" add local.txt
  git -C "$code_root/example/app" commit -m "local commit" >/dev/null 2>&1
  local local_head
  local_head="$(git -C "$code_root/example/app" rev-parse HEAD)"

  push_remote_commit "example" "app" "README.md" "v2" "remote diverge"
  set_mock_response 'W/"v1"' '[{"full_name":"example/app","default_branch":"main","pushed_at":"2026-12-16T01:00:00Z"}]'

  local out
  out="$(run_sync)"
  assert_contains "$out" "skip (cannot ff-only): example/app (main)" "diverged skip log"
  assert_eq "$(git -C "$code_root/example/app" rev-parse HEAD)" "$local_head" "HEAD untouched"
}

test_unpushed_local_tag_preserved() {
  init_repo_pair "example" "app"
  git -C "$code_root/example/app" config fetch.pruneTags true
  git -C "$code_root/example/app" tag v0.1.0-local

  push_remote_commit "example" "app" "README.md" "v2" "update"
  set_mock_response 'W/"v1"' '[{"full_name":"example/app","default_branch":"main","pushed_at":"2026-12-16T01:00:00Z"}]'

  run_sync >/dev/null
  assert_eq "$(git -C "$code_root/example/app" tag -l v0.1.0-local)" "v0.1.0-local" "local tag preserved"
}

test_post_merge_hook_suppressed() {
  init_repo_pair "example" "app"
  cat <<'EOF' >"$code_root/example/app/.git/hooks/post-merge"
#!/usr/bin/env bash
touch "$PWD/.hook-ran"
EOF
  chmod +x "$code_root/example/app/.git/hooks/post-merge"

  push_remote_commit "example" "app" "README.md" "v2" "update"
  set_mock_response 'W/"v1"' '[{"full_name":"example/app","default_branch":"main","pushed_at":"2026-12-16T01:00:00Z"}]'

  run_sync >/dev/null
  assert_eq "$(cat "$code_root/example/app/README.md")" "v2" "updated"
  [ ! -e "$code_root/example/app/.hook-ran" ]
}

test_mise_relink_on_dotfiles_home_change() {
  init_repo_pair "example" "dotfiles"
  push_remote_commit "example" "dotfiles" "mise.toml" $'[dotfiles]\n"~" = { source = "home" }\n\n[tasks.link]\nrun = "echo ok"' "add mise task"
  git -C "$code_root/example/dotfiles" pull --ff-only >/dev/null 2>&1

  push_remote_commit "example" "dotfiles" "home/.newrc" "export FOO=1" "add home file"
  set_mock_response 'W/"v1"' '[{"full_name":"example/dotfiles","default_branch":"main","pushed_at":"2026-12-16T01:00:00Z"}]'

  local out
  out="$(run_sync)"
  assert_contains "$out" "relinked: example/dotfiles" "relinked log"
  assert_contains "$(cat "$mock_state/mise-calls.log")" "run link" "mise run link called"
}

test_lock_prevents_overlap_and_recovers_stale() {
  init_repo_pair "example" "app"
  push_remote_commit "example" "app" "README.md" "v2" "update"
  set_mock_response 'W/"v1"' '[{"full_name":"example/app","default_branch":"main","pushed_at":"2026-12-16T01:00:00Z"}]'

  mkdir -p "$cache_dir/lock"
  printf '%s\n' "$$" >"$cache_dir/lock/pid"
  run_sync >/dev/null
  assert_eq "$(cat "$code_root/example/app/README.md")" "v1" "blocked by live lock"

  printf '999999\n' >"$cache_dir/lock/pid"
  run_sync >/dev/null
  assert_eq "$(cat "$code_root/example/app/README.md")" "v2" "recovered stale lock"
}

test_gh_unauthenticated_exits_quietly() {
  touch "$mock_state/gh-unauthenticated"
  local out
  out="$(run_sync)"
  assert_eq "$out" "" "quiet exit"
}

test_empty_repo_list_succeeds() {
  set_mock_response 'W/"empty"' '[]'
  local out
  out="$(run_sync)"
  assert_eq "$out" "" "empty list produces no error"
  assert_eq "$(cat "$cache_dir/etag")" 'W/"empty"' "etag saved"
}

test_api_error_preserves_cache_and_retries_local_merge() {
  init_repo_pair "example" "notes"
  push_remote_commit "example" "notes" "README.md" "v2" "update"
  set_mock_response 'W/"v1"' '[{"full_name":"example/notes","default_branch":"main","pushed_at":"2026-12-16T01:00:00Z"}]'

  printf 'local-edit\n' >"$code_root/example/notes/draft.md"
  run_sync >/dev/null

  # API が落ちている状態でも、すでに fetch 済みなら clean 化後にローカル早送りが完了する
  rm "$code_root/example/notes/draft.md"
  touch "$mock_state/api-error"
  local out
  out="$(run_sync)"
  assert_contains "$out" "error (gh api" "api error log"
  assert_contains "$out" "updated: example/notes (main " "local retry succeeded despite api error"
  assert_eq "$(cat "$code_root/example/notes/README.md")" "v2" "updated to v2 offline"
  assert_eq "$(cat "$cache_dir/etag")" 'W/"v1"' "etag preserved"
}

test_path_traversal_rejected() {
  init_repo_pair "example" "app"
  push_remote_commit "example" "app" "README.md" "v2" "update"
  set_mock_response 'W/"v1"' '[{"full_name":"../app","default_branch":"main","pushed_at":"2026-12-16T01:00:00Z"},{"full_name":"example/..","default_branch":"main","pushed_at":"2026-12-16T01:00:00Z"}]'

  local out
  out="$(run_sync)"
  assert_eq "$out" "" "traversal skipped silently"
  assert_eq "$(cat "$code_root/example/app/README.md")" "v1" "untouched"
}

run_test "main が clean なときリモートの最新コミットへ fast-forward される" test_fast_forward_clean_main
run_test "ETag 一致で 304 Not Modified のときは正常終了し何も出力しない" test_etag_304_noop
run_test "dirty なときはスキップし clean になった次回は 304 応答でも再試行して早送りされる" test_dirty_skip_then_retry_on_304
run_test "別ブランチで作業中のときは作業ツリーに触れずローカル main 参照だけ進む" test_other_branch_updates_main_ref_only
run_test "ローカル main が分岐していて fast-forward できないときは強制更新せずスキップする" test_diverged_main_skipped
run_test "fetch.pruneTags が有効でも未 push のローカルタグを削除しない" test_unpushed_local_tag_preserved
run_test "対象リポジトリの post-merge hook を発火させずに早送りする" test_post_merge_hook_suppressed
run_test "mise.toml に dotfiles と tasks.link があり home 配下にファイル追加があれば mise run link を実行する" test_mise_relink_on_dotfiles_home_change
run_test "ロック保持中の二重起動を防ぎ、死んだ PID のロックは回収する" test_lock_prevents_overlap_and_recovers_stale
run_test "gh が未認証のときはエラーにせず正常終了する" test_gh_unauthenticated_exits_quietly
run_test "所有リポジトリが 0 件の空配列でもエラーにせず正常終了する" test_empty_repo_list_succeeds
run_test "API エラー時も既存キャッシュを壊さず fetch 済みリポジトリのローカル早送りを再試行する" test_api_error_preserves_cache_and_retries_local_merge
run_test "パストラバーサルを含むリポジトリ名は無視する" test_path_traversal_rejected

printf '\nTotal: %d passed, %d failed\n' "$passed" "$failed"
[ "$failed" -eq 0 ]
