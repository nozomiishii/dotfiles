#!/usr/bin/env swift
import AppKit
import ApplicationServices
import Foundation

// Raycast の .rayconfig を自動インポートする。
// パスフレーズはログインキーチェーンを優先し、未登録時のみ 1Password CLI から取得して保存する。
// インポート画面は WebView (AXWebArea) のため、kAXValueAttribute ではなく Cmd+V で入力する。

let keychainService = "dev.mise.raycast-import"
let keychainAccount = "RAYCAST_EXPORT_PASSPHRASE"
let opReference = "op://dotfiles/raycast/RAYCAST_EXPORT_PASSPHRASE"

struct ImportError: Error {
    let message: String
    let fallbackClipboard: Bool

    init(_ message: String, fallbackClipboard: Bool = true) {
        self.message = message
        self.fallbackClipboard = fallbackClipboard
    }
}

struct CommandResult {
    let code: Int32
    let stdout: String
    let stderr: String
}

func run(_ path: String, _ args: [String], stdin: String? = nil) -> CommandResult {
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: path)
    proc.arguments = args
    let outPipe = Pipe()
    let errPipe = Pipe()
    proc.standardOutput = outPipe
    proc.standardError = errPipe

    if let stdin {
        let inPipe = Pipe()
        proc.standardInput = inPipe
        guard (try? proc.run()) != nil else { return CommandResult(code: 127, stdout: "", stderr: "") }
        inPipe.fileHandleForWriting.write(Data(stdin.utf8))
        inPipe.fileHandleForWriting.closeFile()
    } else {
        guard (try? proc.run()) != nil else { return CommandResult(code: 127, stdout: "", stderr: "") }
    }

    proc.waitUntilExit()
    let stdout = String(data: outPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    let stderr = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    return CommandResult(code: proc.terminationStatus, stdout: stdout, stderr: stderr)
}

func notify(_ message: String, succeeded: Bool) {
    if succeeded {
        print(message)
    } else {
        fputs("\(message)\n", stderr)
    }
    _ = run("/usr/bin/env", [
        "terminal-notifier", "-group", keychainService,
        "-title", "Raycast Import", "-message", message,
        "-sound", succeeded ? "Glass" : "Basso",
    ])
}

func loadPassphrase() throws -> (value: String, fromKeychain: Bool) {
    let keychainArgs = ["find-generic-password", "-s", keychainService, "-a", keychainAccount, "-w"]
    let keychainResult = run("/usr/bin/security", keychainArgs)
    let cached = keychainResult.stdout.trimmingCharacters(in: .newlines)
    if keychainResult.code == 0, !cached.isEmpty { return (cached, true) }

    print("ログインキーチェーンに未登録のため 1Password からパスフレーズを取得します...")
    let opResult = run("/usr/bin/env", ["op", "read", "--no-newline", opReference])
    guard opResult.code == 0, !opResult.stdout.isEmpty else {
        let detail = opResult.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
        throw ImportError("1Password からパスフレーズを取得できませんでした: \(detail)", fallbackClipboard: false)
    }

    // 引数や一時ファイルに平文を出さないよう、security -i の標準入力経由で hex 登録する
    let hex = Data(opResult.stdout.utf8).map { String(format: "%02x", $0) }.joined()
    let addCmd = "add-generic-password -U -s \(keychainService) -a \(keychainAccount) -X \(hex)\n"
    if run("/usr/bin/security", ["-i"], stdin: addCmd).code == 0 {
        print("パスフレーズをログインキーチェーンに保存しました")
    }
    return (opResult.stdout, false)
}

func setClipboard(_ text: String?) {
    NSPasteboard.general.clearContents()
    if let text { NSPasteboard.general.setString(text, forType: .string) }
}

func axAttr<T>(_ element: AXUIElement, _ key: String) -> T? {
    var ref: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, key as CFString, &ref) == .success else { return nil }
    return ref as? T
}

