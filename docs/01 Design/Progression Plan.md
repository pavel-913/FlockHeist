---
tags: [design, progression, raid]
status: draft for review
updated: 2026-11-29
---

# Progression Plan

How Flock Heist keeps giving players something to chase, from the first minute to the hundredth hour. Built on [[Raid Mode]]: trophies earn income, income buys power and space, power reaches better trophies, and better trophies are worth stealing.

> Draft. Numbers are starting points for tuning, not tested values. Replaces the PvE plan in [[Progression and Currencies]] where they conflict.

## The engine

```mermaid
flowchart LR
  A[Steal loot<br>park and rare spawns] --> B[Bank it as a trophy]
  B --> C[Trophies earn Crumbs<br>every second]
  C --> D[Upgrade bird and nest]
  D --> E[Lift heavier, rarer loot<br>hold more trophies]
  E --> A
  B --> F[Other birds raid you]
  F --> G[Revenge raids]
  G --> B
  C --> H[Migration: reset for<br>permanent bonuses]
  H --> A
```

Two forces keep it from stalling. **Growth** comes from upgrades, which let you hold heavier and rarer trophies. **Churn** comes from raids, which move trophies between players, so the top of a server never sits still.

## Five layers, five clocks

Every layer runs at a different speed, so there is always one goal minutes away and another one days away.

| Layer | Clock | What the player chases | Resets on Migration |
| --- | --- | --- | --- |
| 1. Bird stats | Minutes | Lift, Speed, Stamina, Grip | Yes |
| 2. Nest | Hours | Trophy slots, lock time, defences, income bonus | Yes |
| 3. Loot tiers and rarities | Days | Higher-tier trophies, rarer mutations | Yes (trophies) |
| 4. Migration | A week each | Permanent multipliers, new species, new districts | It is the reset |
| 5. Collection and seasons | Months | The Snackdex, titles, seasonal mutations, leaderboards | Never |

## Currencies (simplified for raid mode)

| Currency | Earned from | Spent on | Sold for Robux |
| --- | --- | --- | --- |
| Crumbs | Banking fresh loot, trophy income, revenge bonuses | Bird stats, nest levels, traps | No |
| Feathers | Migration only | Species, permanent perks | No |
| Shinies | Daily quests, events, Snackdex milestones | Cosmetics only | Yes |

Clout from the old plan is merged into trophy income. Three currencies are easier to explain than four.

## Layer 1: bird stats

Bought with Crumbs. Each costs more as it rises: **cost = base x 1.35 ^ (level - 1)**, so early levels come every minute or two and later ones take a session.

| Stat | What it does | Base cost | Cap before Migration |
| --- | --- | --- | --- |
| Lift | Heavier loot | 40 | 25 + 5 per Migration |
| Speed | Faster flight and getaways | 30 | 15 |
| Stamina | Longer climbs and carries | 30 | 15 |
| Grip | Survive a human's swat without dropping (chance). Never against a nest owner's swat | 60 | 10 |

The rule that keeps stats meaningful: **every few Lift levels should unlock a new loot tier.** A stat that unlocks nothing new is a chore.

## Layer 2: the nest

Nest level is bought with Crumbs, from 1 to 20 before Migration. Each level gives one visible improvement.

| Nest level | Unlock |
| --- | --- |
| 1 | 4 trophy slots |
| 2 to 10 | +1 trophy slot per level (13 at level 10) |
| 3 | Alarm: a ping when someone grabs your trophy |
| 5 | Lock lasts 40 s |
| 6 | First trap slot: sticky gum |
| 8 | Vault slot: one trophy that can never be stolen |
| 10 | Decoy trophy trap |
| 12 to 20 | +1 slot every two levels, +2% income per level |
| 15 | Guard crow |
| 20 | Second vault slot, lock lasts 50 s |

**Slots are the main grind pressure.** When the nest is full, a new trophy must replace your worst one, so players always want the next slot. **The vault slot** protects the one trophy a player cares most about, which keeps the stealing exciting rather than devastating.

## Layer 3: loot tiers and rarities

### Tiers by Weight

Heavier loot sits in harder places, needs more Lift (or friends), and earns more per second.

