---
tags: [build, map]
updated: 2026-12-02
---

# Pigeon Park Map

The park as it stood on 2026-12-02 (cloud version 137), before the layout pass. How it is stored: [[Architecture]] "How the map works".

![[Pigeon Park top-down 2026-12-02.jpg]]

Top-down, north (-Z) up, +X right. Big Tree at the top, bandstand at the bottom.

## Size

- Lawn: **440 x 440 studs** (X and Z from -220 to 220), top at y = 1. Everything below is height above the lawn.
- Things placed on it span X -175 to 167 and Z -169 to 176 (about 342 x 345). The outer 45 to 55 studs on every side are empty grass.
- Tallest: Church steeple 70, Ferris tower 65 (wheel top 61), Water tower 60, Clock tower 55, Big Tree platform 52. Then Billboard 35, Chimney 30, House 20, Fountain statue 22, Lamppost 20, Hedge arch 13, shelters 10.

## Bird speeds (studs/s, Look scheme, level 1)

| What | Speed |
| --- | --- |
| Cruise (powered, level) | 46 |
| Glide (no input) | 16, sinking 9 |
| Top (dive cap) | 95 (Classic Dive key: 80 across, 60 down) |
| Carrying a fry (Weight 1, base Lift 2) | 46: Lift is double the Weight, so full speed |
| Hot dog (Weight 3) at Lift 3 | 16 (35%); full 46 at Lift 6 |
| Pizza (Weight 6) at Lift 6 | 16; full at Lift 12 |
| Cake (Weight 40) at combined Lift 40 | 16; full at Lift 80 |

Carry speed is 35% at Lift = Weight, rising in a straight line to 100% at Lift = 2 x Weight. Cruise, top speed, glide, flap and the steepest climb (45 degrees empty, about 16 at 35%) all scale with it. Speed stat: +3% a level (up to +42%); espresso x1.3 for 15 s.

Crossing the lawn at cruise: **9.6 s** edge to edge, 13.5 s corner to corner; 7.5 s across the placed area.

## Nests

Straight-line distance at cruise (46), so a lower bound: climbing back up with cargo is slower.

| Nest (Order) | Position (X, Z) | Height | Nearest food | Seconds | Nearest guarded food | Seconds | To centre | Seconds |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 Big Tree | -8, -150 | 52 | Fry (-22, -28), 133 st | 2.9 | Pizza, 207 st | 4.5 | 159 st | 3.5 |
| 2 Church steeple | -160, -110 | 70 | Fry (-26, -24), 173 st | 3.8 | Pizza, 177 st | 3.8 | 206 st | 4.5 |
| 3 Water tower | 160, -110 | 60 | Fry (28, -20), 170 st | 3.7 | Hot dog, 174 st | 3.8 | 203 st | 4.4 |
| 4 Ferris tower | -10, -60 | 65 | Fry (-22, -28), 73 st | 1.6 | Pizza, 137 st | 3.0 | 89 st | 1.9 |
| 5 Lamppost | 60, 90 | 20 | Hot dog (75, 34), 60 st | 1.3 | same | 1.3 | 110 st | 2.4 |
| 6 Fountain statue | -40, 90 | 22 | Soda (-83, 65), 53 st | 1.2 | same | 1.2 | 101 st | 2.2 |
| 7 Billboard | 150, 40 | 35 | Hot dog (81, 34), 76 st | 1.6 | same | 1.6 | 159 st | 3.5 |
| 8 Chimney | -150, 30 | 30 | Pizza (-86, 36), 69 st | 1.5 | same | 1.5 | 156 st | 3.4 |

## Food

| Food | Where | Guard |
| --- | --- | --- |
| 10 fries | 5 picnic blankets around the centre: (26, -18), (-24, -26), (34, 22), (-30, 18), (4, 38) | none |
| 4 hot dogs | Hot dog cart (78, 34), 3 up | Vendor |
| 2 pizzas, 2 sodas | Cafe tables (-86, 36) and (-86, 62), 3.8 up | Chef |
| Wedding cake | Bandstand (0, 160), 2 up | Guard |
| 4 snackers' food (2 fries, 2 hot dogs) | in hand, walking a 52-radius circle round (0, 0) | the snacker |

## Humans

| Human | Post (X, Z) |
| --- | --- |
| Vendor | 78, 43 |
| Chef | -74, 49 |
| Guard | 0, 138 (defends the bandstand centre, 0, 160) |
| 4 snackers | the loop, radius 52 round (0, 0) |
| Bread Lady (event) | walks in from (200, -40) to the bench (70, -65), out to (200, -90) |
| Pest Control, Hawk, Seagull | come to the birds; the seagull circles radius 110 at 75 up |

## Perches and espresso (Workspace.GrowthSpots)

| Perch | X, Z | Height | Risky |
| --- | --- | --- | --- |
| PicnicLawn | -12, -40 | 0 | no |
| TreeBranch | 0, -141 | 18 | no |
| ChurchRoof | -160, -90 | 25 | no |
| HouseRoof | -140, 30 | 20 | no |
| FountainRim | -46, 84 | 2 | no |
| BenchBack | 70, -59 | 5 | no |
| HedgeArch | -70, -40 | 13 | no |
| Bandstand | 10, 150 | 2 | yes |
| ClockTower | 110, -20 | 55 | yes |
| HotDogCart | 86, 40 | 0 | no |

Espresso cups: (-89, 33) and (-89, 59), on the cafe tables.

## Landmarks

| Landmark | X, Z | Top | Notes |
| --- | --- | --- | --- |
| Big Tree | 0, -150 | 52 | 38 x 38 crown platform; branches at 18 and 35 |
| Church + steeple | -160, -110 | 70 (church 25) | nest on the steeple |
| Water tower | 160, -110 | 60 | 4-wide post, tank 48 to 58 |
| Ferris wheel | -10, -60 | 65 | 50-wide wheel, see-through, not solid |
| Clock tower | 110, -20 | 55 | 8 x 8 |
| Billboard | 150, 40 | 35 | face 24 x 10 |
| House + chimney | -150, 30 | 30 (house 20) | |
| Fountain | -40, 90 | 22 | basin 18 x 18 |
| Lamppost | 60, 90 | 20 | 1.5 wide |
| Bandstand | 0, 160 | 2 | 32 x 32 |
| Hedge arch | -70, -40 | 13 | 6-stud gap birds fit through, the hawk does not |
| Shelters | Awning (-74, 76), Bus shelter (110, 60), Gazebo (40, 130) | 10 | roofs on 4 posts |
| Bench | 70, -60 | 5 | Bread Lady's spot |

## Above tree height

Nothing to fly through. Above the Big Tree's top (52) there are only four poles: the church steeple (70), Ferris tower (65), water tower (60) and clock tower (55). They are thin and far apart (no two closer than about 100 studs), so high flight is open sky up to the 260 altitude cap. The Ferris wheel (to 61) is see-through and has no collision, so birds pass through it. The hedge arch (13) is the only gap to fly through, and it is near the ground.

## Can a player knock cargo loose mid-air?

Yes. The peck (R, or the Peck button) has no ground check. After a 0.25 s wind-up and dash, every bird within 7 studs of the beak (8 near your own nest) is hit, in the air or not. A hit bird carrying loot drops it (Grip never helps), is dizzy for 1 s and knocked back; the pecker takes the loot at once if their claws are free. Cooldown 4 s. Join-shielded birds cannot be hit. Flying into another bird at 30+ studs/s stuns and drops the loot of the bird that flew into it, not the one it hit.
