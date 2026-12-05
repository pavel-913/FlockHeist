# Chick Mode Design

Written 5 December 2026. Builds on [[Match Mode Design]], [[Loot, Spawns and Banking]] and [[Difficulty - Heat, Reach and Bots]]. Idea 1 from [[Big Moves - 41 Game-Shaping Ideas]].

**Status:** built behind `Config.Chick.Enabled` (off) on 5 December 2026, bot-soaked, not hand-played. See section 11 for what was built and where it differs. If it loses the comparison in section 8, the switch stays off and nothing else changes.

**The pitch:** steal snacks from humans and each other to raise the fattest chick.

---

## 1. Why

| Problem today | What chick mode does about it |
| --- | --- |
| The goal takes a paragraph to explain (Crumbs, trophies, income) | "Fattest chick wins" is one sentence |
| Trophy income compounds, so an early lead can run away (the snowball risk) | No passive income. A lead only grows by more stealing |
| The score is a number in a corner | The score is the size of a chick anyone can see from across the park |
| Nothing explains why birds steal food | They have a baby to feed |
| Nothing to own between matches | The chick is the hook for a later collection (out of scope here) |

**What success looks like:** in a friend test, players understand the goal without help, raid at least as often as in the current mode, and prefer this version when asked.

**What would make it a failure even if it works:** raids become rare because nests are usually empty, or a new player's first bank feels like nothing happened.

---

## 2. Approaches considered

| Approach | How eating works | Verdict |
| --- | --- | --- |
| A. One at a time, fixed speed | The chick eats items in a queue | Rejected. Either it eats so fast there is never anything to raid, or so slowly that every good player hits the same ceiling |
| **B. Everything at once, bigger takes longer** | Each item on the plate has its own timer, longer for more valuable food | **Chosen.** No ceiling on score, small food is safe quickly, and big food stays exposed long enough to be worth raiding. It fits the rule "difficulty rises with greed" |
| C. Banked is safe, raid the carrier only | Food scores the moment it lands | Rejected. It removes nest raids, which is the part that tested as fun |

Pavel approved the direction on 5 December. The numbers and rules below are my calls and are marked as starting values.

---

## 3. Rules

### The plate

1. Banking is unchanged: land on your nest for 0.4 s and the food is placed. In chick mode the nest is called the **plate**.
2. **Banked food gives no Crumbs yet.** It scores when the chick swallows it.
3. Every item on the plate has its own eat timer and can be stolen until the timer ends. Raiding works exactly as now: same hold-to-grab, same lock, same shields, same tracking and revenge mark.
4. The item shrinks while it is being eaten, so a raider can see from a distance what is fresh.
5. **Stolen food starts again.** When a thief banks it, the timer restarts at full on the thief's plate.

### Eat time

`seconds = 8 + 0.8 x value`, capped at 120.

| Item | Value | Seconds on the plate |
| --- | --- | --- |
| Fry | 5 | 12 |
| Soda six-pack | 9 | 15 |
| Hot dog | 13 | 18 |
| Pretzel | 21 | 25 |
| Pizza | 25 | 28 |
| Watermelon | 57 | 54 |
| Picnic basket | 91 | 81 |
| Wedding cake | 140 | 120 |

Value includes rarity, so a Golden pizza (50) takes 48 seconds.

**The first bank of the match is swallowed at once,** so a new player sees the chick eat and grow straight away.

### Score

- **Score = Crumbs the chick has swallowed.** The HUD keeps the Crumb icon and the big number.
- Trophy income is off in chick mode.
- Multipliers are fixed at the moment of banking and paid at the swallow: Order Up x3, Golden Hour x2.
- Any instant raid reward that exists today, such as the revenge bonus, stays and goes straight to the score.
- Spendable Crumbs work as now: you can spend what the chick has swallowed, and spending never lowers the score.

### The final whistle

**At 10:00 every chick gulps everything on its plate at once.** Whatever is on your plate at the whistle is yours. Food still in the air counts for nobody.

This keeps the last minute worth playing: a bank or a raid at 9:58 still counts.

### The chick

