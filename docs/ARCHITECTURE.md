# Writing Battle Pass: its architecture, and the decisions behind it

A battle pass for writing, as a Mac app: fifteen minutes of writing unlock a
tier of a monthly season pass (a big one each hour), every letter typed
earns a little XP, levels bring gift boxes, and coins buy treats she sets
herself. It is [DAW Battle Pass](https://github.com/KallumS/DAW-Battle-Pass)
(a REAPER script) rebuilt in Swift for a writer friend.

## The shape

```
   macOS  <-->  Watcher.swift     typing counted (an event tap), the front app,
   (the only    (KeyTap, Watch)   seconds since the mouse or keys were touched
    part that        |
    touches it)      v
                Model.swift  ---->  PassCore.Engine   the rules: state, the clock,
                (twice a second:    (st, ss)          XP, tiers, quests, check-in,
                 tick, refresh,        |              shop, wardrobe, trophies
                 save)                 | ss.notices: what just happened
                     ^                 v
   SwiftUI  <-->  ContentView, the ten pages (and the relic collection), StageView (celebrations),
                  ToastStack, FXOverlay (particles), the menu bar
```

- **PassCore is pure Swift** (Foundation only): dice, rarities, word lists,
  prompts, the wardrobe and its relics, loot, the rules, dates, saving. It
  never imports AppKit or SwiftUI, so XCTest runs weeks of play in seconds.
- **Two kinds of state:** `GameState` is saved (JSON, atomic, with a
  backup); `Session` lives only while the app runs.
- **Everything handed out is made, not stored:** thirteen kinds of writing
  prompt, eight wardrobe slots with thirteen affixes, ten powers and 25
  relics, titles, banners, season names.

## Inherited from DAW Battle Pass

These hold here exactly as there; their records live in that repository.

| | |
| --- | --- |
| [0002](https://github.com/KallumS/DAW-Battle-Pass/blob/main/docs/decisions/0002-active-time-not-wall-time.md) | Only active time counts. Here: input in one of her writing apps; idle after 3 minutes. |
| [0003](https://github.com/KallumS/DAW-Battle-Pass/blob/main/docs/decisions/0003-time-is-passed-in.md) | The rules never read a clock: `tick(tp, epoch, signals)`. |
| [0004](https://github.com/KallumS/DAW-Battle-Pass/blob/main/docs/decisions/0004-tiers-are-time-levels-are-actions.md) | Tiers are time; levels are XP. |
| [0005](https://github.com/KallumS/DAW-Battle-Pass/blob/main/docs/decisions/0005-rewards-are-made-from-a-seed.md) | A tier's reward is a function of season and tier, so the track shows ahead. |
| [0006](https://github.com/KallumS/DAW-Battle-Pass/blob/main/docs/decisions/0006-gear-never-shortens-the-clock.md) | No gear stat or power ever shortens a tier. |
| [0007](https://github.com/KallumS/DAW-Battle-Pass/blob/main/docs/decisions/0007-seven-rarities.md) | Seven rarities, Poor to Mythic; rarer is richer. |
| [0008](https://github.com/KallumS/DAW-Battle-Pass/blob/main/docs/decisions/0008-nothing-earned-is-lost.md) | Drops granted the moment they're won; unclaimed quests claimed at the reset; a full wardrobe sells its weakest piece. |
| [0013](https://github.com/KallumS/DAW-Battle-Pass/blob/main/docs/decisions/0013-prices-from-a-simulated-economy.md) | Prices from a simulated economy: the Economy test measures about 600 coins an hour. |
| [0014](https://github.com/KallumS/DAW-Battle-Pass/blob/main/docs/decisions/0014-seasons-are-months-days-start-at-4am.md) | A season is a calendar month; a day starts at 4am. |
| [0015](decisions/0015-sprints-are-a-nudge.md) | Timed sprints, counted down in the menu bar; paid by the minute for an hour a day; bests by length. |
| [0016](decisions/0016-projects-are-hers-to-count.md) | Projects: she types her own total; three milestones pay once; she says when it's finished. |
| [0015](https://github.com/KallumS/DAW-Battle-Pass/blob/main/docs/decisions/0015-sure-before-spending.md) | Anything that spends or destroys asks "Sure?" first. |

## Its own decisions

| | |
| --- | --- |
| [0001](decisions/0001-the-writer-is-a-native-mac-app.md) | A native Swift and SwiftUI app, compiled, tested and packaged by GitHub's Mac runners. |
| [0002](decisions/0002-typing-is-counted-never-recorded.md) | A listen-only event tap counts letters and words in her writing apps; nothing typed is kept. |
| [0003](decisions/0003-letters-are-a-top-up.md) | A letter is 0.1 XP, capped at 30 base XP a minute; tiers stay time. |
| [0004](decisions/0004-her-treats-are-hers-to-edit.md) | The shop's permission slips are saved state, editable in Settings. |
| [0005](decisions/0005-closing-the-window-keeps-counting.md) | Closing the window keeps the clock running in the menu bar. |
| [0006](decisions/0006-clothes-and-kit-not-frills.md) | She's a bit of a tomboy: gig tickets and jackets, not lipstick and dresses; tested. |
| [0007](decisions/0007-borrowed-from-miderator.md) | From Miderator: a .dmg with "Read me first", text at 7:1, Reduce Motion respected. |
| [0008](decisions/0008-relics-from-famous-books.md) | Some Legendary and Mythic pieces are relics from Poe, Stephen King and other writers' books. |
| [0009](decisions/0009-a-repository-of-its-own.md) | Moved out of DAW Battle Pass into this repository, history kept. |
| [0010](decisions/0010-only-writing-apps-are-looked-at.md) | Keys pressed outside her writing apps are dropped unread; nothing is noted about other apps; counting can be paused. |
| [0011](decisions/0011-a-break-ends-a-sitting.md) | Away for fifteen minutes, or the Mac asleep, and a new sitting begins. |
| [0012](decisions/0012-quests-that-can-be-done.md) | Weeklies fit what's left of the week; no word quests without Input Monitoring; automatic claims bring the bonus box. |
| [0013](decisions/0013-a-save-is-never-missing.md) | One-step saves, a backup that can't be overwritten by damage, and failures shown. |
| [0014](decisions/0014-relics-are-a-collection.md) | Every relic found is remembered, sold or not; three sets pay once; gift boxes favour what's missing. |

Colour has its own page, [`COLOUR.md`](COLOUR.md). How to build, test and
look at it without a Mac: [`BUILDING.md`](BUILDING.md).
