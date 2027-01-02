#!/usr/bin/env swift
import AppKit
import ApplicationServices
import Foundation

// Raycast の .rayconfig バックアップを自動インポートする。
// パスフレーズはログインキーチェーンから取得し、未登録時のみ 1Password CLI から取得して保存する。
// Raycast のインポート画面は AXWebArea（WebView）のため、kAXValueAttribute では
// 入力イベントが発火しない。そのためクリップボード経由の Cmd+A -> Cmd+V で入力する。

let keychainService = "dev.mise.raycast-import"
let keychainAccount = "RAYCAST_EXPORT_PASSPHRASE"
let opReference = "op://dotfiles/raycast/RAYCAST_EXPORT_PASSPHRASE"
let raycastBundleId = "com.raycast.macos"
let notifyTitle = "Raycast Import"
let notifyGroup = "dev.mise.raycast-import"

enum NotifyStatus {
  case success
  case failure
}

struct ProcessResult {
  let exitCode: Int32
  let stdout: String
  let stderr: String
}

func runProcess(
  _ executablePath: String,
  arguments: [String],
  stdinData: Data? = nil
) -> ProcessResult {
  let process = Process()
  process.executableURL = URL(fileURLWithPath: executablePath)
  process.arguments = arguments

  let stdoutPipe = Pipe()
  let stderrPipe = Pipe()
  process.standardOutput = stdoutPipe
  process.standardError = stderrPipe

  if let stdinData {
    let stdinPipe = Pipe()
    process.standardInput = stdinPipe
    do {
      try process.run()
    } catch {
      return ProcessResult(exitCode: 127, stdout: "", stderr: error.localizedDescription)
    }
    stdinPipe.fileHandleForWriting.write(stdinData)
    stdinPipe.fileHandleForWriting.closeFile()
  } else {
    do {
      try process.run()
    } catch {
      return ProcessResult(exitCode: 127, stdout: "", stderr: error.localizedDescription)
    }
  }

  process.waitUntilExit()
  let outData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
  let errData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
  return ProcessResult(
    exitCode: process.terminationStatus,
    stdout: String(data: outData, encoding: .utf8) ?? "",
    stderr: String(data: errData, encoding: .utf8) ?? ""
  )
}

func notify(_ status: NotifyStatus, _ message: String) {
  if status == .failure {
    fputs("\(message)\n", stderr)
  } else {
    print(message)
  }

  let sound = status == .success ? "Glass" : "Basso"
  let notifier = runProcess(
    "/usr/bin/env",
    arguments: [
      "terminal-notifier",
      "-group", notifyGroup,
      "-title", notifyTitle,
      "-message", message,
      "-sound", sound,
    ]
  )
  if notifier.exitCode != 0 {
    let escaped = message
      .replacingOccurrences(of: "\\", with: "\\\\")
      .replacingOccurrences(of: "\"", with: "\\\"")
    _ = runProcess(
      "/usr/bin/osascript",
      arguments: ["-e", "display notification \"\(escaped)\" with title \"\(notifyTitle)\""]
    )
  }
}

func hexEncode(_ value: String) -> String {
  Data(value.utf8).map { String(format: "%02x", $0) }.joined()
}

func readPassphraseFromKeychain() -> String? {
  let result = runProcess(
    "/usr/bin/security",
    arguments: [
      "find-generic-password",
      "-s", keychainService,
      "-a", keychainAccount,
      "-w",
    ]
  )
  guard result.exitCode == 0 else { return nil }
  let trimmed = result.stdout.trimmingCharacters(in: CharacterSet.newlines)
  return trimmed.isEmpty ? nil : trimmed
}

func savePassphraseToKeychain(_ passphrase: String) -> Bool {
  // コマンド引数や一時ファイルに平文を出さないよう、security -i の標準入力経由で hex 登録する。
  let command =
    "add-generic-password -U -s \(keychainService) -a \(keychainAccount) -X \(hexEncode(passphrase))\n"
  let result = runProcess(
    "/usr/bin/security",
    arguments: ["-i"],
    stdinData: Data(command.utf8)
  )
  return result.exitCode == 0
}

func deletePassphraseFromKeychain() {
  _ = runProcess(
    "/usr/bin/security",
    arguments: [
      "delete-generic-password",
      "-s", keychainService,
      "-a", keychainAccount,
    ]
  )
}

