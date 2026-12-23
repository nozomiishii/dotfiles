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
# Security & Privacy
# ----------------------------------------------------------------
echo "- 👮 Security & Privacy"

# ファイアウォールを有効にする
# (alf plist への直接書き込みは現行 macOS では反映されず、実際には無効のままだった。
#  socketfilterfw が現行のインターフェース)
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --setglobalstate on

# ----------------------------------------------------------------
# Network
# ----------------------------------------------------------------
echo "- 📡 Network"
# Wi-Fi の DNS を Cloudflare DNS（IPv6 / IPv4）に設定する
# 確認コマンド: networksetup -getdnsservers "Wi-Fi"
networksetup -setdnsservers Wi-Fi 2606:4700:4700::1111 2606:4700:4700::1001 1.1.1.1 1.0.0.1 || true

# ----------------------------------------------------------------
# Trackpad
# ----------------------------------------------------------------
echo "- 🖲 Trackpad"

# クリックの強さ（0: 弱い / 1: 中 / 2: 強い）を「弱い」にする
defaults write com.apple.AppleMultitouchTrackpad FirstClickThreshold -int 0
defaults write com.apple.AppleMultitouchTrackpad SecondClickThreshold -int 0

# トラックパッドの軌跡の速さ（0: 遅い 〜 3: 速い）を最速にする
defaults write NSGlobalDomain com.apple.trackpad.scaling -float 3

# スワイプでページ間を移動する機能をオフにする
defaults write NSGlobalDomain AppleEnableSwipeNavigateWithScrolls -bool false

# 強めのクリック（調べる＆データ検出）と 3 本指タップをオフにする
defaults write NSGlobalDomain com.apple.trackpad.forceClick -bool false
defaults write com.apple.AppleMultitouchTrackpad TrackpadThreeFingerTapGesture -int 0

# ----------------------------------------------------------------
# Mouse
# ----------------------------------------------------------------
echo "- 🖱 Mouse"

# マウスの軌跡の速さ（0: 遅い 〜 3: 速い）を最速にする
defaults write NSGlobalDomain com.apple.mouse.scaling -float 3

# ----------------------------------------------------------------
# Display
# ----------------------------------------------------------------
echo "- 🖥 Display"

# Night Shift を常時オン（7:00〜翌 6:59）にする（https://github.com/smudge/nightlight）
if [ "${CI:-false}" = "false" ] && command -v nightlight >/dev/null 2>&1; then
  nightlight on
  nightlight schedule 7:00 6:59
fi

# Sidecar の設定（Apple Pencil ダブルタップ有効、Touch Bar・サイドバー非表示）
defaults write com.apple.sidecar.display doubleTapEnabled -bool true
defaults write com.apple.sidecar.display showTouchbar -bool false
defaults write com.apple.sidecar.display sidebarShown -bool false

# ----------------------------------------------------------------
# Simulator
# ----------------------------------------------------------------
echo '- 📱 Simulator'

# Simulator 起動時に前回使ったシミュレータを自動起動しない
defaults write com.apple.iphonesimulator StartLastDeviceOnLaunch -int 0

# ----------------------------------------------------------------
# Remote Login
# ----------------------------------------------------------------
echo '- 📡 Remote Login'
sudo launchctl load -w \
  /System/Library/LaunchDaemons/ssh.plist
sudo launchctl list com.openssh.sshd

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
