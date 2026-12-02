-- ~/Downloads の中身を ~/Desktop に移動する。
-- LaunchAgent の fswatch 監視 → osascript でこのスクリプトを起動。
-- Finder 経由で move するため TCC は Finder が解決し、Full Disk Access は不要。
--
-- 再発防止 (Finder 認証ダイアログの無限ループ対策):
-- - 作成・更新から SETTLE_SECONDS 秒以内のアイテムは触らない。書き込み途中のファイルを掴まないため。
--   起動側 (downloads-to-desktop.sh) のデバウンスで「最後のイベントから待つ」ことも保証する。
-- - move の前に「試行中」として状態ファイルへ記録し、成功したら消す。失敗した記録は
--   COOLDOWN_SECONDS 秒残り、その間は再挑戦しない。
--   動かせないアイテムへの認証ダイアログはエラーではなく「待ち」になるため try では防げないが、
--   試行前に記録しておけば、ダイアログ待ちのままプロセスが死んでも次回以降は再挑戦しない。
--   クールダウンが切れた後は、次のイベントで再挑戦する。

property SETTLE_SECONDS : 10
property COOLDOWN_SECONDS : 3600

on epochSeconds(aDate)
  -- ローカル時刻の 1970-01-01 00:00 を基点にした秒数。真の Unix epoch とはズレるが、
  -- 全ての値をこの関数で作るため、差分 (settle / クールダウン / キー照合) の中では自己整合する。
  set epoch to current date
  set day of epoch to 1
  set month of epoch to January
  set year of epoch to 1970
  set time of epoch to 0
  return (aDate - epoch) as integer
end epochSeconds

on stateFilePath()
  return (POSIX path of (path to home folder)) & ".local/state/downloads-to-desktop-failures.tsv"
end stateFilePath

on loadFailures()
  -- 状態ファイル (1 行 = 試行 epoch <TAB> 更新 epoch <TAB> アイテム名) を
  -- {{アイテム名, 試行 epoch, 更新 epoch}, ...} で返す。無ければ空。
  set failures to {}
  set filePath to stateFilePath()
  try
    set fileRef to open for access (POSIX file filePath)
    set theText to read fileRef as «class utf8»
    close access fileRef
  on error
    try
      close access fileRef
    end try
    return failures
  end try
  set oldDelimiters to AppleScript's text item delimiters
  set AppleScript's text item delimiters to return
  set theLines to text items of theText
  set AppleScript's text item delimiters to tab
  repeat with aLine in theLines
    try
      set theFields to text items of aLine
      if (count of theFields) ≥ 3 then
        -- アイテム名にタブが含まれてもよいよう、3 列目以降はつなぎ直す
        set theName to item 3 of theFields
        repeat with i from 4 to count of theFields
          set theName to theName & tab & (item i of theFields)
        end repeat
        set end of failures to {theName, (item 1 of theFields) as integer, (item 2 of theFields) as integer}
      end if
    end try
  end repeat
  set AppleScript's text item delimiters to oldDelimiters
  return failures
end loadFailures

on saveFailures(failures)
  try
    set stateDir to (POSIX path of (path to home folder)) & ".local/state"
    do shell script "/bin/mkdir -p " & quoted form of stateDir
    set theText to ""
    repeat with aFailure in failures
      set theText to theText & (item 2 of aFailure) & tab & (item 3 of aFailure) & tab & (item 1 of aFailure) & return
    end repeat
    set fileRef to open for access (POSIX file stateFilePath()) with write permission
    set eof of fileRef to 0
    write theText to fileRef as «class utf8»
    close access fileRef
  on error
    try
      close access fileRef
    end try
    -- 保存に失敗したまま気づけないのが一番危ないので、最低限ログには残す
    try
      do shell script "/usr/bin/logger -t downloads-to-desktop 'failed to save failure state'"
    end try
  end try
end saveFailures

on findRecord(anItemName, aModEpoch, records)
  -- 名前と更新 epoch が両方一致する記録だけを同一アイテムとみなす
  repeat with aRecord in records
    if (item 1 of aRecord) is anItemName and (item 3 of aRecord) is aModEpoch then return contents of aRecord
  end repeat
  return missing value
end findRecord

on findRecordByName(anItemName, records)
  repeat with aRecord in records
    if (item 1 of aRecord) is anItemName then return contents of aRecord
  end repeat
  return missing value
end findRecordByName

on removeRecord(aRecord, records)
  set kept to {}
  repeat with eachRecord in records
    if (contents of eachRecord) is not aRecord then set end of kept to (contents of eachRecord)
  end repeat
  return kept
end removeRecord

set state to loadFailures()
set presentNames to {}

tell application "Finder"
  set src to folder "Downloads" of (path to home folder)
  set dst to folder "Desktop" of (path to home folder)
  repeat with anItem in (get items of src)
    try
      set itemName to name of anItem
      set end of presentNames to itemName
      set itemExt to name extension of anItem
      -- ドット始まり (.DS_Store 等) と、各ブラウザのダウンロード途中ファイルを除外
      if itemName does not start with "." ¬
        and itemExt is not in {"crdownload", "download", "part"} then
        set modEpoch to my epochSeconds(modification date of anItem)
        set createEpoch to modEpoch
        try
          set creationDate to creation date of anItem
          if creationDate is not missing value then set createEpoch to my epochSeconds(creationDate)
        end try
        -- 作成・更新のうち新しい方で「直後」を判定する (保存型タイムスタンプの展開にも効くよう)
        set itemStamp to modEpoch
        if createEpoch > itemStamp then set itemStamp to createEpoch
        set aRecord to my findRecord(itemName, modEpoch, state)
        if aRecord is missing value then
          -- 同名でも更新 epoch が違う記録は、別ファイルに置き換わったものとして捨てる
          set staleRecord to my findRecordByName(itemName, state)
          if staleRecord is not missing value then set state to my removeRecord(staleRecord, state)
        end if
        set nowEpoch to my epochSeconds(current date)
        if nowEpoch - itemStamp < SETTLE_SECONDS then
          -- 作成・更新直後のアイテムは触らない
        else if aRecord is not missing value and nowEpoch - (item 2 of aRecord) < COOLDOWN_SECONDS then
          -- 失敗直後のアイテムはクールダウン中は再挑戦しない
        else
          -- ダイアログ待ちのまま止まっても記録が残るよう、move の前に試行中として記録する
          if aRecord is not missing value then set state to my removeRecord(aRecord, state)
          set attemptRecord to {itemName, my epochSeconds(current date), modEpoch}
          set end of state to attemptRecord
          my saveFailures(state)
          try
            move anItem to dst with replacing
            set state to my removeRecord(attemptRecord, state)
          on error
            -- 記録は試行前に保存済みなので、ここでは何もしない
          end try
        end if
      end if
    on error
      -- アイテム情報の取得に失敗した場合は、そのアイテムだけ見送る (全体は止めない)
    end try
  end repeat
end tell

-- Downloads から消えたアイテムの記録は掃除する
set finalFailures to {}
repeat with aRecord in state
  if (item 1 of aRecord) is in presentNames then set end of finalFailures to (contents of aRecord)
end repeat
saveFailures(finalFailures)
