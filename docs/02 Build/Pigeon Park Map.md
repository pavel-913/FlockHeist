---
tags: [build, map]
updated: 2026-12-02
---

# Pigeon Park Map

The park as it stands after layout v2 (2026-12-02, cloud version 139). How it is stored: [[Architecture]] "How the map works". The v1 park is kept as `ServerStorage.MapBackup_v1` (not loaded; Greybox reads only `Workspace.Map`); v1's numbers are in this note's Git history.

![[Pigeon Park top-down v2 2026-12-02.jpg]]

Top-down, north (-Z) up, +X right. Big Tree at the top, clock tower at the bottom, plaza and hedge ring in the middle, the four quarters on the diagonals.

## Size

- Lawn: **760 x 760 studs** (X and Z from -380 to 380), top at y = 1. Everything below is height above the lawn.
- Play area -350 to 350. The outer 30 studs are a street band (asphalt) with 48 lamp posts on its inner edge, set off the axes so Pest Control can walk in.
- Outside the lawn: a pavement ring and 70 plain grey city blocks, 25 to 45 tall, as a skyline.
- An invisible wall stands at the lawn edge (`Ground.EdgeWalls`) up to y 131, past the altitude cap (`Config.Flight.MaxAltitude` = **120**, was 260). It has CanQuery off, so cameras, landing rays and the hawk's checks ignore it.
- Tallest: Church steeple 70, Ferris tower 65, Water tower 60, Clock tower 55, Big Tree platform 52, big trees (canopies to about 41 to 50). Then Billboard 35, Chimney 30, Tree models 20 to 29, Fountain statue 22, Lamppost 20, bandstand roof 16, Hedge arches 13, stall awnings and shelters 10, bridge deck 8.5.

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

Crossing at cruise: **15.2 s** across the play area (700), 16.5 s across the lawn (760), 21.5 s corner to corner of the play area. Goal was about 15 s (v1: 9.6 s).

## Nests

All eight on the edge, landmarks moved from v1 at the same heights. The clock tower is now a nest (Order 6, Id `ClockTower`) and the fountain is not. Straight-line distance at cruise (46), so a lower bound: climbing back up with cargo is slower. Measured in a playtest: a fry from a plaza blanket to the clock tower nest, climbing to 70 first, took 7.6 s and banked +5.

| Nest (Order) | Position (X, Z) | Height | Multiplier | To plaza edge | Seconds | To centre | Nearest guarded food | Seconds |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 Big Tree | -8, -300 | 52 | 0.9 | 260 st | 5.7 | 6.5 s | Hot dog (campsite), 204 st | 4.4 |
| 2 Church steeple | -300, 0 | 70 | 0.8 | 260 st | 5.7 | 6.5 s | Pizza (campsite), 210 st | 4.6 |
| 3 Water tower | 230, -230 | 60 | 0.85 | 285 st | 6.2 | 7.1 s | Soda (cafe), 104 st | 2.3 |
| 4 Ferris tower | -230, -230 | 65 | 0.8 | 285 st | 6.2 | 7.1 s | Hot dog (campsite), 111 st | 2.4 (was 8.0) |
| 5 Lamppost | 230, 230 | 20 | 1.3 | 285 st | 6.2 | 7.1 s | Cake (bandstand), 113 st | 2.5 |
| 6 Clock tower | 0, 300 | 55 | 0.85 | 260 st | 5.7 | 6.5 s | Hot dog (cart), 208 st | 4.5 |
| 7 Billboard | 300, 0 | 35 | 1.15 | 260 st | 5.7 | 6.5 s | Soda (cafe), 199 st | 4.3 |
| 8 Chimney | -230, 230 | 30 | 1.2 | 285 st | 6.2 | 7.1 s | Hot dog (cart), 163 st | 3.5 |

`Config.NestSpots` now follows height only (every nest is equally far out): the lower, the more it earns. The Camper's picnic in the grove (2026-12-02, session 5) gives the Ferris tower nest its home quarter: guarded food 2.4 s away instead of 8.0.

### Cover on the way in

Leaves are cover too: a bird whose root is inside a Canopy box (tree crowns, hedges) is `InLeaves`, flies at 0.6 speed and cannot be targeted by the hawk or the seagull (see [[Architecture]] "How leaves work").

Every straight line from a nest to the plaza crosses at least one piece of cover (a Canopy box, roof, awning, arch top or bridge deck, inside it or under it) at 10, 20, 30 and 40 studs up. Pieces crossed (10 / 20 / 30 / 40): Big Tree 1/1/1/1 (the axis tree), Church 2/1/1/1, Chimney 2/2/1/1, Water tower 1/1/1/1, Ferris 3/3/2/1, Billboard 2/1/1/1, Clock tower 2/1/1/1, Lamppost 5/2/1/1. At 40 it is always a big tree's canopy.

## Food

| Food | Where | Guard |
| --- | --- | --- |
| 10 fries | 5 picnic blankets on the plaza, radius 30 round (0, 0) | none |
| 4 hot dogs | Hot dog cart (-107, 120), beside the SW diagonal path | Vendor |
| 2 pizzas, 2 sodas | Cafe tables (150, -163) and (150, -137) | Chef |
| Wedding cake | Bandstand (150, 150), under its roof | Guard |
| 2 hot dogs, 1 pizza | Camper's picnic blanket in the grove clearing (-150, -150) | Camper |
| 4 snackers' food (2 fries, 2 hot dogs) | in hand, walking the path ring (radius 110) | the snacker |
| Rares | only on the plaza blankets: their Loot attachments carry `RareSpot` (RareService falls back to every food spot if none do). Seen in a playtest: a rare fry at radius 30. | none |