func loadPassphrase() -> (passphrase: String, fromKeychain: Bool)? {
  if let cached = readPassphraseFromKeychain() {
    return (cached, true)
  }

  print("ログインキーチェーンに未登録のため 1Password からパスフレーズを取得します...")
  let opResult = runProcess(
    "/usr/bin/env",
    arguments: ["op", "read", "--no-newline", opReference]
  )
  guard opResult.exitCode == 0, !opResult.stdout.isEmpty else {
    let detail = opResult.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
    notify(.failure, "1Password からパスフレーズを取得できませんでした: \(detail)")
    return nil
  }

  if savePassphraseToKeychain(opResult.stdout) {
    print("パスフレーズをログインキーチェーンに保存しました")
  } else {
    fputs("警告: ログインキーチェーンへの保存に失敗しました（インポートは続行します）\n", stderr)
  }
  return (opResult.stdout, false)
}

func setClipboard(_ value: String) {
  let pasteboard = NSPasteboard.general
  pasteboard.clearContents()
  pasteboard.setString(value, forType: .string)
}

func clearClipboard() {
  NSPasteboard.general.clearContents()
}

func axStringAttribute(_ element: AXUIElement, _ attribute: String) -> String? {
  var value: CFTypeRef?
  guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else {
    return nil
  }
  return value as? String
}

func axBoolAttribute(_ element: AXUIElement, _ attribute: String) -> Bool? {
  var value: CFTypeRef?
  guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else {
    return nil
  }
  if let boolValue = value as? Bool { return boolValue }
  if let numValue = value as? NSNumber { return numValue.boolValue }
  return nil
}

func axChildren(_ element: AXUIElement) -> [AXUIElement] {
  var value: CFTypeRef?
  guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &value) == .success,
    let children = value as? [AXUIElement]
  else {
    return []
  }
  return children
}

func raycastApplication() -> NSRunningApplication? {
  let currentUid = getuid()
  let apps = NSRunningApplication.runningApplications(withBundleIdentifier: raycastBundleId)
  // 同一ユーザーの Raycast プロセスを優先する
  return apps.first { app in
    var info = kinfo_proc()
    var size = MemoryLayout<kinfo_proc>.stride
    var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, app.processIdentifier]
    guard sysctl(&mib, UInt32(mib.count), &info, &size, nil, 0) == 0 else { return false }
    return info.kp_eproc.e_ucred.cr_uid == currentUid
  } ?? apps.first
}

func raycastWindows(_ app: NSRunningApplication) -> [AXUIElement] {
  let appElement = AXUIElementCreateApplication(app.processIdentifier)
  var value: CFTypeRef?
  guard AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &value) == .success,
    let windows = value as? [AXUIElement]
  else {
    return []
  }
  return windows
}

func collectElements(in roots: [AXUIElement]) -> [AXUIElement] {
  var result: [AXUIElement] = []
  var stack = roots
  while let current = stack.popLast() {
    result.append(current)
    let children = axChildren(current)
    for child in children.reversed() {
      stack.append(child)
    }
  }
  return result
}

func findButton(in elements: [AXUIElement], exactTitle: String) -> AXUIElement? {
  elements.first { element in
    axStringAttribute(element, kAXRoleAttribute) == kAXButtonRole
      && axStringAttribute(element, kAXTitleAttribute) == exactTitle
  }
}

func findButton(in elements: [AXUIElement], titlePrefix: String) -> AXUIElement? {
  elements.first { element in
    axStringAttribute(element, kAXRoleAttribute) == kAXButtonRole
      && (axStringAttribute(element, kAXTitleAttribute)?.hasPrefix(titlePrefix) ?? false)
  }
}

func findPasswordField(in elements: [AXUIElement]) -> AXUIElement? {
  elements.first { element in
    axStringAttribute(element, kAXRoleAttribute) == kAXTextFieldRole
      && axStringAttribute(element, kAXSubroleAttribute) == kAXSecureTextFieldSubrole
  }
}

