# 0013 - A save is never missing, and she is told

Saving moved the old file to the backup, then the new one into place. A crash
between the two left no save, which the next launch took for a first launch;
two saves later the backup was gone too, and everything with it.

- The new file is written beside the old one, read back, and swapped in with
  one `rename`. There is always a whole save.
- The backup is only replaced by a save that can be read, so a damaged one
  can't push out the good one.
- No save but a backup beside it counts as damage, not as a first launch.
- If neither can be read, both are copied aside before a fresh start.
- **She is told**: "Progress not saved" with the reason, kept in the menu bar
  and Settings until it works again; and when a backup was used.

To start again from nothing, move the whole folder, not only `progress.json`.
