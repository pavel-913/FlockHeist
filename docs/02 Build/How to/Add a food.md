---
tags: [build, how-to]
updated: 2026-12-05
---

# Add a food

A food is one entry in `Config.Loot` plus a few lists that name it. All in `src/ReplicatedStorage/FlockHeist/Config.luau`. No script changes. See [[Architecture]] "How carrying works" and "How loot models work".

## 1. The Loot entry

Copy into the `Config.Loot = { ... }` list (before the snack-power foods):

```lua
{
	Id = "Taco", -- unique, no spaces; every other list uses this
	Name = "Taco", -- shown to players; also the key in Config.Icons.Foods
	Weight = 2, -- Lift needed to carry it (a bird starts with Config.Lift.Base = 2; each pigeon adds 1)
	Income = 2, -- trophy income per tick while it sits on a nest (Crumbs mode)
	Value = 9, -- Crumbs when banked (before rarity and Order Up)
	SpawnSize = "Small", -- "Small", "Medium" or "Large": which spawn points fit it
	Size = Vector3.new(1.4, 0.8, 2), -- the invisible box: grab reach, collision, carrying
	Model = "taco", -- optional: a Model of this name in ServerStorage.LootModels; leave out for a grey box
	Color = Color3.fromRGB(230, 180, 70), -- grey-box colour and the album colour
	-- Shape = "Ball", -- optional grey-box shape
},
```

Weight guide: Fry 1, Hot dog 3, Pizza 6. Value is roughly 4 to 5 Crumbs per Weight.

## 2. The model (optional)

1. Make the model in Blender (see `art/models/` for the scripts of the others), import it into Studio.
2. Put it in `ServerStorage.LootModels` named as `Model` above.
3. Export the folder over `src/ServerStorage/LootModels.rbxm` (Rojo syncs .rbxm one way only). LootLook scales the model to fit `Size`.

## 3. Where it spawns

In `Config.Spawns.Weights` add `Taco = 2,` to each quarter it should appear in (NE, NW, SE, SW, Centre). Higher = more often, relative to the other weights in that quarter. A point only spawns items whose `SpawnSize` fits it.

## 4. Album kind (required: a self-check stops the server without it)

In `Config.Collection.Kinds` add:

```lua
{ Food = "Taco", Name = "Taco Pigeon", Color = Color3.fromRGB(230, 180, 70) },
```

## 5. Icon

In `Config.Icons.Foods` add `["Taco"] = "glyph:\u{1F32E}",` (keyed by `Name`). Replace with an `rbxassetid://` image when there is one.

## 6. Cravings and Order Up

- Cravings pick any loose food the owner can lift alone: nothing to add.
- Order Up only orders foods in `Config.Order.Pool`; add the Id there if you want it ordered.

## 7. Power (optional)

To make it edible for a power, see [[Add a snack power]] (`Config.Powers.ByFood`).

## 8. Check

1. Save; Rojo syncs; start a playtest. No "self-check" or "Unknown loot id" errors in Output.
2. Fly round the park until it spawns (raise its weight in one quarter to speed this up), carry it, bank it.
3. Add the numbers to [[Tuning Log]] and [[Placeholders]] if the icon or model is a stand-in.