func findIncorrectPasswordError(in elements: [AXUIElement]) -> String? {
  for element in elements {
    guard axStringAttribute(element, kAXRoleAttribute) == kAXStaticTextRole else { continue }
    if let text = axStringAttribute(element, kAXValueAttribute),
      text.localizedCaseInsensitiveContains("password")
        && text.localizedCaseInsensitiveContains("incorrect")
    {
      return text
    }
  }
  return nil
}

func waitUntil<T>(timeout: TimeInterval, interval: TimeInterval = 0.25, _ body: () -> T?) -> T? {
  let deadline = Date().addingTimeInterval(timeout)
  while Date() < deadline {
    if let value = body() {
      return value
    }
    Thread.sleep(forTimeInterval: interval)
  }
  return nil
}

func sendCommandKey(_ keyCode: CGKeyCode) {
  guard let source = CGEventSource(stateID: .hidSystemState),
    let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
    let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
  else {
    return
  }
  keyDown.flags = .maskCommand
  keyUp.flags = .maskCommand
  keyDown.post(tap: .cghidEventTap)
  keyUp.post(tap: .cghidEventTap)
}

func failWithClipboardFallback(_ passphrase: String, _ message: String) -> Never {
  setClipboard(passphrase)
  notify(.failure, "\(message)（パスフレーズをクリップボードにコピー済みのため、手動で貼り付けてください）")
  exit(1)
}

// --- Main ---

let configArg =
  CommandLine.arguments.count > 1
  ? CommandLine.arguments[1]
  : "./home/.config/raycast/backup/Raycast.rayconfig"
let configPath = URL(fileURLWithPath: configArg).standardizedFileURL.path

guard FileManager.default.fileExists(atPath: configPath) else {
  notify(.failure, "バックアップファイルが見つかりません: \(configPath)")
  exit(1)
}

guard let loaded = loadPassphrase() else {
  exit(1)
}
let passphrase = loaded.passphrase

let openResult = runProcess("/usr/bin/open", arguments: ["-a", "Raycast", configPath])
guard openResult.exitCode == 0 else {
  failWithClipboardFallback(passphrase, "Raycast でバックアップファイルを開けませんでした")
}

guard AXIsProcessTrusted() else {
  failWithClipboardFallback(
    passphrase,
    "アクセシビリティ権限が無いため自動入力できません"
  )
}

guard let app = waitUntil(timeout: 10, { raycastApplication() }) else {
  failWithClipboardFallback(passphrase, "Raycast プロセスを検出できませんでした")
}

// Step 1: 「Import Settings & Data」画面の「Import ⌘\n↵」ボタンを押す
// 前回のインポート完了画面（Continue ↵）が残っている場合は先に閉じて開き直す
enum InitialScreen {
  case importSelection(AXUIElement)
  case previousSummary(AXUIElement)
  case passwordModal
}

func detectInitialScreen(in app: NSRunningApplication) -> InitialScreen? {
  let elements = collectElements(in: raycastWindows(app))
  if findPasswordField(in: elements) != nil {
    return .passwordModal
  }
  if let button = findButton(in: elements, exactTitle: "Import ⌘\n↵") {
    return .importSelection(button)
  }
  if let continueButton = findButton(in: elements, titlePrefix: "Continue") {
    return .previousSummary(continueButton)
  }
  return nil
}

var initialScreen = waitUntil(timeout: 15) { detectInitialScreen(in: app) }

if case .previousSummary(let continueButton) = initialScreen {
  _ = AXUIElementPerformAction(continueButton, kAXPressAction as CFString)
  Thread.sleep(forTimeInterval: 0.5)
  _ = runProcess("/usr/bin/open", arguments: ["-a", "Raycast", configPath])
  initialScreen = waitUntil(timeout: 15) {
    let screen = detectInitialScreen(in: app)
    if case .previousSummary = screen { return nil }
    return screen
  }
}

switch initialScreen {
case .importSelection(let button):
  let pressErr = AXUIElementPerformAction(button, kAXPressAction as CFString)
  if pressErr != .success {
    failWithClipboardFallback(passphrase, "Raycast の Import ボタン押下に失敗しました (AXError: \(pressErr.rawValue))")
  }
case .passwordModal:
  break
case .previousSummary, .none:
  failWithClipboardFallback(passphrase, "Raycast のインポート画面を検出できませんでした")
}

