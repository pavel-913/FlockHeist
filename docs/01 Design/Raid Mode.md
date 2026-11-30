---
tags: [design, raid, experiment]
updated: 2026-11-29
---

# Raid Mode

An experiment on the `experiment/raid` branch: every bird keeps a nest, banked loot stays on display and earns, and other birds can steal it. It answers Pavel's verdict that the solo loop was repetitive by giving players something to protect, something to take, and a reason to come back.

## The loop

1. **Gather.** Steal from the park as before: fries, hot dogs, the cafe, the cake, snackers, Order Up and rare spawns. Fresh loot pays every carrier in full when banked.
2. **Display.** Banked loot stays on your nest as a trophy and earns Crumbs every second: its Income (fry 1, hot dog 2, soda 1.5, pizza 4, cake 8) x 0.2 x your nest spot's multiplier x its rarity bonus. Income is not tied to Weight. Your sign shows the total as **Nest Value**.
3. **Defend.** Watch your nest. Swat intruders (R), lock it (L) when a raid is coming, move it if the spot is too exposed.
4. **Raid.** Steal trophies from other nests, with the normal Weight and Lift rules, so a cake needs a flock. Carried into your nest, a trophy becomes yours. Being raided gives you a revenge mark on the raider and 25% of the trophy's Value as insurance. Who you may raid depends on Raid Rating (see "Raid fairness").

Each step feeds the next: gathering makes trophies, trophies make income and targets, raids make grudges, grudges make raids.

## Nest spots across the map

Eight landmark spots, at least 80 studs apart, nests between 20 and 70 studs up. High, far spots are safer and earn less; low spots near food are exposed and earn more. A joining player gets a random free spot. Any free spot has a "Move nest here" prompt (60 s cooldown); your trophies, shield and lock move with you.

| Spot | Height | Income | Why |
| --- | --- | --- | --- |
| Church steeple | 70 | x0.8 | Highest, at the far west edge |
| Water tower | 60 | x0.8 | High, far east |
| Big Tree | 53 | x0.85 | High, far from food |
| Ferris tower | 65 | x0.9 | High, but over the picnic lawn |
| Billboard | 35 | x1.2 | Next to the hot dog cart |
| Chimney | 30 | x1.2 | Next to the cafe |
| Fountain statue | 22 | x1.25 | Low, between the cafe and the bandstand |
| Lamppost | 20 | x1.3 | Lowest, between the cart and the bandstand |

## Lock button

A HUD button and the L key lock your nest for 30 s, then recharge for 90 s. While locked, nobody else can grab your trophies, not even ones knocked loose. A shield bubble shows around the nest and its sign counts down for everyone. Locking while a raider is mid-grab knocks their loot loose. Your HUD shows the lock and recharge time.

## Announced rare spawns

Every 120 to 180 s a one-off rare copy of a food spot's loot appears beside it: Golden (80%, x1.5 Value and income) or Rainbow (20%, x2). Rarity mostly buys prestige, not income (see [[Direction Decisions]]). It has its colour, a glow and a tall light beam. A server-wide announcement ("A GOLDEN WHOLE PIZZA appeared at the cafe!") and a gold arrow on every HUD for 15 s send everyone after it. The rarity stays on the trophy and survives raids, so a Rainbow trophy is the juiciest target in the park.

## Revenge mark

When a raider banks a trophy stolen from your nest, they are marked for you for 60 s: a red REVENGE marker above them that only you see, and a toast, "<name> raided you! Insurance +N Crumbs. Steal back for a revenge bonus". Stealing any trophy from their nest in that window pays an instant bonus of 2x the trophy's Value, and their post-raid shield does not apply to you.

## Raid fairness

Raids create grudges and revenge, never helplessness ([[Direction Decisions]]).

- **Raid Rating** (hidden): the higher of your peak Nest Value in the last 7 days and a floor of 0.1 per stat level. It is saved, so dumping trophies does not make you look small.
- **Bands:** you can't grab trophies from an owner rated below half your rating. The prompt says "Too small to bother". Raiding an owner rated above twice yours pays an **underdog bonus** of 50% of the trophy's Value when you bank it.
- **No farming one bird:** you can bank a trophy from the same victim once every 10 minutes. The prompt shows the time left. Revenge is the exception: while you hold a revenge mark on them, you can raid them again.
- **Insurance:** when a raider banks your trophy, you get 25% of its Value.
- **Recovery window:** for 60 s after a trophy leaves your nest, you see it highlighted through walls with an arrow pointing at it.
- **Grip** only helps against humans. A nest owner's swat always knocks a raider's loot loose.

## Safety valves

- A nest is shielded for 60 s after its owner joins, and for 20 s after each successful raid on it.
- Trophies leave the server with their owner, so offline nests can't be raided.
- Re-banking a trophy pays nothing up front; only fresh loot, revenge and the underdog bonus pay instantly.
- Swats, locks and shields never hurt a bird, only make it drop the loot.
- Paid items may never affect raiding or defending (see [[Decisions]]).

Related: [[Core Loop and Mechanics]], [[Maps and Events]], [[Architecture]], [[Backlog]]
