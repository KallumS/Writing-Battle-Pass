import Foundation

extension Engine {
  static func setPath(_ scope: String) -> WritableKeyPath<GameState, QuestSet> {
    scope == "daily" ? \GameState.daily : \GameState.weekly
  }

  /// What is left of the week, so that a weekly made part-way through it is
  /// one that can still be done (0012).
  struct WeekRoom {
    var daysLeft = 7
    /// The most each kind could still reach.
    var most: [String: Int] = [:]
  }

  func weekRoom(_ epoch: Int) -> WeekRoom {
    let days = Dates.daysLeftInWeek(epoch), today = Dates.dayKey(epoch)
    // Half of what's left, in fives: nobody writes until 4am on the dot.
    let minutes = Dates.secsToNextWeek(epoch) / 60 / 2 / 5 * 5
    return WeekRoom(daysLeft: days, most: [
      "dailies": st.daily.quests.filter { !$0.done }.count + 3 * (days - 1),
      "checkins": days - (checkinAvailable(epoch) ? 0 : 1),
      "days": days - (st.days[today] == nil ? 0 : 1),
      "minutes": max(5, minutes), "session": minutes,
    ])
  }

  /// A quest's lowest, highest and step, made to fit what is left of the
  /// week; nil when it can't be asked at all.
  static func spec(_ tpl: Rules.QuestTemplate, _ scope: String, _ room: WeekRoom?) -> (Int, Int, Int)? {
    guard let full = scope == "daily" ? tpl.daily : tpl.weekly else { return nil }
    guard scope == "weekly", let room = room else { return full }
    var (lo, hi, step) = full
    // A sitting or a sprint is done in one go, however late in the week.
    if room.daysLeft < 7 && tpl.kind != "session" && tpl.kind != "sprint" {
      let part = Double(room.daysLeft) / 7
      lo = max(2, step, Int((Double(lo) * part / Double(step)).rounded(.up)) * step)
      hi = max(lo, Int((Double(hi) * part / Double(step)).rounded(.down)) * step)
    }
    if let most = room.most[tpl.kind] {
      if most < 2 { return nil }
      hi = min(hi, most)
      lo = min(lo, hi)
    }
    return (lo, hi, step)
  }

  static func makeQuest(_ d: Dice, _ tpl: Rules.QuestTemplate, _ scope: String, room: WeekRoom? = nil) -> Quest {
    let spec = Engine.spec(tpl, scope, room) ?? (1, 1, 1)
    let steps = (spec.1 - spec.0) / spec.2
    let target = spec.0 + Int(d.next() * Double(steps + 1)) * spec.2
    let diff = steps > 0 ? Double(target - spec.0) / Double(spec.1 - spec.0) : 0.5
    let text = agree(tpl.text.replacingOccurrences(of: "%d", with: String(target)), Double(target))
    var q = Quest(kind: tpl.kind, text: text,
                  target: Double(target) * tpl.unit, scope: scope, unit: tpl.unit)
    if scope == "daily" {
      q.coins = roundHalf(40 + diff * 50)
      q.xp = roundHalf(80 + diff * 80)
      q.rarity = diff > 0.66 ? 4 : 3
    } else {
      q.coins = roundHalf(250 + diff * 200)
      q.xp = roundHalf(500 + diff * 400)
      q.crate = 4
      q.rarity = diff > 0.66 ? 6 : 5
    }
    return q
  }

  /// Quests that need typing counted.
  static let typed: Set<String> = ["words", "sprint"]

  static func questPool(_ scope: String, _ exclude: Set<String>, typing: Bool = true,
                        room: WeekRoom? = nil) -> [(Double, Rules.QuestTemplate)] {
    Rules.quests.filter { tpl in
      spec(tpl, scope, room) != nil && !exclude.contains(tpl.kind) && (typing || !typed.contains(tpl.kind))
    }.map { ($0.weight, $0) }
  }

