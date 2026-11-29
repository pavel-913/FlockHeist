---
tags: [build, prototype]
status: in progress
updated: 2026-11-29
---

# Prototype 0 Plan

One question: is it funny to steal food as a bird and haul it away with friends? Done when five testers play 15 minutes unprompted and someone laughs.

## What it must prove

| Risk | What the prototype shows | Pass looks like |
| --- | --- | --- |
| Flight feel | Flap, glide and dive on keyboard and phone | Testers fly in circles for fun before touching loot |
| Combined Lift | Cargo moves only when holders' Lift meets its Weight | Two testers lift the pizza together without being told how |
| The chase | A human runs at thieves and swats loot loose | Testers shout at the Vendor |

Not included: saving, a bird model, species, street pigeons, events, a shop, sound.

## The test park

| Place | Loot | Weight | Pays each carrier | Guarded by |
| --- | --- | --- | --- | --- |
| Picnic blankets by spawn | 10 French fries | 1 | 5 | Nobody |
| Hot dog cart | 4 hot dogs | 3 | 20 | Vendor |
| Cafe tables | 2 whole pizzas | 6 | 70 | Chef |
| Bandstand | 1 wedding cake | 40 | 600 | Guard |

The nest is on top of a 50-stud tree. Lift upgrades are bought at the yellow perch on the nest for 20 Crumbs times current Lift.

## Controls

| Action | Keyboard | Phone |
| --- | --- | --- |
| Flap (hold to keep flapping) | Space | Jump button |
| Steer | WASD, relative to the camera | Thumbstick |
| Dive | Left Ctrl or C | Dive button |
| Grab or let go | E on the prompt | Tap the prompt |
| Drop | F | Drop button |
| Squawk | Q | Squawk button |

## Milestones

- [x] 1. **Connect.** Claude Code reaches the Studio place through the Roblox_Studio MCP server.
- [ ] 2. **Flight.** Scripts installed, the bird flies. Tune until flying with nothing to do is fun.
- [ ] 3. **Solo loop.** Fry to nest, Crumbs, Lift upgrade, first hot dog.
- [ ] 4. **The chase.** The Vendor catches careless birds and misses careful ones. Squawk pulls him away.
- [ ] 5. **Two birds.** Two-player test server. Lift the pizza together, both paid in full.
- [ ] 6. **Phones.** Private publish, two phones, touch buttons usable.
- [ ] 7. **Gate 1.** Five testers, 15 minutes, no instructions.

## Status

The six scripts in `src/` are a first draft that has not been run. Expect errors on the first playtest. Milestone 2 starts with installing them and fixing what the console reports.

Related: [[Architecture]], [[Playtest Checklist]], [[Tuning Log]], [[Roadmap]]
