# Create a directory and move it there
mkcd() {
  mkdir -p "$@" && cd "$_"
}

# Copy current directory as `cd <path>` to clipboard
jf() {
  local payload="cd $(printf '%q' "$PWD")"
  printf '%s' "$payload" | pbcopy
  printf '\033[32m✓\033[0m Copied to clipboard\n  \033[2m%s\033[0m\n' "$payload"
}

# mvmv: 動画を yt-dlp で Google Drive の My Drive/MV に保存する。
# GoogleDrive-<メールアドレス> の部分は Mac ごとに違うので glob で探す。
mvmv() {
  # -a で配列にする。見つかったパスを 1 つずつ要素に持ち、件数を数える
  local -a dirs=(~/Library/CloudStorage/GoogleDrive-*/"My Drive"/MV(N-/))
  if (( ${#dirs} != 1 )); then
    echo "mvmv: My Drive/MV が 1 つに定まりません (${#dirs} 件)" >&2
    return 1
  fi
  yt-dlp -P "$dirs[1]" -P "temp:${TMPDIR:-/tmp}" "$@"
}
