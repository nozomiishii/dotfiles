#!/usr/bin/env bash
# 各種クラウドエージェントのセットアップ欄に貼る:
#   curl -fsSL https://raw.githubusercontent.com/nozomiishii/dotfiles/main/scripts/cloud/setup.sh | bash
# 対象例: Antigravity Remote Agents / Cursor (Grok Build) Cloud Agents / Codex Cloud / Claude Code on the web
#
# クラウド環境の Build / Install スクリプトは準備済みディスク上で再実行されるため、
# 上書きリダイレクトを許す set -euo pipefail を使う（-C は付けない）。
set -euo pipefail

export PATH="$HOME/.local/share/mise/shims:$HOME/.local/bin:/usr/local/bin:$PATH"

tmp_dir="$(mktemp -d)"
staged_settings=""
cleanup() {
  rm -rf "$tmp_dir"
  if [ -n "$staged_settings" ]; then
    rm -f "$staged_settings"
  fi
}
trap cleanup EXIT

# mise
if ! command -v mise >/dev/null 2>&1; then
  if [ -w /usr/local/bin ]; then
    curl -fsSL https://mise.run | MISE_INSTALL_PATH=/usr/local/bin/mise sh
  else
    curl -fsSL https://mise.run | sh
  fi
fi

# 非公開の共通設定は公開 tarball に含めず、クラウド環境に紐づいた nozomiishii/brain から mise bootstrap で反映する。
# 作業ディレクトリ内の既存 home/ を壊さないよう、一時ディレクトリへ展開する。
curl -fsSL "https://nozomiishii.github.io/dotfiles/cloud-setup.tar.gz" | tar xz -C "$tmp_dir"

# Claude Code
if [ -f "$tmp_dir/home/.claude/settings.json" ]; then
  mkdir -p "$HOME/.claude"
  # 失敗時に既存の ~/.claude/settings.json を空にしないよう一時ファイル経由で置き換える
  staged_settings="$(mktemp "$HOME/.claude/settings.json.XXXXXX")"
  # 再実行時は mise の jq shim が未設定エラーで止まるため、shim を除いた PATH でシステム jq を探す
  shims_dir="$HOME/.local/share/mise/shims"
  path_without_shims=""
  IFS=: read -r -a path_parts <<<"$PATH"
  for part in "${path_parts[@]}"; do
    if [ "$part" != "$shims_dir" ] && [ -n "$part" ]; then
      path_without_shims="${path_without_shims:+$path_without_shims:}$part"
    fi
  done
  if [ -n "$path_without_shims" ] && PATH="$path_without_shims" command -v jq >/dev/null 2>&1; then
    PATH="$path_without_shims" jq 'del(.statusLine, .sandbox)' "$tmp_dir/home/.claude/settings.json" >"$staged_settings"
  else
    # 未信頼の $PWD/mise.toml や未宣言ツールを避けるため一時ディレクトリで jq@latest を使う
    mise -C "$tmp_dir" exec jq@latest -- jq 'del(.statusLine, .sandbox)' "$tmp_dir/home/.claude/settings.json" >"$staged_settings"
  fi
  mv "$staged_settings" "$HOME/.claude/settings.json"
  staged_settings=""
fi

if [ "${CLOUD_SETUP_SKIP_BRAIN:-0}" = "1" ]; then
  exit 0
fi

is_brain_dir() {
  local dir="$1"
  [ -f "$dir/.agents/AGENTS.md" ] && [ -f "$dir/mise.toml" ] || return 1

  # remote.origin.url があるときだけリポジトリを照合し、別リポジトリの誤認を防ぐ
  # Claude Code on the web のローカルプロキシ URL（http://local_proxy@127.0.0.1:<port>/git/nozomiishii/brain）も許容する
  if [ -e "$dir/.git" ]; then
    local remote_url
    local brain_url_re='^(https?://([^/@]+@)?github\.com(:[0-9]+)?/|ssh://git@github\.com(:[0-9]+)?/|git://github\.com/|git@github\.com:|https?://([^/@]+@)?(127\.0\.0\.1|localhost|\[::1\])(:[0-9]+)?/git/)nozomiishii/brain(\.git)?/?$'
    remote_url="$(git -C "$dir" config --get remote.origin.url 2>/dev/null || true)"
    if [ -n "$remote_url" ] && ! [[ "$remote_url" =~ $brain_url_re ]]; then
      return 1
    fi
  fi
}

brain_dir=""
if [ -n "${BRAIN_DIR:-}" ]; then
  if ! is_brain_dir "$BRAIN_DIR"; then
    echo "Error: BRAIN_DIR does not look like a nozomiishii/brain checkout: $BRAIN_DIR" >&2
    exit 1
  fi
  brain_dir="$BRAIN_DIR"
else
  parent_dir="$(dirname "$PWD")"
  candidates=(
    "$PWD"
    "$PWD/brain"
    "$parent_dir/brain"
    "$HOME/Code/nozomiishii/brain"
    "$HOME/brain"
    "/workspace/brain"
    "/workspaces/brain"
  )
  for candidate in "${candidates[@]}"; do
    if is_brain_dir "$candidate"; then
      brain_dir="$candidate"
      break
    fi
  done

  if [ -z "$brain_dir" ]; then
    clone_code_dir="$HOME/Code"
    clone_parent="$clone_code_dir/nozomiishii"
    clone_target="$clone_parent/brain"
    if [ ! -e "$clone_target" ] && [ ! -L "$clone_target" ] && command -v git >/dev/null 2>&1; then
      created_code_dir=0
      created_parent_dir=0
      [ -e "$clone_code_dir" ] || created_code_dir=1
      [ -e "$clone_parent" ] || created_parent_dir=1
      mkdir -p "$clone_parent"
      if GIT_TERMINAL_PROMPT=0 git clone --depth=1 https://github.com/nozomiishii/brain.git "$clone_target" >/dev/null 2>&1; then
        brain_dir="$clone_target"
      else
        rm -rf "$clone_target"
        if [ "$created_parent_dir" = "1" ]; then
          rmdir "$clone_parent" 2>/dev/null || true
        fi
        if [ "$created_code_dir" = "1" ]; then
          rmdir "$clone_code_dir" 2>/dev/null || true
        fi
      fi
    fi
  fi
fi

if [ -z "$brain_dir" ]; then
  echo "Note: nozomiishii/brain is not attached or not accessible; skipping brain bootstrap." >&2
  exit 0
fi

mise trust "$brain_dir/mise.toml"
mise -C "$brain_dir" bootstrap --only dotfiles,tools,task --yes --force-dotfiles
