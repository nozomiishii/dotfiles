#!/usr/bin/env bash

# エラー・未定義変数・パイプラインの失敗で終了し、リダイレクトによる上書きを防ぐ
set -Ceuo pipefail

# ----------------------------------------------------------------
# macOS セットアップ
# ----------------------------------------------------------------
echo "💻 Initializing MacOS setup..."

# ----------------------------------------------------------------
# NVRAM（起動・起動音）
# ----------------------------------------------------------------
echo "- 🤖 nvram"

# 自動起動の抑制設定（旧 Intel Mac 向けキー。本来の無効化値は %00 で、Apple Silicon macOS 15+ では BootPreference=%00 を使用）
sudo nvram AutoBoot=%01

# 起動音を消音する（現行 macOS 向け / 旧 Intel Mac 向け）
sudo nvram StartupMute=%01
sudo nvram SystemAudioVolume=%80

# ----------------------------------------------------------------
# バッテリー・省エネルギー（pmset）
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
# Dock
# ----------------------------------------------------------------
echo "- 🚢 Dock" # killall Dock

# Dock を画面の右側に配置する
defaults write com.apple.dock orientation -string "right"

# Dock を自動で隠す（⌥ + ⌘ + D で切り替え可能）
defaults write com.apple.dock autohide -bool true

# 隠した Dock が表示されるまでの待ち時間を 60 秒にする（誤表示防止）
defaults write com.apple.Dock autohide-delay -float 60

# Dock に固定されているアプリアイコンをすべて消す
defaults write com.apple.dock persistent-apps -array

# 最近使ったアプリを Dock に表示しない
defaults write com.apple.dock show-recents -bool false

# Dock アイコンの基本サイズを 48px にする
defaults write com.apple.dock tilesize -int 48

# ポインタを乗せたときに Dock アイコンを拡大する
defaults write com.apple.dock magnification -bool true

# Dock アイコン拡大時のサイズを 56px にする
defaults write com.apple.dock largesize -int 56

# Stage Manager の運用を試して合わなかったら消す
# Launchpad のピンチジェスチャを無効にする
# defaults write com.apple.dock showLaunchpadGestureEnabled -bool false

# Stage Manager を無効にする
# defaults write com.apple.WindowManager GloballyEnabled -bool false

# 壁紙をクリックしてデスクトップを表示する機能をオフにする
defaults write com.apple.WindowManager EnableStandardClickToShowDesktop -bool false

# ----------------------------------------------------------------
# メニューバー
# ----------------------------------------------------------------
echo "- 🕹 Menu bar" # killall SystemUIServer

# メニューバーの時計: 曜日と AM/PM を表示し、日付はスペースに余裕があるときだけ表示する
# (旧 DateFormat キーは現行 macOS では読まれない)
defaults write com.apple.menuextra.clock ShowDayOfWeek -bool true
defaults write com.apple.menuextra.clock ShowAMPM -bool true
defaults write com.apple.menuextra.clock ShowDate -int 0

# 時刻表示を 12 時間表記（AM/PM）にする
defaults write NSGlobalDomain AppleICUForce12HourTime -bool true

# Time Machine をメニューバーに表示する
# (System Settings > Control Center の Show in Menu Bar トグルが書くキー。
#  旧 menuExtras 配列は現行 macOS では読まれない)
defaults write com.apple.systemuiserver "NSStatusItem VisibleCC com.apple.menuextra.TimeMachine" -bool true

# 集中モード（おやすみモード）の状態をデバイス間で共有しない
defaults write com.apple.donotdisturbd disableCloudSync -bool true

# ----------------------------------------------------------------
# コントロールセンター（メニューバーの表示項目）
# ----------------------------------------------------------------
echo "- 🪁 Control Center"

# Spotlight アイコンをメニューバーに表示しない
defaults write com.apple.controlcenter "NSStatusItem Visible Item-0" -bool false

# 集中モードをメニューバーに表示しない
defaults write com.apple.controlcenter "NSStatusItem Visible DoNotDisturb" -bool false

# 画面ミラーリングをメニューバーに表示しない
defaults write com.apple.controlcenter "NSStatusItem Visible ScreenMirroring" -bool false

# ディスプレイをメニューバーに表示しない
defaults write com.apple.controlcenter "NSStatusItem Visible Display" -bool false

# サウンドをメニューバーに表示しない
defaults write com.apple.controlcenter "NSStatusItem Visible Sound" -bool false

# 再生中をメニューバーに表示しない
defaults write com.apple.controlcenter "NSStatusItem Visible NowPlaying" -bool false

# ----------------------------------------------------------------
# スクリーンショット
# ----------------------------------------------------------------
echo "- 📸 Screenshot"

# スクリーンショット撮影後の右下サムネイル表示をオフにする
defaults write com.apple.screencapture show-thumbnail -bool false

