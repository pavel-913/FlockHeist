---
tags: [build, how-to]
updated: 2026-12-05
---

# Add a snack power

A snack power is a food that a bird can eat for a short power instead of banking it. PowerService owns everything. A new power needs one Config entry and one small module. See [[Architecture]] "How snack powers work".

Rules: powers come only from food in the park. Never sell one, never save one, never let bots eat.

## 1. The food

Use an existing food, or add one to `Config.Loot` (with `SpawnSize`), to `Config.Spawns.Weights`, to `Config.Collection.Kinds` (the self-check asks for it) and an icon to `Config.Icons.Foods`.

## 2. The Config entry

Copy this into `Config.Powers.ByFood`, keyed by the food's Id:

```lua
Pretzel = {
	Power = "Twist", -- the module's name in ServerScriptService.FlockHeist.Powers
	Icon = "glyph:\u{1F968}", -- shown in the ring while it runs
	Duration = 6, -- seconds; leave it out for an instant power. Scaled by RarityScale
	Radius = 20, -- optional, studs. Scaled by RarityScale
	Color = Color3.fromRGB(165, 95, 40), -- the ring's dots and any effect
	-- Optional, read by FlightClient while the power runs:
	-- SpeedScale = 1.5, TurnScale = 0.5, NoBoost = true, FovBoost = 10, FallScale = 0.6,
	-- Then this power's own numbers.
},
```

To add admin steppers, add rows to `Config.Admin.PowerSliders` (`Food`, `Key`, `Label`, `Min`, `Max`, `Step`).

## 3. The module

Create `src/ServerScriptService/FlockHeist/Powers/Twist.luau`. PowerService registers it by its name.

```lua
--!nonstrict
-- TWIST (pretzel, Duration): what it does, in one line.

local Twist = {
	-- Absorbs = true, -- it takes the next hit of any kind, then ends (the bubble)
	-- EndsOnGrab = true, -- any grab ends it (the rocket)
}

-- power = { Bird, Root, Def (the Config entry), Duration, Radius (rarity-scaled), Api }
-- Api: RootOf(bird), Absorb(bird), Knock(bird, from, scale), Startle(point, radius, seconds),
--      Protected(bird) (first-timers and join shields: skip them), Notify(bird, text).
function Twist.start(power)
	-- Make the effect everyone sees here (parts, Fire, sounds). Store it on `power` to remove it in stop.
end

function Twist.stop(power)
	-- Remove what start made. Instant powers get stop right after start.
end

return Twist
```

## 4. Check

1. Rojo syncs it; check Studio matches by content hash.
2. Playtest: Admin → Powers needs a Give button for the food (AdminClient, the "Give me" list), or carry it from the park.
3. Eat it: the power starts, ends on time, the food is gone and no Crumbs were paid.
4. Add the numbers to the [[Tuning Log]].
