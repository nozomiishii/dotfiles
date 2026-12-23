#!/usr/bin/env bash

# エラー・未定義変数・パイプラインの失敗で終了し、リダイレクトによる上書きを防ぐ
set -Ceuo pipefail

# ----------------------------------------------------------------
# macOS setup
# ----------------------------------------------------------------
echo "💻 Initializing MacOS setup..."

# ----------------------------------------------------------------
# nvram
# ----------------------------------------------------------------
echo "- 🤖 nvram"

# 起動音を消音する
sudo nvram StartupMute=%01

# ----------------------------------------------------------------
# Battery
# ----------------------------------------------------------------
echo "- 🔋 Battery"
# pmset の設定は /Library/Preferences/SystemConfiguration/com.apple.PowerManagement.plist に保存される

# バッテリー駆動時に画面を自動で少し暗くしない（-b: バッテリー駆動時）
sudo pmset -b lessbright 0

# 電源アダプタ接続時はディスプレイがオフになっても自動スリープさせない（-c: AC 電源接続時）
sudo pmset -c sleep 0

# ディスプレイスリープ中も TCP 接続を維持する（画面ロック中の SSH / Claude Code 接続に必要）
sudo pmset -c tcpkeepalive 1

# ----------------------------------------------------------------
# Display
# ----------------------------------------------------------------
echo "- 🖥 Display"

# Night Shift を常時オン（7:00〜翌 6:59）にする（https://github.com/smudge/nightlight）
if [ "${CI:-false}" = "false" ] && command -v nightlight >/dev/null 2>&1; then
  nightlight on
  nightlight schedule 7:00 6:59
fi

# ----------------------------------------------------------------
# Killall
# ----------------------------------------------------------------
echo "- 👼 Killall..."

killall Dock
killall Finder
killall SystemUIServer
killall ControlCenter || true
# cfprefsd は設定ファイルの読み書きをキャッシュするデーモン。
# killall は対象プロセスが居ないと exit 1 になり set -e で終盤に死ぬため握りつぶす
sudo killall cfprefsd || true
sudo killall corebrightnessd || true

echo "💻 MacOS setup is complete 🎉"
