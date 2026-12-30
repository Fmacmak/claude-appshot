// App Shot: menu bar helper. Tap both Shift keys to capture the frontmost
// window (image + Accessibility text) into ~/.claude/appshots for Claude Code.
import ApplicationServices
import Cocoa

let root = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/appshots")
let shotsDir = root.appendingPathComponent("shots")
let inboxDir = root.appendingPathComponent("inbox")
let maxChars = 40_000

struct Shot: Codable {
  var id, app, bundle, title, url, image, thumb, text: String
  var isTruncated: Bool
}

struct Hotkey {
  let name: String
  let left, right: UInt
  let flag: NSEvent.ModifierFlags
}
let hotkeys = [
  Hotkey(name: "Both Shift keys", left: 0x2, right: 0x4, flag: .shift),
  Hotkey(name: "Both Command keys", left: 0x8, right: 0x10, flag: .command),
  Hotkey(name: "Both Option keys", left: 0x20, right: 0x40, flag: .option),
]

// MARK: Accessibility text

func attr(_ el: AXUIElement, _ name: String) -> AnyObject? {
  var value: AnyObject?
  return AXUIElementCopyAttributeValue(el, name as CFString, &value) == .success ? value : nil
}

func element(_ value: AnyObject?) -> AXUIElement? {
  guard let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
  return (value as! AXUIElement)
}

struct WindowText {
  var lines: [String] = []
  var count = 0
  var nodes = 0
  var url = ""
  var title = ""
  var isTruncated = false
}

let roleNames = [
  "AXWebArea": "page", "AXHeading": "heading", "AXLink": "link", "AXButton": "button",
  "AXMenuButton": "menu button", "AXPopUpButton": "pop-up button", "AXCheckBox": "checkbox",
  "AXRadioButton": "radio button", "AXSwitch": "switch", "AXStaticText": "text", "AXTextField": "text field",
  "AXTextArea": "text area", "AXComboBox": "combo box", "AXImage": "image", "AXList": "list",
  "AXTable": "table", "AXOutline": "outline", "AXRow": "row", "AXCell": "cell", "AXTabGroup": "tab group",
  "AXSlider": "slider", "AXMenuItem": "menu item", "AXSheet": "sheet", "AXDialog": "dialog",
]
let wrappers: Set<String> = ["AXList", "AXTable", "AXOutline", "AXRow", "AXCell", "AXTabGroup", "AXSheet"]

