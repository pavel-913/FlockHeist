---
tags: [design]
updated: 2026-12-02
---

# Loot, Spawns and Banking

Written 2 December 2026 after the first hand-play of layout v2. Builds on [[Match Mode Design]] and [[Pigeon Park Layout v2]]. Inspired by Steal Or Die, where rarer loot pays more but slows you down.

**Status:** built on `experiment/match` (2 December 2026, cloud version 158), not yet hand-played. All numbers are starting values for playtests. See [[2026-12-02]] (session 6).

---

## 1. Jump and take off

**Problem:** on the ground, Space starts flight, so a bird can't hop or walk and jump.

| Input on the ground | Result |
| --- | --- |
| Tap Space / Flap | A small hop, then back to walking |
| Hold Space / Flap for 0.25 s, or press again during the hop | Take off |
| In the air | Unchanged: each press is a flap |

Both habits work: people who hold to fly and people who double-tap.

---

## 2. Land to bank

**Problem:** flying through the nest at full speed banks the loot, so the end of a chase has no moment of tension.

**Rule:** loot banks only when a carrier **lands on their nest**. After 0.4 s on the nest it is placed automatically, with no button press.

- The landing is the commitment: a chaser who arrives in time can still peck the loot away. Defenders' longer peck reach at the nest matters more.
- Heavy co-op loot: one carrier landing on their own nest is enough, and every carrier is paid as now.
- While carrying, the nest shows a clear landing ring so players know where to set down.

---

## 3. Value by weight and rarity

What already exists: Weight decides how much Lift an item needs, and carry speed drops as Weight approaches your Lift. Heavier is already slower. What's new: **value scales with weight, and every spawn rolls a rarity**, so the decision every trip is "safe and small, or slow and rich".

### Bank value

Roughly 5 x Weight^0.9, rounded:

| Item | Weight | Base value | Note |
| --- | --- | --- | --- |
| Fry | 1 | 5 | Reliable starter |
| Bread | 1 | 4 | Bread Lady event |
| Soda six-pack | 2 | 9 | Fizz quirk |
| Hot dog | 3 | 13 | |
| Pretzel (new) | 5 | 21 | |
| Pizza | 6 | 25 | Loses slices |
| Watermelon (new) | 15 | 57 | Needs a big flock or a friend |
| Picnic basket (new) | 25 | 91 | Needs a big flock or a friend |
| Wedding cake | 40 | 140 | Fragile, needs co-op |

The three new items are grey-box shapes until the food art exists. They fill the gap between pizza and cake: big enough to be a decision, not yet a server-wide heist.

### Rarity roll on every spawn

| Rarity | Chance | Value | Look |
| --- | --- | --- | --- |
| Common | 85% | x1 | Plain |
| Shiny | 10% | x1.5 | Sparkles |
| Golden | 4% | x2 | Gold with a glow |
| Rainbow | 1% | x4 | Rainbow trail; announced to the server when banked |

The announced plaza rare spawns stay as they are. Trophy income is unchanged for now: the friend test's active-versus-passive split decides whether it needs tuning.

---

## 4. Random spawns: exploration over memory

**Problem:** with fixed spawns, players learn the map and fly the same route every match.

- **About 50 spawn points** spread across the park, each tagged with its quarter and a size (small, medium, large; large points are open lawn or tables, for heavy items). About a third are **hidden spots**: under tables, in bins, under the bridge and awnings, in the grove. Finding them means flying low and looking.
- **About 20 loose items** on the map at once. When one is taken, a new one appears at a random free point after a short delay, never at the same point.
- **Balanced by quarter:** each quarter gets about the same share, so no nest is lucky.
- **Quarter flavour:** item types are weighted by quarter. The cafe market leans to pizza and soda, the grove picnic to hot dogs and the basket, the bandstand lawn to big items.
- **Guarded posts stay put**, because the humans are the posts, but their stock varies: the cart might hold hot dogs or a pretzel.
- **The plaza fries stay fixed**, so new players always find food in their first minute.
- **Signals, not a map:** the minimap does not show ordinary food. Shiny and better items sparkle and can be seen from a distance, so exploring has cues.

---

## 5. What to check in the playtest

- Do players hop and walk on the ground, or still take off by accident?
- Does landing to bank create tense finishes, or just feel slow?
- Do players go for heavy and rare items, or always grab the nearest small one?
- Do players explore, or camp the plaza fries?
- Does any quarter or nest end up with more food than the others?
