---
tags: [design, ui]
updated: 2026-11-30
---

# Flock Heist: UI Design Spec

Copied from the planning project on 30 November 2026. Mockups: https://claude.ai/artifact/T7U8FSp5EAY8WUwstkXu9H (exported boards, if any, are in `art/ui-mockups/`). Builds on [[Match Mode Design]]. Not yet tested on a phone; the playtest decides.

## 1. Rules

1. The 3D lip means you can press it. Nothing else gets a lip.
2. Yellow means "tap me" or "this is you". Red is only for danger.
3. One toast at a time, top centre: danger first, then reward, then hint. Headline only; show the instructional second line the first three times, then drop it.
4. The big number is the score (Crumbs earned this match). Spendable Crumbs sit on the Upgrades button.
5. Grab and Drop appear only when they can be used, always in the same spot.
6. Phone budget: 7 things always on screen, 12 at the busiest moment. A new feature has to replace or reuse something.
7. No text under 13 px on a phone. Touch targets at least 44 px.
8. Keep clear of Roblox's own controls: the menu button top left, the move stick bottom left, the chat window on PC.

## 2. Style

| Token | Value | Use |
| --- | --- | --- |
| Charcoal | `#1E1E24` | Outlines, text, HUD plates |
| Cream | `#FFF4E0` | Panels, secondary buttons, hint toasts |
| Yellow | `#F5B323` | Primary buttons, "you", progress |
| Amber | `#D98312` | Lip under yellow buttons |
| Red | `#D03A2F` | Danger (lip `#96231B`) |
| Green | `#4FAE8E` | Income, success, protected (lip `#316874`) |
| Blue | `#6FB3FF` | Stamina |
| Grey | `#B9B4A8` | Disabled, cooling down (lip `#8F8A7F`) |

- Font: Fredoka One.
- Sizes: outlined numbers 20 to 28 px (score, rank, timer, podium only); headings 22 px bold; labels and toasts 15 px bold; body 13 px.
- Button: two layers (face plus darker lip), 3 px charcoal outline, 12 px corners.
- Info chip: flat charcoal at 74% opacity, 12 px corners, no outline, no lip.
- Panel: cream, 3 px outline, 16 px corners.
- Toast: flat, 2 px outline. Cream hint, green reward, red danger.

## 3. Phone HUD layout

| Zone | Always shown | Shown only when needed |
| --- | --- | --- |
| Top left | Score chip: rank, Crumbs earned, income per second. Tap for the top 5 | |
| Under it | Upgrades button with spendable Crumbs. Lock button | |
| Top centre | Nothing | One toast or warning |
| Top right | Minimap with the timer under it | Order Up chip ("pays x3") |
| Around the bird | Nothing | Nest pointer, threat pointer, stamina ring, loot label |
| Bottom right | Flap (largest), Dive, Squawk | Grab or Drop |

- Upgrades is yellow only when something is affordable, cream otherwise.
- Lock has three states: Ready, Protected with seconds left (green), Recharging with seconds left (grey). During a raid it turns red, and the raid banner is also a lock button.
- Drop shows the icon of the food you carry, so Grab and Drop never look alike.
- Minimap shows only you, your nest, rare spawns and a tracked thief.
- Stamina is a ring beside the bird, hidden when full, red under 25%.
- Lift is not on the HUD when idle. It appears on food you cannot carry ("Need 8 more Lift") and in the Upgrades panel.
- The space left of Dive is for the Peck button.

## 4. Raiding sequence

1. Open nest: a label shows the owner and the nearest trophy with its income; Grab appears.
2. Locked nest: "Locked for 12s"; no Grab.
3. Grabbing: a progress bar on the label; the button reads "Hold".
4. Getting away: toast "Got it! Fly it home", nest pointer, Drop button with the trophy.
5. Victim: red banner "Burger stolen! Tap to track SkyBandit".
6. Tracking: a target marker on the minimap and a pointer beside the bird.
7. Revenge: toast "Revenge! Fly it home".

## 5. First-minute sequence

Each step is triggered by the previous action, not by a timer.

1. Spawn: "Steal food. Grow your flock!" with a pointer to the nearest food.
2. First grab: "Tap Grab!" with a dashed ring around the Grab button.
3. First delivery: "Land on your nest!" with the nest pointer and the landing ring ([[Loot Spawns and Banking]]).
4. First income: "Your food earns Crumbs!" and the income pill turns yellow.
5. First upgrade: "Recruit a pigeon!" with a dashed ring around the Upgrades button.

## 6. PC keys

Space flap, Ctrl dive, E grab and drop (one contextual key), Q squawk, L lock nest, U upgrades, R peck, Esc close.

## 7. Open items

- PC HUD needs the phone layout applied.
- Not designed yet: match start and joining late, bird picker, event announcements, settings.
- Zxgly UI packs and the pack-derived icons: no licence found. Don't ship pack images until the terms are checked.

Related: [[Match Mode Design]], [[Architecture]]