# ----------------------------------------------------------------
# 全般（NSGlobalDomain）
# ----------------------------------------------------------------
echo "- 🐤 NSGlobalDomain(General)"

# 外観をダークモードにする
defaults write NSGlobalDomain AppleInterfaceStyle -string "Dark"

# ウィンドウのタイトルバーをダブルクリックしたときの動作を「何もしない」にする
defaults write NSGlobalDomain AppleActionOnDoubleClick -string "None"

# アクセントカラーをグリーンにする
# defaults write NSGlobalDomain AppleAccentColor -int 3

# ハイライトカラーをグリーンにする
# defaults write NSGlobalDomain AppleHighlightColor -string "0.752941 0.964706 0.678431 Green"

# メニューバーを自動で隠す
# defaults write NSGlobalDomain _HIHideMenuBar -bool true

# Finder で全ファイルの拡張子を常に表示する
defaults write NSGlobalDomain AppleShowAllExtensions -bool true

# 警告音の音量を 0（消音）にする
defaults write NSGlobalDomain com.apple.sound.beep.volume -int 0

# キーボードナビゲーションを有効にする（Tab / Shift+Tab でボタンなどのコントロール間を移動）
defaults write NSGlobalDomain AppleKeyboardUIMode -int 2

# スペル自動修正とテキスト予測変換をオフにする
defaults write NSGlobalDomain NSAutomaticSpellingCorrectionEnabled -bool false
defaults write NSGlobalDomain NSAutomaticTextCompletionEnabled -bool false

# 文頭の自動大文字化をオフにする
defaults write NSGlobalDomain NSAutomaticCapitalizationEnabled -bool false

# スペース 2 回押しでのピリオド自動入力をオフにする
defaults write NSGlobalDomain NSAutomaticPeriodSubstitutionEnabled -bool false

# ----------------------------------------------------------------
# Finder
# ----------------------------------------------------------------
echo "- 🗂 Finder" # killall Finder

# Finder の既定の表示形式をアイコン表示（icnv）にする
defaults write com.apple.Finder FXPreferredViewStyle -string "icnv"

# Finder の下部ステータスバーを表示する
defaults write com.apple.finder ShowStatusBar -bool true

# Finder の下部パスバーを表示する
defaults write com.apple.finder ShowPathbar -bool true

# 新規 Finder ウィンドウで開くフォルダをホームディレクトリにする
# 種別例: PfDo = 書類, PfID = iCloud Drive, PfLo = 任意パス
defaults write com.apple.finder NewWindowTarget -string "PfLo"
defaults write com.apple.finder NewWindowTargetPath -string "file:///Users/$USER"

# Finder 検索時の既定の検索範囲を「現在のフォルダ」にする
defaults write com.apple.finder FXDefaultSearchScope -string "SCcf"

# ゴミ箱に入れて 30 日経った項目を自動削除する
defaults write com.apple.finder "FXRemoveOldTrashItems" -bool "true"

# ----------------------------------------------------------------
# Mission Control
# ----------------------------------------------------------------
echo "- 🪧 Mission Control" # killall Dock

# 最新の使用状況に基づいて操作スペースを自動で並べ替えない
defaults write com.apple.dock mru-spaces -bool false

# Mission Control でウィンドウをアプリごとにグループ化する
defaults write com.apple.dock expose-group-apps -bool true

# ----------------------------------------------------------------
# セキュリティとプライバシー
# ----------------------------------------------------------------
echo "- 👮 Security & Privacy"

# ファイアウォールを有効にする
# (alf plist への直接書き込みは現行 macOS では反映されず、実際には無効のままだった。
#  socketfilterfw が現行のインターフェース)
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --setglobalstate on

# ----------------------------------------------------------------
# キーボード・ショートカット
# ----------------------------------------------------------------
echo "- ⌨️ Keyboard"

# キーのリピート速度をシステム設定上の最速（2）にする
defaults write NSGlobalDomain KeyRepeat -int 2

# キーを押し続けてからリピートが始まるまでの待ち時間を短く（15）する
defaults write NSGlobalDomain InitialKeyRepeat -int 15

# Fn キー単体押しを「何もしない（0）」にする
defaults write com.apple.HIToolbox AppleFnUsageType -int 0

# NSUserKeyEquivalents の修飾キー表記:
#   @ = Command (⌘) / ^ = Control (⌃) / ~ = Option (⌥) / $ = Shift (⇧)
# 全アプリ共通:「ペーストしてスタイルを合わせる」を ⌘ + V に割り当てる（代わりに ⌘ + ⇧ + V を使うため無効化）
# defaults write NSGlobalDomain NSUserKeyEquivalents -dict-add "Paste and Match Style" -string "@v"