func raycastElements(_ app: NSRunningApplication) -> [AXUIElement] {
    let appElement = AXUIElementCreateApplication(app.processIdentifier)
    var stack: [AXUIElement] = axAttr(appElement, kAXWindowsAttribute) ?? []
    var all: [AXUIElement] = []
    while let element = stack.popLast() {
        all.append(element)
        if let children: [AXUIElement] = axAttr(element, kAXChildrenAttribute) {
            stack.append(contentsOf: children.reversed())
        }
    }
    return all
}

func button(_ elements: [AXUIElement], title: String, prefix: Bool = false) -> AXUIElement? {
    elements.first {
        guard axAttr($0, kAXRoleAttribute) == kAXButtonRole,
              let label: String = axAttr($0, kAXTitleAttribute)
        else { return false }
        return prefix ? label.hasPrefix(title) : label == title
    }
}

func passwordField(_ elements: [AXUIElement]) -> AXUIElement? {
    elements.first {
        axAttr($0, kAXRoleAttribute) == kAXTextFieldRole
            && axAttr($0, kAXSubroleAttribute) == kAXSecureTextFieldSubrole
    }
}

func incorrectPasswordError(_ elements: [AXUIElement]) -> String? {
    elements.compactMap { element -> String? in
        guard axAttr(element, kAXRoleAttribute) == kAXStaticTextRole,
              let text: String = axAttr(element, kAXValueAttribute),
              text.localizedCaseInsensitiveContains("password"),
              text.localizedCaseInsensitiveContains("incorrect")
        else { return nil }
        return text
    }.first
}

func waitFor<T>(timeout: TimeInterval, interval: TimeInterval = 0.25, _ check: () -> T?) -> T? {
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
        if let value = check() { return value }
        Thread.sleep(forTimeInterval: interval)
    }
    return nil
}

func press(_ element: AXUIElement, label: String) throws {
    let err = AXUIElementPerformAction(element, kAXPressAction as CFString)
    guard err == .success else { throw ImportError("\(label)の押下に失敗しました (AXError: \(err.rawValue))") }
}

func sendCmdKey(_ keyCode: CGKeyCode) {
    guard let src = CGEventSource(stateID: .hidSystemState),
          let keyDown = CGEvent(keyboardEventSource: src, virtualKey: keyCode, keyDown: true),
          let keyUp = CGEvent(keyboardEventSource: src, virtualKey: keyCode, keyDown: false)
    else { return }
    keyDown.flags = .maskCommand
    keyUp.flags = .maskCommand
    keyDown.post(tap: .cghidEventTap)
    keyUp.post(tap: .cghidEventTap)
}

func openImportScreen(configPath: String) throws -> NSRunningApplication {
    guard run("/usr/bin/open", ["-a", "Raycast", configPath]).code == 0 else {
        throw ImportError("Raycast でバックアップファイルを開けませんでした")
    }
    let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
    guard AXIsProcessTrustedWithOptions([promptKey: true] as CFDictionary) else {
        throw ImportError(
            "アクセシビリティ権限が無いため自動入力できません。表示されたダイアログから「システム設定を開く」を選び、実行元アプリを許可してから再実行してください",
        )
    }
    guard let app = waitFor(timeout: 10, {
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.raycast.macos").first
    }) else {
        throw ImportError("Raycast プロセスを検出できませんでした")
    }

    // 初期画面を待つ（前回の完了画面 Continue ↵ が残っていれば閉じて開き直す）
    let ready: Bool? = waitFor(timeout: 15) {
        let elements = raycastElements(app)
        if passwordField(elements) != nil { return true }
        if let startBtn = button(elements, title: "Import ⌘\n↵") {
            return AXUIElementPerformAction(startBtn, kAXPressAction as CFString) == .success ? true : nil
        }
        if let cont = button(elements, title: "Continue", prefix: true) {
            _ = AXUIElementPerformAction(cont, kAXPressAction as CFString)
            Thread.sleep(forTimeInterval: 0.5)
            _ = run("/usr/bin/open", ["-a", "Raycast", configPath])
        }
        return nil
    }
    guard ready == true else { throw ImportError("Raycast のインポート画面を検出できませんでした") }
    return app
}

