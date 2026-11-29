---
tags: [build, code]
updated: 2026-11-29
---

# Architecture

The server owns the cargo and the humans. Each client only flies its own bird.

## Scripts

| Script | Studio path | Type | Job |
| --- | --- | --- | --- |
| Config | ReplicatedStorage.FlockHeist.Config | ModuleScript | Every tuning number, the loot table, shout lines and sound ids |
| Sfx | ReplicatedStorage.FlockHeist.Sfx | ModuleScript | Plays a sound from Config.Sounds at a part (server or client) |
| Main | ServerScriptService.FlockHeist.Main | Script | Players, remotes, squawk, Lift upgrades, wiring the services together |
| Greybox | ServerScriptService.FlockHeist.Greybox | ModuleScript | Builds the test park from code at server start |
| CargoService | ServerScriptService.FlockHeist.CargoService | ModuleScript | Grab, combined Lift, carrying, banking, respawn, snacks held by Snackers |
| Celebration | ServerScriptService.FlockHeist.Celebration | ModuleScript | Bank burst, sound, floating "+value", server-wide message for big loot |
| CargoQuirks | ServerScriptService.FlockHeist.CargoQuirks | ModuleScript | Cargo personality: pizza slices, cake quality, soda fizz. Label text, payout, tilt |
| SeagullService | ServerScriptService.FlockHeist.SeagullService | ModuleScript | The seagull bandit: circle, approach, telegraph, swoop, flee with stolen cargo |
| OrderService | ServerScriptService.FlockHeist.OrderService | ModuleScript | Order Up: a new ordered loot type every 60 s, pays x3 once |
| HumanService | ServerScriptService.FlockHeist.HumanService | ModuleScript | Vendor, Chef, Guard and Snackers: chase, swat, distraction, shouts |
| FlightClient | StarterPlayer.StarterPlayerScripts.FlockHeist.FlightClient | LocalScript | Flight, input, on-screen status, swat knockback, dive FOV, wind |

Source files live in `src/` with the same folder layout.

## How they talk

```mermaid
flowchart LR
  subgraph Client[Each player's device]
    FC[FlightClient]
  end
  subgraph Server[Roblox server]
    M[Main]
    CS[CargoService]
    HS[HumanService]
    GB[Greybox]
    CEL[Celebration]
    CQ[CargoQuirks]
    SG[SeagullService]
    OS[OrderService]
  end
  SFX[(Sfx)]
  CFG[(Config)]
  FC -- "Drop, Squawk (RemoteEvents)" --> M
  M -- "Notify, Swatted, Jolt (RemoteEvents)" --> FC
  OS -- "Order* attributes on ReplicatedStorage.FlockHeist" --> FC
  CS -- "label, payout, step" --> CQ
  CS -- "payout multiplier" --> OS
  SG -- "airborne carriers, steal, release" --> CS
  CS -- "recovered" --> SG
  CS -- "Lift, CarrySpeed, DizzyUntil, Carrying (player attributes)" --> FC
  M --> CS
  M --> HS
  GB --> M
  HS -- "asks who holds guarded loot; swats; adds snacks" --> CS
  CS -- "robbed" --> HS
  CS -- "banked" --> CEL
  SFX -.-> FC
  SFX -.-> CS
  SFX -.-> HS
  SFX -.-> CEL
  CFG -.-> FC
  CFG -.-> CS
  CFG -.-> HS
```

## Server to client contract

| Channel | Name | Direction | Meaning |
| --- | --- | --- | --- |
| RemoteEvent | Drop | Client to server | Let go of my cargo |
| RemoteEvent | Squawk | Client to server | Distract humans near me |
| RemoteEvent | Notify | Server to client | Short message for the screen (also sent to everyone for big steals) |
| RemoteEvent | Swatted | Server to client | You were swatted from this position: apply knockback |
| RemoteEvent | Jolt | Server to client | Fizzing soda: add this sideways push to the bird |
| Folder attribute | OrderLootId, OrderLoot, OrderEndsAt | Server sets | The live order and when it ends (server time) |
| Folder attribute | OrderFilledBy, OrderFilledAt | Server sets | Who filled the last order, for the HUD |
| Player attribute | Lift | Server sets | This bird's Lift |
| Player attribute | CarrySpeed | Server sets | Speed multiplier while carrying, 0.35 to 1 |
| Player attribute | DizzyUntil | Server sets | Server time until which the bird cannot flap |
| Player attribute | Carrying | Server sets | Name of the held loot, or empty |
| leaderstats | Crumbs, Lift | Server sets | Shown on the player list |

