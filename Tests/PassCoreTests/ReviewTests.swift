import XCTest
@testable import PassCore

// What an outside review found on 31 December 2026, and what was found while
// checking it (docs/sessions/2026-12-31.md). Each of these failed before.

final class ClockChangeTests: XCTestCase {
  func testTheDayTurnsAtFourEvenWhenTheClocksChange() {
    for (y, m, d) in [(2026, 10, 25), (2027, 3, 28), (2027, 1, 15)] {
      let four = at(y, m, d, 4)
      let today = String(format: "%04d-%02d-%02d", y, m, d)
      XCTAssertNotEqual(Dates.dayKey(four - 60), today, "a minute to four on \(today) is still the day before")
      XCTAssertEqual(Dates.dayKey(four), today, "four o'clock on \(today) is the new day")
      XCTAssertEqual(Dates.secsToNextDay(four - 60), 60, "and the countdown agrees")
    }
  }

  func testDaysLeftInTheWeek() {
    XCTAssertEqual(Dates.daysLeftInWeek(at(2026, 10, 5, 9)), 7, "Monday")
    XCTAssertEqual(Dates.daysLeftInWeek(START), 4, "Thursday")
    XCTAssertEqual(Dates.daysLeftInWeek(at(2026, 10, 11, 9)), 1, "Sunday")
    XCTAssertEqual(Dates.daysLeftInWeek(at(2026, 10, 12, 2)), 1, "2am on Monday is still Sunday")
  }
}

final class FairQuestTests: XCTestCase {
  func finish(_ g: Engine, _ scope: String) {
    let kp = Engine.setPath(scope)
    for i in g.st[keyPath: kp].quests.indices {
      g.st[keyPath: kp].quests[i].done = true
      g.st[keyPath: kp].quests[i].crate = 0
      g.st[keyPath: kp].quests[i].xp = 0
    }
  }

  func testTheClockClaimsTheBonusBoxToo() {
    for (scope, box) in [("daily", 3), ("weekly", 5)] {
      let r = Rig()
      r.g.refresh(r.epoch)
      finish(r.g, scope)
      r.g.st.inv.crates = [0, 0, 0, 0, 0, 0, 0]
      r.g.refresh(r.epoch + 8 * 86400)
      XCTAssertEqual(r.g.st.inv.crates[box - 1], 1, "all \(scope) quests done but unclaimed still give the box")
    }
  }

  func testTheBonusBoxComesOnce() {
    let r = Rig()
    r.g.refresh(r.epoch)
    finish(r.g, "daily")
    r.g.st.inv.crates = [0, 0, 0, 0, 0, 0, 0]
    for i in 0..<3 { r.g.claimQuest("daily", i) }
    r.g.refresh(r.epoch + 86400)
    XCTAssertEqual(r.g.st.inv.crates[2], 1, "claimed by hand, then the day turns: one box")
  }

  func testWeekliesMadeLateCanStillBeDone() {
    for (day, left) in [(5, 7), (8, 4), (10, 2), (11, 1)] {
      let r = Rig(at(2026, 10, day, 20))
      r.g.refresh(r.epoch)
      let room = r.g.weekRoom(r.epoch)
      XCTAssertEqual(room.daysLeft, left)
      for seed in 1...300 {
        let w = Engine.makeQuests(Dice(seed), "weekly", room: room)
        XCTAssertEqual(w.count, 4, "still four quests")
        for q in w {
          let most = ["dailies": 3 * left, "days": left, "checkins": left][q.kind] ?? Int.max
          XCTAssertLessThanOrEqual(Int(q.target), most, "\(left) days left: \(q.text)")
          if q.unit == 60 { XCTAssertLessThan(Int(q.target), Dates.secsToNextWeek(r.epoch), q.text) }
        }
      }
    }
  }

  func testAFullWeekIsAsItWas() {
    let r = Rig(at(2026, 10, 5, 9))
    r.g.refresh(r.epoch)
    let room = r.g.weekRoom(r.epoch)
    for seed in 1...50 {
      XCTAssertEqual(Engine.makeQuests(Dice(seed), "weekly", room: room), Engine.makeQuests(Dice(seed), "weekly"))
    }
  }

  func testTheLastHourOfTheWeek() {
    let r = Rig(at(2026, 10, 12, 3))
    r.g.refresh(r.epoch)
    for q in r.g.st.weekly.quests where q.unit == 60 { XCTAssertLessThanOrEqual(q.target, 1800, q.text) }
  }

  func testNoTypingNoTypingQuests() {
    for seed in 1...300 {
      for scope in ["daily", "weekly"] {
        let q = Engine.makeQuests(Dice(seed), scope, typing: false)
        XCTAssertEqual(q.count, scope == "daily" ? 3 : 4)
        XCTAssertFalse(q.contains { ["words", "sprint"].contains($0.kind) }, "can't be done without Input Monitoring")
      }
    }
  }

