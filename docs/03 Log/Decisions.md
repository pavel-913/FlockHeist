---
tags: [log, decisions]
updated: 2026-11-29
---

# Decisions

Choices that would be costly to reverse, newest first. Copy the [[Decision]] template for a new entry.

## 2026-11-29: Trophies leave the server with their owner

**Decision:** A player's trophies are saved with their profile. When they leave, their nest and every trophy on it leave the server with them; when they join, the trophies are rebuilt on whatever free nest spot they get. A trophy stolen while its owner is online belongs to the thief once banked, and stays theirs across rejoins.
**Why:** Offline raiding would let players lose progress while they cannot defend it, which feels unfair and drives people away. Saving only spot-free data (loot id and rarity) also means nests never need a fixed home.
**Trade-off:** A rich player can log off to protect their hoard, and there are fewer targets in quiet servers. A trophy in a raider's claws when its owner leaves is lost to the owner.

## 2026-11-29: Save progress with ProfileStore

**Decision:** Player saves use ProfileStore 1.0.3 (loleris, Apache 2.0), copied into `src/ServerStorage` from the official repository at a pinned commit. The store name lives in `Config.Data.StoreName`; a failed load kicks the player instead of starting them blank.
**Why:** Session locking and safe retries are hard to get right by hand, and lost saves are the fastest way to lose players. Pavel approved the dependency.
**Trade-off:** Saved data is shaped by its template; renaming or removing fields later needs a migration. Moving off ProfileStore later means converting every save.

## 2026-11-29: Paid items may never affect raiding or defending

**Decision:** Nothing sold for Robux may change raiding or defending: no extra locks, longer shields, stronger swats, faster nest moves, more income per trophy, revenge bonuses or protection from raids.
**Why:** Raids are player against player. Anything bought that tilts them is pay-to-win against another person, which is worse than the existing "no pay-to-win" rule for solo stats, and it would kill trust in the raid loop.
**Trade-off:** Raid mode can only be monetised with cosmetics (nest decorations, trophy stands, raid emotes) or convenience that does not touch the contest. Applies to any future species, items or passes.

## 2026-11-29: Raid mode: nests spread across the map with risk and reward spots

**Decision:** Player nests sit on 8 landmark spots across the park instead of around the Big Tree. High, far spots earn x0.8 to x0.9 income; low spots near food earn x1.2 to x1.3. Players start on a random free spot and can move to any free one (60 s cooldown), taking their trophies with them.
**Why:** Nests bunched on one tree made raids trivial and the map flat. Spread-out spots turn the park into the board: every bird chooses between safe-and-slow and exposed-and-rich, and raiders have routes to plan.
**Trade-off:** More flying between nests, and the layout is fixed in Greybox code. A bad spot can feel unfair; the move prompt and the multipliers are the levers.

## 2026-11-29: Experiment: player raids

**Decision:** On the `experiment/raid` branch, every player gets a nest, and banked loot stays there as a trophy that earns Crumbs per second. Other birds can steal trophies with the normal Lift rules. Nests are shielded for 60 s after the owner joins and 20 s after each raid, and the owner can swat intruders. `main` is untouched.
**Why:** Pavel's hand tests found the solo loop repetitive. Raids add a reason to come back (income), something to protect, and stories between friends, using systems that already exist: carrying, Lift, swats and alerts.
**Trade-off:** This reverses "Humans are the victims, not other players" for the experiment, which risks griefing. Shields, swats and the rule that re-banking a trophy pays nothing are the safety valves. Merge only if the friend test prefers it to `main`. The cloud place holds the experiment from version 19 on; version 17 is the last pre-raid save.

## 2026-11-29: Friend test decides keep or pivot

**Decision:** If friends laugh and want more in the friend test, keep building Flock Heist. If they are bored too, stop and move to Creature Movers, keeping the flight controller, carrying and human AI.
**Why:** Pavel's own hand tests after fun pass 1 ("still boring") and fun pass 2 ("it's repetitive, I don't think I would play more") were negative. One more fun pass without outside players would be guessing.
**Trade-off:** One small test decides the project. The code is kept either way, so a pivot loses the theme and park, not the systems.

## 2026-11-29: Birds start with Lift 2

