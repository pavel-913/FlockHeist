---
tags: [build, how-to, release]
updated: 2026-12-05
---

# Publish an update, and roll one back

The place is a Team Create cloud place (Flock Heist, placeId 126384356912527). **Save** (Ctrl+S) writes a new cloud version that only Studio sees. **Publish** makes it live for players. Git holds the scripts; the cloud place holds the scripts too, plus the map, models and GUIs that are not in `src/`.

## Before publishing

1. `Raid.TestStartTrophies` is 0, the [[START HERE]] switch table matches what you want live, `Admin.UserIds` is only you.
2. Studio matches `src/` (Rojo connected, see [[Fix Rojo sync]]).
3. Self-checks and a soak pass ([[Run the tests]]).
4. Commit: `git add -A src docs` then `git commit -m "Release: <what>"` and `git push`.
5. Tag it so you can find it: `git tag release-YYYY-MM-DD` then `git push --tags`.

## Publish

1. Studio → **File → Publish to Roblox** (Alt+P).
2. Note the version number shown in **File → Version History** (or Creator Hub → the place → Version History) in the session log.
3. Old servers keep running the old version. To move everyone now: Creator Hub → your experience → the **⋯** menu → **Restart Servers** (players are sent to new servers).
4. Join the live game once from the Roblox app and play a match.

## Roll back

Fastest (the whole place, map included):

1. Creator Hub → **Creations** → the experience → **Places** → Flock Heist → **Version History**.
2. Find the last good published version, click **Restore**. That version becomes live at once.
3. Restart servers (above) so nobody stays on the bad one.
4. In Studio, close and reopen the place so Studio works from the restored version.
5. Bring git back in line: `git log --oneline`, find the commits after the good release, and undo them newest first with `git revert <commit>` (each makes an undo commit; files added since are removed too). Rojo then syncs that `src/` into Studio. Never leave `src/` and Studio different.

Save data: rolling back the place never rolls back player saves. A change to the save schema (DataService) cannot be undone this way; ask before shipping one.
