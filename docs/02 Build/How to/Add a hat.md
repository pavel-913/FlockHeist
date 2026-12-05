---
tags: [build, how-to]
updated: 2026-12-05
---

# Add a hat

Hats are grey-box parts that HatService builds from `Config.Hats.Looks`. A new hat is one Config entry and no script changes. See [[Architecture]] "How hats work".

Rules: a look only (no effect on speed, Lift or hitbox), never sold, Mild.

## 1. The look

In `src/ReplicatedStorage/FlockHeist/Config.luau`, inside `Config.Hats = {` → `Looks = {`. Each key is a human role: the Name of the human's post (`Chef`, `Guard`, `Vendor`, `Camper`, `Snacker`). A role with several looks hands them out in turn (the snackers).

Add a look to a role's list:

```lua
Snacker = {
	{ Name = "Red cap", Shape = "Cylinder", Height = 0.9, Width = 2.7, Color = Color3.fromRGB(210, 60, 60) },
	-- new:
	{ Name = "Party hat", Shape = "Block", Height = 1.6, Width = 1.4, Depth = 1.4, Color = Color3.fromRGB(250, 120, 200) },
},
```

- `Shape`: `"Cylinder"` (stands upright) or `"Block"` (`Depth` front to back; defaults to Width).
- `Height`, `Width`: studs on a normal human head (`LookHeadSize` = 2.8). On a pigeon it is `BirdScale` of that.
- `Name`: for you and for debugging (the part's `Look` attribute).

A new human role needs its own key with the exact post Name; a role with no key wears no hat.

## 2. A model instead of a part (later)

HatService makes one Part per hat (`makeHat`). For a modelled hat, give the look an asset and change `makeHat` to clone it; keep it Massless with CanCollide, CanQuery and CanTouch off, or it starts to change flight.

## 3. Check

1. Rojo syncs; Studio matches. Playtest.
2. Admin → Hats: On. Admin → Match → End match (hats are set at each match reset).
3. The human wears the new hat at the right height. Swoop past its head at full speed: it moves to your bird's head, the human shouts and chases.
4. Peck yourself free of it in a 2-player test, or let a human swat you: the top hat falls and can be picked up.
5. Note the look in [[Placeholders]] if it stands in for art.