**Decision:** `Lift.Base` is 2, not 1.
**Why:** At Lift 1 a fry (Weight 1) crawled at the minimum carry speed of 0.35, which made the first minute feel heavy. At Lift 2 a fry flies at full speed, and a hot dog (Weight 3) still needs one upgrade, so the upgrade still has a clear first goal.
**Trade-off:** The first upgrade now costs 40 Crumbs (20 × current Lift), which is 8 fries, up from 4. Two fresh birds have combined Lift 4, which still cannot lift a pizza (Weight 8). Every Weight and price is measured against a base of 2 from now on.
**Update, session 6:** pizza Weight lowered from 8 to 6, so two birds at Lift 3 can lift it together and neither can alone. The reasoning above still holds.

## 2026-11-29: Humans startle, then wind up before a swat

**Decision:** A human who spots a theft freezes for `Human.StartleSeconds` (0.8 s). Every swat starts with a `Human.SwatWindupSeconds` (0.4 s) wind-up: he leans back and shows "SWAT!", and the swat lands only if the bird is still in range when it ends. A miss shows "huh?" and still costs the full cooldown.
**Why:** Before this, a bird grabbing loot next to the cart was swatted on the first frame. The plan says the Vendor should catch careless birds and miss careful ones, and that needs a readable tell and a moment to react.
**Trade-off:** Unguarded-feeling theft is easier. Balance with ChaseSpeed, SwatRange and the two timers, not by removing the tell.

## 2026-11-29: Distracted humans never swat

**Decision:** A human lured by a squawk walks to the squawker but cannot swat anyone until the distraction ends.
**Why:** If squawking got you swatted, the squawk would punish the teamwork it exists for.
**Trade-off:** A squawking bird is completely safe for `Human.DistractSeconds`. The cooldown and radius are the levers if that is abused.

## 2026-11-29: A squawk does not distract the human you are robbing

**Decision:** `onSquawk` skips any human who guards loot the squawker is holding.
**Why:** The squawk is a decoy for a teammate's theft. Letting a thief squawk away their own pursuer would make the chase meaningless solo.
**Trade-off:** Solo players cannot use the squawk to escape. It only helps a group.

## 2026-11-29: This folder is the single home of the project

**Decision:** `D:\Projects\Roblox\Flock Heist` holds the place file, the source in `src/`, the notes in `docs/` and Claude's instructions in `CLAUDE.md`. `docs/` is opened in Obsidian as its own vault.
**Why:** Claude Code reads `CLAUDE.md` and the notes from the folder it runs in, and it is the client connected to Studio.
**Trade-off:** The original design document lives on as a Claude doc. The vault notes are the working copy from now on.

## 2026-11-29: `src/` is the source of truth, not Studio

**Decision:** Scripts are edited in `src/` first and then pushed to Studio.
**Why:** Files can be diffed, reviewed and versioned. Studio alone cannot.
**Trade-off:** Two copies must stay in step. Claude does both in the same change.

## 2026-11-29: Carrying is faked, not simulated

**Decision:** The server anchors cargo and eases it toward the carriers' average position. Ropes are visual only.
**Why:** Real rope physics with many players on different connections is unstable, and carrying is the whole game.
**Trade-off:** Cargo does not swing. Add fake sway later if it feels stiff.

## 2026-11-29: Every carrier gets the full payout

**Decision:** Rewards are never split between carriers.
**Why:** A split makes each extra bird cost the others. Full payouts make strangers help by default.
**Trade-off:** Big groups earn fast. Balance with Weight and price, never with a split.

## 2026-11-29: Humans are the victims, not other players

**Decision:** Stealing targets NPCs. Player-versus-player theft is limited to opt-in trophies.
**Why:** The popular steal games let players ruin each other's sessions. This keeps the loop without the grief.
**Trade-off:** Less rivalry. Brag Perch raids cover it for players who want it.

## 2026-11-29: Three ideas adopted from the second concept list

**Decision:** Cargo with personality, snack fusion and daily park disasters go on the backlog after Gate 1.
**Why:** Each multiplies existing content without new systems.
**Trade-off:** None yet. They are not scheduled.

## 2026-11-29: Build Flock Heist

**Decision:** Flock Heist was chosen from eight concepts, and kept after reviewing seven more.
**Why:** It is the only one where friends change what is physically possible, and one person can build it.
**Trade-off:** If it misses its targets after two tuning passes, Creature Movers reuses the carrying code.

Related: [[Market Notes]], [[Roadmap]]