  func testTypingQuestsAreSwappedWhenPermissionGoes() {
    let r = Rig()
    r.g.refresh(r.epoch)
    var words = Engine.makeQuest(Dice(1), Rules.questTemplate("words")!, "daily")
    words.progress = words.target / 2
    var done = Engine.makeQuest(Dice(1), Rules.questTemplate("sprint")!, "daily")
    done.done = true
    r.g.st.daily.quests = [Engine.makeQuest(Dice(1), Rules.questTemplate("minutes")!, "daily"), words, done]
    r.g.canCountTyping = false
    r.g.refresh(r.epoch)
    let q = r.g.st.daily.quests
    XCTAssertNotEqual(q[1].kind, "words")
    XCTAssertNotEqual(q[1].kind, "minutes", "not one she has already")
    XCTAssertEqual(q[1].progress, (q[1].target / 2).rounded(.down), "half done stays half done")
    XCTAssertEqual(q[2].kind, "sprint", "a finished one is left to claim")
    XCTAssertEqual(r.g.st.inv.tokens["reroll"], 1, "and it costs nothing")
  }
}

final class SittingTests: XCTestCase {
  func testShortSessionsDontAddUp() {
    let r = Rig()
    for _ in 0..<6 { r.run(600); r.run(20 * 60, every: nil) }
    XCTAssertLessThan(r.g.st.stats.longest, 800, "six ten-minute sittings aren't an hour in one")
    XCTAssertGreaterThan(r.g.st.stats.active, 3500, "but all of it counts as writing")
  }

  func testAShortBreakKeepsTheSitting() {
    let r = Rig()
    r.run(600); r.run(10 * 60, every: nil); r.run(600)
    XCTAssertGreaterThan(r.g.ss.active, 1190, "ten minutes for a cup of tea is the same sitting")
  }

  func testALongIdleSettingNeverEndsASittingEarly() {
    let r = Rig()
    r.g.st.settings.idle = 1800
    r.run(600); r.run(20 * 60, every: nil); r.run(60)
    XCTAssertGreaterThan(r.g.ss.active, 1800)
  }

  func testAMacAsleepEndsTheSittingAndTheSprint() {
    let r = Rig()
    r.run(600)
    r.g.event("words", 300)
    r.epoch += 36000                          // the Mac's own clock stands still
    r.run(5, every: 1)
    r.g.event("words", 300)
    XCTAssertLessThan(r.g.ss.active, 10, "a new sitting in the morning")
    XCTAssertEqual(r.g.st.stats.sprintBest, 300, "ten hours isn't fifteen minutes")
    XCTAssertEqual(r.g.ss.words, 300)
  }

  func testWakingIsntWriting() {
    let r = Rig()
    r.run(600)
    let a = r.g.st.stats.active
    r.epoch += 36000
    r.run(60, every: nil)
    XCTAssertEqual(r.g.st.stats.active, a, "opening the lid doesn't start the clock")
  }

  func testPausingStopsTheClockAtOnce() {
    let r = Rig()
    r.run(60, every: 1)
    let a = r.g.st.stats.active
    for _ in 0..<60 { r.tp += 1; r.epoch += 1; r.g.tick(r.tp, r.epoch, Signals(input: true, paused: true)) }
    XCTAssertEqual(r.g.st.stats.active, a)
    XCTAssertTrue(r.g.ss.idle)
  }

  func testSecondWindStillBlowsAfterALongBreak() {
    let r = Rig()
    var hat = Gear.make(Dice(1), Rarity.legendary, ilvl: 1, slot: "hat")
    hat.power = "second_wind"
    r.g.st.gear.equipped["hat"] = hat
    r.run(60, every: 1); r.run(3600, every: nil)
    let before = r.g.ss.notices.filter { $0.text == "Second Wind" }.count
    r.run(5, every: 1)
    XCTAssertEqual(r.g.ss.notices.filter { $0.text == "Second Wind" }.count, before + 1)
  }
}

final class TypingTests: XCTestCase {
  func type(_ c: inout TypingCounter, _ app: String?, _ text: String) {
    for ch in text { c.key(app: app, shortcut: false, repeating: false) { ch } }
  }
  func counter() -> TypingCounter { var c = TypingCounter(me: "me"); c.apps = ["word"]; return c }

  func testLettersAndWords() {
    var c = counter()
    type(&c, "word", "Don't stop: a well-known cat, 42. ")
    let got = c.take()
    XCTAssertEqual(got.words, 6)
    XCTAssertEqual(got.letters, 24)
    XCTAssertEqual(got.byApp, ["word": 24])
    XCTAssertEqual(c.take().letters, 0, "taken once")
  }