## Humans

| Human | Post (X, Z) |
| --- | --- |
| Vendor | -107, 129 |
| Chef | 162, -150 (under the cafe awning) |
| Guard | 150, 128 (defends the bandstand centre, 150, 150) |
| Camper | -141, -150 (orange; chases thieves like the Vendor) |
| 4 snackers | the path ring, radius 110 round (0, 0) |
| Bread Lady (event) | walks in from the east street (365, -26) through the east arch to the bench spot (46, 2), and back out the same way. WalkSpeed 16 (was 10): about 20 s in. |
| Pest Control, Hawk, Seagull | come to the birds; Pest Control starts 70 out from the nest (was 90, which put him behind the edge wall); the hawk circles radius 90 at 80, the seagull radius 110 at 75 |

## Perches and espresso (Workspace.GrowthSpots)

| Perch | X, Z | Height | Risky |
| --- | --- | --- | --- |
| GroveClearing | -150, -141 | 0 | no (beside the Camper; he chases only thieves) |
| GroveRock | -178, -102 | 9 | no |
| CafeAwning1 | 118, -172 | 10 | no |
| CafeAwning2 | 172, -118 | 10 | no |
| Bridge | -150, 150 | 8.5 | no |
| BenchRing1 | 110, 46 | 4.5 | no |
| BenchRing2 | -110, 46 | 4.5 | no |
| BenchRing3 | 46, -110 | 4.5 | no |
| BandstandRoof | 150, 150 | 16 | yes (inside the Guard's DefendRadius) |
| FountainRim | -6, -6 | 2 | yes |

Espresso cups: (147, -166) and (147, -140), on the cafe tables. WildPigeons' fallback table (used only when the folder is missing) has the same points.

## Landmarks and quarters

| Thing | X, Z | Top | Notes |
| --- | --- | --- | --- |
| Plaza | 0, 0 | 0.3 | stone circle radius 40, Fountain in the middle (basin 18 x 18, statue 22) |
| Hedge ring | radius 75 | 6 to 11 | 35 Hedge models (no collision, Canopy boxes); open 10-stud gaps where the diagonal paths cross |
| Hedge arches | N, E, S, W at radius 75 | 13 | solid, a 6-stud gap birds fit through and the hawk does not |
| Path ring | radius 110 | 0 | `Paths.PathLoop` (220 wide) for the snackers, plus 40 visible segments |
| Paths | axes r 40 to 290, diagonals r 40 to 180 | 0 | `Paths.Walkways`, no collision |
| Tree avenues | each diagonal | to 41 | a big tree by the hedge (r 88), then 4 Trees with touching crowns (r 130 to 172); nothing on the path ring |
| Axis trees | beside each axis path at r 200 | to 41 | high cover on the N, E, S, W nest lines |
| NW Forest grove | -150, -150 | to 50 | 2 BigTree, 6 Tree, 6 YoungTree, 5 Hedge, 6 Rock within radius 60; the Camper's picnic in the clearing in the middle; the NW path runs in |
| NE Cafe market | 150, -150 | 10 | Cafe (2 tables, Chef), the old rain awning over the Chef, 4 stalls (counter, posts, awning at 9 to fly under), a big tree on the diagonal at (185, -185) |
| SE Bandstand | 150, 150 | 16 | 32 x 32 stand, roof on 4 posts (gap 11 under it), open lawn round it |
| SW Pond | -150, 150 | 8.5 | water disc radius 32, stone bridge along the diagonal (deck at 7 to 8.5, a 6-stud gap under it), 7 rocks round the edge, 2 trees beside it |
| Rain shelters | Awning (166, -150), Bus shelter (150, 0), Gazebo (-150, 0) | 10 | the last two roof the E and W axis paths |
| Bread Lady's bench | 52, 2 | 5 | east plaza edge, facing the fountain |
| Ring benches | r 118 at 22.5, 157.5 and 292.5 degrees | 4.5 | perches |

Minimap outlines (`FlockHeistMapShape`): plaza, hedge ring, path ring, grove, pond, bridge deck, stall awnings, the four arch tops, cafe area, bandstand, hot dog cart, bench, clock tower, Big Tree platform.

Counts (`Workspace.Map`): 564 parts (470 Parts, 94 MeshParts), 171 Models, 787 instances. Forest models by Role: 12 BigTree, 23 Tree, 6 YoungTree, 40 Hedge, 13 Rock.

## Above tree height

Below 50 the park is dense: canopies, roofs, awnings, arches and the bridge on every nest line. Above the tallest canopies (about 50) there are only the nest poles on the edge, so high flight is open sky up to the cap at 120, about 70 studs of it. The Ferris wheel (to 61) is see-through and has no collision.

## Can a player knock cargo loose mid-air?

Yes. The peck (R, or the Peck button) has no ground check. After a 0.25 s wind-up and dash, every bird within 7 studs of the beak (8 near your own nest) is hit, in the air or not. A hit bird carrying loot drops it (Grip never helps), is dizzy for 1 s and knocked back; the pecker takes the loot at once if their claws are free. Cooldown 4 s. Join-shielded birds cannot be hit. Flying into another bird at 30+ studs/s stuns and drops the loot of the bird that flew into it, not the one it hit.
