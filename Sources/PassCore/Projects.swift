import Foundation

/// Something she is writing, with a goal (0016). The total is hers to type
/// in: the app can't know a manuscript's length, and shouldn't look.
public struct Project: Codable, Equatable, Identifiable {
  public var id: Int
  public var name: String
  public var unit: String       // words, pages
  public var goal: Int
  public var now: Int
  public var began: Int         // what was already written when it was added
  public var added: Int         // epoch
  public var updated: Int
  public var marks: [Int]       // milestones reached: each pays once
  public var finished: Int      // epoch, 0 while it's being written

  public var share: Double { goal > 0 ? Double(now) / Double(goal) : 0 }
  public var done: Bool { finished > 0 }
  /// Near enough the goal to be called finished: that's hers to say.
  public var canFinish: Bool { !done && now > began && share >= 0.75 }
  func asWords(_ n: Int) -> Int { max(0, n) * (unit == "pages" ? Rules.pageWords : 1) }
}

/// What a milestone or a finish gives.
public struct ProjectReward: Equatable {
  public var coins: Int
  public var crate: Int         // a gift box's rarity, 0 for none
}

extension Rules {
  public static let pageWords = 250
  public static let projectMarks = [25, 50, 75]
  public static let projectsAtOnce = 12
  static let projectMost = 10_000_000

  /// `words`: how much of it is written with the app, start to goal.
  public static func markReward(_ words: Int) -> ProjectReward {
    ProjectReward(coins: max(5, min(words, 120_000) / 200), crate: words >= 40_000 ? 4 : (words >= 10_000 ? 3 : 0))
  }

  public static func finishReward(_ words: Int) -> ProjectReward {
    let crate = words >= 80_000 ? 7 : words >= 40_000 ? 6 : words >= 10_000 ? 5 : words >= 1000 ? 4 : 0
    return ProjectReward(coins: max(10, min(words, 120_000) / 50), crate: crate)
  }
}

extension Engine {
  func projectIndex(_ id: Int) -> Int? { st.projects.firstIndex { $0.id == id } }

  static func cleanName(_ s: String) -> String {
    String(s.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
  }

  @discardableResult
  public func addProject(name: String, unit: String, goal: Int, now: Int, epoch: Int) -> Int? {
    let name = Engine.cleanName(name)
    guard !name.isEmpty, goal > 0, goal <= Rules.projectMost, now >= 0, now < goal,
          st.projects.filter({ !$0.done }).count < Rules.projectsAtOnce else { return nil }
    var p = Project(id: newId(), name: name, unit: unit == "pages" ? "pages" : "words", goal: goal, now: now,
                    began: now, added: epoch, updated: epoch, marks: [], finished: 0)
    // What was written before the app knew of it isn't paid for.
    p.marks = Rules.projectMarks.filter { p.share * 100 >= Double($0) }
    st.projects.insert(p, at: 0)
    return p.id
  }

  /// Her new total. It can go down: cutting is writing too.
  @discardableResult
  public func updateProject(_ id: Int, now: Int, epoch: Int) -> Bool {
    guard let i = projectIndex(id), !st.projects[i].done, now >= 0, now <= Rules.projectMost else { return false }
    st.projects[i].now = now
    st.projects[i].updated = epoch
    payMarks(i)
    return true
  }

  @discardableResult
  public func editProject(_ id: Int, name: String, goal: Int) -> Bool {
    let name = Engine.cleanName(name)
    guard let i = projectIndex(id), !st.projects[i].done, !name.isEmpty,
          goal > st.projects[i].began, goal <= Rules.projectMost else { return false }
    st.projects[i].name = name
    st.projects[i].goal = goal
    payMarks(i)
    return true
  }

  public func markReward(_ p: Project) -> ProjectReward { Rules.markReward(p.asWords(p.goal - p.began)) }
  public func finishReward(_ p: Project) -> ProjectReward { Rules.finishReward(p.asWords(p.now - p.began)) }

  func payMarks(_ i: Int) {
    for m in Rules.projectMarks where !st.projects[i].marks.contains(m) && st.projects[i].share * 100 >= Double(m) {
      st.projects[i].marks.append(m)
      let r = markReward(st.projects[i])
      var n = Notice(.project, text: "\(m)% of \(st.projects[i].name)", rarity: 5)
      n.coins = addCoins(Double(r.coins), found: false)
      n.crate = r.crate
      if r.crate > 0 { st.inv.crates[r.crate - 1] += 1 }
      notice(n)
    }
  }

  /// The End. Hers to declare from three quarters of the goal on. Paid for
  /// what was written, not for the goal; the title is hers to wear.
  @discardableResult
  public func finishProject(_ id: Int, epoch: Int) -> Bool {
    guard let i = projectIndex(id), st.projects[i].canFinish else { return false }
    st.projects[i].finished = epoch
    let p = st.projects[i], r = finishReward(p)
    var n = Notice(.finished, rarity: max(4, r.crate))
    n.coins = addCoins(Double(r.coins), found: false)
    n.crate = r.crate
    if r.crate > 0 { st.inv.crates[r.crate - 1] += 1 }
    n.title = "Author of " + p.name
    if !st.cos.titles.contains(where: { $0.text == n.title }) {
      st.cos.titles.append(Cosmetic(text: n.title!, rarity: max(4, r.crate)))
    }
    st.stats.finished += 1
    n.project = p
    notice(n)
    return true
  }

  @discardableResult
  public func removeProject(_ id: Int) -> Bool {
    guard let i = projectIndex(id) else { return false }
    st.projects.remove(at: i)
    return true
  }
}
