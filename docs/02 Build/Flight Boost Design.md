---
tags: [build, design, flight]
date: 2026-12-04
status: waiting for Pavel's approval
---

# Flight Boost Design

Change 2 of 2 in the flight rework (change 1, continuous wing beats, shipped in cloud version 244; see the [[2026-12-04]] session log, session 22). Branch `experiment/match`.

## Why

Pavel wants flight to feel like **chases**: escaping with loot, catching a thief, dodging the hawk, racing to a rare spawn. Stamina today only limits climbing, is invisible when full, and is never a choice. It becomes a **boost tank** you spend to go faster. **Spending boost must be a decision**, not something held down all the time.

## Goals

- Hold a Boost control to fly faster, draining the tank. The tank refills when you stop.
- Boost is weaker the closer cargo Weight is to your Lift.
- Climbing costs nothing, but is slower than level flight. Cargo still lowers the steepest climb; the height cap (`Config.Flight.MaxAltitude`) stays.
- The tank shows as a thin blue arc beside the bird, always visible.
- The Stamina upgrade becomes a bigger tank.
- Bots boost under the same rules.
- A Config switch keeps today's stamina rules for comparison.

## Non-goals

- The skill tree is not touched. "Deep breath" (Explorer1, max stamina +8) adds to the tank because the tank is max stamina.
- The Classic flight scheme keeps its own rules; boost is for the Look scheme only.
- No server-side speed checks (players' flight is client-owned today; that is unchanged).
- No new sounds or particles beyond what speed already triggers (FOV and wind streaks follow speed already).

## Anti-goals

- Boost held down all the time: a tank that never runs dry, or refills while held.
- Boost that outruns a hawk dive in a straight line.
- Boost that clashes with hold-to-flap on a phone.

## Approaches

The style of spending was Pavel's choice.

| Approach | Trade-off | |
| --- | --- | --- |
| **Hold to boost:** drains while held | Smooth for long chases; needs a brake on "always held" | **Chosen by Pavel** |
| Burst: each tap is a fixed 1.5 s burst for a fixed cost | Every burst a clear decision; less control mid-chase | Not chosen |
| Charges: the tank holds whole charges | Upgrades would have to add whole charges: lumpy | Dropped |

**The brake on holding it all the time** (my call, so hold still means a decision): a full tank lasts about 3 s; refilling waits 1.5 s after you let go and then takes about 7 s in the air; running dry locks boost until the tank is back to 30%.

Phone control (my proposal, Pavel to approve): **a Boost button you hold**, in the empty spot left of Peck (Dive's spot, hidden in Look flying), blue ring (stamina colour). Gestures were dropped: double-tap Flap clashes with quick flaps, a swipe off Flap clashes with hold-to-flap, pushing the joystick to its edge fires by accident.

```
                     [Grab]       <- only when something is in reach
           (Squawk)
 (Boost) (Peck)  (  FLAP  )
```

## The design

### Switch

`Config.Flight.StaminaMode = "Boost"` (new rules) or `"Climb"` (today's rules, unchanged). Read once at script start by FlightClient and BotService. Changing it is an edit and a restart, like `Config.Flight.Scheme`.

### Controls

| Device | Boost | Notes |
| --- | --- | --- |
| PC | Left Shift, held | `StarterPlayer.EnableMouseLockOption` is set to false at server start (BirdService, next to StarterCharacter), because Shift toggles Roblox's shift-lock. Look flying already locks the camera. A "Shift / Boost" keycap joins the PC key row after Flap. |
| Phone | Boost button, held | Dive's slot left of Peck (Dive is Classic only, so they never show together). Blue ring. Label "Boost" in the first match, like the others. |
| Gamepad | ButtonL2, held | |

Boost only does something while flying. On the ground the control does nothing (no take-off). The phone button and the PC keycap show whenever the action buttons do (like Peck), in Boost mode only; in Climb mode they are not built.

### Tank

New `Config.Boost` table (every number below lives there):

| Name | Value | Meaning |
| --- | --- | --- |
| `Drain` | 35 | tank per second while boosting (100 lasts about 3 s) |
| `RegenDelay` | 1.5 | seconds after letting go before it refills |
| `RegenAir` | 12 | per second in the air after the delay |
| `RegenGround` | uses `Config.Flight.StaminaRegenGround` (45) | per second standing, after the delay |
| `RecoverShare` | 0.3 | run dry: no boost until the tank is back to this share |
| `LowShare` | 0.25 | the arc turns red below this share, and while locked |

Tank size is today's `staminaMax()`: `Config.Flight.StaminaMax` + Stamina level × `Config.Stats.Stamina.PerLevel` + Explorer1.

### Speed

- **Boosted cruise** = cruise + `Config.Boost.Extra` × cruise × cargo share, where cruise is today's `FlyLook.CruiseSpeed × carry × speedBonus()`.
  - `Extra` = 0.6 (+60% at full strength).
  - **Cargo share** = (CarrySpeed − `Cargo.MinCarrySpeed`) / (1 − `MinCarrySpeed`), clamped 0 to 1, never below `Config.Boost.HeavyShare` = 0.25. So an empty beak gets the full +60%; cargo at exactly your Lift gets a quarter of it.
  - While boosting, speed rises toward boosted cruise at `Config.Boost.Acceleration` = 60 studs/s²; after letting go it drains back to cruise at today's `FlyLook.Drag`.
- **Cap:** boosting never pushes speed above `Config.Boost.MaxSpeed` = 90 studs/s, whatever Speed level or espresso says. The hawk dives at 120 (`Timeline.Hawk.DiveSpeed`), so a straight-line boost cannot outrun it; a sharp turn still dodges it (its dive turns at 35 degrees/s). A dive can still reach `FlyLook.MaxSpeed` (95) as today; the cap is on what boost adds.
- **Leaves:** in leaves boost does nothing (today's rule: leaves brake to cruise at once); the tank does not drain there.
- **Steering input:** boost applies only while steering (a direction held). With no input the bird keeps today's slow sinking glide and the tank does not drain.
- **No boost** while dizzy (swatted, stunned), splatted, or during a peck dash; the tank does not drain then. Holding the control through it resumes boost when it ends.
- Boost never slows a bird that is already faster than boosted cruise (a dive): it simply adds nothing, but the tank still drains while held, so holding it in a dive is a waste. My call: simple and honest; the arc shows the cost.

### Climbing

In Boost mode:

- Climbing costs nothing. `FlyLook.ClimbDrain`, `TiredGlideDegrees`, `TiredRecoverShare` and the Tired state are not used.
- **Climbs are slower:** the cruise target is multiplied by a factor that falls from 1 when level to `Config.Boost.ClimbSpeedShare` = 0.6 at the steepest allowed climb (by the climb's sine over the sine of the steepest climb). Boost still adds on top while climbing.
- The steepest climb stays `FlyLook.MaxClimbDegrees` × carry; `MaxAltitude` stays.
- **Flap presses** are free (no `FlapCost`); `FlapCooldown` stays.

### The arc

Replaces the 12-dot ring, in both modes:

- A thin arc of short segments on the bird's right (the ring's BillboardGui place, `Config.Hud.StaminaOffset`), about 110 degrees, reading as one thin line. Sizes in `Config.Hud` (`StaminaArc*`).
- **Always visible** while the bird has a body and the results screen is not up (today it hides when full).
- Filled segments blue (`UIStyle` Blue, `#6FB3FF`); empty ones dark and faint; all red while locked or below `LowShare`. In Climb mode red means below `LowShare` or dizzy, as the ring does today.

### Stamina upgrade

The Stamina stat keeps its numbers (+8 tank per level). In Boost mode its text reads "+8 boost tank" and "Bigger boost" instead of "+8 max stamina" and "Longer climbs" (new `BoostEffect` and `BoostShort` fields beside `Effect` and `Short` in `Config.Stats.Stamina`; wherever the Upgrades panel shows Effect/Short it picks by mode).

### Bots

BotService runs the same rules (tank, drain, delay, lockout, cargo share, cap, free climbs, slower climbs). A bot holds boost while flying and steering when one of these is true, and lets go when it stops being true or the tank runs dry:

| When | Extra condition |
| --- | --- |
| Flee job | always |
| Defend, chasing a raider | raider within `Config.Bots.BoostChaseRadius` (60 studs) |
| Gather, carrying home | a danger is in sight (the same dangers that can trigger Flee) |
| Gather, heading to rare loot: a part with a `Roll` attribute (Shiny or better), or an announced rare spawn | tank above `Config.Bots.BoostRaceShare` (0.6), so it keeps some for escapes |

Announced rares (`CargoService.spawnRare`) carry no attribute a bot can read today; the builder adds a `Rare` attribute (the rarity's name) to the part there. Bots never boost while arriving at a landing spot, perched, dizzy or banking.

Bots react to dangers after `ReactMin..ReactMax` as today, so their boost starts late in the same way. Their "Rest until TakeOffShare stamina" rule is not needed in Boost mode (flight is free); they rest only when dizzy or banking.

### Done means

- With `StaminaMode = "Climb"`, flight, bots and the arc's numbers behave as today (the arc now always shows).
- With `"Boost"`, in a playtest on PC and the phone emulator:
  - holding Boost speeds the bird up and drains the arc; it lasts about 3 s; letting go refills after 1.5 s; running dry locks it until 30%;
  - a fry (light) boosts near the full +60%; cargo at your Lift boosts about a quarter of it;
  - climbing never drains the arc and is visibly slower than level flight;
  - the phone layout keeps Flap's hold-to-flap working while Boost is held with the other thumb;
  - bots boost while fleeing, and their arc-equivalent never goes below zero;
  - **a hawk dive catches a bird boosting in a straight line**, and a sharp turn still dodges it (scripted test: force the hawk event onto a boosting bird).
- Every new number is in Config; the self-checks pass; the console has no errors from our scripts.
- Tuning after Pavel's playtest goes in the [[Tuning Log]].

## Left to the builder

- The Boost button's icon (from UIStyle's icon set; a speed or wind icon, else a "»" glyph).
- How the arc segments are drawn, within the look above.
- Code layout: the tank logic should live in one place each for the client (FlightClient) and the server (BotService), following how stamina is written today.
- Whether the server needs to know a bird is boosting: today nothing on the server reads it; add an attribute only if a test or a bot needs it.