- One per nest, beside the landing spot. It never blocks landing, banking or grabbing, and nothing collides with it.
- **Size shows score:** from 2 studs to 8 studs across, growing with the square root of the score, so early growth is visible and late growth doesn't fill the map.
- Placeholder art: a grey ball with two eyes. Real art comes later.
- It cheeps when the plate has been empty for 20 seconds, and gulps with a small pop when it swallows.

### Unchanged

Flight, carrying, Weight and Lift, humans, heat, the hawk, Pest Control, the seagull, cargo quirks, random spawns, the lock, shields, pecking, in-match growth (shop or wild pigeons, whichever is on), the minimap and the match timeline.

- **Pest Control** still opens the leader's nest. In chick mode that exposes the leader's plate, not what the chick has already eaten.
- **Late joiners** get their catch-up as a chick that starts pre-fed.
- **Bots** follow the same rules with no special handling. Their raid targets are plate items.

---

## 4. Config

All numbers live in `Config.Chick`.

| Value | Start | Meaning |
| --- | --- | --- |
| `Enabled` | false | The switch. Read at match start |
| `EatBaseSeconds` | 8 | Eat time for food worth nothing |
| `EatSecondsPerValue` | 0.8 | Extra seconds per Crumb of value |
| `EatMaxSeconds` | 120 | Cap |
| `FirstBankInstant` | true | First bank of the match is swallowed at once |
| `ShrinkTo` | 0.4 | Size of an item just before the gulp, as a share of full size |
| `GulpAllAtWhistle` | true | Plates count at the final whistle |
| `LeaderEatMultiplier` | 1.0 | Above 1.0 the leader's chick eats slower. Off for now; a comeback lever to try later |
| `MinSize`, `MaxSize` | 2, 8 | Chick size in studs |
| `FullSizeScore` | to be set | The score at which the chick reaches full size. Claude Code sets it from recent match scores |
| `HungryAfterSeconds` | 20 | Empty-plate time before the chick cheeps |

---

## 5. Interface changes

Small, and only while chick mode is on.

| Place | Now | Chick mode |
| --- | --- | --- |
| Under the score | Income per second, green | Plate count: a plate icon and the number of items waiting |
| Trophy tag (nearest item in grab range) | Icon, name, income | Icon, name, and a ring showing eat time left |
| First-minute hint, step 4 | "Your food earns Crumbs!" | "Your chick is eating!" |
| Results | Score | Same number. Chicks on the podium come with the real art |

Everything else in [[UI Design Spec]] stays as it is.

---

## 6. What to log

For each player, each match:

- Value banked, value swallowed, value lost from the plate to raiders, value gained by raiding.
- Raids attempted and raids completed.
- Average number of items on the plate, sampled every 10 seconds.

Server-wide: raids per match, and the share of matches where the leader at 5:00 also wins.

The same numbers should be logged with the switch off, so the two modes can be compared.

---

## 7. Risks

| Risk | Sign in the test | First thing to try |
| --- | --- | --- |
| Plates are usually empty, so raids dry up | Fewer raids than the current mode; average plate count under 1 | Raise `EatSecondsPerValue` |
| The lock covers most of an item's time on the plate | Players lock after every bank and are never raided | Shorten the lock in chick mode only |
| Banking feels flat without instant Crumbs | Players ask "did that work?" | A stronger chew animation and sound at the moment of banking |
| In-match upgrades arrive later, because Crumbs come at the swallow | First upgrade happens much later than today | Lower `EatBaseSeconds` |
| The chick gets in the way on tower nests | Failed landings, blocked grabs | Move the anchor; it has no collision by design |
| Still no comeback from far behind | The 5:00 leader nearly always wins | Try `LeaderEatMultiplier` at 1.25 |

---

## 8. How it gets decided

1. Hand-play one full match in each mode, solo with bots.
2. Friend test: one match in each mode, alternating which goes first between groups.
3. Compare the logs from section 6 and ask which version they would play again.

Chick mode is adopted only if it wins step 3. If it does, [[Match Mode Design]] gets updated and cravings, snack powers and the collection follow.

---

## 9. Left to the builder

- Where the chick sits on each nest shape.
- How the shrink is done without breaking the pizza-slice and cake-quality quirks.
- How nest capacity behaves, since items now leave the plate by themselves. Keep the current limit and report how it works.
- Sounds: use placeholders and put the IDs in Config.

---

