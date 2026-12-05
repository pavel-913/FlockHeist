---
tags: [build, handover]
updated: 2026-12-05
---

# Placeholders

Everything in the game that stands in for real art, sound or a real product. Each row says where the real one goes. All Config keys are in `src/ReplicatedStorage/FlockHeist/Config.luau`.

To swap a sound or icon: upload it (Creator Hub → Development Items → Audio / Decals), copy its asset id, paste it as `"rbxassetid://<id>"` in the key below. For a model, see [[Add a food]] step 2.

## Products (Robux)

| What | Config key | Now |
| --- | --- | --- |
| Fancy Flock pass | `Products.FancyFlock.Id` | 0 ("Coming soon") |
| Squawk Pack pass | `Products.SquawkPack.Id` | 0 |
| Feast for All product | `Products.FeastForAll.Id` | 0 |

How: [[Set up the products]].

## Sounds (`Config.Sounds`)

| Sound | Key | Stand-in |
| --- | --- | --- |
| Chick swallows | `Sounds.Gulp.Id` | The Grab pop |
| Hungry chick | `Sounds.Cheep.Id` | The squawk, quieter |
| BURP power | `Sounds.Burp.Id` | The squawk, slowed down |
| BUBBLE pops | `Sounds.Pop.Id` | The Grab pop, lower |
| Guard's whistle | `Sounds.Whistle.Id` | Empty: plays nothing |
| Squawk Pack (4 squawks) | `Sounds.SquawkChirp/Croak/Peep/Bellow` | The same squawk at other speeds |
| Wild pigeon flutter | (none yet; add `Sounds.Flutter`) | Flap + squawk (WildPigeons.luau) |

## Icons (`Config.Icons`)

"glyph:" icons are emoji text, not images.

| Icon | Key | Stand-in |
| --- | --- | --- |
| Food icons: Wedding cake, Pretzel, Watermelon, Picnic basket, Donut, Chilli, Bubblegum | `Icons.Foods["<Name>"]` | Emoji glyphs |
| Unknown food | `Icons.Drop` | Burger glyph |
| Feathers | `Icons.Feather` | UI Pack bird |
| Hint marker | `Icons.Pin` | Circle glyph |
| Eat button | `Icons.Eat` | Lips glyph |
| Plate count (chick mode HUD) | HudClient (no key; uses the nest icon) | Nest icon |
| Shop icons, trails | `Products.*.Icon`, `Config.Trails` | UI Pack icons, plain gradients |
| HUD icon packs without a licence file | `UIStyle.Kit.Images` | Confirm terms before launch |

## Models and looks

| What | Where the real one goes | Stand-in |
| --- | --- | --- |
| Chilli, Bubblegum | `Config.Loot` `Model` + `ServerStorage.LootModels` | Grey boxes |
| The chick (chick mode) | `Config.Chick.Color` / ChickService | Grey ball |
| The grown-up bird (album, results) | `UIStyle.Layout.RevealBird`, MatchClient | UI Pack white bird, tinted |
| Species | `Config.Species` | Names only, no looks or abilities |
| Bird select portraits | `Config.Species[*].Portrait` | The pigeon |
| Humans | HumanService | Block figures |
| Hats | `Config.Hats.Looks` | One coloured cylinder or block per hat |
| Decree icons | `Config.Decrees.List[*].Icon` | Emoji glyphs |

## Content

| What | Config key | Note |
| --- | --- | --- |
| Daily quests | `Config.Quests` | Placeholder goals |
| Weekly quests | `Config.WeeklyQuests` | Off, placeholder goals |
| Shop "Featured" section | `Config.Shop.Sections` | Placeholder items |
| Species taglines | `Config.Species` | Placeholder text |
