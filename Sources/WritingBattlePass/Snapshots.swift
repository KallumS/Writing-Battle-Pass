import SwiftUI
import AppKit
import PassCore

/// Draws every page and every celebration of a made-up, well-played save to
/// PNGs. CI runs it (`--snapshots`) so the look can be checked without a Mac
/// in front of anyone.
@MainActor
enum Snapshots {
  static func demoEngine() -> Engine {
    let epoch = Int(Date().timeIntervalSince1970)
    let e = Engine(state: GameState(epoch: epoch), tp: 0, epoch: epoch)
    e.st.profile.name = "Rosalind"
    e.st.settings.welcome = true
    e.refresh(epoch)
    let d = Dice(2026)
    e.st.level = 14
    e.st.xp = 420
    e.st.coins = 3240
    e.st.pass.tier = 23
    e.st.pass.secs = 512
    e.st.boost = 600
    for _ in 0..<14 { e.grant(Ideas.make(d, Ideas.randomKind(d), Rarity.roll(d, 2, 7, luck: 200))) }
    for s in Gear.slots.prefix(6) {
      e.grant(Gear.make(d, Rarity.roll(d, 3, 7, luck: 150), ilvl: 12, slot: s.id))
      if let uid = e.st.gear.stash.first?.uid { e.equip(uid) }
    }
    for _ in 0..<9 { e.grant(Gear.make(d, Rarity.roll(d, 1, 7, luck: 50), ilvl: 12)) }
    // Some relics, found over the last few weeks, so the collection has
    // gaps and a finished set.
    let poe = Gear.relicSets[0].relics
    for (i, relic) in (poe + [Gear.relics[1], Gear.relics[12], Gear.relics[6], Gear.relics[6], Gear.relics[18]]).enumerated() {
      e.ss.epoch = epoch - (20 - i) * 86400
      e.grant(Gear.makeRelic(d, relic, Rarity.legendary, ilvl: 12))
      if i < 8, let uid = e.st.gear.stash.first?.uid { e.salvage(uid) }
    }
    e.ss.epoch = epoch
    // Three projects under way, one of them ready to finish, and one done.
    for (name, unit, goal, now, end) in [("Small Hours", "words", 5000, 5120, true), ("Untitled Screenplay", "pages", 90, 12, false),
                                         ("The Lighthouse Letters", "words", 5000, 4300, false), ("The Glass Orchard", "words", 80000, 43250, false)] {
      if let id = e.addProject(name: name, unit: unit, goal: goal, now: 0, epoch: epoch - 60 * 86400) {
        e.updateProject(id, now: now, epoch: epoch - 86400)
        if end { e.finishProject(id, epoch: epoch - 9 * 86400) }
      }
    }
    // A few sprints.
    for (i, (m, words, goal)) in [(15, 290.0, 250), (5, 118, 0), (25, 402, 500), (15, 341, 300), (35, 610, 0)].enumerated() {
      let t = Double(i * 100_000), ep = epoch - (6 - i) * 86400
      e.startSprint(minutes: m, target: goal, tp: t, epoch: ep)
      e.ss.run?.words = words
      e.ss.run?.active = Double(m * 57)
      e.checkSprint(t + Double(m * 60), ep + m * 60)
    }
    let relic = Gear.makeRelic(Dice(7), Gear.relics.first { $0.name == "The Tell-Tale Heart" }!, Rarity.mythic, ilvl: 12)
    e.grant(relic)
    if let uid = e.st.gear.stash.first?.uid { e.equip(uid) }
    for r in [4, 5, 6, 7] { e.grant(Looks.title(d, r)); e.grant(Looks.banner(d, r)) }
    e.st.profile.title = 2
    e.st.profile.banner = 3
    e.st.inv.crates = [0, 2, 1, 1, 1, 0, 1]
    e.st.inv.passes = ["gig": 1, "coffee": 2]
    e.st.inv.tokens = ["reroll": 2, "freeze": 1, "boost": 1]
    e.st.checkin.streak = 4; e.st.checkin.best = 9; e.st.checkin.total = 21
    e.st.checkin.last = Dates.dayKey(epoch - 86400)
    e.st.stats.redeemed = 2
    e.st.stats.words = 48210; e.st.stats.active = 3600 * 31; e.st.stats.letters = 260000
    e.st.stats.tiers = 120; e.st.stats.crates = 33
    let today = Dates.dayKey(epoch)
    for i in 0..<7 {
      let k = Dates.dayKey(epoch - i * 86400)
      e.st.days[k] = Double([2400, 5400, 0, 3600, 7200, 1800, 4200][i])
      e.st.dayWords[k] = Double([620, 1430, 0, 880, 2010, 350, 1100][i])
    }
    e.st.days[today] = 2400
    e.st.daily.quests[0].progress = e.st.daily.quests[0].target * 0.6
    e.st.daily.quests[1].progress = e.st.daily.quests[1].target
    e.st.daily.quests[1].done = true
    e.st.weekly.quests[0].progress = e.st.weekly.quests[0].target * 0.35
    e.st.log = [LogEntry(id: "coffee", name: "Fancy Coffee Pass", t: epoch - 86400 * 2),
                LogEntry(id: "book", name: "New Book Pass", t: epoch - 86400 * 6)]
    e.checkAchievements()
    _ = e.takeNotices()
    e.ss.idle = false
    e.ss.words = 412
    return e
  }