## 10. The Claude Code prompt

Paste this into Claude Code in the project folder.

````
Use the team. This task adds a new scoring mode behind a switch. With
the switch off, the game must behave exactly as it does now.

CONTEXT
I'm testing a different goal for the match: every nest has a chick,
banked food sits on the nest until the chick eats it, and the fattest
chick wins. I will play one match with the switch on and one with it
off and compare. I have Claude for only one more week, so I need to be
able to tune this later from Config and the admin panel without
editing scripts.

STEP 1. LOOK FIRST (main session, before delegating)
Read CLAUDE.md and the code for banking, trophies, trophy income,
raids, the lock, Golden Hour, Order Up, late-join catch-up, bots and
the results screen. Then tell me, in 12 lines or fewer:
1. STATUS SNAPSHOT: which of these are built, and which Config switch
   controls each: data saving, Bird Level and XP, wild pigeons, the
   upgrade shop, the stamina-as-boost change, end-of-match awards,
   analytics events.
2. How you will map the spec below onto the existing trophy code.
3. Anything in the spec that conflicts with the code or the project
   rules.
Then carry on without waiting for me, unless a conflict breaks one of
the rules in CLAUDE.md.

SPEC: CHICK MODE (applies only when Config.Chick.Enabled is true)

The plate
- Banking is unchanged: land on your nest, 0.4 s, the food is placed.
- Banked food gives NO Crumbs at banking. It scores when swallowed.
- Each banked item has its own eat timer. Until the timer ends it can
  be stolen exactly as a trophy can be stolen today (same hold to
  grab, lock, shields, tracking, revenge mark).
- Eat time in seconds = EatBaseSeconds + EatSecondsPerValue x value,
  capped at EatMaxSeconds. Value is the item's bank value including
  rarity.
- While being eaten the item shrinks smoothly from full size to
  ShrinkTo of full size. This must not break the pizza-slice or
  cake-quality quirks.
- When the timer ends: the chick gulps it (sound, small pop), the item
  is removed and its value is added to the owner's score.
- If an item is stolen from a plate, its timer and size reset. When
  the thief banks it, the timer starts again at full on their plate.
- The first item each player banks in a match is swallowed at once
  (FirstBankInstant).

Score
- Score = Crumbs the chick has swallowed. Trophy income is off.
- Multipliers are fixed when the item is banked and paid when it is
  swallowed: Order Up, Golden Hour. A stolen item loses them and gets
  whatever applies when the thief banks it.
- Any instant Crumbs reward that exists today for raiding (for example
  the revenge bonus) stays and goes straight to the score.
- Spendable Crumbs work as now, from swallowed Crumbs. Spending never
  lowers the score.
- Late-join catch-up is added to the joiner's score at once, as now.

Final whistle
- When the match ends, every item still on a plate is swallowed at
  once for that nest's owner (GulpAllAtWhistle), before the results
  are worked out. Food being carried counts for nobody.

The chick
- One per nest, placed beside the landing spot. No collision. It must
  never block landing, banking or grabbing, including on tower nests.
- Placeholder model: a grey ball with two dark eyes.
- Diameter = MinSize + (MaxSize - MinSize) x min(1, sqrt(score /
  FullSizeScore)). Tween size changes.
- Set FullSizeScore from the winning scores in recent soak tests or
  logs, so a winner ends near full size. Tell me what you chose.
- If the plate has been empty for HungryAfterSeconds, the chick cheeps
  (repeat every 10 s while empty).
- Sound IDs go in Config as placeholders.

Unchanged in chick mode
Flight, carrying, Weight and Lift, humans, heat, hawk, Pest Control,
seagull, cargo quirks, spawns, lock rules, shields, pecking, in-match
growth, minimap, match timeline. Bots follow the same rules with no
special handling; their raid targets are plate items.

Config.Chick (all tuning lives here)
  Enabled = false
  EatBaseSeconds = 8
  EatSecondsPerValue = 0.8
  EatMaxSeconds = 120
  FirstBankInstant = true
  ShrinkTo = 0.4
  GulpAllAtWhistle = true
  LeaderEatMultiplier = 1.0  -- eat time is multiplied by this for the
                             -- current leader only; 1.0 means off
  MinSize = 2
  MaxSize = 8
  FullSizeScore = (you set it)
  HungryAfterSeconds = 20