| Tier | Examples | Weight | Where |
| --- | --- | --- | --- |
| Common | Fry, hot dog, soda six-pack | 1 to 3 | Picnic lawn, snackers, cart |
| Uncommon | Pizza, sandwich tower, pretzel | 5 to 8 | Cafe, fountain plaza |
| Rare | Wedding cake, picnic basket | 15 to 40 | Bandstand, guarded |
| Epic | BBQ grill, ice cream cart | 60 to 120 | Heists, guarded by two humans |
| Legendary | Food truck | 250 to 400 | Weekly heist, needs a flock |
| Mythic | The parade float | 800+ | Server-wide Mega Heist only |

Income stays per Weight, so a Legendary trophy earns about 300 times a fry. That gap is the reason to grow.

> **Superseded (30 Nov 2026):** income is no longer tied to Weight. Each tier has its own Income (Common 1 to 2, Uncommon 4, Rare 8, Epic 15, Legendary 30, Mythic 60, fry = 1). See [[Direction Decisions]] section 2. Built: fry 1, hot dog 2, soda 1.5, pizza 4, cake 8.

### Rarities (mutations)

Rolled when rare loot spawns. Each multiplies Value and income.

| Rarity | Multiplier | How it appears |
| --- | --- | --- |
| Golden | x3 | Announced rare spawn, common roll |
| Rainbow | x6 | Announced rare spawn, uncommon roll |
| Soggy | x1.5 | Any loot banked during a Rainstorm |
| Frozen | x4 | Winter event only |
| Giant | x5 | Heist rewards, double Weight |
| Celestial | x25 | Night-only spawn, about 1 in 500 rare rolls |

**Stacking:** at most two rarities on one trophy, multiplied, for example Giant Golden at x15. A stacked Celestial is the server's legend. These are the trophies people screenshot.

> **Superseded (30 Nov 2026):** rarity mostly buys prestige, not income. Golden is +50%, Rainbow x2, Celestial x3, and a second rarity adds prestige only, no extra income. See [[Direction Decisions]] section 2. Built: Golden x1.5 and Rainbow x2, for both income and instant Value.

## Layer 4: Migration (the rebirth)

When the city feels conquered, the flock migrates.

**Requirement for Migration n:** 10,000 x 3^(n-1) Crumbs, plus a key trophy in your nest:

| Migration | Key trophy |
| --- | --- |
| 1 | Any Rare trophy |
| 2 | Any Golden Rare |
| 3 | Any Epic |
| 4 | Any Rainbow Epic |
| 5 | Any Legendary |
| 6 and up | A Legendary with a rarity, then rotating requirements |

Key trophies make Migration a target worth raiding for. Someone close to Migration has to defend their key trophy.

**What resets:** Crumbs, stats, nest level, trophies.
**What stays:** species, Feathers, cosmetics, the Snackdex, achievements.
**What you gain each time:**

- +25% permanent income (adds up: Migration 4 gives +100%)
- +1 starting trophy slot
- +5 Lift cap
- 1 Feather, plus a bonus Feather per stacked rarity in your nest when you migrate
- A leg band showing your Migration count, visible to everyone
- At Migrations 2, 4 and 6: the next district unlocks (see below)

Migration has no top. After 10, requirements rotate weekly, so the most committed players always have a fresh target.

## Layer 5: collection and seasons

- **Snackdex:** every loot item times every rarity. City 1 alone holds about 20 items x 7 forms = 140 entries. Each completed row (one item in every rarity) grants Shinies and a title, such as "Fry Connoisseur".
- **Achievements:** absurd feats with badges: "Stole a cake from a Rainbow nest", "Raided the same bird five times", "Carried a Mythic".
- **Seasons, six weeks each:** a season pass with a free and a cosmetic paid track, a seasonal rarity (Frozen in winter, Sunburnt in summer), and season leaderboards for richest nest and top raider.

## Species (spent with Feathers)

Each species is one perk that changes how you raid or defend. Players switch freely between owned species.

| Species | Feathers | Perk |
| --- | --- | --- |
| Pigeon | Free | Recruits street pigeons for +Lift |
| Seagull | 1 | Snatches food from hands and nests faster |
| Crow | 2 | Picks locks: cuts other players' lock time by half when raiding |
| Goose | 2 | Defender: swat range +50% at your own nest |
| Magpie | 3 | Sees rare trophies through walls, server-wide |
| Pelican | 3 | Carries two small items at once |
| Owl | 4 | Night raids: hidden from nest alarms at night |
| Parrot | 5 | Fakes another player's alarm to pull them away |

