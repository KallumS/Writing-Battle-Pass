import Foundation

/// Saving: one JSON file, written to a temporary file first and swapped in
/// in one step, the one before kept as a backup (0013). A damaged file is
/// copied aside and the backup read instead. Anything missing from an old save is filled in from
/// a fresh state, and nonsense is put right.
public enum Save {
  public static func encode(_ st: GameState) throws -> Data {
    let e = JSONEncoder()
    e.outputFormatting = [.sortedKeys, .prettyPrinted]
    e.nonConformingFloatEncodingStrategy = .convertToString(positiveInfinity: "0", negativeInfinity: "0", nan: "0")
    return try e.encode(st)
  }

  static func isBool(_ x: Any) -> Bool {
    guard let n = x as? NSNumber else { return false }
    return CFGetTypeID(n) == CFBooleanGetTypeID()
  }

  /// Puts every field back inside what exists: missing ones from a fresh
  /// state, the wrong type replaced. Lists are kept as they are.
  static func fill(_ saved: Any?, _ def: Any) -> Any {
    if let d = def as? [String: Any] {
      guard var s = saved as? [String: Any] else { return def }
      for (k, v) in d { s[k] = fill(s[k], v) }
      return s
    }
    guard let saved = saved else { return def }
    if def is [Any] { return saved is [Any] ? saved : def }
    if def is String { return saved is String ? saved : def }
    if isBool(def) { return isBool(saved) ? saved : def }
    if def is NSNumber { return (saved is NSNumber && !isBool(saved)) ? saved : def }
    return saved
  }

  /// Reads a save, or nil if it can't be read at all.
  public static func decode(_ data: Data, epoch: Int = 0) -> GameState? {
    guard let saved = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let defData = try? encode(GameState(epoch: epoch)),
          let def = try? JSONSerialization.jsonObject(with: defData) as? [String: Any] else { return nil }
    let merged = fill(saved, def)
    guard let mData = try? JSONSerialization.data(withJSONObject: merged),
          var st = try? JSONDecoder().decode(GameState.self, from: mData) else { return nil }
    clamp(&st)
    return st
  }

  public static func clamp(_ st: inout GameState) {
    while st.inv.crates.count < 7 { st.inv.crates.append(0) }
    if st.inv.crates.count > 7 { st.inv.crates = Array(st.inv.crates.prefix(7)) }
    st.inv.crates = st.inv.crates.map { max(0, $0) }
    st.level = max(1, st.level)
    st.coins = max(0, st.coins)
    st.xp = st.xp.isFinite ? max(0, st.xp) : 0
    st.settings.idle = min(1800, max(60, st.settings.idle.isFinite ? st.settings.idle : Rules.idleSeconds))
    if !st.cos.titles.indices.contains(st.profile.title) { st.profile.title = -1 }
    if !st.cos.banners.indices.contains(st.profile.banner) { st.profile.banner = -1 }
    st.sprints.minutes = min(Rules.sprintLongest, max(1, st.sprints.minutes))
    st.sprints.target = max(0, st.sprints.target)
    if st.nextId < 1 { st.nextId = 1 }
    // Older versions noted every app she typed in; only writing apps are kept (0010).
    let apps = st.settings.apps
    st.settings.seen = st.settings.seen.filter { apps.contains($0.key) }
  }

  /// Where the save lives: ~/Library/Application Support/Writing Battle Pass.
  public static func folder() -> URL {
    let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
      ?? URL(fileURLWithPath: NSHomeDirectory())
    return base.appendingPathComponent("Writing Battle Pass", isDirectory: true)
  }

  static func backup(_ url: URL) -> URL { url.appendingPathExtension("bak") }

  /// Writes `data` beside `url`, reads it back, and hands back the swap that
  /// puts it in place in one step: whoever looks sees the old file or the new
  /// one, never neither and never half.
  static func stage(_ data: Data, for url: URL) throws -> () throws -> Void {
    let tmp = url.appendingPathExtension("tmp")
    try data.write(to: tmp)
    let h = try FileHandle(forUpdating: tmp)
    defer { try? h.close() }
    try h.synchronize()
    guard try Data(contentsOf: tmp) == data else { throw CocoaError(.fileWriteUnknown) }
    return {
      guard rename(tmp.path, url.path) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
    }
  }

  /// Saves (0013). The save being replaced becomes the backup - but only if
  /// it can be read, so a damaged one never takes the good backup's place.
  /// The new save is whole on disk before the backup is touched; if anything
  /// fails it throws, and what was there is still there.
  public static func write(_ st: GameState, to url: URL) throws {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let data = try encode(st)
    let swapIn = try stage(data, for: url)
    if let old = try? Data(contentsOf: url), old != data, decode(old) != nil {
      try stage(old, for: backup(url))()
    }
    try swapIn()
  }

  /// How reading the save went.
  public enum Outcome { case fine, restored, lost }

  /// Reads the save. If it is damaged, or missing with a backup beside it (a
  /// crash in the middle of an older version's save), the backup is read
  /// instead. Damaged files are copied aside before anything replaces them.
  public static func read(from url: URL, epoch: Int) -> (state: GameState, outcome: Outcome) {
    let fm = FileManager.default
    let bak = backup(url)
    let have = fm.fileExists(atPath: url.path), haveBak = fm.fileExists(atPath: bak.path)
    if !have && !haveBak { return (GameState(epoch: epoch), .fine) }
    if let data = try? Data(contentsOf: url), let st = decode(data, epoch: epoch) { return (st, .fine) }
    let aside = url.deletingPathExtension()
    if have { try? fm.copyItem(at: url, to: aside.appendingPathExtension("damaged-\(epoch).json")) }
    if let data = try? Data(contentsOf: bak), let st = decode(data, epoch: epoch) { return (st, .restored) }
    if haveBak { try? fm.copyItem(at: bak, to: aside.appendingPathExtension("damaged-backup-\(epoch).json")) }
    return (GameState(epoch: epoch), .lost)
  }
}
