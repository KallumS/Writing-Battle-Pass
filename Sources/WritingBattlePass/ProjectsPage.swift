import SwiftUI
import PassCore

/// What she's writing, how far along it is, and the shelf of finished ones
/// (0016). The totals are hers to type in.
struct ProjectsPage: View {
  @ObservedObject var model: Model

  var body: some View {
    let open = model.st.projects.filter { !$0.done }, shelf = model.st.projects.filter(\.done)
    VStack(alignment: .leading, spacing: 16) {
      if !open.isEmpty {
        SectionTitle(text: "What you're writing", right: "Type in your new total whenever you like")
        ForEach(open) { p in ProjectCard(model: model, p: p).id(p.id) }
      }
      NewProject(model: model, first: model.st.projects.isEmpty)
      if !shelf.isEmpty {
        SectionTitle(text: "On the shelf", right: "\(shelf.count) finished")
        Panel {
          VStack(spacing: 10) {
            ForEach(shelf) { p in
              HStack(spacing: 12) {
                Image(systemName: "book.closed.fill").foregroundStyle(Theme.pass)
                Text(p.name).font(Theme.serif(15, .bold)).lineLimit(1)
                Spacer()
                Text("\(Fmt.num(p.now)) \(p.unit)").font(Theme.ui(12.5, .semibold))
                Text("Finished \(Fmt.day(p.finished))").font(Theme.ui(12)).foregroundStyle(Theme.dim)
                SureButton(label: "Remove") { model.act { $0.removeProject(p.id) } }
              }
            }
          }
        }
      }
    }
  }
}

/// Reads a number however it's typed: 80000, 80,000 or 80 000.
func typedNumber(_ s: String) -> Int? {
  let kept = s.filter { !",. \u{00A0}\u{202F}".contains($0) }
  return kept.isEmpty ? nil : Int(kept)
}

/// A text box. The snapshots can't draw a real one, so they get its likeness.
struct Field: View {
  let hint: String
  @Binding var text: String
  static var drawn = false
  var body: some View {
    if Field.drawn {
      Text(text.isEmpty ? hint : text).foregroundStyle(text.isEmpty ? Theme.dim : Theme.text)
        .padding(.horizontal, 7).frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 5).fill(Theme.ground))
        .overlay(RoundedRectangle(cornerRadius: 5).stroke(Theme.dim.opacity(0.4)))
    } else {
      TextField(hint, text: $text).textFieldStyle(.roundedBorder)
    }
  }
}

struct ProjectCard: View {
  @ObservedObject var model: Model
  let p: Project
  @State private var total = ""
  @State private var editing = false
  @State private var name = ""
  @State private var goal = ""

  var body: some View {
    Panel(stroke: p.canFinish ? Theme.pass : nil) {
      VStack(alignment: .leading, spacing: 12) {
        HStack(alignment: .firstTextBaseline) {
          Text(p.name).font(Theme.serif(21, .bold)).lineLimit(2)
          Spacer()
          Text("\(Int(p.share * 100))%").font(Theme.ui(21, .heavy)).foregroundStyle(Theme.pass).monospacedDigit()
        }
        progress
        Text("\(Fmt.num(p.now)) of \(Fmt.num(p.goal)) \(p.unit)  \u{00B7}  updated \(Fmt.day(p.updated))")
          .font(Theme.ui(12.5)).foregroundStyle(Theme.dim)
        HStack(spacing: 8) {
          Text("Total now")
          Field(hint: Fmt.num(p.now), text: $total).frame(width: 110).onSubmit { if !bigJump { save() } }
          Text(p.unit).foregroundStyle(Theme.dim)
          // A slip of a zero would pay out milestones for good: a big jump asks first.
          if bigJump { SureButton(label: "Update") { save() } }
          else { Button("Update") { save() }.buttonStyle(Pill(on: changed)).disabled(!changed) }
          Spacer()
          if p.canFinish { SureButton(label: "It's finished!") { model.act { $0.finishProject(p.id, epoch: Model.epoch()) } } }
          Button(editing ? "Close" : "Change") {
            editing.toggle()
            name = p.name; goal = String(p.goal)
          }
          .buttonStyle(Pill())
        }
        .font(Theme.ui(13))
        next
        if editing { edit }
      }
    }
  }

  var typed: Int? { typedNumber(total) }
  var changed: Bool { typed != nil && typed != p.now }
  var bigJump: Bool { (typed ?? 0) - p.now > max(p.goal / 4, 1) }

  func save() {
    guard let n = typed else { return }
    var ok = false
    model.act { ok = $0.updateProject(p.id, now: n, epoch: Model.epoch()) }
    if ok { total = "" }
  }

  /// The bar, with its three milestones marked on it.
  var progress: some View {
    VStack(spacing: 4) {
      Bar(frac: p.share, colour: Theme.pass, height: 12)
        .overlay {
          GeometryReader { g in
            ForEach(Rules.projectMarks, id: \.self) { m in
              Rectangle().fill(Theme.ground).frame(width: 2, height: 12)
                .position(x: g.size.width * CGFloat(m) / 100, y: 6)
            }
          }
        }
      GeometryReader { g in
        ForEach(Rules.projectMarks, id: \.self) { m in
          let got = p.marks.contains(m)
          HStack(spacing: 3) {
            if got { Image(systemName: "checkmark") }
            Text("\(m)%")
          }
          .font(Theme.ui(10.5, .bold)).foregroundStyle(got ? Theme.pass : Theme.dim)
          .position(x: g.size.width * CGFloat(m) / 100, y: 7)
        }
      }
      .frame(height: 14)
    }
  }