## Districts (new map areas)

The park grows instead of being replaced, so friends at different Migrations still share one server.

| District | Unlock | New loot tier | New hazard | New nest spots |
| --- | --- | --- | --- | --- |
| Pigeon Park | Start | Common to Rare | Sprinklers, the seagull | 8 |
| Market Street | Migration 2 | Epic | Shop owners with brooms, delivery vans | 6 |
| The Harbour | Migration 4 | Legendary | Fishermen's nets, sea wind | 6 |
| Night Market | Migration 6 | Celestial spawns | Darkness, alley cats | 6 |

Lower-Migration players can fly into higher districts but can't lift their loot, which is a reason to keep going and a reason to bring a higher-level friend.

## Daily and weekly goals

- **Daily quests, three a day:** for example "Bank 5 pizzas", "Raid 2 nests", "Lock your nest at the right moment". Shinies and Crumbs.
- **Login calendar:** seven days, a cosmetic on day 7. Streaks pause instead of resetting.
- **Weekly:** one Legendary heist, a flock goal, and a "Bread Lady Saturday" live event where rare spawns are three times as frequent for an hour.

## Expected pace (targets for tuning)

| When | Where a regular player should be |
| --- | --- |
| First 10 minutes | Lift 5, a pizza banked, raided someone once, been raided once |
| End of session 1 | Nest level 4, first Rare trophy, first Golden seen |
| Day 3 | Nest level 10, vault slot, a Golden Rare in the vault |
| Day 7 | First Migration, Seagull unlocked |
| Week 4 | Migration 3 or 4, Market Street open, two or three species |
| Month 3 | Migration 8+, half the city 1 Snackdex, chasing a Celestial |

If players hit these much faster, raise costs. If much slower, raise income. Measure with analytics after soft launch.

## Keeping the grind healthy

- **Offline nests are safe.** Trophies can only be raided while their owner is in the server. Offline income is capped at 8 hours.
- **You can't be wiped.** The vault slot, post-raid shields and per-victim cooldowns mean a bad session costs some trophies, never everything.
- **Catch-up for newcomers:** a 90-second join shield, raid bonuses for stealing from much richer nests, and full payouts on co-op lifts.
- **Sinks:** stat and nest costs rise exponentially, traps are consumable, and Migration wipes Crumbs. That keeps the economy from inflating.
- **Fair money:** Robux never buys stats, trophies, slots, shields, locks or traps. Paid items are cosmetics and server-wide boosts, such as "Lucky Sky": more frequent rare spawns for everyone for 15 minutes. See [[Monetization]].

## Build order

Nothing in this plan matters until progress is saved. Then build from the fastest clock outward, so every playtest has one more layer.

1. **Data saving** with a proven library (ProfileStore). The grind means nothing if it disappears on leave. **Done 2026-11-29** (session 12, branch `experiment/raid`).
2. **Stat ladder** with exponential costs and Lift unlocking loot tiers. **Done 2026-11-29** (session 12): Lift, Speed, Stamina and Grip with an Upgrades panel. Loot tiers come with step 4.
3. **Nest levels and slots**, including the vault slot.
4. **Two more loot tiers** in the current park: Uncommon and Epic, plus one Epic heist.
5. **Daily quests** and the login calendar.
6. **Migration 1 to 3** with key trophies and the leg band.
7. **First two species:** Seagull and Crow.
8. **The Snackdex screen.**
9. **Market Street** (district 2).

Each step is one or two working sessions with Claude Code, with a playtest after each.

Also done (from [[Direction Decisions]], not in the list above): **economy rework** (Income per loot, smaller rarity bonuses) and **Raid Rating and raid fairness** (bands, underdog bonus, anti-targeting, insurance, recovery window). **Done 2026-11-30** (session 13).

## Open questions

- Should raids work between players at very different Migrations, or only within a range? Free raiding is exciting but can feel like bullying.
- Does the nest-full replace rule feel bad? The alternative is an overflow pile that earns nothing.
- How visible should other players' income be? Showing it creates targets; hiding it creates mystery.

Related: [[Raid Mode]], [[Progression and Currencies]], [[Monetization]], [[Retention and Live Ops]], [[Maps and Events]], [[Roadmap]], [[Backlog]]
