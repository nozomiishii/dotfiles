-- 指定された ~/Downloads 直下のアイテム 1 件を ~/Desktop に移動する。
-- LaunchAgent の fswatch 監視 → downloads-to-desktop.sh → osascript でこのスクリプトを起動。
-- Finder 経由で move するため TCC は Finder が解決し、Full Disk Access は不要。

on run {itemName}
  tell application "Finder"
    set src to folder "Downloads" of (path to home folder)
    set dst to folder "Desktop" of (path to home folder)
    if not (exists item itemName of src) then return
    set anItem to item itemName of src
    if locked of anItem then error "locked"
    if (exists item itemName of dst) and (locked of item itemName of dst) then error "destination locked"
    move anItem to dst with replacing
  end tell
end run
