import Foundation

/// The relic collection (0014): every relic she has ever found, kept whether
/// or not she still owns it, and what completing a set earns.
public struct RelicFound: Codable, Equatable {
  public var first = 0          // when it was first found (epoch); 0 for before dates were kept
  public var count = 1
}

public struct RelicSet {
  public let id: String
  public let name: String
  public let title: String      // to wear once it is complete
  public let coins: Int
  public let crate: Int         // a gift box's rarity
  let has: (Relic) -> Bool

  public var relics: [Relic] { Gear.relics.filter(has) }
}

extension Gear {
  public static let relicSets: [RelicSet] = [
    RelicSet(id: "poe", name: "Edgar Allan Poe", title: "Keeper of the Raven", coins: 1000, crate: 6) { $0.author == "Edgar Allan Poe" },
    RelicSet(id: "king", name: "Stephen King", title: "Caretaker of Castle Rock", coins: 1000, crate: 6) { $0.author == "Stephen King" },
    RelicSet(id: "all", name: "The whole collection", title: "The Curator", coins: 3000, crate: 7) { _ in true },
  ]

  /// Relics from everyone else's books: shown together, with no set of their own.
  public static var otherRelics: [Relic] {
    relics.filter { r in !relicSets.contains { $0.id != "all" && $0.has(r) } }
  }

  /// A relic as a piece of the wardrobe, its stats rolled as for any other.
  public static func makeRelic(_ d: Dice, _ relic: Relic, _ r: Int, ilvl: Int) -> Drop {
    var item = make(d, r, ilvl: ilvl, slot: relic.slot)
    item.name = relic.name; item.text = relic.name
    item.flavour = relic.flavour; item.after = relic.author; item.power = relic.power
    return item
  }
}

extension Engine {
  public func relicsFound(_ list: [Relic]) -> Int { list.filter { st.relics[$0.name] != nil }.count }

  /// Notes a relic in the collection. The first of each is announced.
  func recordRelic(_ d: Drop) {
    guard d.flavour != nil, Gear.relics.contains(where: { $0.name == d.name }) else { return }
    if st.relics[d.name] != nil {
      st.relics[d.name]!.count += 1
      return
    }
    st.relics[d.name] = RelicFound(first: ss.epoch)
    notice(Notice(.toast, text: "A new relic: \(d.name)", sub: "\(st.relics.count) of \(Gear.relics.count) in your collection",
                  icon: "books.vertical.fill", rarity: d.rarity))
    checkRelicSets()
  }

  /// A relic from a gift box is one she hasn't found, while there are any: by
  /// chance alone the last few took hundreds of hours. The season track is
  /// left be, because its rewards are shown ahead.
  func freshRelic(_ d: Drop) -> Drop {
    guard d.flavour != nil, st.relics[d.name] != nil else { return d }
    let left = Gear.relics.filter { st.relics[$0.name] == nil }
    if left.isEmpty { return d }
    return Gear.makeRelic(ss.rnd, ss.rnd.pick(left), d.rarity, ilvl: d.ilvl ?? st.level)
  }

  /// Gives each completed set's rewards, once.
  func checkRelicSets() {
    for set in Gear.relicSets where !st.relicSets.contains(set.id) && relicsFound(set.relics) == set.relics.count {
      st.relicSets.append(set.id)
      addCoins(Double(set.coins), found: false)
      st.inv.crates[set.crate - 1] += 1
      st.cos.titles.append(Cosmetic(text: set.title, rarity: set.crate))
      var n = Notice(.ach, text: "Every relic found. A \(Rarity.name(set.crate)) Gift Box is in Loot", rarity: set.crate)
      n.name = set.name; n.coins = set.coins; n.title = set.title; n.final = true
      notice(n)
    }
  }

  /// A save from before the collection: whatever relics she still has go in,
  /// without a date.
  func fillCollection() {
    for item in Array(st.gear.equipped.values) + st.gear.stash where item.flavour != nil {
      if Gear.relics.contains(where: { $0.name == item.name }) && st.relics[item.name] == nil {
        st.relics[item.name] = RelicFound()
      }
    }
    checkRelicSets()
  }
}
