import AppKit
import CoreGraphics
import PassCore

/// Everything that watches the Mac: typing (counted, never recorded), which
/// app is in front, and how long since the mouse or keyboard was touched.
///
/// Typing is counted with a listen-only event tap, which needs the Input
/// Monitoring permission. The Mac then hands the app every key press; one
/// made outside her writing apps is dropped without looking at what it was,
/// and one made inside them only adds to a count (TypingCounter, 0010). What
/// was typed is never kept, stored or sent anywhere. Pausing removes the tap.
/// Without the permission the clock still runs on mouse and keyboard
/// activity in her writing apps; only the letters go uncounted.
enum KeyTap {
  static var counter = TypingCounter(me: Watch.me)
  static var tap: CFMachPort?
  static var source: CFRunLoopSource?

  static var running: Bool { tap.map { CGEvent.tapIsEnabled(tap: $0) } ?? false }

  /// Starts counting if the Mac allows it. Returns whether it is counting.
  @discardableResult
  static func start() -> Bool {
    if running { return true }
    stop()
    let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
    guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .tailAppendEventTap, options: .listenOnly,
                                    eventsOfInterest: mask, callback: keyTapCallback, userInfo: nil) else { return false }
    tap = t
    source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, t, 0)
    CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    CGEvent.tapEnable(tap: t, enable: true)
    return true
  }

  /// Stops listening altogether.
  static func stop() {
    if let s = source { CFRunLoopRemoveSource(CFRunLoopGetMain(), s, .commonModes) }
    if let t = tap { CGEvent.tapEnable(tap: t, enable: false); CFMachPortInvalidate(t) }
    source = nil
    tap = nil
  }

  static func handle(_ type: CGEventType, _ event: CGEvent) {
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
      if let t = tap { CGEvent.tapEnable(tap: t, enable: true) }
      return
    }
    guard type == .keyDown else { return }
    let shortcut = event.flags.contains(.maskCommand) || event.flags.contains(.maskControl)
    let repeating = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
    // The app in front as the key arrives, not when the clock next ticks.
    // What was typed is only read inside `character`, which the counter only
    // calls for her writing apps.
    counter.key(app: Watch.front()?.id, shortcut: shortcut, repeating: repeating) {
      var len = 0
      var chars = [UniChar](repeating: 0, count: 4)
      event.keyboardGetUnicodeString(maxStringLength: 4, actualStringLength: &len, unicodeString: &chars)
      guard len > 0, let scalar = Unicode.Scalar(chars[0]) else { return nil }
      return Character(scalar)
    }
  }

  static var permitted: Bool { CGPreflightListenEventAccess() }

  /// Asks for Input Monitoring: the Mac's own prompt the first time, and the
  /// right page of System Settings after that.
  static func ask() {
    if !CGRequestListenEventAccess() {
      if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
        NSWorkspace.shared.open(url)
      }
    }
  }
}

private let keyTapCallback: CGEventTapCallBack = { _, type, event, _ in
  KeyTap.handle(type, event)
  return Unmanaged.passUnretained(event)
}

struct FrontApp: Equatable {
  var id: String
  var name: String
}

enum Watch {
  static let me = Bundle.main.bundleIdentifier ?? "com.kallums.writingbattlepass"

  static func front() -> FrontApp? {
    guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
    return FrontApp(id: app.bundleIdentifier ?? app.localizedName ?? "?", name: app.localizedName ?? app.bundleIdentifier ?? "?")
  }

  /// Seconds since anything was touched: mouse, trackpad or keyboard. Needs
  /// no permission.
  static func secondsSinceInput() -> Double {
    let types: [CGEventType] = [.mouseMoved, .leftMouseDown, .rightMouseDown, .scrollWheel, .keyDown, .leftMouseDragged, .flagsChanged]
    return types.map { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) }.min() ?? 1e9
  }

  /// Apps with a window that she might write in, for Settings.
  static func runningApps() -> [FrontApp] {
    NSWorkspace.shared.runningApplications
      .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != me }
      .compactMap { a in a.bundleIdentifier.map { FrontApp(id: $0, name: a.localizedName ?? $0) } }
  }
}
