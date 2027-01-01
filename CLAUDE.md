# Writing Battle Pass

A Mac app (Apple silicon, macOS 13+, Swift and SwiftUI) that turns writing
into a game, for a friend of the user's who is a writer: fifteen minutes of
writing unlock a tier of a monthly season pass (a big one each hour), every
letter typed earns a little XP, levels bring gift boxes, coins buy treats in
a shop she can edit, and there are daily check-ins, quests, a wardrobe in
Diablo's manner (with relics from famous books), writing prompts as loot and
trophies. She can also run timed sprints and set goals for projects. It is [DAW Battle Pass](https://github.com/KallumS/DAW-Battle-Pass)
rebuilt for writing.

**The user is a musician, not a programmer, and passes the app on to his
friend. Explain in plain words, show screenshots of what changed, and make
sure every change reaches them as a downloadable .dmg from CI.**

She is in her thirties, likes clothes and a bit of make-up but is "a bit of
a tomboy": rewards are clothes and kit, not frills (0006). She writes in
LivingWriter.

## Where the reasons are

- **[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md)** - the shape and every
  big decision on one page, including those inherited from DAW Battle Pass.
- **[`docs/decisions/`](docs/decisions/README.md)** - one record per choice
  someone could reasonably make the other way, referred to by number. Not
  edited to stay true: a reversed decision keeps its text and gains a pointer.
- **[`docs/sessions/`](docs/sessions/README.md)** - one log per working
  session. Read the latest one's "Not done yet" before starting.
- **[`docs/BUILDING.md`](docs/BUILDING.md)** - what each file is, and the
  rules that are easy to break. Read it before touching code.

Write to all of them when something changes. A rule without its reason gets
undone.

## The container can't compile it

Claude's Linux containers have no Swift for macOS. `.github/workflows/build.yml`
(macos-15, Apple silicon) is the compiler: it builds the app, draws every
page and celebration with `--snapshots`, runs `swift test`, and uploads the
`.dmg` and the PNGs. After pushing, read the run (GitHub MCP `actions_list`,
`get_job_logs`).

- Artifacts can't be downloaded from the container (the storage host is
  refused), but job logs can: the snapshots are printed into the log as
  base64 JPEGs between `SNAP-BEGIN name` and `SNAP-END name`. Decode them
  and look, after any change to the window.
- The test log prints a **Demo** (a sample of every reward at every rarity -
  read it after changing a word list) and an **Economy** line (coins per
  hour of writing - read it after changing any reward's size; about 600).
- Swift's type checker gives up on long arithmetic and long `+` chains of
  generic calls: name the parts (`let base: Double = ...`), use `Dice.word`
  for word picks, `roundHalf` for Lua's `floor(x + 0.5)`.
- A push trigger that lists `tags:` must also list `branches:`, or branch
  pushes never build.
- `ImageRenderer` can't see into a `ScrollView` or draw text fields:
  snapshot mode lays pages out unscrolled (`HScroll`), and fields show as a
  yellow "no" box (the Projects page's `Field` draws a likeness). That is the renderer, not the app.

## Rules that are easy to break

- **PassCore never imports AppKit or SwiftUI.** The time is always passed in.
- **New saved state goes in `GameState` with a default**; `Save.fill` fills
  old saves from a fresh state before decoding.
- **Typing is counted, never recorded** (0002), and only in her writing apps:
  nothing is looked at or noted anywhere else (0010).
- **There is always a whole save on disk**, and a failed save is shown (0013).
- **Every quest set must be one she can finish** (0012).
- **No gear stat ever shortens a tier**; typing XP stays small and capped
  (0003).
- **Nothing earned is lost**: a full wardrobe sells its weakest piece; a
  tier or box notice is pushed before its drops are granted.
- Anything that spends or destroys goes through `SureButton`.
- **No frills** in anything handed out or sold (0006): `testRewardsAreNotFrilly`.
- Text 7:1 on its ground; Reduce Motion stops the particles (0007).
- Closing the window keeps the clock running in the menu bar (0005).

## Releasing

Every push builds a `.dmg` (Artifacts, 90 days, needs a GitHub login).
Pushing a tag `v1.0`, `v1.1`... publishes a GitHub Release with the `.dmg`:
a permanent public download link. Ad-hoc signed (no Apple Developer ID):
first launch needs Privacy & Security > Open Anyway, and Input Monitoring
must be switched on again after each update.
