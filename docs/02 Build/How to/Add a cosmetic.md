---
tags: [build, howto]
---

# Add a cosmetic

Cosmetics are looks or sounds only. They never change speed, hitbox, name tag, squawk radius or cooldown. All lists are in `src/ReplicatedStorage/FlockHeist/Config.luau`. See [[Architecture]] "How cosmetics and purchases work".

## Pick the slot and the source

| Slot | List | Item fields |
| --- | --- | --- |
| Collar | `Config.Cosmetics` | `Id`, `Name`, `Color` (Color3) |
| Trail | `Config.Trails` | `Id`, `Name`, `Colors = { from, to }` |
| Squawk | `Config.Squawks` | `Id`, `Name`, `Sound` (a `Config.Sounds` name), `Icon` (a UIStyle.Kit.Images name) |

Source, exactly one of:

- `Price = 0`: free for everyone.
- `Price = 25`: bought with Feathers in the Shop (collars only appear in the Shop today).
- `Product = "FancyFlock"` (or another pass key in `Config.Products`): owned with that pass.

## Steps

1. Add the item to its list. Keep the first entry as the default (free).
2. For a squawk: add its sound to `Config.Sounds` first (`Id`, `Volume`, optional `Speed`).
3. A new pass? Add it to `Config.Products` (Kind "Pass", Id 0, Name, Text, Icon) and to `Products.Order`, then follow [[Set up the products]].
4. Playtest: Bird tab, browse with `<` `>`, wear it. Locked items show what unlocks them.
5. Never remove an item players may own; mark it unsold instead (a removed Id falls back to the default).
