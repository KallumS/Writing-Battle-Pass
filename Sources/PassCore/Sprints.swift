import Foundation

/// How a sprint went, for its summary and the list of recent ones.
public struct SprintResult: Codable, Equatable {
  public var t = 0              // when it ended (epoch)
  public var minutes = 0
  public var target = 0         // words aimed for, 0 for none
  public var words = 0.0
  public var active = 0.0       // seconds of it spent writing
  public var counted = false    // wrote for enough of it to count
  public var best = false       // her most words yet in this length
  public var before = 0.0       // her best until then
  public var coins = 0
  public var xp = 0

  public init() {}
  init(t: Int, minutes: Int, target: Int, words: Double, active: Double) {
    self.t = t; self.minutes = minutes; self.target = target; self.words = words; self.active = active
  }

  public var hit: Bool { counted && target > 0 && words >= Double(target) }
  public var perMinute: Double { minutes > 0 ? words / Double(minutes) : 0 }
}

/// Saved: her bests, the last few, and what today's have paid.
public struct SprintBook: Codable, Equatable {
  public var minutes = 15       // what she chose last time
  public var target = 0
  public var done = 0.0
  public var best: [String: Double] = [:]    // words, by length in minutes
  public var recent: [SprintResult] = []
  public var day = ""
  public var paid = 0           // sprint minutes rewarded on `day`
}

/// The one she is in. It lives only while the app runs.
public struct SprintRun {
  public var minutes: Int
  public var target: Int
  let tp: Double
  let epoch: Int
  public var words = 0.0
  public var active = 0.0
}

extension Rules {
  public static let sprintLengths = [5, 15, 25, 45]
  public static let sprintLongest = 120
  /// Writing for this much of a sprint makes it count.
  public static let sprintShare = 0.75
  /// Paid by the minute, so many short sprints earn no more than one long
  /// one, and for an hour of them a day: a nudge, not a wage (0015).
  public static let sprintPaidMinutes = 60
  public static let sprintCoin = 1.0
  public static let sprintXp = 4.0
  /// Hitting a target adds half as much again. The least one can be is five
  /// words a minute, to the next fifty.
  public static let sprintHit = 1.5
  public static func sprintLeastTarget(_ minutes: Int) -> Int { (minutes * 5 + 49) / 50 * 50 }
}

extension Engine {
  @discardableResult
  public func startSprint(minutes: Int, target: Int, remember: Bool = true, tp: Double, epoch: Int) -> Bool {
    guard ss.run == nil else { return false }
    let m = min(Rules.sprintLongest, max(1, minutes))
    let goal = target > 0 && canCountTyping ? max(Rules.sprintLeastTarget(m), target) : 0
    if remember {
      st.sprints.minutes = m
      if canCountTyping { st.sprints.target = goal }
    }
    ss.run = SprintRun(minutes: m, target: goal, tp: tp, epoch: epoch)
    return true
  }

  /// Stopped early: nothing is recorded, and nothing is lost but the sprint.
  public func stopSprint() { ss.run = nil }

  /// Seconds left, by whichever clock says fewer (0011): a sprint doesn't
  /// wait for a sleeping Mac.
  public func sprintLeft(_ tp: Double, _ epoch: Int) -> Double {
    guard let r = ss.run else { return 0 }
    return max(0, Double(r.minutes * 60) - max(tp - r.tp, Double(epoch - r.epoch)))
  }

  /// Ends the sprint when its time is up. Called after each tick's typing has
  /// been counted, so the last words are in.
  public func checkSprint(_ tp: Double, _ epoch: Int) {
    guard let r = ss.run, sprintLeft(tp, epoch) <= 0 else { return }
    ss.run = nil
    var res = SprintResult(t: epoch, minutes: r.minutes, target: r.target, words: r.words, active: r.active)
    res.counted = r.active >= Double(r.minutes * 60) * Rules.sprintShare
    if res.counted {
      st.sprints.done += 1
      let key = String(r.minutes)
      res.before = st.sprints.best[key] ?? 0
      if r.words > res.before { res.best = true; st.sprints.best[key] = r.words }
      let day = Dates.dayKey(epoch)
      if st.sprints.day != day { st.sprints.day = day; st.sprints.paid = 0 }
      let pay = min(r.minutes, max(0, Rules.sprintPaidMinutes - st.sprints.paid))
      if pay > 0 {
        st.sprints.paid += pay
        let mult = Double(pay) * (res.hit ? Rules.sprintHit : 1)
        res.coins = addCoins(mult * Rules.sprintCoin, found: true)
        res.xp = Int(addXp(mult * Rules.sprintXp, "sprint"))
      }
    }
    st.sprints.recent.insert(res, at: 0)
    if st.sprints.recent.count > 20 { st.sprints.recent.removeLast(st.sprints.recent.count - 20) }
    var n = Notice(.sprint); n.sprint = res
    notice(n)
  }

  /// Sprint minutes that will still be rewarded today.
  public func sprintPayLeft(_ epoch: Int) -> Int {
    st.sprints.day == Dates.dayKey(epoch) ? max(0, Rules.sprintPaidMinutes - st.sprints.paid) : Rules.sprintPaidMinutes
  }
}
