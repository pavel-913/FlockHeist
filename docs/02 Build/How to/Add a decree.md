---
tags: [build, how-to]
updated: 2026-12-05
---

# Add a decree

A decree is one silly rule for a whole match. DecreeService owns them; a new one needs one Config entry and one small module. See [[Architecture]] "How decrees work".

Rules: the same rule for every bird (players and bots); never sold; never touches saving or purchases; everything it changes is put back at the final whistle.

## 1. The Config entry

In `src/ReplicatedStorage/FlockHeist/Config.luau`, inside `Config.Decrees = {`:

1. Add the Id to `Order = { ... }` (only listed Ids are drawn).
2. Add an entry to `List = { ... }`:

```lua
SlowHumans = {
	Name = "Slow humans", -- toast ("Decree: Slow humans!") and card title
	Text = "Humans walk at half speed", -- the card's line, short
	Icon = "glyph:\u{1F422}", -- shown beside the timer and on the card; an "rbxassetid://" image works too
	SpeedScale = 0.5, -- then this decree's own numbers
},
```

Check the emoji shows in Roblox (some, like the feather, render as nothing).

## 2. The module

Create `src/ServerScriptService/FlockHeist/Decrees/SlowHumans.luau` (the file name is the Id):

```lua
--!nonstrict
-- SLOW HUMANS: what it does, in one line.

local SlowHumans = {}

-- decree = { Id, Def (its Config entry), Shared (ReplicatedStorage.FlockHeist), Api, Set, SetAttribute }
-- Api: Config, Birds, SetHumanLook(bodyScale, headScale), SetLocksOff(reason or nil), Notify, NotifyAll.
function SlowHumans.start(decree)
	local human = decree.Api.Config.Human
	-- decree.Set(table or Instance, key, value) and decree.SetAttribute(instance, name, value) remember the old
	-- value and put it back after stop: prefer them, then stop has nothing to do.
	decree.Set(human, "ChaseSpeed", human.ChaseSpeed * decree.Def.SpeedScale)
end

function SlowHumans.stop(_decree)
	-- Undo anything start did NOT do through Set/SetAttribute (parts it resized, loops it started).
end

return SlowHumans
```

Changing Config through `decree.Set` works for anything the server reads live. Clients have their own copy of Config: to change what a client does, `decree.SetAttribute(decree.Shared, "MyThing", value)` and read that attribute in the client script (see LowGravity and `DecreeFallScale` in FlightClient and BotService).

If it needs a service the Api does not have, add a function to `api` in DecreeService and pass it in `DecreeService.init({ ... })` in Main.

## 3. Check

1. Rojo syncs; Studio matches. A server start with no "DecreeService self-check" error means the Config entry and the module match.
2. Playtest. Admin → Decrees → the new name (Force next decree), then Match → End match.
3. Next match: the green toast, the icon beside the timer, and the rule working.
4. End the match: everything back as before.
5. A 5-minute soak with `DECREE = "SlowHumans"` in `tools/Soak.server.luau` ([[Run the tests]]).
6. Add the numbers to [[Tuning Log]] and a row to [[START HERE]]'s notes if it needs one.
