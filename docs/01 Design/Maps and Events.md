---
tags: [design]
updated: 2026-11-29
---

# Maps and Events

One small, dense city at launch, then one per Migration tier. Each city adds a hazard and a signature heist.

| City | Unlock | New hazard | Signature heist |
| --- | --- | --- | --- |
| Pigeon Park | Start | Sprinklers, the Granny | The wedding cake |
| The Boardwalk | Migration 1 | Sea wind, fishermen's nets | The fish and chips van |
| Night Market | Migration 2 | Alley cats, darkness | The dumpling tower |
| The Airport | Migration 3 | Jet blast, sliding doors | The duty-free chocolate pallet |
| The Stadium | Migration 4 | Crowd waves, mascot | The giant pretzel, mid-game |
| County Fair | Migration 5 | Ferris wheel, loose goat | The prize-winning pie |

## Pigeon Park (the MVP map)

About 40 seconds of flight from edge to edge. Zones open as Lift grows, with no doors or paywalls.

- **Picnic lawn:** fries, sandwiches, baskets. The tutorial area.
- **Fountain plaza:** hot dog stand, ice cream cart, pretzel seller.
- **Cafe terrace:** pastries under umbrellas, a Chef, tight flying.
- **Bandstand:** the wedding and its cake.
- **The Big Tree:** 16 nests, flock banners, the Swap Meet.

## Raid mode nest spots (experiment)

In [[Raid Mode]] each player's nest sits on one of eight landmarks spread across Pigeon Park, at least 80 studs apart and 20 to 70 studs up. High, far spots earn less and are safer; low spots near food earn more and are exposed.

| Spot | Where (x, z) | Height | Income | Near |
| --- | --- | --- | --- | --- |
| Church steeple | -160, -110 | 70 | x0.8 | West edge |
| Water tower | 160, -110 | 60 | x0.8 | East edge |
| Big Tree | 0, -150 | 53 | x0.85 | North, far from food |
| Ferris tower | -10, -60 | 65 | x0.9 | Picnic lawn |
| Billboard | 150, 40 | 35 | x1.2 | Hot dog cart |
| Chimney | -150, 30 | 30 | x1.2 | Cafe |
| Fountain statue | -40, 90 | 22 | x1.25 | Cafe and bandstand |
| Lamppost | 60, 90 | 20 | x1.3 | Hot dog cart and bandstand |

## Random events (one every seven to ten minutes)

| Event | What happens |
| --- | --- |
| The Bread Lady | A stranger scatters bread, some of it Golden. Feeding frenzy. |
| Spill | A delivery bike crashes. Cargo covers the street for 60 seconds. |
| The Hawk | Hunts birds carrying loot. Four birds together can mob it away. |
| Rainstorm | Humans run and abandon food. Loot turns Soggy. |
| Health inspector | Vendors are distracted. Carts are unguarded. |
| Garbage day | A truck circles with rare junk. Ride it or rob it. |
| Leaf blower | A groundskeeper blows birds and cargo across the lawn. |
| Mega Heist | A parade float. It takes most of the server to lift. |

## Why content scales

New loot is a model, a Weight and a price. New variants multiply every item. New humans are one behaviour on a shared routine. A new city is a layout plus one hazard and one heist. None of it needs new systems.

Related: [[Core Loop and Mechanics]], [[Roadmap]]
