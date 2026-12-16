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

# この placeholder があると softwareupdate -l が CLT をアップデート対象として列挙する
CLT_PLACEHOLDER="/tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress"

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
# CLT 導入・Rosetta 2 導入・/etc/paths.d/homebrew 作成・.pkg 形式の cask 導入・
# macos.sh などが数十分におよぶため、インストール中だけ NOPASSWD を付与し、
# 終了時に EXIT trap で取り除く。
request_admin_privileges() {
  if [ "${CI:-false}" = "true" ]; then
    return
  fi

  echo -e "- 👨🏻‍🚀 Please enter your password to grant sudo access for this operation"
  sudo -v

  SUDOERS_FILE="/etc/sudoers.d/temp_dotfiles_installer"
  # bash の EXIT trap は 1 本のみ。placeholder の掃除もここに集約する
  # (ensure_xcode_clt で trap を新設すると sudoers の掃除を上書きして壊す)
  trap 'sudo rm -f "${SUDOERS_FILE}" "${SUDOERS_FILE}.tmp" "${CLT_PLACEHOLDER}"' EXIT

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

# ensure_xcode_clt はスクリプトに切り出さず、このファイルに置く。
# repo の clone には git が必要で、素の Mac では git を使うのに Command Line Tools が要る。
# つまり curl | bash 経路でこの処理が走る時点では、repo のスクリプトはまだ手元に存在しない。
#
# Homebrew install.sh と同じ softwareupdate ヘッドレス方式でインストールし、
# curl | bash 一発で最後まで走り切れるようにする。失敗時だけ GUI インストーラーに
# フォールバックして再実行を促す。
# @See https://developer.apple.com/documentation/xcode/installing-the-command-line-tools
# @See https://github.com/Homebrew/install/blob/master/install.sh
ensure_xcode_clt() {
  echo "- 👨🏻‍🚀 Checking Xcode CLI tools..."

  if xcode-select -p &>/dev/null; then
    echo "- 👨🏻‍🚀 Xcode CLI tools are already installed"
    return
  fi

  echo "- 👨🏻‍🚀 Xcode CLI tools not found. Installing them (this may take a while)..."
  # 前回の中断で root 所有の残骸が残っていても上書きできるよう sudo で作る
  sudo touch "${CLT_PLACEHOLDER}"

  # ラベル例: "Command Line Tools for Xcode-16.4"
  # ラベルが見つからないと grep が非ゼロ終了し pipefail でパイプ全体が失敗するため、
  # || true で空文字に落として下のフォールバック判定に委ねる
  local clt_label
  clt_label="$(softwareupdate -l 2> /dev/null \
    | grep -B 1 -E 'Command Line Tools' \
    | awk -F'*' '/^ *\*/ {print $2}' \
    | sed -e 's/^ *Label: //' -e 's/^ *//' \
    | sort -V \
    | tail -n 1 \
    || true)"

  if [ -n "${clt_label}" ]; then
    echo "- 👨🏻‍🚀 Installing: ${clt_label}"
    # 失敗しても set -e で即死させず、下の検証とフォールバックに進める
    sudo softwareupdate -i "${clt_label}" --verbose || true
  fi

  sudo rm -f "${CLT_PLACEHOLDER}"

  # インストール失敗時はディレクトリが無く、無条件に switch すると set -e で死ぬ
  if [ -d /Library/Developer/CommandLineTools ]; then
    sudo xcode-select --switch /Library/Developer/CommandLineTools
  fi

  if xcode-select -p &>/dev/null; then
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

ensure_rosetta() {
  if [[ "$(uname -m)" != "arm64" ]]; then
    return
  fi
  if [[ -f /Library/Apple/usr/share/rosetta/rosetta ]]; then
    return
  fi
  echo "- 👨🏻‍🚀 Installing Rosetta 2..."
  sudo softwareupdate --install-rosetta --agree-to-license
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
ensure_xcode_clt
ensure_rosetta
clone_dotfiles_repo
if [ "${CI:-false}" = "true" ]; then
  export MISE_ENV=ci
fi
bash "$SCRIPT_DIR/scripts/nix.sh"
bash "$SCRIPT_DIR/scripts/toolchains/mise.sh"
# mise.sh の PATH 追加はサブシェル限りなので、shims と /opt/homebrew を含めてここで通す
export PATH="$HOME/.local/share/mise/shims:$HOME/.local/bin:/opt/homebrew/bin:/opt/homebrew/sbin:$PATH"
MISE_TASK_RUN_AUTO_INSTALL=0 mise -C "$SCRIPT_DIR" run packages
if [ "${CI:-false}" = "false" ]; then
  mise -C "$SCRIPT_DIR" install "github:smudge/nightlight"
fi
# ツールの取得失敗で macOS 設定を巻き添えにしないよう、toolchains より先に macos.sh を走らせる
bash "$SCRIPT_DIR/scripts/darwin/macos.sh"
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
