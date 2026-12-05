---
tags: [build, how-to]
updated: 2026-12-05
---

# Add a bot name or personality

Bots are fake players that fill the server (`Config.Bots`, BotService). They follow the same rules as players. Everything here is in `src/ReplicatedStorage/FlockHeist/Config.luau`, under `Config.Bots = {`.

## Add a bot name

1. Find `Names = { "Pidge", "Gary", ... },`.
2. Add your name inside the braces, in quotes, with a comma: `"Lord Crumbington",`.
3. Rules: kid-friendly, no real people, under 16 characters so it fits the leaderboard.

## Change a personality's numbers

1. Find `Personalities = {`. Each line is one personality:

```lua
Greedy = { Gather = 0.8, Raid = 0.05, Defend = 0.15, FleeChance = 0.5, LockChance = 0.1, AnswerRaid = 0.3, ValueReach = 250 },
```

2. What each number means:

| Key | Meaning | Range |
| --- | --- | --- |
| `Gather`, `Raid`, `Defend` | Chance of each job when the bot picks a new one (they need not add to 1) | 0 to 1 |
| `FleeChance` | How often a danger makes it flee | 0 to 1 |
| `LockChance` | How often it locks its nest after a bank | 0 to 1 |
| `AnswerRaid` | How often it rushes home when raided | 0 to 1 |
| `ValueReach` | How far food is worth flying for (higher = flies further for value) | 50 to 300 |
| `HomeRadius` | Optional: gathers only within this many studs of its nest | studs |
| `HidesInLeaves` | Optional: flees into the trees | true |

3. To add a new personality, copy a line, rename it (`Sneaky = { ... }`), then put the name in `Lineup = { ... }`: the 1st bot gets the 1st entry, and so on.

## Make bots easier or harder

`ReactMin`/`ReactMax` (reaction delay, seconds) and `WrongFoodChance` just below the personalities.

## Check

Run a bot soak ([[Run the tests]]) and compare banks and raids with the last one. Add the change to [[Tuning Log]].
