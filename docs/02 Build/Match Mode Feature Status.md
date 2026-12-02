---
tags: [build, match]
---

# Match Mode feature status

Every feature built on branch `experiment/match` (and what it kept from `experiment/raid`), as of 2026-12-01, cloud place version 112. Design: [[Match Mode Design]]. How each works: [[Architecture]].

**Tested** = seen working in a scripted Studio test (simulated players, driven by scripts and MCP input), with the session that shows it. **Not tested** = built, never seen running. Nothing here has had a hand-played test by real people yet.

## Match loop and scoring

- 10-minute match, 25 s break, repeat: **tested** (session 14)
- Match start reset (Crumbs, score, stat levels, trophies, locks, shields, revenge marks, respawn on nest): **tested** (14)
- Score = Crumbs earned this match; spending never lowers it: **tested** (14)
- Leader crown over the leader's head, moves on a lead change: **tested** (14)
- Late joiner catch-up (half the median score, once per match): **tested** (14, 15)
- Late joiner's 60 s join shield: **tested** (14)
- No orders, rares or seagull attacks during the break: **tested** (15)
- Calm opening (no Order Up or seagull for the first 30 s): **tested** for Order Up (19); seagull **not tested** (same check)

## XP, awards and saving

- XP per match: place + finish + per bank + per raid, only with a score above 0: **tested** (14)
- XP saved to the profile and loaded in a new session: **tested** (14)
- Crumbs, stats and trophies no longer saved or loaded: **tested** (14)
- Awards: Top Pecker, Biggest Heist, Biggest Flock (+10 XP each): **tested** (18)
- Award Master Thief: **not tested** (shares the code path)
- Failed profile load kicks the player: tested on `experiment/raid` (12) only; **not tested** in match mode

## Match arc (timeline)

- Event schedule 2:00 / 4:00 / 6:00 / 8:00 / 9:50, cancelled at the match end: **tested** (18)
- 2:00 rare and mid-match rares spaced away from events: **tested** (19)
- World event Bread Lady (walks to the bench, 40 bread pieces over 60 s, 1 in 10 Golden): **tested** (scripted, 2 December)
- World event Hawk (shadow and screech warning, slow-turning dive, catch tumbles and stuns, hedge arch is cover): **tested** (scripted, 2 December). Not seen: a catch while carrying loot, a real player dodging the dive
- World event Rainstorm (humans shelter and ignore theft): **tested** (18). Out of the random pool since 2 December; `/event rain` still runs it
- Pest Control at the leader's nest (R6 exterminator walks in, lock and shields off, dodgeable nets, the leader first when in range, 3 s cage): **tested** (scripted, 2 December). Not seen: the leader picked over a nearer bird (needs two players), pigeon loss (the test bird had none), loot drop, pecking him
- Golden Hour (Crumbs x2 from banking only, every lock and post-raid shield off, late-join shield kept, rare every 30 s, golden light, own music): **tested** (scripted, 2 December)
- Event toasts (top centre, danger, reward, hint) with fanfare, 10 s countdown with ticks, crown ding: **tested** (scripted, 2 December). The centre banner was removed
- Studio debug jump `/event <name>`: **tested** (2 December)
- Countdown on a phone: **not tested**

## Combat (Peck)

- Peck (R, gamepad R1, Peck button): wind-up flash, dash, server-judged hit: **tested** (16)
- Hit carrier drops loot and the pecker snatches it; dodge during the wind-up: **tested** (16)
- Peck cooldown: **tested** (16)
- Defender reach near your own nest: **tested** (17)
- Peck while carrying (knocks loot loose, no snatch): **tested** (17)
- Pecking drops your own join shield: **tested** (17)
- Peck button on a phone: **not tested**
- Streaks ("On a roll", glow, +10% per bank; ended by a peck or swat): **tested** (16)
- Shutdown bonus for pecking a bird on a roll: **tested** (16)
- Leader bounty (peck on the crown holder, raid on their nest): **tested** (16)
- Bounty pair cooldown (90 s per pecker and victim): **tested** for the leader bounty (17); for the shutdown bonus **not tested** (same gate)
- Event feed (raids, snatches, rare banks, crown changes, rolls, shutdowns), 4 lines, fading: **tested** (16)

## Nests, raids and progression (kept from `experiment/raid`)

- Player nests on spots with income multipliers; bank only in your own nest: **tested** (10, 11)
- Trophies earn income; raiding moves them to the raider's nest: **tested** (10, 11)
- Lock (L): blocks grabs, knocks a raider loose, recharges: **tested** (11)
- Post-raid shield (20 s): **tested** (10)
- Repeat-raid limit (90 s per raider and victim), cleared each match: **tested** (15)
- Revenge mark and revenge bonus: **tested** (11; the revenge toast again in match mode, 21)
- Insurance (victim gets 25% of a stolen trophy's Value): tested on `experiment/raid` (13); **not tested** in match mode
- Move nest (prompt, 60 s cooldown): tested on `experiment/raid` (11); **not tested** in match mode
- Rare spawns (Golden, Rainbow), rare banks and rare income: **tested** (11, 18)
- In-match upgrades: Lift, Speed, Stamina, Grip ("Keep loot"), reset each match: **tested** (14)
- Pigeons drawn per Lift level (cap 8 then "xN"), one flies off on a human swat: **tested** (14, 15)
- "Longer lock" upgrade: **not built**

## World (kept from Prototype 0)

- Flight, landing, banking, flap and dive: **tested** (sessions 3 to 5)
- Combined Lift carrying and full payouts to every carrier: **tested** (3, 4)
- Humans: chase, startle, swat, distraction by squawk, Snackers: **tested** (4, 7, 8)
- Seagull thief: **tested** (9); its calm-opening hold **not tested**
- Order Up: **tested** (8, 19)
- Cargo quirks: **tested** (7, 8)
- Abandoned loot returns home: **tested** (3)

## HUD and menus

- Top strip: score with rank, timer, Order Up: **tested** (29)
- Top 5 and your rank: **tested** (23, 29)
- Minimap with nests, leader, rares, your trophies: **tested** (14, 15)
- Action buttons (Flap, Dive, Grab, Squawk, Peck) on phone; key list on PC: **tested** (29, 31)
- Upgrades panel: rows on PC, tiles on phone, toggles on the Upgrades button and U: **tested** (30, 31)
- Phone Upgrades and Lock right of the stick ring, never firing from stick use: **tested** (31: 180 drags and taps, 0 fires)
- Toasts, the danger toast, tap-to-track a thief: **tested** (21, 23, 24)
- World labels: food tag with key cap, trophy tag with hold bar, nest tags, bird names, nest flag markers: **tested** (24, 27)
- Hold bar and Grab hold ring filling during a real press: **not tested**
- Swat-warning disc: **not tested** by eye (the screenshot tool skips it; runs without errors)
- Raid pointer while your nest is off screen: **not tested**
- Guide steps for new players, PC and phone: **tested** (21)
- Results: podium with birds standing still, your yellow plate, rewards panel with XP lines, Next match countdown, HUD hidden: **tested** (26, 31)
- Esc closing the Upgrades panel: removed in session 31 (Roblox opens its own menu on Esc)

## Not built

- Bots: none exist.
- Between-match menu, music, stone podium and laurels (art pass), "Longer lock" upgrade.
