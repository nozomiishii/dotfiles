# Muse 連携

macOS の標準メールアプリ（Mail.app）を `osascript` で操作し、Muse への依頼メール送信と返信の到達確認を行う。

## 設定

`$HOME/.config/talk/targets.json` の `muse` オブジェクトから宛先を読む。

```json
{
  "muse": {
    "to": "agent@example.com",
    "from": "you@example.com",
    "senderDomain": "example.com"
  }
}
```

- `to` は必須。未設定ならユーザーへ確認する。
- `from` を省略したときは Mail.app の全アカウントからメールアドレスをフラットに集約して取得する。0 件なら設定不足を伝えて確認し、2 件以上あるときはどれを使うかユーザーへ確認する。
- `senderDomain` を省略したときは `muse.ai` を使う。

## 送信

1. 依頼内容をもとに From・To・件名・本文の下書きをチャットで提示し、ユーザーの承認を待つ。
2. 承認を得たら、次のスニペットを 1 回のシェル実行で流して送信する。Mail.app の `send` は送信キュー投入までを行うため、エラーが無ければ送信依頼の完了として扱う。

```bash
(
set -e
export TALK_FROM='you@example.com'
export TALK_TO='agent@example.com'

TALK_TMPDIR=$(mktemp -d)
trap 'rm -rf "$TALK_TMPDIR"' EXIT

cat > "$TALK_TMPDIR/subject.txt" <<'TALK_SUBJECT_EOF'
件名
TALK_SUBJECT_EOF

cat > "$TALK_TMPDIR/body.txt" <<'TALK_BODY_EOF'
本文をここに書く
TALK_BODY_EOF

export TALK_SUBJECT_FILE="$TALK_TMPDIR/subject.txt"
export TALK_BODY_FILE="$TALK_TMPDIR/body.txt"

osascript <<'EOF'
on readUtf8File(filePath)
    if (get eof (POSIX file filePath)) is 0 then return ""
    set contentText to read (POSIX file filePath) as «class utf8»
    if contentText ends with linefeed then
        if (count of contentText) > 1 then
            return text 1 thru -2 of contentText
        end if
        return ""
    end if
    return contentText
end readUtf8File

set senderAddr to system attribute "TALK_FROM"
set targetAddr to system attribute "TALK_TO"
set msgSubject to my readUtf8File(system attribute "TALK_SUBJECT_FILE")
set msgBody to my readUtf8File(system attribute "TALK_BODY_FILE")

tell application "Mail"
    set newMessage to make new outgoing message with properties {subject:msgSubject, content:msgBody, sender:senderAddr, visible:false}
    tell newMessage
        make new to recipient at end of to recipients with properties {address:targetAddr}
    end tell
    send newMessage
end tell
EOF
)
```

- 件名と本文は一時ファイル経由で UTF-8 として読み込む。環境変数を `system attribute` で直接読むと、非 ASCII 文字が MacRoman として解釈されて文字化けするため。
- 送信元と宛先のメールアドレスは ASCII のため、環境変数でそのまま渡す。

## 返信確認

受信トレイから `@<senderDomain>` を含む差出人の最新メールを取得する。直前の依頼に対する返信か判定するため、送信時刻や件名（`Re: ...`）と照合し、送信より前の過去メールを今回の返信として扱わない。なお、自動振り分けや迷惑メールフォルダへ移動されたメールは受信トレイ検索から漏れるため、見つからないときはその可能性も伝える。

```bash
export TALK_SENDER_DOMAIN='muse.ai'

osascript <<'EOF'
set targetDomain to system attribute "TALK_SENDER_DOMAIN"
if targetDomain is "" then error "TALK_SENDER_DOMAIN is empty"

tell application "Mail"
    set msgs to (messages of inbox whose sender contains ("@" & targetDomain))
    if (count of msgs) is 0 then
        return "NO_MESSAGES"
    end if
    set latestMsg to item 1 of msgs
    set latestDate to date received of latestMsg
    repeat with m in msgs
        if (date received of m) > latestDate then
            set latestMsg to m
            set latestDate to date received of m
        end if
    end repeat
    return "SUBJECT=" & (subject of latestMsg) & linefeed & "SENDER=" & (sender of latestMsg) & linefeed & "DATE=" & ((date received of latestMsg) as string) & linefeed & "MSGID=" & (message id of latestMsg)
end tell
EOF
```

取得した `MSGID`（RFC 822 Message-ID）と `from` をパーセントエンコードして一意 URL を組み立てる。

```bash
python3 -c '
import sys, urllib.parse
u = urllib.parse.quote(sys.argv[1], safe="@.")
m = urllib.parse.quote(sys.argv[2], safe="")
print(f"https://mail.google.com/mail/u/{u}#search/Rfc822msgid%3A{m}")
' '<from>' '<message-id>'
```

- 上記の URL 形式は Gmail / Google Workspace アカウント向け。非 Gmail アカウントの場合は `message://%3C<encoded-message-id>%3E` を使う。
- 報告時は生 URL を貼らず、件名中の `[` や `]` をエスケープした `[件名（受信日時）](URL)` の Markdown リンクで返す。