# Chrome:「閲覧履歴データを削除...」のショートカットを ⌃ + ⇧ + ⌘ + ⌥ + D に変更（誤操作防止）
defaults write com.google.Chrome NSUserKeyEquivalents -dict-add "Clear Browsing Data..." -string "@~^\$d"

# Chrome:「プリント...」のショートカットを ⇧ + ⌘ + ⌥ + P に変更（誤操作防止）
defaults write com.google.Chrome NSUserKeyEquivalents -dict-add "Print..." -string "@~\$p"

# Chrome:「ページを別名で保存...」のショートカットを ⇧ + ⌘ + ⌥ + S に変更（誤操作防止）
defaults write com.google.Chrome NSUserKeyEquivalents -dict-add "Save Page As..." -string "@~\$s"

# Chrome:「このタブをブックマークに追加...」のショートカットを ⇧ + ⌘ + ⌥ + D に変更（誤操作防止）
defaults write com.google.Chrome NSUserKeyEquivalents -dict-add "Bookmark This Tab..." -string "@~\$d"

# Firefox Developer Edition:「プリント...」のショートカットを ⇧ + ⌘ + ⌥ + P に変更（誤操作防止）
defaults write org.mozilla.firefoxdeveloperedition NSUserKeyEquivalents -dict-add "Print..." -string "@~\$p"

# Spotlight 検索の表示（⌘ + Space）を無効にする（Raycast 等へ割り当てるため）
defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 64 '<dict><key>enabled</key><false/></dict>'

# Finder の検索ウィンドウを表示（⌥ + ⌘ + Space）を無効にする
defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 65 '<dict><key>enabled</key><false/></dict>'

# Mission Control（⌃ + ↑）を無効にする
defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 32 '<dict><key>enabled</key><false/></dict>'
defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 34 '<dict><key>enabled</key><false/></dict>'

# 左の操作スペースへ移動（⌃ + ←）を無効にする
defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 79 '<dict><key>enabled</key><false/></dict>'
defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 80 '<dict><key>enabled</key><false/></dict>'

# 右の操作スペースへ移動（⌃ + →）を無効にする
defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 81 '<dict><key>enabled</key><false/></dict>'
defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 82 '<dict><key>enabled</key><false/></dict>'

# ----------------------------------------------------------------
# ネットワーク
# ----------------------------------------------------------------
echo "- 📡 Network"
# Wi-Fi の DNS を Cloudflare DNS（IPv6 / IPv4）に設定する
# 確認コマンド: networksetup -getdnsservers "Wi-Fi"
networksetup -setdnsservers Wi-Fi 2606:4700:4700::1111 2606:4700:4700::1001 1.1.1.1 1.0.0.1 || true

# ----------------------------------------------------------------
# トラックパッド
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
# マウス
# ----------------------------------------------------------------
echo "- 🖱 Mouse"

# マウスの軌跡の速さ（0: 遅い 〜 3: 速い）を最速にする
defaults write NSGlobalDomain com.apple.mouse.scaling -float 3

# ----------------------------------------------------------------
# ディスプレイ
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

# 右下のホットコーナー（クイックメモ）を無効にする
defaults write com.apple.dock wvous-br-corner -int 1
defaults write com.apple.dock wvous-br-modifier -int 1048576

# ----------------------------------------------------------------
# Xcode Simulator
# ----------------------------------------------------------------
echo '- 📱 Simulator'

# Simulator 起動時に前回使ったシミュレータを自動起動しない
defaults write com.apple.iphonesimulator StartLastDeviceOnLaunch -int 0

# ----------------------------------------------------------------
# リモートログイン（SSH）
# ----------------------------------------------------------------
echo '- 📡 Remote Login'
sudo launchctl load -w \
  /System/Library/LaunchDaemons/ssh.plist
sudo launchctl list com.openssh.sshd

# ----------------------------------------------------------------
# ログインウィンドウ
# ----------------------------------------------------------------
echo '- 🪟 window'

# 再ログイン時に前回のウィンドウを自動で開き直さない
# (「ウィンドウを再度開く」をオフにしても、バッテリー切れなどで正常に終了しなかった後は前回のアプリが全部起動する。
#  旧 LoginwindowLaunchesRelaunchApps キーは現行 macOS では読まれない)
defaults write com.apple.loginwindow TALBlockSavingAndLaunch -bool true

# ----------------------------------------------------------------
# 設定反映のためのプロセス再起動
# ----------------------------------------------------------------
echo "- 👼 Killall..."

killall Dock
killall Finder
killall SystemUIServer
# cfprefsd は設定ファイルの読み書きをキャッシュするデーモン。
# killall は対象プロセスが居ないと exit 1 になり set -e で終盤に死ぬため握りつぶす
sudo killall cfprefsd || true
sudo killall corebrightnessd || true

echo "💻 MacOS setup is complete 🎉"