func submitPassphrase(_ passphrase: String, in app: NSRunningApplication, fromKeychain: Bool) throws {
    guard let field = waitFor(timeout: 15, { passwordField(raycastElements(app)) }) else {
        throw ImportError("Raycast のパスワード入力画面を検出できませんでした")
    }
    setClipboard(passphrase)
    app.activate()
    _ = AXUIElementSetAttributeValue(field, kAXFocusedAttribute as CFString, kCFBooleanTrue)
    _ = AXUIElementPerformAction(field, kAXPressAction as CFString)
    Thread.sleep(forTimeInterval: 0.2)
    sendCmdKey(0) // Cmd+A
    Thread.sleep(forTimeInterval: 0.1)
    sendCmdKey(9) // Cmd+V

    guard let submitBtn = waitFor(timeout: 5, { () -> AXUIElement? in
        guard let btn = button(raycastElements(app), title: "Import"),
              (axAttr(btn, kAXEnabledAttribute) as NSNumber?)?.boolValue == true
        else { return nil }
        return btn
    }) else {
        throw ImportError("パスワード入力後に Import ボタンが有効になりませんでした")
    }

    try press(submitBtn, label: "パスワード送信ボタン")
    setClipboard(nil)

    let authError: String? = waitFor(timeout: 15) {
        let elements = raycastElements(app)
        if let text = incorrectPasswordError(elements) { return text }
        return passwordField(elements) == nil ? "" : nil
    }
    guard let authError else { throw ImportError("パスワード送信後の画面遷移を確認できませんでした") }
    guard authError.isEmpty else {
        if fromKeychain {
            let deleteArgs = ["delete-generic-password", "-s", keychainService, "-a", keychainAccount]
            _ = run("/usr/bin/security", deleteArgs)
            throw ImportError(
                "キーチェーンのパスフレーズが一致しなかったため削除しました。再実行すると 1Password から取得し直します",
                fallbackClipboard: false,
            )
        }
        throw ImportError("パスフレーズが一致しませんでした", fallbackClipboard: false)
    }
}

func waitForImportCompletion(in app: NSRunningApplication) throws {
    print("インポートを開始しました。完了を待機しています...")
    let progress = "Importing settings and data"
    _ = waitFor(timeout: 5) { button(raycastElements(app), title: progress, prefix: true) }
    let done = waitFor(timeout: 120, interval: 0.5) {
        button(raycastElements(app), title: progress, prefix: true) == nil ? true : nil
    }
    guard done == true else {
        throw ImportError("インポート完了待ちがタイムアウトしました", fallbackClipboard: false)
    }
    if let continueBtn = waitFor(timeout: 3, { button(raycastElements(app), title: "Continue", prefix: true) }) {
        _ = AXUIElementPerformAction(continueBtn, kAXPressAction as CFString)
    }
}

// --- Main ---

let configArg = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "./home/.config/raycast/backup/Raycast.rayconfig"
let configPath = URL(fileURLWithPath: configArg).standardizedFileURL.path
guard FileManager.default.fileExists(atPath: configPath) else {
    notify("バックアップファイルが見つかりません: \(configPath)", succeeded: false)
    exit(1)
}

do {
    let (passphrase, fromKeychain) = try loadPassphrase()
    do {
        let app = try openImportScreen(configPath: configPath)
        try submitPassphrase(passphrase, in: app, fromKeychain: fromKeychain)
        try waitForImportCompletion(in: app)
        notify("Raycast 設定のインポートが完了しました", succeeded: true)
    } catch let err as ImportError {
        if err.fallbackClipboard {
            setClipboard(passphrase)
            notify("\(err.message)（パスフレーズをクリップボードにコピー済みのため手動で貼り付けてください）", succeeded: false)
        } else {
            notify(err.message, succeeded: false)
        }
        exit(1)
    }
} catch let err as ImportError {
    notify(err.message, succeeded: false)
    exit(1)
}
