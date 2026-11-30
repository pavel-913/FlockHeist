---
tags: [design, decisions]
updated: 2026-11-30
---

# Direction Decisions, 30 November 2026

Copied from the Flock Heist planning project. **Where this note conflicts with older design notes (including [[Progression Plan]] numbers), this note wins.**

## 1. Pillars

| # | Pillar | Meaning |
| --- | --- | --- |
| 1 | Bird fantasy | Diving, perching, squawking, flocking and stealing feel good on their own |
| 2 | Beautiful chaos | Ridiculous cargo, human reactions, chases and failed heists make memorable moments |
| 3 | Friendly rivalry | Raids create grudges and revenge, never helplessness |
| 4 | Ownership and identity | Your nest, bird and trophies feel personal and worth showing off |
| 5 | Better together | Friends unlock things that are impossible alone |

| Constraint | Meaning |
| --- | --- |
| Buildable by one person | Prefer systems that multiply content over hand-made content |
| Fair money | Robux never decides who wins a raid |

Replaces the old pillar "Nobody loses because someone joined", which no longer fits raid mode. The three differentiators: cooperative heists, flight mastery, trophy ownership.

## 2. Economy: compress income, separate prestige

Rarity mostly buys prestige, not income.

### Income per trophy (fry = 1)

| Tier | Income | Weight (for lifting) |
| --- | --- | --- |
| Common | 1 to 2 | 1 to 3 |
| Uncommon | 4 | 5 to 8 |
| Rare | 8 | 15 to 40 |
| Epic | 15 | 60 to 120 |
| Legendary | 30 | 250 to 400 |
| Mythic | 60 | 800+ |

Income is no longer tied to Weight.

### Rarity bonuses

| Rarity | Income bonus | Prestige |
| --- | --- | --- |
| Shiny | +20% | Sparkle |
| Golden | +50% | Gold, glow |
| Sparkly | +75% | Particles |
| Rainbow | x2 | Rainbow trail, announcement when banked |
| Diamond | x2.5 | Announcement, Hall of Fame |
| Neon, Galaxy | x2.5 | Night glow, announcement |
| Celestial | x3 | Global announcement, Hall of Fame, unique plaque |
| Event rarities | +50% | Return yearly |

- A second rarity gives prestige only, no extra income.
- Aging: up to +25%.
- Migration: +10% income per Migration, capped at +100%.

## 3. Raid fairness

**Raid Rating** (hidden) = the highest of: peak Nest Value in the last 7 days, a floor from Bird Level, a floor from Migration count. The nest sign shows Nest Value for bragging; raid bands use Raid Rating.

| Target's rating vs yours | Allowed | Effect |
| --- | --- | --- |
| Above 2x | Yes | Underdog bonus +50% |
| 0.5x to 2x | Yes | Normal raid |
| Below 0.5x | No | "Too small to bother" |

- **Anti-targeting:** the same raider can't steal from the same nest more than once every 10 minutes, except as revenge.
- **Insurance:** when a trophy is stolen, its owner gets 25% of its value in Crumbs.
- **You keep the record:** a stolen trophy stays in your collection and its history.
- **Recovery window:** for 60 s after a theft, the victim sees where the stolen trophy is.
- Existing protections stay: vault slot, offline nests safe, shields after joining and after each raid, revenge bonus.

## 4. Introduce systems gradually

| Player time | What they meet |
| --- | --- |
| First minute | Fly, steal a fry, escape a human |
| 5 minutes | Their nest, first trophy, other birds |
| 15 minutes | First raid, first co-op lift |
| 30 minutes | Stat upgrades, nest slots |
| Session 2+ | Bird Level, first species |
| Week 1 | Migration |
| Later | Skill tree, seasons, flocks |

Deferred until play is proven fun across several sessions: full skill tree, login calendar, complex Migration, chick crew, trading.

## 5. Monetization

- Removed: Long Weekend (longer offline income cap) and Bird's-Eye Map (fast travel).
- Never sold: vault slots, Lift or stat boosts, species with power, traps, instant trophy recovery, longer shields, respecs.
- Added: **Server Festival**, a server-wide festival anyone can buy for everyone, which also happens free on a schedule.

## 6. New ideas adopted

| Idea | When |
| --- | --- |
| Skill-based getaways (gaps, arches, under tables, between branches) | Phase 1, in every map change |
| Hidden stashes | Phase 1 test |
| Multi-stage heists | One heist as a Phase 1 test |
| Bird reputation | After soft launch |
| Community monuments | After soft launch |
| The Daily Squawk newspaper | After soft launch |

## 7. Roadmap

| Phase | Contents | Gate |
| --- | --- | --- |
| 0. Prove the fun (now) | Raid mode friend test, phone test, anti-targeting | Friends play 15 minutes and want more |
| 1. Core progression | Saving, stat ladder, nest slots with pedestal sizes, trophy histories, economy rework, Raid Rating and fairness, Bird Level, one multi-stage heist, getaway routes and stashes | Testers return on a second day by choice |
| 2. Soft launch | Onboarding, phone performance, first cosmetics, Feast for All, analytics | Retention beats benchmarks; under-16 access approved |
| 3. Identity and variety | Nest decorating, achievements, Snackdex, reputation, more heists, events, first species | Session length and day-7 retention improve |
| 4. Long-term game | Skill tree, districts, seasons, holiday events, flocks, Server Festival, season pass | Ongoing |
| 5. Advanced | Trading, global Golden Pigeon, chick crew, new modes | Only if earlier phases are healthy |

Related: [[Raid Mode]], [[Progression Plan]], [[Decisions]], [[Monetization]]
