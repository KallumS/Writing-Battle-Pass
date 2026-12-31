import Foundation

/// Counts typing: letters, words and keys pressed, and nothing else (0002,
/// 0010). Pure, so the tests can hold it to its promise: `character` is only
/// called - what was typed is only ever looked at - for a key pressed in one
/// of her writing apps, with counting not paused. Every other key is ignored
/// without being looked at or counted.
public struct TypingCounter {
  /// The app itself: its own window never counts.
  public var me = ""
  public var apps: Set<String> = []
  public var everywhere = false
  public var paused = false

  public private(set) var letters = 0
  public private(set) var words = 0
  public private(set) var keys = 0
  /// Letters by app, for the note under each writing app in Settings.
  public private(set) var byApp: [String: Int] = [:]
  private var inWord = false
  private var wordApp = ""

  public init(me: String = "") { self.me = me }

  public func counts(_ app: String?) -> Bool {
    guard !paused, let app = app, app != me else { return false }
    return everywhere || apps.contains(app)
  }

  /// One key pressed, with the app that was in front as it was.
  public mutating func key(app: String?, shortcut: Bool, repeating: Bool, character: () -> Character?) {
    guard let app = app, counts(app) else { inWord = false; return }
    keys += 1
    // A word begun in one app isn't finished in another.
    if app != wordApp { inWord = false; wordApp = app }
    // Shortcuts don't write anything, nor does holding a key down.
    if shortcut || repeating { return }
    guard let ch = character() else { return }
    if ch.isLetter || ch.isNumber {
      letters += 1
      if apps.contains(app) { byApp[app, default: 0] += 1 }
      inWord = true
    } else if ch == "'" || ch == "\u{2019}" || ch == "-" {
      // don't, well-known: still the same word
    } else if inWord && (ch.isWhitespace || ch.isPunctuation || ch.isNewline) {
      words += 1
      inWord = false
    }
  }

  /// What's been counted since the last call.
  public mutating func take() -> (letters: Int, words: Int, keys: Int, byApp: [String: Int]) {
    defer { letters = 0; words = 0; keys = 0; byApp = [:] }
    return (letters, words, keys, byApp)
  }
}