  /// Three daily quests or four weekly, always one for writing time; the
  /// week's also always one for finishing dailies.
  static func makeQuests(_ d: Dice, _ scope: String, typing: Bool = true, room: WeekRoom? = nil) -> [Quest] {
    var list: [Quest] = [makeQuest(d, Rules.questTemplate("minutes")!, scope, room: room)]
    var used: Set<String> = ["minutes"]
    let dailies = Rules.questTemplate("dailies")!
    if scope == "weekly" && spec(dailies, scope, room) != nil {
      list.append(makeQuest(d, dailies, scope, room: room))
      used.insert("dailies")
    }
    let want = scope == "daily" ? 3 : 4
    while list.count < want {
      let pool = questPool(scope, used, typing: typing, room: room)
      if pool.isEmpty { break }
      let tpl = d.weighted(pool)
      used.insert(tpl.kind)
      list.append(makeQuest(d, tpl, scope, room: room))
    }
    return list
  }

  func claimQuestRewards(_ scope: String, _ i: Int, silent: Bool) {
    let kp = Engine.setPath(scope)
    st[keyPath: kp].quests[i].claimed = true
    let q = st[keyPath: kp].quests[i]
    let pct = bonus("quest")
    let coins = addCoins(Double(q.coins) * (1 + pct / 100), found: true)
    let xp = Double(q.xp) * (1 + pct / 100) * (hasPower("scholar") ? 1.5 : 1)
    addXp(xp, "quest")
    if q.crate > 0 { st.inv.crates[q.crate - 1] += 1 }
    if !silent {
      var n = Notice(.claim, text: q.text); n.coins = coins; n.xp = Int(xp); n.crate = q.crate
      notice(n)
    }
  }

  /// The box for finishing a whole set, once every quest in it is claimed -
  /// by her or by the clock.
  func claimBonus(_ scope: String) {
    let set = st[keyPath: Engine.setPath(scope)]
    guard !set.bonus, !set.quests.isEmpty, set.quests.allSatisfy({ $0.claimed }) else { return }
    st[keyPath: Engine.setPath(scope)].bonus = true
    let r = scope == "daily" ? 3 : 5
    st.inv.crates[r - 1] += 1
    notice(Notice(.toast, text: "All \(scope) quests done!", sub: "\(Rarity.name(r)) Gift Box added to Loot", icon: "gift.fill", rarity: r))
  }

  /// Whatever is finished and unclaimed, the set's box with it.
  func claimLeft(_ scope: String) {
    let quests = st[keyPath: Engine.setPath(scope)].quests
    for i in quests.indices where quests[i].done && !quests[i].claimed {
      claimQuestRewards(scope, i, silent: true)
    }
    claimBonus(scope)
  }

  /// Typing can't be counted (Input Monitoring is off, as it is after every
  /// update): a quest that needs it is swapped for one that doesn't, keeping
  /// how far along she was.
  func swapTypedQuests(_ epoch: Int) {
    for scope in ["daily", "weekly"] {
      let kp = Engine.setPath(scope)
      let room = scope == "weekly" ? weekRoom(epoch) : nil
      for i in st[keyPath: kp].quests.indices {
        let old = st[keyPath: kp].quests[i]
        if old.done || !Engine.typed.contains(old.kind) { continue }
        let pool = Engine.questPool(scope, Set(st[keyPath: kp].quests.map(\.kind)), typing: false, room: room)
        if pool.isEmpty { continue }
        var q = Engine.makeQuest(ss.rnd, ss.rnd.weighted(pool), scope, room: room)
        q.progress = (q.target * min(1, old.progress / old.target)).rounded(.down)
        st[keyPath: kp].quests[i] = q
      }
    }
  }