  static func run(into dir: URL) {
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let model = Model(snapshot: true, engine: demoEngine())
    model.tapRunning = true
    model.counting = true
    Field.drawn = true
    func shot(_ name: String, height: CGFloat = 760) {
      let view = ContentView(model: model).frame(width: 1020, height: height)
      let r = ImageRenderer(content: view)
      r.scale = 1
      guard let img = r.nsImage, let tiff = img.tiffRepresentation,
            let rep = NSBitmapImageRep(data: tiff), let png = rep.representation(using: .png, properties: [:]) else {
        print("snapshot \(name): could not render")
        return
      }
      try? png.write(to: dir.appendingPathComponent(name + ".png"))
      print("snapshot \(name)")
    }
    for t in Tab.allCases {
      model.tab = t
      shot("page-\(t.rawValue)", height: 1500)
    }
    model.tab = .sprints
    model.engine.startSprint(minutes: 25, target: 500, tp: Model.now() - 640, epoch: Model.epoch() - 640)
    model.engine.ss.run?.words = 231
    shot("page-sprints-running", height: 1500)
    model.engine.stopSprint()
    model.tab = .wardrobe
    model.showRelics = true
    shot("page-relics", height: 1500)
    model.showRelics = false
    model.toast("Quest complete!", "Write 500 words", "scroll", 4)
    model.toast("Big Day I", "Write 500 words in one day", "trophy.fill", 5, coins: 40, xp: 80, trophy: true)
    model.tab = .quests
    shot("toasts")
    model.toasts = []

    let e = model.engine
    let (drops, kind) = Loot.tierRewards(season: e.st.pass.season, tier: 24, ilvl: e.st.level)
    model.stage = [StageItem(kind: .reward, title: Model.tierTitle(kind, 24), sub: "Fifteen more minutes of writing", drops: drops, tierKind: kind)]
    shot("stage-tier")
    let box = Loot.crateContents(Dice(9), Rarity.epic, ilvl: e.st.level)
    model.stage = [StageItem(kind: .reward, title: "Epic Gift Box", sub: "Click to open it", drops: box, crate: Rarity.epic)]
    shot("stage-box-closed")
    model.stage[0].opened = true
    shot("stage-box-open")
    model.stage = [StageItem(kind: .level, crate: Rarity.rare, level: 15)]
    shot("stage-level")
    model.stage = [StageItem(kind: .checkin)]
    shot("stage-checkin")
    var got = CheckinResult()
    got.day = 5; got.streak = 5; got.token = "reroll"
    model.stage = [StageItem(kind: .checkin, checkin: got)]
    shot("stage-checkin-done")
    var sprint = SprintResult()
    sprint.minutes = 25; sprint.target = 500; sprint.words = 547; sprint.active = 1440
    sprint.counted = true; sprint.best = true; sprint.before = 402; sprint.coins = 38; sprint.xp = 150
    model.stage = [StageItem(kind: .sprint, sprint: sprint)]
    shot("stage-sprint")
    var novel = e.st.projects[0]
    novel.now = 82_410; novel.finished = Model.epoch()
    model.stage = [StageItem(kind: .finished, title: "Author of " + novel.name, crate: 7, project: novel, coins: 1648)]
    shot("stage-finished")
    var away = SprintResult()
    away.minutes = 15; away.words = 40; away.active = 240
    model.stage = [StageItem(kind: .sprint, sprint: away)]
    shot("stage-sprint-away")
    model.stage = [StageItem(kind: .redeem, name: "Gig Ticket Pass", icon: "ticket.fill")]
    shot("stage-redeem")
    model.stage = [StageItem(kind: .season, title: Loot.seasonName(e.st.pass.season + 1))]
    shot("stage-season")
    model.tapRunning = false
    model.stage = [StageItem(kind: .welcome)]
    shot("stage-welcome")
  }
}