## How carrying works

1. A grab adds the player to the cargo's carrier list and draws a rope (a Beam, visual only).
2. Every frame the server sums the carriers' Lift.
3. Below the Weight: the cargo stays put. Carriers who stray let go.
4. At or above the Weight: the cargo is anchored and eased toward the average carrier position, hanging below it.
5. Surplus Lift raises CarrySpeed from 0.35 toward 1. The client's flight reads it.
6. Inside the nest radius the cargo is banked and every carrier is paid in full.
7. With no carriers left it falls, and returns home after 20 seconds.
8. Snacker food is cargo with a holder: it follows the snacker's head until a bird grabs it. The grab tells HumanService the snacker was robbed. The snacker gets a new snack 10 seconds after the theft, once nobody is carrying the old one.
9. Banking calls Celebration after the payout toasts, so the server-wide message for big loot is not overwritten.
10. The payout is CargoQuirks.payout (fewer slices or a lower cake quality pay less) times OrderService.claim (x3 for the ordered loot, once). Every carrier still gets the whole amount.
11. CargoQuirks reads the carriers' average velocity every step while cargo is lifted. The cake compares against a 0.15 s running average because the server sees client velocity smoothed by the network.
12. The seagull steals by setting the cargo's Thief: the cargo dangles from the seagull and its prompt stays live, so a bird can grab it back. After 8 s the cargo goes home.

## How humans work

Anchored blocks slid along the ground by the server. States: Idle, Chase, Distracted, Return, plus Walk and Shocked for Snackers. A human who spots a theft is startled for 0.8 s, then chases whoever holds loot they guard. In range, a swat winds up for 0.4 s and lands only if the bird is still in range. They give up after nine seconds (four for Snackers) or 95 studs. A squawk within 45 studs distracts for four seconds, never the human you are robbing, and distracted humans never swat. Every human shouts a random line from Config.Shouts when they spot a theft, swat, miss, give up or are robbed. Snackers walk a loop around the picnic lawn; robbed, they flail for two seconds, then chase. Humans cannot fly, so height is safety.

## How the seagull works

One anchored part with welded wings, moved by the server. It circles at 75 studs. When cooldown allows, it picks the nearest bird whose cargo is in the air, flies to a point behind and above it, glows and screeches for 1 s, then swoops in a straight line aimed where the bird is heading (lead aim). A pass within HitRadius steals the cargo. Dodging means changing course after the swoop starts: a hard turn or a dive. The server judges the hit on the bird's replicated position, which lags; SwoopSpeed and HitRadius are tuned so a real dodge still registers.

## How flight works

Client-side. After the first flap the Humanoid is held in the Physics state (with PlatformStand) and driven by a LinearVelocity and an AlignOrientation. Holding jump keeps flapping. A Swatted event throws the bird away and up, and frees the AlignOrientation for a short spin. Diving widens the camera FOV, and wind streaks show above 40 studs/s. Airborne birds always glide. Flaps set upward speed and cost stamina. Diving raises speed and sink rate. A short downward raycast, which ignores loot, decides landing.

## Known shortcuts

| Shortcut | Replace when |
| --- | --- |
| The avatar flies; no bird model | After Gate 1 |
| Humans are blocks with no pathfinding | Phase 1 |
| Park is rebuilt from code at every start | When Pigeon Park is built by hand |
| Client controls its own flight with no server checks | Before public launch |
| Nothing is saved | Phase 1 |
| The bank "+value" tween runs on the server, so it can look steppy on a laggy connection | If it looks bad in the phone test |
| Particle and bubble styling numbers sit in Celebration, HumanService and FlightClient, not Config | If they need tuning |
| Seagull hits are judged on the server's lagged view of the bird | If dodging feels unfair on phones or high ping |
| ProximityPrompts only show for loot on screen; big cargo must be looked at to grab | Fine for players; tests must aim the camera |

Related: [[Prototype 0 Plan]], [[Core Loop and Mechanics]]
