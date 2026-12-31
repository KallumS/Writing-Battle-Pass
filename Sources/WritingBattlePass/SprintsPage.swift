import SwiftUI
import PassCore

/// Timed sprints (0015): choose a length and perhaps a word target, write
/// until the bell, see how it went.
struct SprintsPage: View {
  @ObservedObject var model: Model
  @State private var minutes = 15
  @State private var target = 0

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack(alignment: .top, spacing: 16) {
        Panel {
          if let run = model.engine.ss.run { running(run) } else { setup }
        }
        Panel { bests }.frame(width: 330)
      }
      recent
    }
    .onAppear {
      minutes = model.st.sprints.minutes
      target = model.st.sprints.target
    }
  }

  // Choosing one -------------------------------------------------------------------

  @ViewBuilder var setup: some View {
    let least = Rules.sprintLeastTarget(minutes)
    let left = model.engine.sprintPayLeft(Model.epoch())
    VStack(alignment: .leading, spacing: 14) {
      SectionTitle(text: "Start a sprint", right: "Best at \(minutes) minutes: \(bestText(minutes))")
      HStack(spacing: 8) {
        ForEach(Rules.sprintLengths, id: \.self) { m in
          Button("\(m) min") { choose(m) }.buttonStyle(Pill(on: minutes == m, big: true))
        }
      }
      HStack(spacing: 8) {
        Text("Your own length").frame(width: 130, alignment: .leading)
        nudge("minus", "Five minutes less", minutes > 5) { choose(max(5, (minutes - 1) / 5 * 5)) }
        Text("\(minutes) minutes").font(Theme.ui(13, .semibold)).monospacedDigit().frame(width: 90)
        nudge("plus", "Five minutes more", minutes < Rules.sprintLongest) { choose(min(Rules.sprintLongest, minutes / 5 * 5 + 5)) }
      }
      if model.engine.canCountTyping {
        HStack(spacing: 8) {
          Text("Word target").frame(width: 130, alignment: .leading)
          nudge("minus", "Fifty words fewer", target > 0) { target = target <= least ? 0 : target - 50 }
          Text(target == 0 ? "None" : "\(Fmt.num(target)) words").font(Theme.ui(13, .semibold)).monospacedDigit().frame(width: 90)
          nudge("plus", "Fifty words more", target < 9950) { target = target == 0 ? least : target + 50 }
        }
      } else {
        Text("Allow typing to count in Settings to set a word target. Until then a sprint only measures time.")
          .font(Theme.ui(12)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
      }
      HStack(spacing: 12) {
        Button("Start") { model.startSprint(minutes, target) }
          .buttonStyle(Pill(on: !model.st.settings.paused, big: true)).disabled(model.st.settings.paused)
        Text(model.st.settings.paused ? "Counting is paused: resume it in Settings first." : "Then switch to your writing app. The countdown is in the menu bar.")
          .font(Theme.ui(12)).foregroundStyle(Theme.dim)
      }
      Text(left > 0
           ? "A sprint earns a coin and 4 XP a minute, half as much again if you hit a target. \(left) of today's \(Rules.sprintPaidMinutes) paid minutes left."
           : "Today's sprint rewards are all earned. Sprints still count towards your bests and trophies.")
        .font(Theme.ui(11.5)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
    }
    .font(Theme.ui(13))
  }

  func choose(_ m: Int) {
    minutes = m
    if target > 0 { target = max(target, Rules.sprintLeastTarget(m)) }
  }

  func nudge(_ icon: String, _ label: String, _ on: Bool, _ act: @escaping () -> Void) -> some View {
    Button(action: act) { Image(systemName: icon).frame(width: 12, height: 14) }
      .buttonStyle(Pill()).disabled(!on).opacity(on ? 1 : 0.4)
      .help(label).accessibilityLabel(label)
  }

  func bestText(_ m: Int) -> String {
    model.st.sprints.best[String(m)].map { "\(Fmt.num($0)) words" } ?? "none yet"
  }

  // In one --------------------------------------------------------------------------

  func running(_ run: SprintRun) -> some View {
    let left = model.sprintLeft
    return VStack(alignment: .leading, spacing: 14) {
      SectionTitle(text: "Sprinting", right: "\(run.minutes) minutes")
      HStack(spacing: 24) {
        ZStack {
          Ring(frac: 1 - left / Double(run.minutes * 60), colour: Theme.accent, width: 12)
          Text(Fmt.clock(left)).font(Theme.ui(30, .heavy)).monospacedDigit()
        }
        .frame(width: 150, height: 150)
        VStack(alignment: .leading, spacing: 10) {
          if model.engine.canCountTyping {
            Text("\(Fmt.num(run.words)) words").font(Theme.ui(26, .heavy)).monospacedDigit()
            if run.target > 0 {
              Bar(frac: run.words / Double(run.target), colour: Theme.pass, height: 9).frame(maxWidth: 260)
              Text(run.words >= Double(run.target) ? "Target hit! Keep going." : "of \(Fmt.num(run.target))")
                .font(Theme.ui(12.5)).foregroundStyle(Theme.dim)
            }
          }
          Text("Go and write. It'll tell you when the time is up.").font(Theme.ui(12.5)).foregroundStyle(Theme.dim)
          SureButton(label: "Stop early") { model.act { $0.stopSprint() } }
        }
      }
    }
  }

  // How it's going --------------------------------------------------------------------

  var bests: some View {
    let book = model.st.sprints
    let own = book.best.keys.compactMap { Int($0) }.filter { !Rules.sprintLengths.contains($0) }.sorted()
    return VStack(alignment: .leading, spacing: 9) {
      SectionTitle(text: "Your bests", right: "\(Fmt.num(book.done)) finished")
      ForEach((Rules.sprintLengths + own.prefix(4)).sorted(), id: \.self) { m in
        HStack {
          Text("\(m) minutes").foregroundStyle(Theme.dim)
          Spacer()
          Text(bestText(m)).font(Theme.ui(13, .bold)).foregroundStyle(book.best[String(m)] == nil ? Theme.dim : Theme.text)
        }
        .font(Theme.ui(13))
      }
    }
  }

  @ViewBuilder var recent: some View {
    let list = model.st.sprints.recent.prefix(8)
    SectionTitle(text: "Recent sprints")
    if list.isEmpty {
      Text("None yet. Five minutes is a good first one.").font(Theme.ui(12.5)).foregroundStyle(Theme.dim)
    } else {
      Panel {
        VStack(spacing: 9) {
          ForEach(Array(list.enumerated()), id: \.offset) { _, s in
            HStack(spacing: 12) {
              Text(Fmt.date(s.t)).foregroundStyle(Theme.dim).frame(width: 170, alignment: .leading)
              Text("\(s.minutes) min").frame(width: 60, alignment: .leading)
              Text("\(Fmt.num(s.words)) words").font(Theme.ui(12.5, .bold)).frame(width: 100, alignment: .leading)
              Text(s.target > 0 ? (s.hit ? "Hit \(Fmt.num(s.target))" : "Aimed for \(Fmt.num(s.target))") : "")
                .foregroundStyle(s.hit ? Theme.rarity(3) : Theme.dim).frame(width: 120, alignment: .leading)
              Spacer()
              if !s.counted { Text("Didn't count").foregroundStyle(Theme.dim) }
              else if s.best { Label("New best", systemImage: "star.fill").foregroundStyle(Theme.pass) }
            }
            .font(Theme.ui(12.5))
          }
        }
      }
    }
  }
}

/// The summary, on the stage when the time is up.
struct SprintSummary: View {
  @ObservedObject var model: Model
  let s: SprintResult
  var body: some View {
    VStack(spacing: 16) {
      if s.words > 0 {
        Text(Fmt.num(s.words)).font(Theme.ui(72, .heavy)).foregroundStyle(Theme.bright)
        Text("words in \(s.minutes) minutes  \u{00B7}  \(Fmt.num(s.perMinute)) a minute").font(Theme.ui(15, .semibold)).foregroundStyle(Theme.dim)
      } else {
        Text("\(s.minutes) minutes, \(Fmt.dur(s.active)) of it writing").font(Theme.ui(17, .semibold))
      }
      if s.best {
        Label(s.before > 0 ? "Your best yet: \(Fmt.num(s.words - s.before)) more than before" : "Your first best at \(s.minutes) minutes", systemImage: "star.fill")
          .font(Theme.ui(16, .bold)).foregroundStyle(Theme.pass)
      } else if s.counted && s.before > 0 {
        Text("Your best at this length is \(Fmt.num(s.before))").font(Theme.ui(13)).foregroundStyle(Theme.dim)
      }
      if s.target > 0 && !s.hit {
        Text(s.words >= Double(s.target) ? "Target of \(Fmt.num(s.target)) hit!" : "The target was \(Fmt.num(s.target)). Every word still counts.")
          .font(Theme.ui(14, .semibold)).foregroundStyle(s.words >= Double(s.target) ? Theme.rarity(3) : Theme.text)
      }
      if s.coins > 0 || s.xp > 0 {
        HStack(spacing: 22) {
          HStack(spacing: 6) { CoinView(size: 22); Text("+\(s.coins)").foregroundStyle(Theme.coin) }
          Text("+\(s.xp) XP").foregroundStyle(Theme.xp)
        }
        .font(Theme.ui(20, .heavy))
      } else {
        Text(s.counted ? "Today's sprint rewards are already earned, but it counts towards your bests."
                       : "You were away for more than a quarter of it, so this one doesn't count. Your writing time and words still do.")
          .font(Theme.ui(13)).foregroundStyle(Theme.dim).multilineTextAlignment(.center).frame(maxWidth: 420)
      }
    }
  }
}
