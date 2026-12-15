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
  mkdir -p "$fake_bin" "$code_root"

  cat <<'EOF' >"$fake_bin/mise"
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$MOCK_MISE_LOG"
exit 0
EOF
  chmod +x "$fake_bin/mise"
}

teardown_env() {
  [ -n "${test_tmp:-}" ] && [ -d "$test_tmp" ] && rm -rf "$test_tmp"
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

run_sync() {
  local script="${1:-$repo_sync_script}"
  GIT_CONFIG_GLOBAL=/dev/null \
    GIT_CONFIG_SYSTEM=/dev/null \
    MOCK_MISE_LOG="$test_tmp/mise.log" \
    PATH="$fake_bin:$PATH" \
    REPO_SYNC_ROOT="$code_root" \
    "$script"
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
    printf '  FAIL (%s): expected %q in %q\n' "$label" "$needle" "$haystack" >&2
    return 1
    ;;
  esac
}

run_test() {
  local title="$1" fn="$2" rc=0
  setup_env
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
  push_remote_commit "example" "app" "README.md" "v2" "update"

  local out
  out="$(run_sync)"
  assert_contains "$out" "updated: example/app (main " "updated log"
  assert_eq "$(cat "$code_root/example/app/README.md")" "v2" "updated content"
  assert_eq "$(run_sync)" "" "noop produces no output"
}

test_dirty_skipped_then_updated_when_clean() {
  init_repo_pair "example" "notes"
  push_remote_commit "example" "notes" "README.md" "v2" "update"
  printf 'wip\n' >"$code_root/example/notes/draft.md"

  assert_eq "$(run_sync)" "" "dirty skipped quietly"
  assert_eq "$(cat "$code_root/example/notes/README.md")" "v1" "unchanged while dirty"

  rm "$code_root/example/notes/draft.md"
  assert_contains "$(run_sync)" "updated: example/notes (main " "updated after clean"
  assert_eq "$(cat "$code_root/example/notes/README.md")" "v2" "updated content"
}

test_other_branch_untouched() {
  init_repo_pair "example" "app"
  git -C "$code_root/example/app" checkout -b feat/work >/dev/null 2>&1
  push_remote_commit "example" "app" "README.md" "v2" "update"

  assert_eq "$(run_sync)" "" "other branch skipped"
  assert_eq "$(git -C "$code_root/example/app" branch --show-current)" "feat/work" "branch kept"
  assert_eq "$(cat "$code_root/example/app/README.md")" "v1" "working tree untouched"
}

test_ahead_main_skipped_quietly() {
  init_repo_pair "example" "app"
  printf 'local\n' >"$code_root/example/app/local.txt"
  git -C "$code_root/example/app" add local.txt
  git -C "$code_root/example/app" commit -m "local ahead" >/dev/null 2>&1
  local local_head
  local_head="$(git -C "$code_root/example/app" rev-parse HEAD)"

  assert_eq "$(run_sync)" "" "ahead skipped quietly"
  assert_eq "$(git -C "$code_root/example/app" rev-parse HEAD)" "$local_head" "HEAD untouched"
}

test_diverged_main_skipped() {
  init_repo_pair "example" "app"
  printf 'local\n' >"$code_root/example/app/local.txt"
  git -C "$code_root/example/app" add local.txt
  git -C "$code_root/example/app" commit -m "local" >/dev/null 2>&1
  local local_head
  local_head="$(git -C "$code_root/example/app" rev-parse HEAD)"

  push_remote_commit "example" "app" "README.md" "v2" "diverge"

  assert_eq "$(run_sync)" "" "diverged skipped"
  assert_eq "$(git -C "$code_root/example/app" rev-parse HEAD)" "$local_head" "HEAD untouched"
}

test_unpushed_tag_and_hook_protection() {
  init_repo_pair "example" "app"
  git -C "$code_root/example/app" config fetch.pruneTags true
  git -C "$code_root/example/app" tag v0.1.0-local
  cat <<'EOF' >"$code_root/example/app/.git/hooks/post-merge"
#!/usr/bin/env bash
touch "$PWD/.hook-ran"
EOF
  chmod +x "$code_root/example/app/.git/hooks/post-merge"

  push_remote_commit "example" "app" "README.md" "v2" "update"
  run_sync >/dev/null

  assert_eq "$(cat "$code_root/example/app/README.md")" "v2" "updated"
  assert_eq "$(git -C "$code_root/example/app" tag -l v0.1.0-local)" "v0.1.0-local" "tag preserved"
  [ ! -e "$code_root/example/app/.hook-ran" ]
}

test_mise_relink_only_for_self_dotfiles_home_structure_change() {
  init_repo_pair "example" "dotfiles"
  init_repo_pair "other" "dotfiles"

  # 自身の dotfiles に repo-sync.sh と mise.toml を配置し、symlink 経由で起動する
  local seed_self="$test_tmp/seed/example/dotfiles"
  mkdir -p "$seed_self/home/.local/bin"
  cp "$repo_sync_script" "$seed_self/home/.local/bin/repo-sync.sh"
  chmod +x "$seed_self/home/.local/bin/repo-sync.sh"
  git -C "$seed_self" add home/.local/bin/repo-sync.sh
  git -C "$seed_self" commit -m "add repo-sync" >/dev/null 2>&1
  git -C "$seed_self" push origin main >/dev/null 2>&1
  push_remote_commit "example" "dotfiles" "mise.toml" $'[dotfiles]\n"~" = { source = "home" }\n\n[tasks.link]\nrun = "echo ok"' "add mise"
  git -C "$code_root/example/dotfiles" pull --ff-only >/dev/null 2>&1

  # 別リポジトリにも同じ mise.toml と home/ 追加を用意（こちらは relink されないはず）
  push_remote_commit "other" "dotfiles" "mise.toml" $'[dotfiles]\n"~" = { source = "home" }\n\n[tasks.link]\nrun = "echo ok"' "add mise"
  git -C "$code_root/other/dotfiles" pull --ff-only >/dev/null 2>&1
  push_remote_commit "other" "dotfiles" "home/.other" "x" "add other home file"

  local symlink_bin="$test_tmp/repo-sync-link.sh"
  ln -s "$code_root/example/dotfiles/home/.local/bin/repo-sync.sh" "$symlink_bin"

  # 1. 別リポジトリの home/ 追加だけでは mise run link は呼ばれない
  run_sync "$symlink_bin" >/dev/null
  [ ! -e "$test_tmp/mise.log" ]

  # 2. 自身の dotfiles で home/ にファイル追加があると mise run --skip-tools link が呼ばれる
  push_remote_commit "example" "dotfiles" "home/.newrc" "export FOO=1" "add home file"
  local out
  out="$(run_sync "$symlink_bin")"
  assert_contains "$out" "relinked: example/dotfiles" "relinked log"
  assert_contains "$(cat "$test_tmp/mise.log")" "run --skip-tools link" "mise run --skip-tools link called"

  # 3. 既存ファイルの内容変更（M）だけでは再リンクされない
  rm -f "$test_tmp/mise.log"
  push_remote_commit "example" "dotfiles" "home/.newrc" "export FOO=2" "modify home file"
  out="$(run_sync "$symlink_bin")"
  assert_contains "$out" "updated: example/dotfiles" "updated log"
  [ ! -e "$test_tmp/mise.log" ]
}

run_test "main が clean なときリモートの最新コミットへ fast-forward される" test_fast_forward_clean_main
run_test "dirty なときはスキップし clean になった次回に早送りされる" test_dirty_skipped_then_updated_when_clean
run_test "別ブランチで作業中のときはスキップする" test_other_branch_untouched
run_test "ローカル main が未 push コミットで先行しているときは出力せずスキップする" test_ahead_main_skipped_quietly
run_test "ローカル main が分岐していて fast-forward できないときは強制更新せずスキップする" test_diverged_main_skipped
run_test "未 push のローカルタグを守りつつ対象リポジトリの post-merge hook を発火させない" test_unpushed_tag_and_hook_protection
run_test "自身の dotfiles の home 配下にファイル追加があったときだけ mise run --skip-tools link を実行する" test_mise_relink_only_for_self_dotfiles_home_structure_change

printf '\nTotal: %d passed, %d failed\n' "$passed" "$failed"
[ "$failed" -eq 0 ]
