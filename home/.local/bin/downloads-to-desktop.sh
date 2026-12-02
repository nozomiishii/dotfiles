#!/usr/bin/env bash
# ~/Downloads にファイルが追加されたら ~/Desktop へ移動する。
# fswatch でイベント検知 → osascript で AppleScript を起動 → Finder が move を実行 (TCC は Finder が解決)。
#
# 注: 実 move は Finder が行うため、bash / fswatch / osascript に Full Disk Access は不要。

set -uo pipefail

SRC="$HOME/Downloads"
APPLESCRIPT="$HOME/.local/lib/downloads-to-desktop.applescript"

log() { printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"; }

if ! command -v fswatch >/dev/null 2>&1; then
  log "fswatch not found in PATH; install via 'brew install fswatch'"
  exit 127
fi

log "watching $SRC"

# -0: NULL 区切り / Created・MovedTo・Renamed・Updated を監視
# Updated も見るのは、最終名へ直接書き込むダウンロード (curl 等) の書き込み中も
# イベントが続き、デバウンスが書き込み完了後に伸びるようにするため。
exec fswatch -0 \
  --event Created \
  --event MovedTo \
  --event Renamed \
  --event Updated \
  "$SRC" |
  while IFS= read -r -d '' _; do
    # デバウンス: イベントが 10 秒間落ち着いてから 1 回だけ実行する。
    # 生成直後のファイル (ダウンロード・展開の途中) を掴まないため。
    # AppleScript 側の SETTLE_SECONDS と揃えている。
    # イベントが続く場合も、最初のイベントから 60 秒で 1 回は実行する。
    burst_start=$SECONDS
    while IFS= read -r -d '' -t 10 _; do
      if (( SECONDS - burst_start >= 60 )); then
        break
      fi
    done
    /usr/bin/osascript "$APPLESCRIPT"
  done