/// An indented outline of the interface: role, label, value, state, address.
/// Unnamed layout containers are left out and their children move up a level.
func readText(_ root: AXUIElement, until deadline: Date, skipping: Set<String> = [], focus: AXUIElement? = nil) -> WindowText {
  var out = WindowText()
  func clean(_ value: AnyObject?) -> String {
    (value as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
  }
  func add(_ line: String, _ level: Int) {
    let line = String(repeating: "  ", count: min(level, 12)) + line
    let kept = String(line.prefix(max(0, maxChars - out.count)))
    if kept.count < line.count { out.isTruncated = true }
    if !kept.isEmpty { out.lines.append(kept) }
    out.count += kept.count + 1
  }
  func walk(_ el: AXUIElement, _ level: Int, _ depth: Int, _ parentLabel: String) {
    if out.count >= maxChars || out.nodes > 15_000 || depth > 100 || Date() > deadline {
      out.isTruncated = true
      return
    }
    out.nodes += 1
    let role = clean(attr(el, kAXRoleAttribute))
    if skipping.contains(role) { return }
    let isFocused = focus.map { CFEqual($0, el) } ?? false
    let mark = isFocused ? " (focused)" : ""
    // Never read a password field, nor anything inside one.
    if clean(attr(el, kAXSubroleAttribute)) == kAXSecureTextFieldSubrole as String {
      add("password field, contents left out\(mark)", level)
      return
    }
    if role == "AXStaticText" {
      let text = clean(attr(el, kAXValueAttribute))
      if !text.isEmpty, text != parentLabel { add(text, level) }
      return
    }

    var label = clean(attr(el, kAXTitleAttribute))
    if label.isEmpty { label = clean(attr(el, kAXDescriptionAttribute)) }
    var parts: [String] = []
    if let name = roleNames[role] {
      parts.append(name)
      if !label.isEmpty { parts.append("\"\(label)\"") }
      switch role {
      case "AXCheckBox", "AXRadioButton", "AXSwitch":
        if let value = attr(el, kAXValueAttribute) as? Int { parts.append(value == 0 ? "off" : value == 1 ? "on" : "mixed") }
      case "AXTextField", "AXTextArea", "AXComboBox", "AXPopUpButton", "AXSlider":
        let raw = attr(el, kAXValueAttribute)
        let value = raw is NSNumber ? "\(raw!)" : clean(raw)
        if !value.isEmpty { parts.append("value: \(value)") }
        let hint = clean(attr(el, kAXPlaceholderValueAttribute))
        if value.isEmpty, !hint.isEmpty { parts.append("placeholder: \(hint)") }
      case "AXLink", "AXWebArea":
        if let url = attr(el, "AXURL") as? URL {
          if role == "AXWebArea", out.url.isEmpty { out.url = url.absoluteString }
          if role == "AXLink" { parts.append("-> \(url.absoluteString.prefix(200))") }
        }
      default: break
      }
      if attr(el, kAXEnabledAttribute) as? Bool == false, role != "AXWebArea", role != "AXImage", !wrappers.contains(role) {
        parts.append("disabled")
      }
      if attr(el, kAXSelectedAttribute) as? Bool == true { parts.append("selected") }
      // A bare image or an unnamed wrapper says nothing by itself.
      if label.isEmpty, parts.count == 1, role == "AXImage" || wrappers.contains(role) { parts = [] }
    } else if !label.isEmpty, label != parentLabel, role == "AXGroup" {
      parts.append("group \"\(label)\"")
    }
    let isShown = !parts.isEmpty || isFocused
    if isShown { add((parts.isEmpty ? "element" : parts.joined(separator: " ")) + mark, level) }
    if ["AXTextField", "AXTextArea"].contains(role) { return }
    for child in attr(el, kAXChildrenAttribute) as? [AXUIElement] ?? [] {
      walk(child, isShown ? level + 1 : level, depth + 1, isShown ? label : parentLabel)
    }
  }
  walk(root, 0, 0, "")
  return out
}

/// The page inside a browser window, past its tabs and toolbar.
func webArea(in window: AXUIElement, until deadline: Date) -> AXUIElement? {
  var queue = [window]
  var next = 0
  while next < queue.count, next < 3_000, Date() < deadline {
    let el = queue[next]
    next += 1
    let role = attr(el, kAXRoleAttribute) as? String ?? ""
    if role == "AXWebArea" { return el }
    if role == "AXTabGroup" || role == "AXToolbar" { continue }
    queue += attr(el, kAXChildrenAttribute) as? [AXUIElement] ?? []
  }
  return nil
}

let chromium = ["com.google.Chrome", "com.microsoft.edgemac", "com.brave.Browser", "company.thebrowser.Browser"]
let otherBrowsers = ["com.apple.Safari", "org.mozilla.firefox"]

func windowText(pid: pid_t, bundle: String) -> WindowText {
  let app = AXUIElementCreateApplication(pid)
  AXUIElementSetMessagingTimeout(app, 0.5)
  guard let window = element(attr(app, kAXFocusedWindowAttribute)) ?? element(attr(app, kAXMainWindowAttribute))
  else { return WindowText() }
  let title = attr(window, kAXTitleAttribute) as? String ?? ""
  let focus = element(attr(app, kAXFocusedUIElementAttribute))
  func titled(_ text: WindowText) -> WindowText {
    var text = text
    text.title = title
    if let focus, attr(focus, kAXSubroleAttribute) as? String != kAXSecureTextFieldSubrole as String,
      let picked = attr(focus, kAXSelectedTextAttribute) as? String, !picked.isEmpty {
      text.lines.append("Selected text: \(picked.prefix(4_000))")
    }
    return text
  }

  let isChromium = chromium.contains { bundle.hasPrefix($0) }
  if isChromium || otherBrowsers.contains(where: { bundle.hasPrefix($0) }) {
    // Chromium builds its page's tree only once asked, and not at once.
    let key = "AXEnhancedUserInterface" as CFString
    if isChromium { AXUIElementSetAttributeValue(app, key, kCFBooleanTrue) }
    defer { if isChromium { AXUIElementSetAttributeValue(app, key, kCFBooleanFalse) } }
    let deadline = Date().addingTimeInterval(4)
    var best = WindowText()
    while Date() < deadline {
      if let page = webArea(in: window, until: deadline) {
        let text = readText(page, until: deadline, focus: focus)
        // Settled: two reads in a row found the same amount.
        if text.count > 0, text.count == best.count { return titled(text) }
        if text.count >= best.count { best = text }
      }
      Thread.sleep(forTimeInterval: 0.3)
    }
    return titled(best)
  }

  let bars: Set<String> = ["AXToolbar"]
  let first = readText(window, until: Date().addingTimeInterval(2.5), skipping: bars, focus: focus)
  // Electron builds its tree only once asked for it.
  guard first.url.isEmpty, first.count < 1_500,
    AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue) == .success
  else { return titled(first) }
  Thread.sleep(forTimeInterval: 0.8)
  let second = readText(window, until: Date().addingTimeInterval(2.5), skipping: bars, focus: focus)
  return titled(second.count > first.count ? second : first)
}

