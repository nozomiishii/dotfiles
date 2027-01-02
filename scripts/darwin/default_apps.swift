#!/usr/bin/env swift
import CoreServices
import Foundation
import UniformTypeIdentifiers

/// 拡張子ごとの既定アプリ設定。
/// NSWorkspace.setDefaultApplication は確認ダイアログが出るため、
/// 無人セットアップ用にダイアログの出ない CoreServices API を使う。
/// jsonc など macOS に UTI が未登録の拡張子は LaunchServices へ登録できないため対象外。
let associations: [(bundleId: String, extensions: [String])] = [
    // Cursor / Grok Build
    (
        "com.todesktop.230313mzl4w4u92",
        [
            "toml", "yaml", "json", "css", "markdown",
            "sh", "js", "ts", "tsx", "svg", "pem",
        ],
    ),
    // VLC
    ("org.videolan.vlc", ["mp4"]),
]

var hasError = false

for (bundleId, extensions) in associations {
    for ext in extensions {
        // 動的 UTI（未登録拡張子）は LaunchServices へ登録できないためスキップする
        guard let uti = UTType(filenameExtension: ext), !uti.isDynamic else {
            fputs("Skipping unregistered extension: .\(ext)\n", stderr)
            continue
        }
        print("Setting \(bundleId) for .\(ext) (\(uti.identifier))")
        let status = LSSetDefaultRoleHandlerForContentType(
            uti.identifier as CFString,
            .all,
            bundleId as CFString,
        )
        if status != noErr {
            fputs("Failed to set \(bundleId) for .\(ext) (\(uti.identifier)): OSStatus \(status)\n", stderr)
            hasError = true
        }
    }
}

exit(hasError ? 1 : 0)
