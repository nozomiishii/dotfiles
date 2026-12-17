#!/usr/bin/env bash

# エラー・未定義変数・パイプラインの失敗で終了し、リダイレクトによる上書きを防ぐ
set -Ceuo pipefail

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Error: This dotfiles installer supports macOS only." >&2
  exit 1
fi

# Ensure UTF-8 encoding for special characters
export LC_ALL=C.UTF-8
export LANG=C.UTF-8

DOTFILES_REPO="https://github.com/nozomiishii/dotfiles.git"
DOTFILES_DIR="${DOTFILES_DIR:-$HOME/Code/nozomiishii/dotfiles}"

# ----------------------------------------------------------------
# utils
# ----------------------------------------------------------------
yellow='\033[1;33m'
reset='\033[0m'

# request_admin_privileges is kept in this file (not extracted to a script)
# because it manages main-process state: it sets an EXIT trap. Running it in
# a subshell would not affect the current process, so it must remain here.
#
# timestamp_timeout + keepalive (sudo -n true) の延命方式は使わない。
# CLT 導入・.pkg 形式の cask 導入・
# macos.sh などが数十分におよぶため、インストール中だけ NOPASSWD を付与し、
# 終了時に EXIT trap で取り除く。
request_admin_privileges() {
  if [ "${CI:-false}" = "true" ]; then
    return
  fi

  echo -e "- 👨🏻‍🚀 Please enter your password to grant sudo access for this operation"
  sudo -v

  SUDOERS_FILE="/etc/sudoers.d/temp_dotfiles_installer"
  trap 'sudo rm -f "${SUDOERS_FILE}" "${SUDOERS_FILE}.tmp"' EXIT

  # 壊れた sudoers.d ファイルは sudo 自体を使用不能にするため、反映前に検証する。
  # includedir は '.' を含むファイル名を無視するので、.tmp のまま検証してから mv する
  sudo sh -c "echo '$(id -un) ALL=(ALL) NOPASSWD: ALL' > ${SUDOERS_FILE}.tmp"
  sudo chmod 0440 "${SUDOERS_FILE}.tmp"
  if ! sudo visudo -c -f "${SUDOERS_FILE}.tmp" > /dev/null; then
    sudo rm -f "${SUDOERS_FILE}.tmp"
    echo "⚠️ Failed to validate ${SUDOERS_FILE}.tmp — aborting so sudo stays usable" >&2
    exit 1
  fi
  sudo mv "${SUDOERS_FILE}.tmp" "${SUDOERS_FILE}"
}

# ensure_mise / ensure_xcode_clt はスクリプトに切り出さず、このファイルに置く。
# curl | bash 経路でこの処理が走る時点では、repo のスクリプトはまだ手元に存在しない。
# 素の Mac でも curl と sh は標準で入っているため、先に mise を入れてから
# mise bootstrap で Xcode Command Line Tools をヘッドレス導入し、そのあと git clone へ進む。
ensure_mise() {
  echo "- 👨‍🍳 Installing mise..."
  curl -fsSL https://mise.run | sh
  export PATH="$HOME/.local/bin:$PATH"
  echo "- 👨‍🍳 mise $(mise --version)"
}

# @See https://mise.jdx.dev/bootstrap/command-line-tools.html
ensure_xcode_clt() {
  echo "- 👨🏻‍🚀 Checking Xcode CLI tools..."

  if xcode-select -p &>/dev/null; then
    echo "- 👨🏻‍🚀 Xcode CLI tools are already installed"
    return
  fi

  echo "- 👨🏻‍🚀 Xcode CLI tools not found. Installing them via mise (this may take a while)..."
  if mise bootstrap macos command-line-tools apply --yes; then
    echo "- 👨🏻‍🚀 Xcode CLI tools are ready to go 🎉"
    return
  fi

  echo "⚠️ Automatic installation failed. Opening Apple's installer instead..." >&2
  if xcode-select --install; then
    echo "- 👨🏻‍🚀 The Xcode CLI tools installation was requested."
  else
    echo "⚠️ Could not open the Xcode CLI tools installer. It may already be open." >&2
  fi
  echo "Complete the installation, then re-run this dotfiles installer." >&2
  exit 1
}

clone_dotfiles_repo() {
  if [[ -n "${BASH_SOURCE[0]:-}" ]]; then
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    return
  fi

  if [[ -d "$DOTFILES_DIR/.git" ]]; then
    echo "👨🏻‍🚀 Updating existing dotfiles repository..."
    git -C "$DOTFILES_DIR" pull --rebase
  else
    echo "👨🏻‍🚀 Cloning dotfiles repository..."
    git clone "$DOTFILES_REPO" "$DOTFILES_DIR"
  fi
  SCRIPT_DIR="$DOTFILES_DIR"
}

