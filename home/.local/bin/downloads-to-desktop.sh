#!/usr/bin/env zsh
# ~/Downloads にファイルが追加されたら ~/Desktop へ移動する。
# fswatch で変化したパスを検知 → デバウンス後にそのアイテムだけ osascript で Finder へ渡す。
#
# 注: 実 move は Finder が行うため、zsh / fswatch / osascript に Full Disk Access は不要。
#     このスクリプトからは ~/Downloads のファイルシステムには触れず、fswatch のパス文字列のみを扱う。

set -uo pipefail

SRC="${HOME%/}/Downloads"
APPLESCRIPT="$HOME/.local/lib/downloads-to-desktop.applescript"
DEBOUNCE_SECONDS=10
MAX_WAIT_SECONDS=60
COOLDOWN_SECONDS=3600

log() { printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"; }

if ! command -v fswatch >/dev/null 2>&1; then
  log "fswatch not found in PATH; install via 'mise bootstrap packages apply brew:fswatch'"
  exit 127
fi

log "watching $SRC"

typeset -A pending=()
typeset -A next_pending=()
typeset -A failed_until=()

collect() {
  local rel="${1#"$SRC"/}"
  [[ "$rel" == "$1" || -z "$rel" ]] && return 1
  local top="${rel%%/*}"
  # ドット始まり (.DS_Store 等) と、各ブラウザのダウンロード途中ファイルを除外
  [[ "$top" == .* ]] && return 1
  case "${top:l}" in
    *.crdownload|*.download|*.part) return 1 ;;
  esac
  pending[$top]=$SECONDS
  return 0
}

# -0: NULL 区切り / Created・MovedTo・Renamed・Updated を監視
# Updated も見るのは、最終名へ直接書き込むダウンロード (curl 等) の書き込み中も
# イベントが続き、デバウンスが書き込み完了後に伸びるようにするため。
exec fswatch -0 \
  --event Created \
  --event MovedTo \
  --event Renamed \
  --event Updated \
  "$SRC" | {
  while true; do
    if (( ${#pending} == 0 )); then
      if ! IFS= read -r -d '' first_path; then
        break
      fi
      collect "$first_path" || continue
    fi

    # デバウンス: イベントが DEBOUNCE_SECONDS 秒間落ち着いてから実行する。
    # イベントが続く場合も、最初のイベントから MAX_WAIT_SECONDS 秒で 1 回は処理する。
    burst_start=$SECONDS
    timed_out=1
    while IFS= read -r -d '' -t "$DEBOUNCE_SECONDS" next_path; do
      collect "$next_path" || true
      if (( SECONDS - burst_start >= MAX_WAIT_SECONDS )); then
        timed_out=0
        break
      fi
    done

    next_pending=()
    for name in "${(@k)pending}"; do
      last_event=${pending[$name]}
      # MAX_WAIT_SECONDS 上限で抜けた際、直前まで更新が続いていたアイテムは次回へ持ち越す
      if (( ! timed_out && SECONDS - last_event < DEBOUNCE_SECONDS )); then
        next_pending[$name]=$last_event
        continue
      fi

      cooldown_until=${failed_until[$name]:-0}
      if (( SECONDS < cooldown_until )); then
        continue
      fi

      failed_until[$name]=$(( SECONDS + COOLDOWN_SECONDS ))
      if /usr/bin/osascript "$APPLESCRIPT" "$name" >/dev/null 2>&1; then
        failed_until[$name]=0
      else
        log "failed to move: $name (cooldown ${COOLDOWN_SECONDS}s)"
      fi
    done

    pending=()
    for name last_event in "${(@kv)next_pending}"; do
      pending[$name]=$last_event
    done
  done
}
