---
tags: [build, plan, flight]
date: 2026-12-04
---

# Flight Boost Implementation Plan

**Goal:** hold-to-boost flight for chases, as in [[Flight Boost Design]] (approved 2026-12-04).

**Architecture:** the boost maths are two pure functions in Config, shared by FlightClient (players) and BotService (bots), so both follow one rule. Each side keeps its own tank state next to today's stamina. `Config.Flight.StaminaMode` picks Boost or today's Climb rules at script start.

**Tech:** Luau, Rojo to Studio, the project's self-check pattern (`assert` at module load) plus scripted playtests. No test runner exists; checks are self-checks and playtest probes.

**Spec:** `docs/02 Build/Flight Boost Design.md`

## Global constraints

- Every number in Config (`Config.Boost`, `Config.Hud.StaminaArc*`, `Config.Bots.Boost*`). No magic numbers.
- Boost is Look-scheme only; Classic is untouched.
- `StaminaMode = "Climb"` must behave as today (apart from the always-visible arc).
- Skill tree untouched.

## Review focus

1. Holding Boost on the ground, then taking off: no drain on the ground, boost starts once flying.
2. Boost held through a swat or wall stun: no drain while dizzy, resumes after.
3. Heavy cargo at exactly Lift: boost still adds 25% of the extra, never negative.
4. Speed level 15 plus espresso plus boost: never above `Boost.MaxSpeed` from boost.
5. Phone: Boost held with the left thumb while Flap is held with the right: both work.

---

### Task 1: Config, shared maths, icon and key row

**Files:** `Config.luau`, `UIStyle.luau`, `BirdService.luau`

- [ ] `Config.Flight.StaminaMode = "Boost"`.
- [ ] `Config.Boost = { Drain = 35, RegenDelay = 1.5, RegenAir = 12, RecoverShare = 0.3, LowShare = 0.25, Extra = 0.6, HeavyShare = 0.25, Acceleration = 60, MaxSpeed = 90, ClimbSpeedShare = 0.6 }`.
- [ ] `Config.boostTarget(cruise: number, carrySpeed: number): number`: cruise + Extra × cruise × max(HeavyShare, clamp((carrySpeed − Cargo.MinCarrySpeed) / (1 − MinCarrySpeed), 0, 1)), at most `Boost.MaxSpeed`, and never below cruise.
- [ ] `Config.climbSpeedShare(pitch: number, maxClimb: number): number`: 1 at or below level, falling linearly in sine to `ClimbSpeedShare` at `maxClimb`.
- [ ] Self-checks at load: boostTarget(46, 1) = 73.6; boostTarget(46, 0.35) = 46 + 0.25 × 27.6 = 52.9; boostTarget(80, 1) = 90 (cap); climbSpeedShare(0, x) = 1; climbSpeedShare(max, max) = 0.6.
- [ ] Boost mode: `Stats.Stamina.Effect` "+8 boost tank", `Short` "Bigger boost" (formatted from PerLevel).
- [ ] `Config.Hud`: `StaminaArc` sizes; `Boost` button size 52, `BoostRing` blue. `Config.Icons.Boost = "line:Boost"`; `UIStyle.LineIcons.Boost` (forward double chevron with a speed line).
- [ ] `Config.Bots.BoostChaseRadius = 60`, `BoostRaceShare = 0.6`.
- [ ] `UIStyle.KeyRow`: "Boost" after Flap, key "Shift", only in Boost mode (keyRowOffset skips it otherwise; the row stays centred).
- [ ] BirdService: `StarterPlayer.EnableMouseLockOption = false` at server start in Boost mode.
- [ ] Studio: play once, self-checks pass, console clean.

### Task 2: Player boost (FlightClient)

**Files:** `FlightClient.client.luau`

- [ ] Tank state on `bird`: `Boosting`, `BoostHeld`, `BoostLocked`, `BoostReleasedAt`. Tank = `bird.Stamina`, size `staminaMax()`.
- [ ] Input: Left Shift and ButtonL2 (ContextActionService, held), phone Boost button (InputBegan/Ended, like Flap) in Dive's slot, keycap in the row. Built only in Boost mode.
- [ ] `stepLook`: boosting = held, flying, steering, not dizzy, not dashing, not in leaves, not locked, tank > 0. Cruise target × `Config.climbSpeedShare`; boosting raises toward `Config.boostTarget` at `Boost.Acceleration`. Drain while boosting; regen after `RegenDelay` (air `RegenAir`, ground `Flight.StaminaRegenGround`); lock at 0 until `RecoverShare`. Climb drain, Tired and flap cost are off in Boost mode.
- [ ] Arc replaces the ring: always shown, blue fill, red when locked or under LowShare.
- [ ] Playtest probe (phone emulator and PC): hold Boost 4 s level: speed about 73.6, tank empties in about 2.9 s and locks; release: no refill for 1.5 s, then 12/s. Climb: tank unchanged, speed below level.

### Task 3: Bots

**Files:** `BotService.luau`, `CargoService.luau`

- [ ] Same rules in `stepFlight` (Boost mode): free climbs, slower climbs, no Tired, flaps free; rest only when dizzy or banking.
- [ ] `wantsBoost(b): boolean` from the design's table (Flee; Defend with raider within 60; carrying home with a danger seen; heading to a `Roll` or `Rare` part with tank above 0.6).
- [ ] `CargoService.spawnRare` sets attribute `Rare` (the rarity) on the part.
- [ ] Playtest probe: a fleeing bot's speed rises above cruise and its tank drains and refills.

### Task 4: Hawk check, docs

- [ ] Scripted test: a bird boosting straight while the hawk dives on it is caught; a sharp turn dodges.
- [ ] Session log, Architecture (how flight works), Tuning Log (none yet), CLAUDE.md status line; sync by hash, save, commit.
