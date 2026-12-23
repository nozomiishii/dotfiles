#!/usr/bin/env bash

# エラー・未定義変数・パイプラインの失敗で終了し、リダイレクトによる上書きを防ぐ
set -Ceuo pipefail

if [[ "$(uname -s)" != "Darwin" ]]; then
  exit 0
fi

APP_NAME="Grok Build IDE"
BUNDLE_ID="com.nozomiishii.grok-build-ide"
APP_DIR="${HOME}/Applications/${APP_NAME}.app"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

echo "- 🧩 ${APP_NAME}.app"

mkdir -p "${HOME}/Applications"
tmp_dir="$(mktemp -d "${HOME}/Applications/.grok-build-ide.XXXXXX")"
trap 'rm -rf "${tmp_dir}"' EXIT

applescript_src="${tmp_dir}/launcher.applescript"
built_app="${tmp_dir}/${APP_NAME}.app"

cat <<'APPLESCRIPT' >"${applescript_src}"
on launchClassic(itemArgs)
  set appPath to POSIX path of (path to me)
  set launcherPath to appPath & "Contents/Resources/app/bin/code"
  do shell script quoted form of launcherPath & itemArgs & " </dev/null >/dev/null 2>&1 &"
end launchClassic

on open theItems
  set itemArgs to ""
  repeat with anItem in theItems
    set itemArgs to itemArgs & " " & quoted form of (POSIX path of anItem)
  end repeat
  launchClassic(itemArgs)
end open

on run
  launchClassic("")
end run
APPLESCRIPT

osacompile -o "${built_app}" "${applescript_src}"

# Raycast の Visual Studio Code - Project Manager 拡張はリモート接続時に
# <app>/Contents/Resources/app/bin/code を直接叩くため、本体ランチャーも同じパスに置く
mkdir -p "${built_app}/Contents/Resources/app/bin"
cat <<'LAUNCHER' >"${built_app}/Contents/Resources/app/bin/code"
#!/usr/bin/env bash

set -Ceuo pipefail

for cli in \
  "/Applications/Grok Build.app/Contents/Resources/app/bin/grok-build" \
  "${HOME}/Applications/Grok Build.app/Contents/Resources/app/bin/grok-build" \
  "/Applications/Cursor.app/Contents/Resources/app/bin/cursor" \
  "${HOME}/Applications/Cursor.app/Contents/Resources/app/bin/cursor"; do
  if [[ -x "${cli}" ]]; then
    exec "${cli}" --classic "$@"
  fi
done

echo "Error: Grok Build CLI not found." >&2
exit 1
LAUNCHER
chmod +x "${built_app}/Contents/Resources/app/bin/code"

plist="${built_app}/Contents/Info.plist"
set_plist() {
  local key="$1"
  local type="$2"
  local value="$3"
  /usr/libexec/PlistBuddy -c "Set :${key} ${value}" "${plist}" 2>/dev/null ||
    /usr/libexec/PlistBuddy -c "Add :${key} ${type} ${value}" "${plist}"
}

for icon in \
  "/Applications/Grok Build.app/Contents/Resources/Cursor.icns" \
  "${HOME}/Applications/Grok Build.app/Contents/Resources/Cursor.icns" \
  "/Applications/Cursor.app/Contents/Resources/Cursor.icns" \
  "${HOME}/Applications/Cursor.app/Contents/Resources/Cursor.icns"; do
  if [[ -f "${icon}" ]]; then
    cp "${icon}" "${built_app}/Contents/Resources/droplet.icns"
    # osacompile が同梱する Assets.car / CFBundleIconName が droplet.icns より優先されるため除去する
    rm -f "${built_app}/Contents/Resources/Assets.car"
    /usr/libexec/PlistBuddy -c "Delete :CFBundleIconName" "${plist}" 2>/dev/null || true
    break
  fi
done

set_plist "CFBundleIdentifier" "string" "${BUNDLE_ID}"
set_plist "CFBundleName" "string" "${APP_NAME}"
set_plist "CFBundleDisplayName" "string" "${APP_NAME}"
set_plist "CFBundleShortVersionString" "string" "1.0"
set_plist "CFBundleVersion" "string" "1.0"
set_plist "LSUIElement" "bool" "true"
# osacompile が作る CFBundleDocumentTypes の既定ランクを下げて他アプリの関連付けを奪わないようにする
set_plist "CFBundleDocumentTypes:0:LSHandlerRank" "string" "Alternate"
/usr/libexec/PlistBuddy -c "Add :CFBundleDocumentTypes:0:LSItemContentTypes array" "${plist}" 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Add :CFBundleDocumentTypes:0:LSItemContentTypes:0 string public.folder" "${plist}"
/usr/libexec/PlistBuddy -c "Add :CFBundleDocumentTypes:0:LSItemContentTypes:1 string public.item" "${plist}"

codesign --force --sign - "${built_app}"

backup_app="${tmp_dir}/prev.app"
if [[ -e "${APP_DIR}" ]]; then
  mv "${APP_DIR}" "${backup_app}"
fi
if ! mv "${built_app}" "${APP_DIR}"; then
  if [[ -e "${backup_app}" ]]; then
    mv "${backup_app}" "${APP_DIR}" || true
  fi
  exit 1
fi

if [[ "${CI:-false}" != "true" ]] && [[ -x "${LSREGISTER}" ]]; then
  "${LSREGISTER}" -f "${APP_DIR}"
fi
