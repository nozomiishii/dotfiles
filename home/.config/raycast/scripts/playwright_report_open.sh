#!/usr/bin/env bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Open playwright report
# @raycast.mode fullOutput

# Optional parameters:
# @raycast.icon 🎭
# @raycast.packageName System

# Documentation:
# @raycast.description This script searches for Playwright report zip files in the Download path, allows the user to select one, extracts it, and opens the report in the default web browser. If only one report file is found, it will automatically open that report without prompting the user. Replace the DOWNLOAD_PATH variable with the path of your download and the REPORT_ZIP_PREFIX variable with the name of your report for the script to work properly.
# @raycast.author Nozomi Ishii
# @raycast.authorURL https://github.com/nozomiishii

# エラー・未定義変数で終了し、リダイレクトによる上書きを防ぐ
set -Ceu

# ----------------------------------------------------------------
# Constants
# ----------------------------------------------------------------
REPORT_ZIP_PREFIX="playwright-report"
DOWNLOAD_PATH="$HOME/Desktop"

# ----------------------------------------------------------------
# Node.js Version Manager
# ----------------------------------------------------------------
# Node.js バージョンマネージャの PATH 設定（Volta を利用している場合）
if [ -d "$HOME/.volta" ]; then
  export VOLTA_HOME="$HOME/.volta"
  export PATH="$VOLTA_HOME/bin:$PATH"
fi

# ----------------------------------------------------------------
# Functions
# ----------------------------------------------------------------
msg_error() {
  local message=$1
  local red="\033[1;31m"
  local reset='\033[0m'

  echo -e "\n${red}ERROR: ${message}${reset}\n\n" >&2
}

select_report_zip() {
  local cyan=$'\e[36m'
  local reset=$'\e[0m'

  # ダウンロード先の直下から対象 zip を更新日時が新しい順に取得する
  local report_files
  report_files=$(find "$DOWNLOAD_PATH" -maxdepth 1 -name "${REPORT_ZIP_PREFIX}*.zip" -type f -exec stat -f "%m %N" {} \; | sort -nr | awk '{print $2}')

  if [ -z "$report_files" ]; then
    msg_error "No ${REPORT_ZIP_PREFIX} file found on ${DOWNLOAD_PATH}"
    exit 1
  fi

  local -a options
  IFS=$'\n' read -rd '' -a options <<< "$report_files"

  if [ "${#options[@]}" -eq 1 ]; then
    echo "${options[0]}"
    return
  fi

  local selected_file
  PS3="${cyan}Choose the playwright-report zip file you want to open:${reset} "
  select opt in "${options[@]}"; do
    if [[ " ${options[*]} " == *" $opt "* ]]; then
      selected_file="$opt"
      break
    fi
  done

  echo "$selected_file"
}

main() {
  if ! command -v node &> /dev/null; then
    msg_error "node is not installed. Please install Node.js and npm to use this script. Additionally, ensure that the path to your Node.js version manager is correctly configured in the 'Node.js Version Manager' section of this script."
    exit 1
  fi

  # ----------------------------------------------------------------
  # Find Latest Report and Extract
  # ----------------------------------------------------------------
  local report_zip
  report_zip=$(select_report_zip)

  local report_directory="${report_zip%.zip}"
  unzip -o "$report_zip" -d "$report_directory"

  # ----------------------------------------------------------------
  # Launch HTTP Server and Open Report
  # ----------------------------------------------------------------
  local output_file
  output_file=$(mktemp)

  # http-server をキャッシュ無効（-c-1）・空きポート自動割り当て（--port 0）で起動する
  # https://www.npmjs.com/package/http-server
  npx -y http-server -c-1 --port 0 "$report_directory" 2>&1 | tee "$output_file" &
  server_pid=$!

  # サーバー起動ログに URL が出るまで待機する
  local max_attempts=50
  local attempts=0
  while ! grep -m1 -o -E "http:\/\/127\.0\.0\.1:([0-9]+)" "$output_file"; do
    sleep 0.1
    attempts=$((attempts + 1))

    if [ "$attempts" -ge "$max_attempts" ]; then
      msg_error "Timeout waiting for the http-server to start"
      exit 1
    fi
  done

  # 出力から ANSI エスケープを除去して割り当てポート番号を取り出す
  local assigned_port
  assigned_port=$(grep -m1 -o -E "http:\/\/127\.0\.0\.1:([0-9]+)" "$output_file" | awk -F: '{print $NF}' | sed $'s/\x1B\\[[0-9;]*[a-zA-Z]//g')
  rm -f "$output_file"

  if [ -z "$assigned_port" ]; then
    msg_error "No assigned port found"
    exit 1
  fi

  open "http://localhost:${assigned_port}"
  # サーバープロセスの終了まで待機する
  wait $server_pid
}
main
