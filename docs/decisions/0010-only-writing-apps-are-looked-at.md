# 0010 - Only writing apps are looked at

An outside review (31 December 2026) pointed out that the app promised more
than it did. Nothing typed was ever kept (0002), but it looked at every key to
tell letters from spaces, whichever app it was typed in, and saved the name of
every app typed in, how many letters and when, so that Settings could offer to
count it. Someone else's app that watches the keyboard has to be better than
that.

- **A key pressed outside her writing apps is dropped unread and uncounted.**
  The Mac still hands it over - Input Monitoring is all or nothing - but
  `TypingCounter` only asks what it was after checking the app in front as
  the key arrives. It lives in PassCore so a test holds it to that.
- **Only writing apps are noted** in the save. Notes about others in older
  saves are dropped on reading. Settings can still offer any app: it lists the
  ones that are open, which needs no history. "Count every app" keeps no list.
- **She can pause it** from the menu bar or Settings: the clock stops at once
  and the event tap is removed, not just ignored. It stays paused after a
  restart, and the menu bar says "Off".
- **The words say what happens:** what is counted, what is kept, and that
  words typed measures work, not length.

Checking the app as each key arrives also stopped typing being credited to the
wrong app for up to half a second after switching.
