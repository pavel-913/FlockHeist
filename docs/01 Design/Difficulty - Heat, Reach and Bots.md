# Difficulty: Heat, Reach and Bots

Written 3 December 2026, after Pavel's solo playtest: "the game seems a bit easy". Builds on [[Match Mode Design]], [[Loot, Spawns and Banking]] and [[Soft Launch Scope and Update Plan]] (bots are a soft launch must-have).

**Status:** designed, not built. All numbers are starting values in Config, to be tuned in playtests.

---

## 1. Why it feels easy

- **Solo is missing the main difficulty:** other birds. With no rivals, nobody raids you and nobody contests your loot.
- **Height is safety.** Humans can't reach the air, so grab-and-climb always works.
- **Nothing escalates.** The tenth theft is as easy as the first.

**Rule for every fix: difficulty rises with greed.** The first minute and the plaza fries stay easy. Big loot, rare loot, raids and high heat are where it gets hard.

---

## 2. Heat

Each bird has a **heat** value, 0 to 100, kept by the server and reset at match start.

### Gaining heat

| Action | Heat |
| --- | --- |
| Grab food a human guards (cart, cafe, picnic, cake) | +20 |
| Steal from a snacker's hand | +15 |
| Get swatted by a human | +10 |

Raids and pecks don't add heat. Heat is about the humans, not other birds.

### Losing heat

- **-4 per second** once you carry nothing and no human has chased you for 3 s.
- **Twice as fast while hiding in leaves.**
- No cooling while carrying.

### What heat does

| Heat | Level | Effect |
| --- | --- | --- |
| 0 to 39 | Calm | Humans as now |
| 40 to 69 | Wary | Startle 0.8 to 0.5 s, chase time 9 to 12 s, give-up distance 95 to 120 studs |
| 70 to 100 | Wanted | As Wary, plus: **a guard who spots you whistles and every human within 60 studs joins the chase**; the hawk and the seagull pick you first |

### On screen

A small three-step indicator beside the score: empty when Calm, yellow when Wary, red and pulsing when Wanted. A whistle sound and a short danger toast the first time you hit Wanted in a match ("The park is after you!").

---

## 3. Reach: humans swing upwards

Guarding humans (Vendor, Chef, Guard, Camper) get an **upward swing**: a broom, a rolled newspaper, a ladle, a hat. It reaches up to **8 studs above the human's head** (about 17 studs off the ground).

- Same 0.4 s wind-up and threat icon as the ground swat, so it can be dodged.
- Same result: knocked about, cargo dropped, a pigeon scattered. Mild: nobody is hurt.
- Snackers don't swing up; they flail as now.

Hovering just above guarded food is no longer safe. You have to commit: dive in, grab, get out.

---

## 4. Bots

### Purpose

A lone player always has rivals to raid and rivals who raid them. Bots must be **beatable, a little silly, and worth robbing**, not smart.

### Rules

- **Fill to 6 birds** per server when there are fewer players (Config.Bots.FillTo). When a player joins, a bot leaves at the next match start.
- A bot owns a nest spot like a player and shows under its name only, in the standings and everywhere else, with no bot mark (Pavel, 2026-12-04: nobody cares whether a bird is a bot), and silly names ("Pidge", "Gary", "Crumbs McGee").
- **Bots follow every player rule:** Lift, carry speed, grab time, land to bank, lock only at their nest, heat, humans, hawk. **No hidden bonuses, no loot or Crumbs from nothing.**
- They don't earn XP or Feathers, and their results don't count for quests.

### One state machine, three personalities

States: **Gather** (fly to food, grab, fly home, land, bank), **Raid** (fly to a nest, lift a trophy, fly home), **Defend** (return home when raided and peck the raider), **Flee** (from a chasing human, the hawk or a pecker; prefers leaves), **Perch** (short rests).

| Personality | Gather | Raid | Defend | Style |
| --- | --- | --- | --- | --- |
| **Greedy** | 80% | 5% | 15% | Goes for heavy and rare loot, rarely locks: a rich nest worth robbing, and often in the top 3 to show new players a target |
| **Opportunist** | 50% | 40% | 10% | Raids nests whose owner is far away and that aren't locked; flees when chased |
| **Coward** | 70% | 0% | 30% | Gathers near home, locks after every bank, hides in leaves at the first danger |

### Flying

- Reuse the hawk and seagull flight code.
- A waypoint graph along the avenues, axis paths, quarters and nest lines. A bot flies straight when a raycast shows the way is clear, otherwise along waypoints.
- Stuck for more than 3 s: re-route through the nearest waypoint. **Never teleport;** it looks broken.

### Keeping them beatable

- Reaction delays of 0.5 to 1.2 s before changing state.
- Small mistakes: sometimes picking the wrong food, a late dodge, giving up a chase early.
- Target: a new player finishing a few matches beats the bots most of the time; the Greedy bot often places in the top 3.

### Test gate

The soft launch's **solo test**: one player alone with bots enjoys a full match.

---

## 5. Build order

1. Heat and the upward swing (small, fast to test).
2. Bots.
3. The HUD heat indicator, once heat exists.

---

## 6. What to check in the playtest

- Does heat make you change how you steal (bursts, hiding to cool off), or just feel like punishment?
- Is Wanted exciting or unfair? How often do players reach it?
- Does the upward swing make guarded food a real challenge without making it impossible?
- Solo with bots: do you get raided, do you raid back, do you enjoy a full match?
- Are the bots beatable but not pushovers?