# ----------------------------------------------------------------
# Install
# ----------------------------------------------------------------
echo -e "${yellow}"
printf '%s\n' \
  "👨🏻‍🚀 Nozomiishii Doting Dotfiles" \
  "   Get ready for your ultimate Mac setup!" \
  "" \
  "██████╗░░█████╗░████████╗███████╗██╗██╗░░░░░███████╗░██████╗" \
  "██╔══██╗██╔══██╗╚══██╔══╝██╔════╝██║██║░░░░░██╔════╝██╔════╝" \
  "██║░░██║██║░░██║░░░██║░░░█████╗░░██║██║░░░░░█████╗░░╚█████╗░" \
  "██║░░██║██║░░██║░░░██║░░░██╔══╝░░██║██║░░░░░██╔══╝░░░╚═══██╗" \
  "██████╔╝╚█████╔╝░░░██║░░░██║░░░░░██║███████╗███████╗██████╔╝" \
  "╚═════╝░░╚════╝░░░░╚═╝░░░╚═╝░░░░░╚═╝╚══════╝╚══════╝╚═════╝░" \
  ""
echo -e "${reset}"

# 人間の操作 (パスワード入力) を先頭に集約する。
# ensure_xcode_clt は sudo を使い、CLT のダウンロードに数十分かかることがあるため、
# NOPASSWD sudoers を先に確立してからヘッドレスで走らせる
request_admin_privileges
ensure_mise
ensure_xcode_clt
clone_dotfiles_repo
bash "$SCRIPT_DIR/scripts/toolchains/mise.sh"
# shims と /opt/homebrew を含めて後続タスクへ通す
export PATH="$HOME/.local/share/mise/shims:$HOME/.local/bin:/opt/homebrew/bin:/opt/homebrew/sbin:$PATH"
MISE_TASK_RUN_AUTO_INSTALL=0 mise -C "$SCRIPT_DIR" run packages
if [ "${CI:-false}" = "false" ]; then
  mise -C "$SCRIPT_DIR" install "github:smudge/nightlight"
fi
# ツールの取得失敗で macOS 設定を巻き添えにしないよう、toolchains より先に macos タスクを走らせる
MISE_TASK_RUN_AUTO_INSTALL=0 mise -C "$SCRIPT_DIR" run macos
mise -C "$SCRIPT_DIR" run toolchains
bash "$SCRIPT_DIR/scripts/default_apps.sh"
bash "$SCRIPT_DIR/scripts/darwin/open_config_apps.sh"

echo -e "${yellow}"
printf '%s\n' \
  "" \
  "" \
  "" \
  "░█████╗░░█████╗░███╗░░██╗░██████╗░██████╗░░█████╗░████████╗░██████╗██╗" \
  "██╔══██╗██╔══██╗████╗░██║██╔════╝░██╔══██╗██╔══██╗╚══██╔══╝██╔════╝██║" \
  "██║░░╚═╝██║░░██║██╔██╗██║██║░░██╗░██████╔╝███████║░░░██║░░░╚█████╗░██║" \
  "██║░░██╗██║░░██║██║╚████║██║░░╚██╗██╔══██╗██╔══██║░░░██║░░░░╚═══██╗╚═╝" \
  "╚█████╔╝╚█████╔╝██║░╚███║╚██████╔╝██║░░██║██║░░██║░░░██║░░░██████╔╝██╗" \
  "░╚════╝░░╚════╝░╚═╝░░╚══╝░╚═════╝░╚═╝░░╚═╝╚═╝░░╚═╝░░░╚═╝░░░╚═════╝░╚═╝" \
  "" \
  "" \
  "🎉 All dotfiles installation is now complete 🎉" \
  "" \
  "" \
  "👨🏻‍🚀 Restart your mac to reflect the settings. Happy Coding🫰🏻" \
  "" \
  "    run:" \
  "      sudo reboot" \
  "" \
  "" \
  "📦 If package installation was interrupted:" \
  "" \
  "    run:" \
  "      mise --cd \"$SCRIPT_DIR\" run packages" \
  "" \
  "" \
  "📦 After restarting, complete the remaining setup:" \
  "" \
  "    Follow the \"After installation\" section in:" \
  "      $SCRIPT_DIR/README.md" \
  "" \
  ""
echo -e "${reset}"
