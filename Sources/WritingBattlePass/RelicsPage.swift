import SwiftUI
import PassCore

/// The relic collection (0014): every relic there is, the ones she hasn't
/// found as silhouettes, and what each set earns.
struct RelicsPage: View {
  @ObservedObject var model: Model

  var body: some View {
    let all = Gear.relicSets.first { $0.id == "all" }!
    VStack(alignment: .leading, spacing: 18) {
      Panel {
        VStack(alignment: .leading, spacing: 8) {
          SetHeader(model: model, set: all)
          Text("Relics turn up among Legendary and Mythic finds. Once found, one stays in your collection even if you sell it.")
            .font(Theme.ui(12)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
        }
      }
      ForEach(Gear.relicSets.filter { $0.id != "all" }, id: \.id) { set in
        VStack(alignment: .leading, spacing: 10) {
          SetHeader(model: model, set: set)
          grid(set.relics)
        }
      }
      VStack(alignment: .leading, spacing: 10) {
        let others = Gear.otherRelics
        SectionTitle(text: "Other writers", right: "\(model.engine.relicsFound(others)) of \(others.count)")
        grid(others)
      }
    }
  }

  func grid(_ relics: [Relic]) -> some View {
    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: 3), spacing: 10) {
      ForEach(relics, id: \.name) { r in RelicCard(relic: r, found: model.st.relics[r.name]) }
    }
  }
}

/// A set's name, how far along it is, and its reward.
struct SetHeader: View {
  @ObservedObject var model: Model
  let set: RelicSet
  var body: some View {
    let have = model.engine.relicsFound(set.relics), n = set.relics.count
    let done = model.st.relicSets.contains(set.id)
    VStack(alignment: .leading, spacing: 6) {
      SectionTitle(text: set.name, right: "\(have) of \(n)")
      Bar(frac: Double(have) / Double(n), colour: Theme.rarity(set.crate), height: 7)
      HStack(spacing: 5) {
        if done {
          Label("Complete", systemImage: "checkmark.circle.fill").foregroundStyle(Theme.rarity(3))
          Text("You earned").foregroundStyle(Theme.dim)
        } else {
          Text("Find them all for").foregroundStyle(Theme.dim)
        }
        CoinView(size: 11)
        Text(Fmt.num(set.coins)).foregroundStyle(Theme.coin)
        Text("a \(Rarity.name(set.crate)) Gift Box").foregroundStyle(Theme.rarity(set.crate))
        Text("and the title \u{201C}\(set.title)\u{201D}").foregroundStyle(Theme.text)
      }
      .font(Theme.ui(11.5, .semibold))
    }
  }
}

struct RelicCard: View {
  let relic: Relic
  let found: RelicFound?
  var body: some View {
    let slot = Gear.slot(relic.slot)
    let icon = slot?.icon ?? "questionmark"
    let col = Theme.rarity(Rarity.legendary)
    HStack(alignment: .top, spacing: 10) {
      Icon(name: icon, size: 26, colour: found == nil ? Theme.grab : col)
        .frame(width: 34)
      VStack(alignment: .leading, spacing: 3) {
        if let f = found {
          Text(relic.name).font(Theme.ui(13, .bold)).foregroundStyle(col).fixedSize(horizontal: false, vertical: true)
          Text("\u{201C}\(relic.flavour)\u{201D}").font(Theme.serif(12).italic()).fixedSize(horizontal: false, vertical: true)
          Text("From the books of \(relic.author)").font(Theme.ui(10.5, .semibold)).foregroundStyle(Theme.dim)
          Text(when(f)).font(Theme.ui(10.5)).foregroundStyle(Theme.dim)
        } else {
          Text("Not found yet").font(Theme.ui(13, .bold)).foregroundStyle(Theme.dim)
          Text(slot?.name ?? "").font(Theme.ui(11)).foregroundStyle(Theme.dim)
        }
      }
      Spacer(minLength: 0)
    }
    .padding(10)
    .frame(maxWidth: .infinity, minHeight: 98, alignment: .topLeading)
    .background(RoundedRectangle(cornerRadius: 10).fill(found == nil ? Theme.deep : Theme.sunken))
    .overlay(RoundedRectangle(cornerRadius: 10)
      .strokeBorder(found == nil ? Theme.rule : col.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: found == nil ? [4, 4] : [])))
    .accessibilityElement(children: .combine)
  }

  func when(_ f: RelicFound) -> String {
    let day = f.first > 0 ? "Found " + Fmt.day(f.first) : "Found before dates were kept"
    return day + (f.count > 1 ? "  \u{00B7}  \(f.count) times" : "")
  }
}
