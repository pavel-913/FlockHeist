---
tags: [build, how-to]
updated: 2026-12-05
---

# Add an end-of-match award

Awards are titles on the results screen (no reward). MatchService gives each award, in list order, to the bird with the highest count for its `Stat` this match; each bird gets at most one; ties go to the higher rank; a count of 0 gives nobody the award.

## If the count already exists

Counts MatchService already keeps (in `actionsOf`, `src/ServerScriptService/FlockHeist/MatchService.luau`): `Banks`, `Raids`, `PeckHits`, `BiggestBank`, `Raided`, `Swallowed`, `Gained`, `Lost`, `RaidTries`, `CravingsFed`, `Espresso`, `ScatterGrabs`, `Swatted`, `Hawked`, `Gulled`, plus `Pigeons` (flock size).

1. In `Config.luau`, inside `Config.Match = {`, find `Awards = {` and add a line:

```lua
{ Label = "Busy Beak", Stat = "Banks" }, -- most banks
```

2. Optional icon: in `src/StarterPlayer/StarterPlayerScripts/FlockHeist/MatchClient.client.luau` find `AWARD_ICONS` and add `["Busy Beak"] = K.Images.Star,`. Without it the star is used.

## If it needs a new count

This needs code (ask a coding assistant):

1. Add the field with `= 0` to the table in `actionsOf` in MatchService.
2. Add a `MatchService.onSomething(player)` that does `actionsOf(player).MyStat += 1` while `running`.
3. Call it from the service where the thing happens.
4. Then do the steps above with `Stat = "MyStat"`.

## Check

Playtest a short match (Admin → Match length 2 min), do the thing, read the results screen.