// MARK: Capture

struct Failure: Error { let message: String }

func capture(_ app: NSRunningApplication) throws -> Shot {
  guard CGPreflightScreenCaptureAccess() else { throw Failure(message: "Needs Screen Recording permission") }
  let pid = app.processIdentifier
  let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
  let found = all.first { info in
    let bounds = info[kCGWindowBounds as String] as? [String: Double] ?? [:]
    return info[kCGWindowOwnerPID as String] as? Int32 == pid
      && info[kCGWindowLayer as String] as? Int == 0
      && (bounds["Width"] ?? 0) > 60 && (bounds["Height"] ?? 0) > 60
  }
  guard let found, let number = found[kCGWindowNumber as String] as? Int else {
    throw Failure(message: "No window to capture")
  }
  let id = "\(Int(Date().timeIntervalSince1970 * 1000))-\(UUID().uuidString.prefix(8).lowercased())"
  let image = shotsDir.appendingPathComponent("\(id).png")
  func run(_ tool: String, _ arguments: [String]) throws {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: tool)
    task.arguments = arguments
    task.standardOutput = FileHandle.nullDevice
    task.standardError = FileHandle.nullDevice
    try task.run()
    task.waitUntilExit()
  }
  try run("/usr/sbin/screencapture", ["-x", "-o", "-l\(number)", image.path])
  guard FileManager.default.fileExists(atPath: image.path) else { throw Failure(message: "macOS refused the capture") }
  try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: image.path)
  let thumb = shotsDir.appendingPathComponent("\(id).thumb.png")
  try? run("/usr/bin/sips", ["-Z", "320", image.path, "--out", thumb.path])
  try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: thumb.path)

  let bundle = app.bundleIdentifier ?? ""
  let text = AXIsProcessTrusted() ? windowText(pid: pid, bundle: bundle) : WindowText()
  return Shot(
    id: id, app: app.localizedName ?? "App", bundle: bundle,
    title: text.title.isEmpty ? found[kCGWindowName as String] as? String ?? "" : text.title,
    url: text.url, image: image.path, thumb: thumb.path,
    text: text.lines.joined(separator: "\n"), isTruncated: text.isTruncated)
}

func prepareFolders() throws {
  for dir in [root, shotsDir, inboxDir] {
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: dir.path)
  }
  let old = Date().addingTimeInterval(-7 * 86_400)
  for dir in [shotsDir, inboxDir] {
    for file in try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey]) {
      let date = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
      if let date, date < old { try? FileManager.default.removeItem(at: file) }
    }
  }
}

// MARK: Menu bar app

