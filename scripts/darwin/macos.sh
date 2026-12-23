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
# バッテリー非搭載の Mac（Mac mini 等）や CI VM では対象外のため、内蔵バッテリーがある場合のみ適用する
if [[ "$(pmset -g batt 2>/dev/null || true)" == *InternalBattery* ]]; then
  # バッテリー駆動時に画面を自動で少し暗くしない（-b: バッテリー駆動時）
  sudo pmset -b lessbright 0
fi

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
