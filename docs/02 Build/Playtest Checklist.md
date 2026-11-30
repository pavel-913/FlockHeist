---
tags: [build, testing]
updated: 2026-11-29
---

# Playtest Checklist

Tick an item only after seeing it work in a playtest.

## First playtest (solo)

- [x] The server prints "[FlockHeist] Prototype server ready" and the park appears
- [x] No errors in Studio's Output window on start
- [ ] Take off, circle the park and land on the nest without reading instructions
- [x] Run out of stamina in the air and recover by gliding
- [x] Dive, then pull out of the dive
- [x] Bank a fry and see Crumbs go up
- [x] Buy a Lift upgrade at the yellow perch (perch removed in session 12; replaced by the Upgrades panel below)
- [x] Grab a hot dog at starting Lift and see the "Too heavy" message (seen at Lift 2: "Too heavy! Lift 2 of 3.")
- [x] Carry a hot dog to the nest at Lift 3 (Lift set for the test, not bought)
- [ ] Land on a tree branch to refill stamina on the way up
- [x] Get swatted, drop the loot and recover after two seconds
- [x] Dropped loot returns home after 20 seconds
- [ ] No errors in the Output window during a 10-minute session

## Two-player test

- [ ] Squawk pulls the Vendor away from the other player's theft
- [ ] Two players lift a pizza that neither can lift alone
- [ ] Both receive 70 Crumbs when it is banked
- [ ] One carrier lets go in the air and the pizza falls
- [ ] A second player can grab cargo that is already in the air

## Saving and stats (experiment/raid)

- [x] Leave and rejoin: Crumbs, stat levels and trophies come back
- [x] A trophy raided from you is gone after rejoin; the thief still has it after theirs
- [x] A new profile gets TestStartTrophies; an existing one does not
- [x] Carry your own trophy away and back: it returns to a slot, no payout
- [x] Upgrades panel prices match Config.Stats and caps stop purchases
- [x] Grip held on to the loot through a Vendor swat (Grip forced to 100% for the test)
- [ ] Open the Upgrades panel by hand (button and U) and buy with real Crumbs
- [x] A failed load kicks with the message instead of starting blank (session 13, with Config.Data.DebugForceLoadFail)
- [x] A strong bird is refused at a much weaker nest ("Too small to bother"); a weak bird gets the underdog bonus
- [x] A second raid on the same victim inside 10 minutes is refused, unless it is revenge
- [x] The victim gets insurance and sees the stolen trophy highlighted for 60 s

## Phone test

- [ ] The thumbstick steers and the jump button flaps
- [ ] Dive, Drop and Squawk buttons are reachable and do not overlap
- [ ] The grab prompt can be tapped while flying
- [ ] Frame rate stays smooth with every loot item carried at once

## Gate 1

- [ ] Five testers played 15 minutes with no instructions
- [ ] At least one laughed out loud
- [ ] Notes from each tester filed with the [[Playtest Report]] template

Related: [[Prototype 0 Plan]], [[Tuning Log]]