  /// New quests when the day or week turns. Finished but unclaimed quests are
  /// claimed for her first: nothing earned is lost to the clock.
  public func refresh(_ epoch: Int) {
    checkSeason(epoch)
    let day = Dates.dayKey(epoch), week = Dates.weekKey(epoch)
    if st.daily.key != day {
      claimLeft("daily")
      let had = st.daily.key != ""
      st.daily = QuestSet(key: day, quests: Engine.makeQuests(Dice(seedOf("daily", day, epoch)), "daily", typing: canCountTyping))
      if had { notice(Notice(.toast, text: "New daily quests", sub: "Three fresh quests are waiting", icon: "scroll", rarity: 3)) }
      for k in st.days.keys where Dates.daysBetween(k, day) > 120 { st.days[k] = nil }
      for k in st.dayWords.keys where Dates.daysBetween(k, day) > 120 { st.dayWords[k] = nil }
    }
    if st.weekly.key != week {
      claimLeft("weekly")
      let had = st.weekly.key != ""
      st.weekly = QuestSet(key: week, quests: Engine.makeQuests(Dice(seedOf("weekly", week, epoch)), "weekly",
                                                                typing: canCountTyping, room: weekRoom(epoch)))
      if had { notice(Notice(.toast, text: "New weekly quests", sub: "Four big quests for the week", icon: "scroll", rarity: 5)) }
    }
    if !canCountTyping { swapTypedQuests(epoch) }
    if st.shop.day != day { makeDeals(day) }
  }

  /// Moves every quest a thing counts towards.
  public func progress(_ kind: String, _ n: Double) {
    for scope in ["daily", "weekly"] {
      let kp = Engine.setPath(scope)
      for i in st[keyPath: kp].quests.indices {
        var q = st[keyPath: kp].quests[i]
        if q.done { continue }
        if q.kind == "session" && kind == "session" {
          q.progress = min(q.target, max(q.progress, ss.active))
        } else if q.kind == "sprint" && kind == "sprint" {
          q.progress = min(q.target, max(q.progress, sprintWords()))
        } else if q.kind == kind && kind != "session" && kind != "sprint" {
          q.progress = min(q.target, q.progress + n)
        } else {
          continue
        }
        let finished = q.progress >= q.target
        if finished {
          q.done = true
          if scope == "daily" { st.stats.dailies += 1 } else { st.stats.weeklies += 1 }
          notice(Notice(.quest, text: q.text, sub: scope, rarity: q.rarity))
        }
        st[keyPath: kp].quests[i] = q
        if finished && scope == "daily" { progress("dailies", 1) }
      }
    }
  }

  /// Claim a finished quest. Claiming the last of a set opens its bonus box.
  @discardableResult
  public func claimQuest(_ scope: String, _ i: Int) -> Bool {
    let kp = Engine.setPath(scope)
    guard st[keyPath: kp].quests.indices.contains(i) else { return false }
    let q = st[keyPath: kp].quests[i]
    if !q.done || q.claimed { return false }
    claimQuestRewards(scope, i, silent: false)
    claimBonus(scope)
    return true
  }

  public func canReroll(_ scope: String) -> Bool {
    if scope == "daily" && hasPower("fickle") && !st.daily.fickle { return true }
    return (st.inv.tokens["reroll"] ?? 0) > 0
  }

  @discardableResult
  public func reroll(_ scope: String, _ i: Int) -> Bool {
    let kp = Engine.setPath(scope)
    guard st[keyPath: kp].quests.indices.contains(i), !st[keyPath: kp].quests[i].done, canReroll(scope) else { return false }
    var used = Set(st[keyPath: kp].quests.map { $0.kind })
    let room = scope == "weekly" ? weekRoom(ss.epoch) : nil
    var pool = Engine.questPool(scope, used, typing: canCountTyping, room: room)
    if pool.isEmpty {
      used = ["minutes", "dailies", st[keyPath: kp].quests[i].kind]
      pool = Engine.questPool(scope, used, typing: canCountTyping, room: room)
    }
    if pool.isEmpty { pool = Engine.questPool(scope, ["minutes", "dailies"], typing: canCountTyping, room: room) }
    if pool.isEmpty { return false }
    if scope == "daily" && hasPower("fickle") && !st.daily.fickle { st.daily.fickle = true }
    else { st.inv.tokens["reroll", default: 0] -= 1 }
    let q = Engine.makeQuest(ss.rnd, ss.rnd.weighted(pool), scope, room: room)
    st[keyPath: kp].quests[i] = q
    notice(Notice(.toast, text: "Quest rerolled", sub: q.text, icon: "dice", rarity: 3))
    return true
  }
}
