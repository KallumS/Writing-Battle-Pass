import XCTest
@testable import PassCore

final class SprintTests: XCTestCase {
  /// Runs `secs`, `words` of them typed each minute.
  func write(_ r: Rig, _ secs: Int, words: Double = 0, every: Int? = 20) {
    for i in 1...secs {
      r.run(1, every: every == nil ? nil : (i % every! == 0 ? 1 : nil))
      if words > 0 && i % 60 == 0 { r.g.event("words", words) }
      r.g.checkSprint(r.tp, r.epoch)
    }
  }
  func rig() -> Rig { let r = Rig(); r.run(1, every: 1); return r }
  func go(_ r: Rig, _ minutes: Int, _ target: Int = 0) { r.g.startSprint(minutes: minutes, target: target, tp: r.tp, epoch: r.epoch) }

  func testASprint() {
    let r = rig()
    go(r, 5, 100)
    XCTAssertFalse(r.g.startSprint(minutes: 15, target: 0, tp: r.tp, epoch: r.epoch), "one at a time")
    write(r, 299, words: 30)
    XCTAssertEqual(r.g.sprintLeft(r.tp, r.epoch), 1)
    XCTAssertEqual(r.count(.sprint), 0)
    let coins = r.g.st.coins
    write(r, 1)
    r.g.event("words", 500)
    let s = r.last(.sprint)!.sprint!
    XCTAssertEqual(s.words, 120, "words after the bell don't count")
    XCTAssertTrue(s.counted); XCTAssertTrue(s.hit); XCTAssertTrue(s.best)
    XCTAssertEqual(s.coins, 8, "five minutes and half as much again for the target")
    XCTAssertEqual(r.g.st.coins, coins + 8)
    XCTAssertNil(r.g.ss.run)
    XCTAssertEqual(r.g.st.sprints.done, 1)
    XCTAssertEqual(r.g.st.sprints.recent, [s])
  }

  func testTheLastWordsAreIn() {
    let r = rig()
    go(r, 1)
    r.run(60, every: 1)
    r.g.event("words", 9)                 // typed in the last half second
    r.g.checkSprint(r.tp, r.epoch)
    XCTAssertEqual(r.last(.sprint)!.sprint!.words, 9)
  }

  func testBestsAreByLength() {
    let r = rig()
    go(r, 5); write(r, 300, words: 40)
    go(r, 5); write(r, 300, words: 30)
    XCTAssertFalse(r.last(.sprint)!.sprint!.best)
    XCTAssertEqual(r.last(.sprint)!.sprint!.before, 200)
    go(r, 15); write(r, 900, words: 20)
    XCTAssertTrue(r.last(.sprint)!.sprint!.best, "the first of its length")
    XCTAssertEqual(r.g.st.sprints.best, ["5": 200, "15": 300])
  }

  func testWalkingAwayDoesntCount() {
    let r = rig()
    go(r, 15); write(r, 60, words: 50); write(r, 14 * 60, every: nil)
    let s = r.last(.sprint)!.sprint!
    XCTAssertFalse(s.counted)
    XCTAssertEqual(s.coins + s.xp, 0)
    XCTAssertEqual(r.g.st.sprints.best, [:])
    XCTAssertEqual(r.g.st.sprints.done, 0)
  }

  func testShortSprintsCantBeFarmed() {
    let many = rig(), one = rig()
    many.g.st.level = 90; one.g.st.level = 90
    var a = 0, b = 0
    for _ in 0..<20 { go(many, 5); write(many, 300); a += many.last(.sprint)!.sprint!.coins }
    go(one, 60); write(one, 3600); b += one.last(.sprint)!.sprint!.coins
    XCTAssertEqual(a, 60, "an hour's worth a day, however it's cut up")
    XCTAssertEqual(b, 60)
    XCTAssertEqual(many.g.sprintPayLeft(many.epoch), 0)
    XCTAssertEqual(many.g.st.sprints.done, 20, "the rest still count")
    many.epoch += 86400
    XCTAssertEqual(many.g.sprintPayLeft(many.epoch), 60, "a new day")
  }

  func testATinyTargetIsRaised() {
    let r = rig()
    go(r, 25, 1)
    XCTAssertEqual(r.g.ss.run?.target, 150)
    XCTAssertEqual(Rules.sprintLeastTarget(5), 50)
    XCTAssertEqual(Rules.sprintLeastTarget(45), 250)
  }

  func testWithoutTypingThereIsNoTarget() {
    let r = rig()
    r.g.st.sprints.target = 300
    r.g.canCountTyping = false
    go(r, 5, 300)
    XCTAssertEqual(r.g.ss.run?.target, 0)
    XCTAssertEqual(r.g.st.sprints.target, 300, "her choice is kept for later")
    write(r, 300)
    XCTAssertTrue(r.last(.sprint)!.sprint!.counted, "time still counts")
  }

  func testASleepingMacDoesntStopTheClock() {
    let r = rig()
    go(r, 25); write(r, 60, words: 40)
    r.epoch += 36000
    r.g.tick(r.tp + 1, r.epoch, Signals(input: false))
    r.g.checkSprint(r.tp + 1, r.epoch)
    XCTAssertFalse(r.last(.sprint)!.sprint!.counted)
    XCTAssertNil(r.g.ss.run)
  }

  func testStoppingLeavesNothingBehind() {
    let r = rig()
    go(r, 5); write(r, 60, words: 40)
    r.g.stopSprint()
    write(r, 600)
    XCTAssertEqual(r.count(.sprint), 0)
    XCTAssertEqual(r.g.st.sprints.recent, [])
    XCTAssertEqual(r.g.st.stats.words, 40, "the words still count as writing")
  }

  func testAQuickSprintLeavesHerChoiceAlone() {
    let r = rig()
    go(r, 25, 500); r.g.stopSprint()
    r.g.startSprint(minutes: 5, target: 0, remember: false, tp: r.tp, epoch: r.epoch)
    XCTAssertEqual(r.g.ss.run?.minutes, 5)
    XCTAssertEqual(r.g.st.sprints.minutes, 25)
    XCTAssertEqual(r.g.st.sprints.target, 500)
  }

  func testSprintsAreSaved() throws {
    let r = rig()
    for _ in 0..<25 { go(r, 1); write(r, 60, words: 9) }
    XCTAssertEqual(r.g.st.sprints.recent.count, 20, "the last twenty")
    let back = Save.decode(try Save.encode(r.g.st))!
    XCTAssertEqual(back.sprints, r.g.st.sprints)
  }
}