final class Delegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
  let queue = DispatchQueue(label: "appshot.capture")
  var last = "Ready"
  var isBusy = false
  var armed: (at: Date, keys: UInt32)?
  var hotkey: Hotkey { hotkeys[min(max(UserDefaults.standard.integer(forKey: "hotkey"), 0), hotkeys.count - 1)] }

  func applicationDidFinishLaunching(_: Notification) {
    do { try prepareFolders() } catch { last = "Cannot write ~/.claude/appshots" }
    icon("camera.viewfinder")
    let menu = NSMenu()
    menu.delegate = self
    item.menu = menu
    if !CGPreflightScreenCaptureAccess() { CGRequestScreenCaptureAccess() }
    if !AXIsProcessTrusted() {
      AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
    }
    // Modifier changes only: this never sees which other keys are typed.
    NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] in self?.flags($0.modifierFlags) }
  }

  func flags(_ flags: NSEvent.ModifierFlags) {
    let key = hotkey
    let others = flags.intersection([.shift, .command, .option, .control]).subtracting(key.flag)
    let keysTyped = CGEventSource.counterForEventType(.combinedSessionState, eventType: .keyDown)
    if flags.rawValue & key.left != 0, flags.rawValue & key.right != 0, others.isEmpty {
      armed = (Date(), keysTyped)
    } else if !others.isEmpty {
      armed = nil
    } else if !flags.contains(key.flag), let was = armed {
      armed = nil
      // Both went down and up again, with no other key in between.
      if Date().timeIntervalSince(was.at) < 1, was.keys == keysTyped { take() }
    }
  }

  func icon(_ name: String) {
    item.button?.image = NSImage(systemSymbolName: name, accessibilityDescription: "App Shot")
  }

  @objc func take() {
    guard !isBusy, let app = NSWorkspace.shared.frontmostApplication else { return }
    isBusy = true
    icon("camera.fill")
    queue.async {
      let result = Result { () throws -> Shot in
        try prepareFolders()
        let shot = try capture(app)
        let file = inboxDir.appendingPathComponent("\(shot.id).json")
        try JSONEncoder().encode(shot).write(to: file, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        return shot
      }
      DispatchQueue.main.async {
        self.isBusy = false
        switch result {
        case .success(let shot):
          self.last = "Captured \(shot.app)" + (shot.text.isEmpty ? " (image only)" : "")
          NSSound(named: "Tink")?.play()
          self.icon("camera.viewfinder")
        case .failure(let error):
          self.last = (error as? Failure)?.message ?? error.localizedDescription
          NSSound.beep()
          self.icon("exclamationmark.triangle")
        }
      }
    }
  }

  func menuNeedsUpdate(_ menu: NSMenu) {
    menu.removeAllItems()
    menu.addItem(withTitle: last, action: nil, keyEquivalent: "")
    menu.addItem(.separator())
    add(menu, "Capture front window", #selector(take))
    let keys = NSMenu()
    for (index, key) in hotkeys.enumerated() {
      let row = add(keys, key.name, #selector(pick(_:)))
      row.tag = index
      row.state = key.name == hotkey.name ? .on : .off
    }
    let row = menu.addItem(withTitle: "Hotkey", action: nil, keyEquivalent: "")
    menu.setSubmenu(keys, for: row)
    menu.addItem(.separator())
    let screen = add(menu, "Screen Recording (image)", #selector(openScreen))
    screen.state = CGPreflightScreenCaptureAccess() ? .on : .off
    let access = add(menu, "Accessibility (text and hotkey)", #selector(openAccess))
    access.state = AXIsProcessTrusted() ? .on : .off
    menu.addItem(.separator())
    menu.addItem(withTitle: "Quit App Shot", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
  }

  @discardableResult
  func add(_ menu: NSMenu, _ title: String, _ action: Selector) -> NSMenuItem {
    let row = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
    row.target = self
    return row
  }

  @objc func pick(_ row: NSMenuItem) { UserDefaults.standard.set(row.tag, forKey: "hotkey") }
  @objc func openScreen() { settings("Privacy_ScreenCapture") }
  @objc func openAccess() { settings("Privacy_Accessibility") }
  func settings(_ pane: String) {
    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!)
  }
}

// The application comes first: a status item needs its window server link.
NSApplication.shared.setActivationPolicy(.accessory)
let delegate = Delegate()
NSApplication.shared.delegate = delegate
NSApplication.shared.run()
