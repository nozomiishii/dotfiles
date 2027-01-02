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

func run(_ path: String, _ args: [String], stdin: String? = nil) -> (code: Int32, out: String, err: String) {
  let proc = Process()
  proc.executableURL = URL(fileURLWithPath: path)
  proc.arguments = args
  let outPipe = Pipe(), errPipe = Pipe()
  proc.standardOutput = outPipe
  proc.standardError = errPipe
  if let stdin {
    let inPipe = Pipe()
    proc.standardInput = inPipe
    guard (try? proc.run()) != nil else { return (127, "", "") }
    inPipe.fileHandleForWriting.write(Data(stdin.utf8))
    inPipe.fileHandleForWriting.closeFile()
  } else {
    guard (try? proc.run()) != nil else { return (127, "", "") }
  }
  proc.waitUntilExit()
  let out = String(data: outPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
  let err = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
  return (proc.terminationStatus, out, err)
}

func notify(_ message: String, ok: Bool) {
  if ok { print(message) } else { fputs("\(message)\n", stderr) }
  _ = run("/usr/bin/env", [
    "terminal-notifier", "-group", keychainService,
    "-title", "Raycast Import", "-message", message,
    "-sound", ok ? "Glass" : "Basso",
  ])
}

func loadPassphrase() throws -> (value: String, fromKeychain: Bool) {
  let kc = run("/usr/bin/security", ["find-generic-password", "-s", keychainService, "-a", keychainAccount, "-w"])
  let cached = kc.out.trimmingCharacters(in: .newlines)
  if kc.code == 0, !cached.isEmpty { return (cached, true) }

  print("ログインキーチェーンに未登録のため 1Password からパスフレーズを取得します...")
  let op = run("/usr/bin/env", ["op", "read", "--no-newline", opReference])
  guard op.code == 0, !op.out.isEmpty else {
    throw ImportError("1Password からパスフレーズを取得できませんでした: \(op.err.trimmingCharacters(in: .whitespacesAndNewlines))", fallbackClipboard: false)
  }

  // 引数や一時ファイルに平文を出さないよう、security -i の標準入力経由で hex 登録する
  let hex = Data(op.out.utf8).map { String(format: "%02x", $0) }.joined()
  let save = run("/usr/bin/security", ["-i"], stdin: "add-generic-password -U -s \(keychainService) -a \(keychainAccount) -X \(hex)\n")
  if save.code == 0 { print("パスフレーズをログインキーチェーンに保存しました") }
  return (op.out, false)
}

func setClipboard(_ text: String?) {
  NSPasteboard.general.clearContents()
  if let text { NSPasteboard.general.setString(text, forType: .string) }
}

func axAttr<T>(_ el: AXUIElement, _ key: String) -> T? {
  var ref: CFTypeRef?
  guard AXUIElementCopyAttributeValue(el, key as CFString, &ref) == .success else { return nil }
  return ref as? T
}

func raycastElements(_ app: NSRunningApplication) -> [AXUIElement] {
  let appEl = AXUIElementCreateApplication(app.processIdentifier)
  var stack: [AXUIElement] = axAttr(appEl, kAXWindowsAttribute) ?? []
  var all: [AXUIElement] = []
  while let el = stack.popLast() {
    all.append(el)
    if let children: [AXUIElement] = axAttr(el, kAXChildrenAttribute) {
      stack.append(contentsOf: children.reversed())
    }
  }
  return all
}

func button(_ els: [AXUIElement], title: String, prefix: Bool = false) -> AXUIElement? {
  els.first {
    guard axAttr($0, kAXRoleAttribute) == kAXButtonRole,
      let t: String = axAttr($0, kAXTitleAttribute)
    else { return false }
    return prefix ? t.hasPrefix(title) : t == title
  }
}

func passwordField(_ els: [AXUIElement]) -> AXUIElement? {
  els.first {
    axAttr($0, kAXRoleAttribute) == kAXTextFieldRole
      && axAttr($0, kAXSubroleAttribute) == kAXSecureTextFieldSubrole
  }
}

func waitFor<T>(timeout: TimeInterval, interval: TimeInterval = 0.25, _ check: () -> T?) -> T? {
  let deadline = Date().addingTimeInterval(timeout)
  while Date() < deadline {
    if let v = check() { return v }
    Thread.sleep(forTimeInterval: interval)
  }
  return nil
}

func press(_ el: AXUIElement, label: String) throws {
  let err = AXUIElementPerformAction(el, kAXPressAction as CFString)
  guard err == .success else { throw ImportError("\(label)の押下に失敗しました (AXError: \(err.rawValue))") }
}

func sendCmdKey(_ keyCode: CGKeyCode) {
  guard let src = CGEventSource(stateID: .hidSystemState),
    let down = CGEvent(keyboardEventSource: src, virtualKey: keyCode, keyDown: true),
    let up = CGEvent(keyboardEventSource: src, virtualKey: keyCode, keyDown: false)
  else { return }
  down.flags = .maskCommand
  up.flags = .maskCommand
  down.post(tap: .cghidEventTap)
  up.post(tap: .cghidEventTap)
}

func runImport(configPath: String, passphrase: String, fromKeychain: Bool) throws {
  guard run("/usr/bin/open", ["-a", "Raycast", configPath]).code == 0 else {
    throw ImportError("Raycast でバックアップファイルを開けませんでした")
  }
  guard AXIsProcessTrusted() else {
    throw ImportError("アクセシビリティ権限が無いため自動入力できません")
  }
  guard let app = waitFor(timeout: 10, { NSRunningApplication.runningApplications(withBundleIdentifier: "com.raycast.macos").first }) else {
    throw ImportError("Raycast プロセスを検出できませんでした")
  }

  // 初期画面を待つ（前回の完了画面 Continue ↵ が残っていれば閉じて開き直す）
  let ready: Bool? = waitFor(timeout: 15) {
    let els = raycastElements(app)
    if passwordField(els) != nil { return true }
    if let startBtn = button(els, title: "Import ⌘\n↵") {
      return AXUIElementPerformAction(startBtn, kAXPressAction as CFString) == .success ? true : nil
    }
    if let cont = button(els, title: "Continue", prefix: true) {
      _ = AXUIElementPerformAction(cont, kAXPressAction as CFString)
      Thread.sleep(forTimeInterval: 0.5)
      _ = run("/usr/bin/open", ["-a", "Raycast", configPath])
    }
    return nil
  }
  guard ready == true else { throw ImportError("Raycast のインポート画面を検出できませんでした") }

  // パスワード入力モーダルを待ち、Cmd+A -> Cmd+V で入力して送信する
  guard let field = waitFor(timeout: 15, { passwordField(raycastElements(app)) }) else {
    throw ImportError("Raycast のパスワード入力画面を検出できませんでした")
  }
  setClipboard(passphrase)
  app.activate()
  _ = AXUIElementSetAttributeValue(field, kAXFocusedAttribute as CFString, kCFBooleanTrue)
  _ = AXUIElementPerformAction(field, kAXPressAction as CFString)
  Thread.sleep(forTimeInterval: 0.2)
  sendCmdKey(0)  // Cmd+A
  Thread.sleep(forTimeInterval: 0.1)
  sendCmdKey(9)  // Cmd+V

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

  // モーダル消失またはパスワード不一致エラーを待つ
  let authFailed: String? = waitFor(timeout: 15) {
    let els = raycastElements(app)
    if let errText = els.compactMap({ el -> String? in
      guard axAttr(el, kAXRoleAttribute) == kAXStaticTextRole,
        let t: String = axAttr(el, kAXValueAttribute),
        t.localizedCaseInsensitiveContains("password"),
        t.localizedCaseInsensitiveContains("incorrect")
      else { return nil }
      return t
    }).first { return errText }
    return passwordField(els) == nil ? "" : nil
  }

  guard let authFailed else { throw ImportError("パスワード送信後の画面遷移を確認できませんでした") }
  if !authFailed.isEmpty {
    if fromKeychain {
      _ = run("/usr/bin/security", ["delete-generic-password", "-s", keychainService, "-a", keychainAccount])
      throw ImportError("キーチェーンのパスフレーズが一致しなかったため削除しました。再実行すると 1Password から取得し直します", fallbackClipboard: false)
    }
    throw ImportError("パスフレーズが一致しませんでした", fallbackClipboard: false)
  }

  // フッターの進行状況トーストが消えるまで待機し、完了サマリ画面を閉じる
  print("インポートを開始しました。完了を待機しています...")
  let progress = "Importing settings and data"
  _ = waitFor(timeout: 5) { button(raycastElements(app), title: progress, prefix: true) }
  guard waitFor(timeout: 120, interval: 0.5, { button(raycastElements(app), title: progress, prefix: true) == nil ? true : nil }) == true else {
    throw ImportError("インポート完了待ちがタイムアウトしました", fallbackClipboard: false)
  }
  if let done = waitFor(timeout: 3, { button(raycastElements(app), title: "Continue", prefix: true) }) {
    _ = AXUIElementPerformAction(done, kAXPressAction as CFString)
  }
}

// --- Main ---

let configArg = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "./home/.config/raycast/backup/Raycast.rayconfig"
let configPath = URL(fileURLWithPath: configArg).standardizedFileURL.path
guard FileManager.default.fileExists(atPath: configPath) else {
  notify("バックアップファイルが見つかりません: \(configPath)", ok: false)
  exit(1)
}

do {
  let (passphrase, fromKeychain) = try loadPassphrase()
  do {
    try runImport(configPath: configPath, passphrase: passphrase, fromKeychain: fromKeychain)
    notify("Raycast 設定のインポートが完了しました", ok: true)
  } catch let err as ImportError {
    if err.fallbackClipboard {
      setClipboard(passphrase)
      notify("\(err.message)（パスフレーズをクリップボードにコピー済みのため手動で貼り付けてください）", ok: false)
    } else {
      notify(err.message, ok: false)
    }
    exit(1)
  }
} catch let err as ImportError {
  notify(err.message, ok: false)
  exit(1)
}
