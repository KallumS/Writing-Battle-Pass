import XCTest
@testable import PassCore

final class ProjectTests: XCTestCase {
  func novel(_ r: Rig, goal: Int = 80_000, now: Int = 0, unit: String = "words") -> Int {
    r.g.addProject(name: "  The Novel ", unit: unit, goal: goal, now: now, epoch: r.epoch)!
  }
  func p(_ r: Rig) -> Project { r.g.st.projects[0] }

  func testMilestonesPayOnce() {
    let r = Rig(), id = novel(r)
    XCTAssertEqual(p(r).name, "The Novel")
    r.g.updateProject(id, now: 19_999, epoch: r.epoch)
    XCTAssertEqual(r.g.st.coins, 0)
    r.g.updateProject(id, now: 20_000, epoch: r.epoch)
    XCTAssertEqual(r.g.st.coins, 400, "a quarter of a novel")
    XCTAssertEqual(r.g.st.inv.crates[3], 1)
    r.g.updateProject(id, now: 15_000, epoch: r.epoch)
    XCTAssertEqual(p(r).now, 15_000, "cutting is writing too")
    r.g.updateProject(id, now: 21_000, epoch: r.epoch)
    XCTAssertEqual(r.g.st.coins, 400, "not twice")
    r.g.updateProject(id, now: 61_000, epoch: r.epoch)
    XCTAssertEqual(r.g.st.coins, 1200, "two at once are both paid")
    XCTAssertEqual(p(r).marks, [25, 50, 75])
    XCTAssertEqual(r.count(.project), 3)
  }

  func testFinishingIsHersToSay() {
    let r = Rig(), id = novel(r)
    r.g.updateProject(id, now: 59_999, epoch: r.epoch)
    XCTAssertFalse(r.g.finishProject(id, epoch: r.epoch), "not yet")
    r.g.updateProject(id, now: 74_000, epoch: r.epoch)
    XCTAssertFalse(p(r).done, "nor by itself")
    let coins = r.g.st.coins
    XCTAssertTrue(r.g.finishProject(id, epoch: r.epoch), "a novel can be done short of its goal")
    XCTAssertEqual(r.g.st.coins, coins + 1480, "paid for what was written")
    XCTAssertEqual(r.g.st.inv.crates[5], 1)
    XCTAssertTrue(r.g.st.cos.titles.contains { $0.text == "Author of The Novel" })
    XCTAssertEqual(r.last(.finished)?.project?.finished, r.epoch)
    XCTAssertFalse(r.g.finishProject(id, epoch: r.epoch), "once")
    XCTAssertFalse(r.g.updateProject(id, now: 90_000, epoch: r.epoch))
    r.g.checkAchievements()
    XCTAssertEqual(r.g.st.ach["finished"], 1)
    r.g.removeProject(id)
    XCTAssertEqual(r.g.st.stats.finished, 1, "taking it off the shelf doesn't unfinish it")
  }

  func testWhatWasAlreadyWrittenIsntPaid() {
    let r = Rig(), id = novel(r, now: 70_000)
    XCTAssertEqual(p(r).marks, [25, 50, 75])
    XCTAssertFalse(p(r).canFinish, "nothing written since")
    r.g.updateProject(id, now: 80_000, epoch: r.epoch)
    XCTAssertEqual(r.g.st.coins, 0)
    r.g.finishProject(id, epoch: r.epoch)
    XCTAssertEqual(r.g.st.coins, 200, "ten thousand words' worth, not eighty")
    XCTAssertEqual(r.g.st.inv.crates[4], 1)
  }

  func testTwoOfOneNameGiveOneTitle() {
    let r = Rig()
    for _ in 0..<2 { let id = novel(r); r.g.updateProject(id, now: 80_000, epoch: r.epoch); r.g.finishProject(id, epoch: r.epoch) }
    XCTAssertEqual(r.g.st.cos.titles.filter { $0.text == "Author of The Novel" }.count, 1)
    XCTAssertEqual(r.g.st.stats.finished, 2)
  }

  func testPages() {
    let r = Rig(), id = novel(r, goal: 100, unit: "pages")
    r.g.updateProject(id, now: 25, epoch: r.epoch)
    XCTAssertEqual(r.g.st.coins, 125, "a page is about 250 words")
  }

  func testTinyProjectsPayLittle() {
    let r = Rig(), id = novel(r, goal: 10)
    r.g.updateProject(id, now: 10, epoch: r.epoch)
    r.g.finishProject(id, epoch: r.epoch)
    XCTAssertEqual(r.g.st.coins, 25)
    XCTAssertEqual(r.g.st.inv.crates.reduce(0, +), 0)
  }

  func testNonsenseIsRefused() {
    let r = Rig()
    XCTAssertNil(r.g.addProject(name: "  ", unit: "words", goal: 100, now: 0, epoch: 0))
    XCTAssertNil(r.g.addProject(name: "A", unit: "words", goal: 0, now: 0, epoch: 0))
    XCTAssertNil(r.g.addProject(name: "A", unit: "words", goal: 100, now: 100, epoch: 0), "already there")
    XCTAssertNil(r.g.addProject(name: "A", unit: "words", goal: Int.max, now: 0, epoch: 0))
    let id = novel(r)
    XCTAssertFalse(r.g.updateProject(id, now: -1, epoch: 0))
    XCTAssertFalse(r.g.updateProject(id, now: Int.max, epoch: 0))
    XCTAssertFalse(r.g.editProject(id, name: "", goal: 100))
    XCTAssertFalse(r.g.editProject(id, name: "A", goal: 0))
    for _ in 0..<20 { r.g.addProject(name: "B", unit: "words", goal: 9, now: 0, epoch: 0) }
    XCTAssertEqual(r.g.st.projects.count, Rules.projectsAtOnce)
  }

  func testEditing() {
    let r = Rig(), id = novel(r)
    r.g.updateProject(id, now: 20_000, epoch: r.epoch)
    XCTAssertTrue(r.g.editProject(id, name: "Better Name", goal: 100_000))
    XCTAssertEqual(p(r).name, "Better Name")
    XCTAssertEqual(p(r).marks, [25], "a milestone reached stays reached")
    r.g.updateProject(id, now: 25_000, epoch: r.epoch)
    XCTAssertEqual(r.count(.project), 1)
  }

  func testProjectsAreSaved() throws {
    let r = Rig(), id = novel(r)
    r.g.updateProject(id, now: 30_000, epoch: r.epoch)
    XCTAssertEqual(Save.decode(try Save.encode(r.g.st))!.projects, r.g.st.projects)
  }
}
