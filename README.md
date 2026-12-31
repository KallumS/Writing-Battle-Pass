# Writing Battle Pass

A battle pass for writing, as a Mac app (Apple silicon: any Mac from late
2020 on with an M1, M2, M3 or M4 chip; macOS 13 Ventura or newer).

Keep it running while you write. Every **15 minutes** of actual writing
unlocks a tier of this month's season pass, and every **hour** a big one.
Every **letter you type** earns a little XP (a tenth of a point each, so a
thousand words is roughly a level early on), and every level brings a **gift
box**. Gifts are coins, writing prompts (characters, first lines, plot
twists, book titles...), titles, banners - and a **wardrobe** of clothes,
hats, headphones, trainers and pens, each with stats that make you earn
faster - and the rarest are relics from famous books: The Raven's Quill,
the Overlook caretaker's jacket, the Tell-Tale Heart, Room 237's key. The Wardrobe keeps a **collection**
of the 25 relics, with silhouettes for the ones still to find and a reward for
completing a set. Coins buy **treats** in the shop: permission slips for a fancy
coffee, a game night, gig tickets, a new top, new trainers, a makeup
restock, a new jacket, a shopping spree. Buy one, then redeem it when you
take the treat. You can rename, reprice, add and remove treats in Settings.

When you stop writing, the clock pauses; a break of fifteen minutes or more
ends the sitting. Close the window and it carries on
from the menu bar (the pencil at the top of the screen); choose Quit there to
stop it.

**Sprints:** choose 5, 15, 25 or 45 minutes, or your own length, with a word
target if you like, then go and write. The menu bar counts down, and at the end
you see your words, your pace and whether it's your best yet.

**Projects:** give what you're writing a goal in words or pages and type in
your new total as you go. There are rewards at a quarter, half and three
quarters, and a proper ending when you say it's finished.

## Installing

1. Download **Writing-Battle-Pass.dmg** and double-click it. Drag
   **Writing Battle Pass** onto the **Applications** shortcut beside it.
2. Open it. The first time, the Mac will say it can't check the app for
   malicious software, because it isn't from the App Store or a paid Apple
   developer account. Click **Done** (not Move to Bin), then open **System
   Settings → Privacy & Security**, scroll down, and click **Open Anyway**
   next to Writing Battle Pass. You only do this once. (If it says the app
   "is damaged", paste `xattr -cr "/Applications/Writing Battle Pass.app"`
   into Terminal and press Return - see "Read me first" in the .dmg.)
3. To count letters, the Mac has to let the app see key presses. Click
   **Allow typing to count** on the welcome screen, then turn on Writing
   Battle Pass in **System Settings → Privacy & Security → Input
   Monitoring**. Quit and reopen the app if it doesn't notice straight away.

**What it does with your typing.** The Mac's permission covers every key you
press, so this is what the app does with them. In your writing apps it checks
whether each key is a letter, a space or punctuation, adds to a count, and
forgets it. In every other app it ignores your keys, and notes nothing about
the app. What you type is never kept or sent anywhere. It keeps
how many letters and words you typed and how long you wrote, by day, and how
many letters in each writing app. You can **pause counting** at any time from
the menu bar or Settings; the app then stops listening altogether. Without the
permission everything else still works: no words are counted, and no quest asks
for them.

**Words typed** measures work, not length: a word you delete still counts, and
pasted or dictated words don't.

**After an update** you may need to turn Input Monitoring off and on again
for the new version (the Mac sees it as a new app).

## Which apps count

Out of the box: Word, Pages, Scrivener, Ulysses, iA Writer, Bear, Notes,
TextEdit, Obsidian, Typora and Reedsy - and LivingWriter's Mac app, which
switches itself on the first time you use it (a note pops up to say so). In **Settings → Writing apps** you can
switch on any other app (it's listed while it's open).
Writing in **Google Docs** or LivingWriter in a browser? Switch on your web browser - but then browsing
counts too. There's also a switch to count every app.

## Your progress

Saved in `~/Library/Application Support/Writing Battle Pass/progress.json`
every few seconds, with a backup of the save before. If a save ever fails, the
menu bar says so until it works again. Settings has a button that shows the
file in Finder. To start again from nothing, quit the app and move that whole folder
somewhere else.

## For whoever maintains it

See [`docs/BUILDING.md`](docs/BUILDING.md).
