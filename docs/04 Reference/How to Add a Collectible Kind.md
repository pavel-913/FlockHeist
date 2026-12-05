---
tags: [reference, how-to]
updated: 2026-12-05
---

# How to Add a Collectible Kind

A collectible kind is the grown-up bird a player gets in chick mode when one food gave them the most swallowed value. Every food in `Config.Loot` needs exactly one. See [[Architecture]] "How saving and the album work".

1. Add the food to `Config.Loot` as usual (Id, Name, Color and the rest).
2. Add one line to `Config.Collection.Kinds`:
   `{ Food = "<the Loot Id>", Name = "<Name> Pigeon", Color = <the Loot Color> },`
   - `Food` must match the Loot `Id` exactly.
   - `Color` is the food's main colour; copy the Loot `Color`.
   - The line's place in the list is the bird's row in the album.
3. Start a playtest. The Config self-check stops the game with "Config.Collection.Kinds needs a kind for ..." if a food has no kind.
4. Check it: admin panel, Progress tab, "Grant test bird" until the new kind appears (it is random), then open ALBUM on the results screen. The album grows by four slots (one per rarity), so the progress line changes, for example from 40 to 44.

Saved albums need no migration: slots are keyed "Food_Rarity", so a new food just adds empty slots. Do not rename a food's `Id` after release: its saved birds would stop showing.
