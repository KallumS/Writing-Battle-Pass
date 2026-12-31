import XCTest
@testable import PassCore

final class CollectionTests: XCTestCase {
  func find(_ g: Engine, _ list: [Relic]) { for r in list { g.grant(Gear.makeRelic(Dice(1), r, Rarity.legendary, ilvl: 5)) } }
  func set(_ id: String) -> RelicSet { Gear.relicSets.first { $0.id == id }! }

  func testTheSets() {
    XCTAssertEqual(set("poe").relics.count, 6)
    XCTAssertEqual(set("king").relics.count, 7)
    XCTAssertEqual(set("all").relics.count, Gear.relics.count)
    XCTAssertEqual(6 + 7 + Gear.otherRelics.count, Gear.relics.count, "every relic is shown once")
  }

  func testARelicIsRememberedOnceSold() {
    let r = Rig()
    let relic = Gear.relics[0]
    find(r.g, [relic, relic])
    XCTAssertEqual(r.g.st.relics[relic.name], RelicFound(first: START, count: 2))
    XCTAssertEqual(r.g.ss.notices.filter { $0.text.contains("new relic") }.count, 1, "announced the first time only")
    for uid in r.g.st.gear.stash.compactMap(\.uid) { r.g.salvage(uid) }
    XCTAssertEqual(r.g.st.gear.stash.count, 0)
    XCTAssertEqual(r.g.relicsFound(Gear.relics), 1, "selling it doesn't lose it")
  }

  func testAnOrdinaryPieceIsntARelic() {
    let r = Rig()
    r.g.grant(Gear.make(Dice(3), Rarity.epic, ilvl: 5))
    XCTAssertEqual(r.g.st.relics.count, 0)
  }

  func testCompletingASetPaysOnce() {
    let r = Rig()
    let poe = set("poe")
    find(r.g, Array(poe.relics.dropLast()))
    XCTAssertEqual(r.g.st.relicSets, [])
    let coins = r.g.st.coins, boxes = r.g.st.inv.crates[5]
    find(r.g, [poe.relics.last!])
    XCTAssertEqual(r.g.st.relicSets, ["poe"])
    XCTAssertEqual(r.g.st.coins, coins + poe.coins)
    XCTAssertEqual(r.g.st.inv.crates[5], boxes + 1)
    XCTAssertTrue(r.g.st.cos.titles.contains { $0.text == poe.title })
    XCTAssertEqual(r.count(.ach), 1, "and it is celebrated")
    find(r.g, poe.relics)
    XCTAssertEqual(r.g.st.coins, coins + poe.coins, "once")
    find(r.g, Gear.relics)
    XCTAssertEqual(r.g.st.relicSets.sorted(), ["all", "king", "poe"])
    XCTAssertEqual(r.g.st.inv.crates[6], 1, "everything found: a Mythic box")
  }

  func testBoxesFavourWhatsMissing() {
    let r = Rig()
    find(r.g, Array(Gear.relics.dropLast()))
    let last = Gear.relics.last!
    let again = Gear.makeRelic(Dice(2), Gear.relics[0], Rarity.mythic, ilvl: 9)
    let got = r.g.freshRelic(again)
    XCTAssertEqual(got.name, last.name, "a repeat becomes the one she hasn't found")
    XCTAssertEqual(got.slot, last.slot)
    XCTAssertEqual(got.rarity, Rarity.mythic)
    XCTAssertEqual(r.g.freshRelic(got), got, "a new one is left alone")
    find(r.g, [last])
    XCTAssertEqual(r.g.freshRelic(again), again, "nothing missing: repeats are fine")
    let plain = Gear.make(Dice(3), Rarity.epic, ilvl: 5)
    XCTAssertEqual(r.g.freshRelic(plain), plain)
  }

  func testOpeningBoxesFillsTheCollection() {
    let r = Rig()
    r.g.st.inv.crates[6] = 400
    while r.g.st.relics.count < Gear.relics.count, r.g.openCrate(7) != nil {}
    XCTAssertEqual(r.g.st.relics.count, Gear.relics.count)
    XCTAssertTrue(r.g.st.relics.values.allSatisfy { $0.count == 1 }, "without a repeat along the way")
  }

  func testAnOlderSaveKeepsTheRelicsItHas() throws {
    var st = GameState(epoch: START)
    st.gear.stash = [Gear.makeRelic(Dice(1), Gear.relics[0], Rarity.mythic, ilvl: 3)]
    st.gear.equipped["hat"] = Gear.makeRelic(Dice(1), Gear.relics[5], Rarity.mythic, ilvl: 3)
    var json = try JSONSerialization.jsonObject(with: Save.encode(st)) as! [String: Any]
    json["relics"] = nil; json["relicSets"] = nil
    let old = Save.decode(try JSONSerialization.data(withJSONObject: json))!
    let g = Engine(state: old, tp: 0, epoch: START)
    XCTAssertEqual(g.relicsFound(Gear.relics), 2)
    XCTAssertEqual(g.st.relics[Gear.relics[0].name]?.first, 0, "found before dates were kept")
    let again = Engine(state: Save.decode(try Save.encode(g.st))!, tp: 0, epoch: START)
    XCTAssertEqual(again.st.relics, g.st.relics, "and only once")
  }
}