// Step 2: 「Enter your password」モーダルの表示を待つ
guard
  let modal: (field: AXUIElement, importButton: AXUIElement) = waitUntil(timeout: 15, {
    let elements = collectElements(in: raycastWindows(app))
    guard let field = findPasswordField(in: elements),
      let importButton = findButton(in: elements, exactTitle: "Import")
    else {
      return nil
    }
    return (field, importButton)
  })
else {
  failWithClipboardFallback(passphrase, "Raycast のパスワード入力画面を検出できませんでした")
}

// Step 3: クリップボード経由で Cmd+A -> Cmd+V を行い、Import ボタンを有効化して押下する
setClipboard(passphrase)
app.activate()
_ = AXUIElementSetAttributeValue(modal.field, kAXFocusedAttribute as CFString, kCFBooleanTrue)
_ = AXUIElementPerformAction(modal.field, kAXPressAction as CFString)
Thread.sleep(forTimeInterval: 0.2)
sendCommandKey(0)  // Cmd+A
Thread.sleep(forTimeInterval: 0.1)
sendCommandKey(9)  // Cmd+V

let importEnabled = waitUntil(timeout: 5) { () -> Bool? in
  let elements = collectElements(in: raycastWindows(app))
  guard let button = findButton(in: elements, exactTitle: "Import") else { return nil }
  return axBoolAttribute(button, kAXEnabledAttribute) == true ? true : nil
}

guard importEnabled == true else {
  failWithClipboardFallback(passphrase, "パスワードの自動入力後に Import ボタンが有効になりませんでした")
}

let currentElements = collectElements(in: raycastWindows(app))
guard let submitButton = findButton(in: currentElements, exactTitle: "Import") else {
  failWithClipboardFallback(passphrase, "Import ボタンが見つかりませんでした")
}

let submitErr = AXUIElementPerformAction(submitButton, kAXPressAction as CFString)
clearClipboard()
guard submitErr == .success else {
  failWithClipboardFallback(passphrase, "パスワード送信ボタンの押下に失敗しました (AXError: \(submitErr.rawValue))")
}

// Step 4: 認証通過（モーダル消失）を確認する
enum AuthResult {
  case started
  case wrongPassword(String)
}

let authResult: AuthResult? = waitUntil(timeout: 15) {
  let elements = collectElements(in: raycastWindows(app))
  if let errorText = findIncorrectPasswordError(in: elements) {
    return .wrongPassword(errorText)
  }
  if findPasswordField(in: elements) == nil {
    return .started
  }
  return nil
}

switch authResult {
case .wrongPassword(let detail):
  if loaded.fromKeychain {
    deletePassphraseFromKeychain()
    notify(.failure, "キーチェーンのパスフレーズが一致しなかったため削除しました。再実行すると 1Password から取得し直します (\(detail))")
  } else {
    notify(.failure, "パスフレーズが一致しませんでした (\(detail))")
  }
  exit(1)
case .none:
  failWithClipboardFallback(passphrase, "パスワード送信後の画面遷移を確認できませんでした")
case .started:
  print("インポートを開始しました。完了を待機しています...")
}

// Step 5: フッターの進行状況トーストが消えるまで待つ
let progressPrefix = "Importing settings and data"
// トースト出現まで少し待ってから完了監視へ入る
_ = waitUntil(timeout: 5) { () -> Bool? in
  let elements = collectElements(in: raycastWindows(app))
  return findButton(in: elements, titlePrefix: progressPrefix) != nil ? true : nil
}

let finished = waitUntil(timeout: 120, interval: 0.5) { () -> Bool? in
  let elements = collectElements(in: raycastWindows(app))
  return findButton(in: elements, titlePrefix: progressPrefix) == nil ? true : nil
}

guard finished == true else {
  notify(.failure, "Raycast のインポート完了待ちがタイムアウトしました（Raycast 画面で進行状況を確認してください）")
  exit(1)
}

// 完了サマリ画面の「Continue ↵」が表示されていれば閉じておく
if let continueButton = waitUntil(timeout: 3, {
  findButton(in: collectElements(in: raycastWindows(app)), titlePrefix: "Continue")
}) {
  _ = AXUIElementPerformAction(continueButton, kAXPressAction as CFString)
}

notify(.success, "Raycast 設定のインポートが完了しました")