  @ViewBuilder var next: some View {
    let mark = Rules.projectMarks.first { !p.marks.contains($0) }
    let r = mark == nil ? model.engine.finishReward(p) : model.engine.markReward(p)
    HStack(spacing: 5) {
      if let m = mark { Text("At \(m)%:") }
      else if p.canFinish { Text("Call it finished whenever you're ready:") }
      else { Text("Write a little more and you can call it finished.") }
      if mark != nil || p.canFinish {
        CoinView(size: 11)
        Text(Fmt.num(r.coins)).foregroundStyle(Theme.coin)
        if r.crate > 0 { Text("and a gift box: \(Rarity.name(r.crate))").foregroundStyle(Theme.rarity(r.crate)) }
      }
    }
    .font(Theme.ui(11.5, .semibold)).foregroundStyle(Theme.dim)
  }

  var edit: some View {
    HStack(spacing: 8) {
      Field(hint: "Name", text: $name).frame(maxWidth: 260)
      Text("Goal")
      Field(hint: "Goal", text: $goal).frame(width: 100)
      Button("Save") {
        var ok = false
        model.act { ok = $0.editProject(p.id, name: name, goal: typedNumber(goal) ?? 0) }
        if ok { editing = false } else { model.toast("Couldn't change that", "It needs a name, and a goal above \(Fmt.num(p.began)) \(p.unit)", "exclamationmark.triangle", 1) }
      }
      .buttonStyle(Pill(on: true))
      Spacer()
      SureButton(label: "Remove project") { model.act { $0.removeProject(p.id) } }
    }
    .font(Theme.ui(13))
  }
}

struct NewProject: View {
  @ObservedObject var model: Model
  let first: Bool
  @State private var name = ""
  @State private var unit = "words"
  @State private var goal = ""
  @State private var already = ""

  var body: some View {
    let g = typedNumber(goal) ?? 0, a = already.isEmpty ? 0 : typedNumber(already) ?? -1
    let ready = !name.trimmingCharacters(in: .whitespaces).isEmpty && g > 0 && a >= 0 && a < g
    Panel {
      VStack(alignment: .leading, spacing: 12) {
        SectionTitle(text: first ? "Your first project" : "A new project")
        if first {
          Text("A novel, a story, a script. Set a goal and update your total as you go: there's a reward at each quarter, and a proper one for finishing.")
            .font(Theme.ui(12.5)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
        }
        HStack(spacing: 8) {
          Field(hint: "What's it called?", text: $name).frame(maxWidth: 300)
          ForEach(["words", "pages"], id: \.self) { u in
            Button(u.capitalized) { unit = u }.buttonStyle(Pill(on: unit == u))
          }
        }
        HStack(spacing: 8) {
          Text("Goal")
          Field(hint: unit == "words" ? "80,000" : "90", text: $goal).frame(width: 100)
          Text("Already written")
          Field(hint: "0", text: $already).frame(width: 100)
          Button("Add it") {
            var id: Int?
            model.act { id = $0.addProject(name: name, unit: unit, goal: g, now: a, epoch: Model.epoch()) }
            if id != nil { name = ""; goal = ""; already = "" }
            else { model.toast("Couldn't add that", "Finish or remove a project first: \(Rules.projectsAtOnce) at once is the most", "exclamationmark.triangle", 1) }
          }
          .buttonStyle(Pill(on: ready)).disabled(!ready)
        }
        Text("The app never reads your manuscript, so the total is yours to type in from your writing app. Rewards are for what you write from here on.")
          .font(Theme.ui(11.5)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
      }
      .font(Theme.ui(13))
    }
  }
}

/// The last page of a manuscript, for the stage.
struct TheEnd: View {
  @ObservedObject var model: Model
  let item: StageItem
  let p: Project
  var body: some View {
    let ink = Color(hex: 0x2B2118), faint = Color(hex: 0x6B5643)
    let days = max(1, Dates.daysBetween(Dates.dayKey(p.added), Dates.dayKey(p.finished)) + 1)
    VStack(spacing: 14) {
      Text(p.name).font(Theme.serif(32, .bold)).foregroundStyle(ink).multilineTextAlignment(.center)
      Text("by \(model.st.profile.name)").font(Theme.serif(16).italic()).foregroundStyle(faint)
      Text("\(Fmt.num(p.now)) \(p.unit)").font(Theme.serif(20, .medium)).foregroundStyle(ink).padding(.top, 8)
      Text(days == 1 ? "Finished \(Fmt.day(p.finished))" : "\(Fmt.day(p.added)) to \(Fmt.day(p.finished)), \(days) days")
        .font(Theme.serif(13)).foregroundStyle(faint)
      Text("The End").font(Theme.serif(44, .bold).italic()).foregroundStyle(ink).padding(.top, 18)
    }
    .padding(.horizontal, 40).padding(.vertical, 38)
    .frame(width: 460)
    .background(RoundedRectangle(cornerRadius: 4).fill(Color(hex: 0xF6EBD6)).shadow(color: .black.opacity(0.5), radius: 20, y: 8))
    HStack(spacing: 18) {
      HStack(spacing: 6) { CoinView(size: 22); Text("+\(Fmt.num(item.coins))").foregroundStyle(Theme.coin) }
      if item.crate > 0 {
        Label("\(Rarity.name(item.crate)) Gift Box in Loot", systemImage: "gift.fill").foregroundStyle(Theme.rarity(item.crate))
      }
    }
    .font(Theme.ui(18, .heavy))
    Text("A new title to wear: \(item.title)").font(Theme.ui(13.5, .semibold)).foregroundStyle(Theme.text)
  }
}