Admin panel
Add a "Chick mode" toggle and sliders for EatBaseSeconds,
EatSecondsPerValue, EatMaxSeconds and LeaderEatMultiplier. The toggle
takes effect at the next match start. Admins only.

Logging (in BOTH modes, so I can compare)
Per player per match: value banked, value swallowed (or Crumbs earned
with the switch off), value lost from the nest to raiders, value
gained by raiding, raids attempted, raids completed, and the average
number of items on their nest sampled every 10 s.
Per match: total raids, and whether the leader at 5:00 won.
Print a short summary at match end and keep it readable.

TASKS
mechanics: everything above except the interface.
ui (after the mechanics report), only while chick mode is on:
- Under the score, replace income per second with a plate icon and
  the number of items waiting on my plate.
- On the trophy tag (nearest item in grab range), replace income with
  a ring showing eat time left.
- First-minute hint step 4 reads "Your chick is eating!".
- Nothing else changes. Follow the existing UI spec rules: one text
  tag in the world at a time, no text under 13 px, red only for danger.
reviewer: check both against this spec and CLAUDE.md.

TEST BEFORE YOU REPORT
1. With the switch off, run the existing scripted tests. Nothing may
   change.
2. With the switch on, run a bot soak of at least 5 minutes. I need:
   banks, swallows, raids completed, stuck events, and the average
   plate count.
3. Check the final whistle: items left on plates are counted.
4. Check a late joiner and a player leaving mid-match with food on
   their plate.

DON'T
- Don't remove or rewrite the current scoring. It must keep working
  with the switch off.
- Don't add new food, powers, cravings or a collection. Those come
  later.
- Don't change the lock, heat, bots' personalities or the timeline.
- Don't put any tuning number outside Config.

REPORT
1. The status snapshot from step 1.
2. What each agent built, in three lines or fewer each, and the files
   changed.
3. Soak results in both modes, side by side.
4. The FullSizeScore you chose and why.
5. How nest capacity behaves in chick mode.
6. Reviewer verdicts.
7. What I should hand-play, and anything you are unsure about.
Then save this spec as a note in docs/01 Design and commit.
````

---

## 11. As built (5 December 2026)

Built on `experiment/match` by ChickService, with small hooks in CargoService, NestService, MatchService, Main, AdminService and three clients. See [[Architecture]] "How chick mode works" and [[State of the Build]].

Where the build differs from sections 3 to 5, and why:

- **Full payouts:** every carrier of a banked item gets its full value when the chick swallows it, not only the nest owner. The project rule "every carrier gets the whole reward" wins over "added to the owner's score".
- **"On a roll" bonus:** (changed 2026-12-05) streaks start in chick mode too; a bank by a bird on a roll adds the +10% to that item's plate payout, fixed at banking like the other multipliers, and it is paid when the chick swallows it. The shutdown bonus (pecking a bird on a roll) pays Crumbs at once, like every peck bounty.
- **FirstBankInstant** is per nest owner: the first fresh bank into each nest in a match is eaten at once.
- **Admin controls** are -/+ steppers, not sliders (the panel kit has no slider). Steps and limits: `Config.Admin.ChickSliders`.
- **Plate icon** on the HUD is the nest icon until the kit has a plate.
- **Placement:** the chick sits beside each nest on its +X side, outside the 10-stud pad, at nest-top height. It has no collision, no queries and no touch, so it never blocks landing, banking, grabbing or the camera. On tower nests it hangs in the air beside the pad.
- **Shrink:** LootLook.setScale rescales the look's pieces and weld offsets from their built values, then CargoQuirks.refreshLook re-applies the cake lean; hidden pizza slices stay hidden. Grey-box loot scales its part.
- **Nest capacity:** NestService has no slot limit (rings stack higher); chick mode keeps that. In the 5-minute bot soak plates averaged 0.2 to 0.4 items, against 1.8 to 4.7 trophies per nest with the switch off.
- **Risk seen in the soak:** with the starting eat times, plates are nearly always empty (section 7's failure case). Bots raided once in chick mode and twice in the off run. Raise `EatBaseSeconds` or `EatSecondsPerValue` from the admin panel to test longer plates.
