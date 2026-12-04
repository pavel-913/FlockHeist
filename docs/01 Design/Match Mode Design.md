---
tags: [design, match-mode, experiment]
status: draft
updated: 2026-11-30
---

# Match Mode Design

Draft, 30 November 2026. Combines what worked in the browser prototype (matches, a score race, in-match upgrades, a permanent skill tree) with what already works in the Roblox build (flight, carrying, humans, raids, events). **If adopted, this replaces the open-world grind and the persistent-trophy parts of [[Direction Decisions]] and [[Progression Plan]].**

## 1. The idea

Short matches where every bird starts small, steals and raids to earn the most Crumbs, buys upgrades mid-match, and keeps permanent progress between matches.

| Layer | Lasts | What it holds |
| --- | --- | --- |
| The match | About 10 minutes | Crumbs (score and money), in-match upgrades, your nest and trophies, the leaderboard |
| Your bird | Forever | Bird Level, skill tree, species, cosmetics, achievements, collection |

## 2. One match

- **Start:** everyone gets a nest spot, 0 Crumbs, Lift 2, plus permanent perks. Short countdown.
- **During:** steal, bank (instant Crumbs plus a trophy that earns per second), spend on in-match upgrades, raid other nests, chase events.
- **Score = total Crumbs earned this match.** Spending doesn't lower it. Live top-5 leaderboard; the leader wears a crown visible across the map.
- **End:** podium for the top three. Rewards: XP, Feathers, quest progress. 20 to 30 s intermission with results and a map vote.
- **Joining mid-match:** catch-up Crumbs (about half the current median) and a 60 s nest shield.

Matches fix the old problems: no AFK farming, fairness resets every 10 minutes, and every match has a story.

## 3. In-match upgrades (lost at match end)

| Upgrade | Effect |
| --- | --- |
| Recruit a pigeon | +1 Lift. A pigeon joins your flock and flies behind you, so flock size is visible |
| Speed | Faster flight |
| Stamina | Longer climbs |
| Grip | Chance to keep loot when a human swats you (never against players) |
| Nest lock | Longer lock or faster recharge |
| Trap | Sticky gum on your nest (later) |

Costs rise per purchase. A human swat scatters one recruited pigeon.

## 4. Match timeline

| Time | What happens |
| --- | --- |
| 0:00 | Start. Easy food everywhere |
| 0:30 on | Order Up every 60 s; seagull patrols |
| 2:00 | First announced rare spawn |
| 4:00 | Random world event: Bread Lady, rainstorm, hawk, health inspector, garbage day or leaf blower |
| 6:00 | Pest Control targets the leader's nest; others can loot it |
| 8:00 | Golden Hour: shields off, rare spawns every 30 s, all Crumbs x2 |
| 10:00 | End. Podium |

## 5. Minimap

Your nest, other nests in owner colours, the leader's crown, rare spawns and events, your stolen trophy while carried away, flockmates in team modes.

## 6. Permanent progress

- **Bird Level:** XP from every match. Three skill points per level up to level 20; node N of a branch costs N points (see [[Decisions]], 2026-12-04).
- **Skill tree:** permanent perks are small, so veterans win by skill, not numbers. Branches: Thief, Guardian, Hauler, Flock, Economy. Examples: grab 10% faster; lock lasts 5 s longer; start with Lift 3; first recruit free; +5% Crumbs from banking.
- **Species:** unlocked with Feathers, picked in the lobby, one ability each.
- **Also:** collection, achievements and titles, daily and weekly quests, seasons.

| Currency | Earned | Spent on | Lasts |
| --- | --- | --- | --- |
| Crumbs | In a match | In-match upgrades; also the score | One match |
| XP | Every match | Bird Level and skill points | Forever |
| Feathers | Match rewards, quests | Species, cosmetic unlocks | Forever |
| Shinies | Quests, events | Cosmetics; sold for Robux | Forever |

## 7. Maps and modes

Maps: Pigeon Park, The Harbour, Night Market, The Airport, The Stadium.
Modes (after Classic works): Classic, Flock Wars (teams), Heist Night (co-op vs humans), King of the Perch, Golden Cake.

## 8. What carries over

| Keeps working | Changes | Dropped or later |
| --- | --- | --- |
| Flight, carrying, Weight and Lift | Stat ladder becomes in-match upgrades | Persistent trophies, offline nests |
| Humans, Snackers, swats, squawk | Saving stores the bird, not trophies | Raid Rating, insurance, anti-targeting |
| Seagull, cargo quirks, Order Up | Lift purchases become recruited pigeons | Migration |
| Nest spots, lock, raids, revenge | Rare spawns move to the timeline | Nest levels as a long grind |
| Sounds, celebration, knockback | Nest income only during a match | |

## 9. Monetization

Cosmetics (skins, flock trails, nest themes, podium poses, squawks), Feast for All, Server Festival, cosmetic season pass. Never sold: in-match upgrades, skill points, starting bonuses, species with power.

## 10. Build plan

Experiment branch from `experiment/raid`.

1. **Slice 1, the match:** round timer, reset, score, leaderboard, crown, podium, intermission, mid-match joining, in-match upgrades with visible recruited pigeons, minimap.
2. **Slice 2, the arc:** the match timeline events. **Built 30 November 2026** on `experiment/match`: 2:00 rare, 4:00 world event (Bread Lady or Rainstorm), 6:00 Pest Control, 8:00 Golden Hour, the final countdown, banners and sounds, and end-of-match awards. Not built yet: Order Up and the seagull starting at 0:30, the other world events (hawk, health inspector, garbage day, leaf blower), map vote. See [[Architecture]] "How the match arc works".
3. **Slice 3, permanent progress:** Bird Level and XP, one skill branch, then species.

Playtest after each slice. Slices 2 and 3 only if slice 1 is fun.

## 11. Combat

Birds compete directly, not only through raids. Numbers live in `Config.Combat`.

- **Peck** (R, or the Peck button on phones), anywhere on the map. A 0.25 s wind-up (the bird leans back and flashes) is the tell, then a short dash forward. It hits any bird within 7 studs of the beak at the end of the dash; get out of range during the wind-up to dodge. 4 s cooldown. A miss shows a "whiff".
- **Hit a carrier:** the loot drops, the victim is dizzy for 1 s with a small knockback, and the pecker can grab it at once. **Hit an empty-clawed bird:** small knockback only.
- Grip never helps against a peck. The 60 s late-join shield also blocks pecks. Near your own nest a peck keeps the old defender reach.
- **Event feed** under the leaderboard: nest raids, snatches by peck, rare items banked, crown changes, shutdowns. Four lines at most, each fading after 6 s.
- **Streaks:** bank three times within 60 s without being pecked or swatted and you are **On a roll**: a glow, +10% Crumbs on every bank and a feed line. A peck or a swat ends it. Pecking a bird on a roll is a **shutdown**: 50 Crumbs and a feed line.
- **Leader bounty:** pecking the crown holder pays 25 Crumbs; banking a trophy stolen from the leader's nest pays +25% of its Value.
- Every bonus is Crumbs, so it counts toward the score. Combat is bird against bird and stays Mild: knockbacks and dizziness, never harm.

Related: [[Raid Mode]], [[Direction Decisions]], [[Progression Plan]]