  func testOtherAppsAreNeverLookedAt() {
    var c = counter()
    var looked = 0
    func press(_ app: String?) { c.key(app: app, shortcut: false, repeating: false) { looked += 1; return "x" } }
    press("messages"); press("me"); press(nil)
    c.paused = true
    press("word")
    XCTAssertEqual(looked, 0, "what was typed is not even read")
    XCTAssertEqual(c.take().keys, 0, "nor counted")
    c.paused = false; press("word")
    XCTAssertEqual(looked, 1)
  }

  func testEveryAppCountsButIsntListed() {
    var c = counter()
    c.everywhere = true
    type(&c, "messages", "hello ")
    let got = c.take()
    XCTAssertEqual(got.words, 1)
    XCTAssertEqual(got.byApp, [:], "no note of which apps she uses")
  }

  func testAWordStaysInItsApp() {
    var c = counter()
    c.apps = ["word", "notes"]
    type(&c, "messages", "hello"); type(&c, "word", " ")
    XCTAssertEqual(c.take().words, 0, "a word from elsewhere")
    type(&c, "notes", "hello"); type(&c, "word", " ")
    XCTAssertEqual(c.take().words, 0)
  }

  func testShortcutsAndHeldKeys() {
    var c = counter()
    c.key(app: "word", shortcut: true, repeating: false) { "s" }
    c.key(app: "word", shortcut: false, repeating: true) { "a" }
    let got = c.take()
    XCTAssertEqual(got.letters, 0)
    XCTAssertEqual(got.keys, 2, "still a sign of life")
  }

  func testOtherAppsAreForgottenFromOldSaves() throws {
    var st = GameState(epoch: START)
    st.settings.apps = ["word"]
    st.settings.seen = ["word": SeenApp(name: "Word", letters: 5), "messages": SeenApp(name: "Messages", letters: 900)]
    let back = Save.decode(try Save.encode(st))!
    XCTAssertEqual(Array(back.settings.seen.keys), ["word"])
  }
}

final class SaveSafetyTests: XCTestCase {
  func save(_ levels: Int...) throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("wbp-\(UUID().uuidString)/progress.json")
    for l in levels { try Save.write(level(l), to: url) }
    return url
  }
  func level(_ l: Int) -> GameState { var st = GameState(epoch: START); st.level = l; return st }
  func at(_ url: URL) -> Int? { (try? Data(contentsOf: url)).flatMap { Save.decode($0)?.level } }

  func testAMissingSaveIsReadFromItsBackup() throws {
    let url = try save(40, 41)
    // What an older version left behind if it died between its two moves.
    try FileManager.default.moveItem(at: url, to: url.deletingLastPathComponent().appendingPathComponent("moved"))
    let got = Save.read(from: url, epoch: START)
    XCTAssertEqual(got.state.level, 40, "not a fresh start")
    XCTAssertEqual(got.outcome, .restored, "and she is told")
  }

  func testADamagedSaveNeverReplacesTheBackup() throws {
    let url = try save(40, 41)
    try Data("{ broken".utf8).write(to: url)
    try Save.write(Save.read(from: url, epoch: START).state, to: url)
    XCTAssertEqual(at(url), 40)
    XCTAssertEqual(at(Save.backup(url)), 40, "the good backup is still there")
  }

  func testAFailedSaveSaysSoAndHarmsNothing() throws {
    let url = try save(40, 41)
    try FileManager.default.createDirectory(at: url.appendingPathExtension("tmp"), withIntermediateDirectories: true)
    XCTAssertThrowsError(try Save.write(level(42), to: url))
    XCTAssertEqual(at(url), 41)
    XCTAssertEqual(at(Save.backup(url)), 40)
  }

  func testBothDamagedAreBothKept() throws {
    let url = try save(40, 41)
    try Data("{ broken".utf8).write(to: url)
    try Data("{ also".utf8).write(to: Save.backup(url))
    let got = Save.read(from: url, epoch: START)
    XCTAssertEqual(got.outcome, .lost)
    let files = try FileManager.default.contentsOfDirectory(atPath: url.deletingLastPathComponent().path)
    XCTAssertEqual(files.filter { $0.contains("damaged") }.count, 2, "both copied aside")
  }

  func testAFirstLaunchIsFine() {
    let none = FileManager.default.temporaryDirectory.appendingPathComponent("wbp-\(UUID().uuidString)/progress.json")
    XCTAssertEqual(Save.read(from: none, epoch: START).outcome, .fine)
  }

  func testTheBackupIsTheSaveBefore() throws {
    let url = try save(40, 41, 42)
    XCTAssertEqual(at(url), 42)
    XCTAssertEqual(at(Save.backup(url)), 41)
  }
}
