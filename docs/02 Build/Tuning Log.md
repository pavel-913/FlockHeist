---
tags: [build, tuning]
updated: 2026-12-05
---

# Tuning Log

Every Config change that came from playing goes here, newest first. Change one value at a time.

| Date | Setting | From | To | Why |
| --- | --- | --- | --- | --- |
| 2026-12-05 | Settings (whole table) | (new) | see Config | Player settings. Defaults = the game before settings (volume x1, look speed x1, invert off, detail Auto, feed on). Steps from the brief (5 each); not tuned by playtest |
| 2026-12-05 | AntiCheat.Mode | "Correct" | "Log" | Quiet public test: log breaches only, to see how often real phones exceed LagSeconds 1 (kept). Switch to "Correct" after a week of logs |
| 2026-12-05 | Combat.RollChickText | (new) | "On a roll! +%d for your chick" | Chick mode: the roll bonus joins the plate payout |
| 2026-12-05 | AntiCheat (whole table) | (new) | see Config | Security audit. BaseSpeed 110 x Tolerance 1.25 is above every legal top speed (95 dive cap); LagSeconds 1.5 → 1 after a Studio test let a 218-stud teleport through. Legal 95 studs/s for 4 s: no breach |
| 2026-12-05 | Cargo grab reach slack | +4 inline | AntiCheat.ReachSlack 4 | Same value, moved to Config |
| 2026-12-05 | Decrees.OutOfPool | (new) | { LowGravity = true } | Low gravity soak: 16 bot stuck events. Out of cards and random rolls; module kept |
| 2026-12-05 | Raid.TestStartTrophies | 3 | 0 | Public release rule |
| 2026-12-05 | Chick.FullSizeScore | 200 | 450 | The 5-min chick soak winner now scores 219, so 200 was reached by minute 5 of a 10-min match |
| 2026-12-05 | Guide.AirStart* , SnackerRadius, FlapHint*, NestNearDistance, RivalNestDistance, ShieldSeconds, BotRaidFreeSeconds; Analytics (whole table) | (new) | see Config | First minute and analytics. Starting values from the brief; not tuned by playtest. See "First minute and analytics values" below |
| 2026-12-05 | Chick.EatBaseSeconds, EatMaxSeconds | 8, 120 | 45, 150 | Pavel's hand-play of chick mode: plates were nearly always empty, nothing to raid. 5-min chick soak after: plates averaged 1.5 items, 2 raids |
| 2026-12-05 | Chick.PriceMultiplier | (new) | 0.2 | Chick-mode scores are about a fifth of the old mode's (soak winners 94 vs 638), so Upgrades prices were 5x too dear. Lift level 2: 32 → 6 |
| 2026-12-05 | Collection (whole table), Data.StudioStoreName, SchemaVersion, NoSaveMessage, NoSaveToastDelay, DebugFailSeconds | (new) | see Config | Saving and the bird collection. Starting values from the brief; not tuned by playtest. See "Collection and saving values" below |
| 2026-12-05 | Chick (whole table), Match.LogSampleSeconds, LogLeaderCheckSeconds, Hud.PlateIcon, Sounds.Gulp, Sounds.Cheep | (new) | see Config | Chick mode experiment, off by default. Starting values from the spec; FullSizeScore 200 from the 5-min chick bot soak (winner 94, so a 10-min winner lands near full size). See "Chick mode values" below |
| 2026-12-04 | Bird.GroundProbe (BirdClient ground check: ray to ball) | thin ray | 0.8 studs radius | Pavel: wings opened while walking with WASD. Tested: 0 of 152 walking frames on the nest and 0 of 151 on the lawn showed spread wings |
| 2026-12-03 | Bots.Personalities.Coward.HomeRadius | 130 | 230 | Soak test: nests sit at the park edge, 0 to 2 foods within 130 studs (Nest6 none); Cowards banked 0 to 1 in 3.5 min. At 230 every nest has 6+ foods; Cowards banked 4 and 2 in 5 min |
| 2026-12-03 | Bots.Enabled | false | true | 5-minute soak (6 bots, no player flying): 0 stuck events, every bot banked; full solo match ran without errors |
| 2026-12-03 | Bots.ArriveSlowRadius, ArriveStopRadius, ArriveSpeed, DescendSpeed, DescendCatchUp, ArriveEase | (new) | 25, 6, 10, 8, 0.8, 4 | Pavel's arrival spec (25 and 6). Speeds are first guesses; soak showed no overshoot or circling |
| 2026-12-02 | Hud.PopSparkle, PopSparkles, PopTrailEvery, PopSparkleSeconds | 6, 8, 0.03, 0.45 | 11, 12, 0.02, 0.6 | Reward pop sparkles were 4 to 8 px and shrank to nothing, invisible in the PC playtest captures; seen on the phone bank after the change |
| 2026-12-02 | Cargo.GrabSecondsPerWeight, GrabMaxSeconds, GrabInstantBelow | food instant | 0.08 s per Weight, at most 1.0, under 0.15 instant | Pavel: heavier food takes longer to grab. Tested: fry instant, soda 0.16, hot dog 0.24 (ring filled in 0.24 s), pizza 0.48, cake 1.0 |
| 2026-12-02 | Flight.SplatSeconds, SplatHopSpeed, SplatFeathers, SplatStarRate, SplatStarHeight | (new) | 1.0, 14, 10, 10, 1.5 | Pavel: a crash landing lies flat for 1 s. Tested: flat 0.4 s after touchdown, stood up 1.0 s after it |
| 2026-12-02 | Labels.KeyChip, KeyChipLift (replace KeyBeside) | key cap beside the item | 28 px chip, 0.4 studs above it | Pavel: the E prompt becomes a key chip on the item |
| 2026-12-02 | Timeline.GoldenHour.CrumbMultiplier | x2 on every Crumb earned | x2 on banking only (bank payouts, revenge bonus, leader raid bounty) | Pavel: trophy income should not double. Tested: a 5-Crumb fry paid 10, income stayed 0.24/s |
| 2026-12-02 | Timeline.PestControl.Range | nearest bird within 60 | the leader within 60 first, else the nearest bird within 60 | Pavel: Pest Control should go for the leader. Same value, new meaning |
| 2026-12-02 | Timeline.PestControl.NetGraceSeconds | (new) | 3 | Scripted playtest: a bird let out of the cage was netted again at once, every 4 s, while it stood still |
| 2026-12-02 | Timeline (whole table) | RareAt etc. | Schedule table, Hawk, new BreadLady and PestControl numbers, GoldenHour.MusicId | Slice 2 brief. Starting values, not yet hand-played: hawk dive 120 studs/s turning 35°/s, 1.5 s warning and stun; nets 35 studs/s every 2.5 s, 3 s cage; Bread Lady 40 pieces over 60 s |
| 2026-12-02 | Impact (whole table) | (new) | MinSpeed 30, StunSeconds 1.5, Bounce 0.3, KeepSpeed 0.2 | Wall stun. Cruise (46) into a wall stuns; a glide (16) or a glancing scrape does not. Not yet hand-flown |
| 2026-12-02 | FlyLook.Crosshair, CrosshairOpacity | (new) | 14, 0.85 | Ring shown instead of the mouse cursor while the camera is locked |
| 2026-12-02 | Flight.Scheme, FlyLook (whole table) | (new) | "Look", see Config | "Fly where you look" controls. Starting values matched to Classic: cruise 46, glide sink 9, lean 40. Not yet hand-flown |
| 2026-12-02 | FlyLook.AimPitchOffsetDegrees | (new) | 15 | Scripted playtest: the default camera looks 15° down at the bird, so W from takeoff dived straight back to the ground. With 15 the bird holds altitude at the default camera |
| 2026-12-02 | FlyLook.TiredRecoverShare | (new) | 0.25 | Scripted playtest: at zero stamina, descending regenerated a sliver that let the bird climb again, so it crept upward on an empty bar |
| 2026-12-02 | FlyLook.SkimHeight, SkimSeconds, SkimMinShare, SkimPullRate | 25, -, 0.15, - | 25, 2, 0.1, 10 | Scripted playtest: a 60° dive at 95 studs/s hit the ground at 67 down. Now it levels to 17 down and touches down at a shallow angle |
| 2026-12-01 | Raid.SignHeight, SignDistance, OwnSignCompactDistance | 8, 60, 15 | (removed) | Nest signs are gone in the quiet HUD pass; LabelClient draws a marker and a nearby tag (Config.Labels). Not a playtest tuning change |
| 2026-12-01 | Raid.SignHeight, SignDistance, OwnSignCompactDistance | (new) | 8, 60, 15 | Nest signs above the bird, only nearby, your own one line up close. Tested on the A06 and iPhone: your label never covered the toast, your bird or the HUD in 60 camera views each |
| 2026-12-01 | Raid.StolenBannerSeconds | (new) | 6 | The red "stolen" banner stays long enough to tap. Tested: tapping it started tracking on PC and the A06 |
| 2026-12-01 | Guide.ForceShow, Guide.IncomeStepSeconds | (new) | false, 6 | First-minute guide: a testing switch, and how long "Your food earns Crumbs!" shows. Tested on PC and iPhone: step 4 showed for 6 s after the first income |
| 2026-11-30 | Cargo.TrophyHoldSeconds | (new) | 0.6 | Grabbing another player's trophy needs a hold; food stays instant. Tested on the A06: the fill took 0.6 s, then carrying |
| 2026-11-30 | Combat.FeedLinesTouch | (new) | 2 | Phone feed under the Lock button; PC keeps FeedLines 4 |
| 2026-11-30 | Match.MinimapSize, Rare.ArrowSeconds | 88, (set) | removed | The minimap size lives in UIStyle (80); the rare arrow is gone |
| 2026-11-30 | Timeline.MidRareMinSeconds, MidRareMaxSeconds, MidRareEventGap | (new) | 75, 105, 30 | Mid-match rares between 2:00 and Golden Hour. A 10,000-run simulation of the real values gives 3 rares 61% of the time, 4 the rest. Tested at 0.2x (15 to 21 s, gap 6): rares at 38.1, 57.4, 76.2, 96.3, 111.4 s, at least 6.3 s from the world event (50) and Pest Control (90), none in the break |
| 2026-11-30 | Timeline.CalmSeconds | (new) | 30 | Order Up and the seagull start at 0:30, as in [[Match Mode Design]]. Tested at 10: CalmOver and the first order at 10.0 and 10.7 s, cleared in the break, again at 10.0 and 10.3 s in the next match |
| 2026-11-30 | Timeline.RareAt, WorldEventAt, PestControlAt, GoldenHourAt, CountdownSeconds | (new) | 120, 240, 360, 480, 10 | Slice 2, from [[Match Mode Design]]. Tested scaled down (90 s match: 10, 20, 35, 60, 80): each fired within 0.1 s, nothing in the break, the next match restarted at 10 s |
| 2026-11-30 | Rare.MinIntervalSeconds, MaxIntervalSeconds | 120, 180 | (removed) | Rares now come only from the timeline: one at 2:00, then every 30 s in Golden Hour |
| 2026-11-30 | Timeline.BreadLady.Pieces, Seconds, GoldenChance, Scatter; Loot.Bread | (new) | 15, 30, 0.2, 5; Weight 1, Value 3, Income 0.5 | Given values; Income 0.5 and Scatter 5 are my guesses. Tested: 5 pieces in the first 10 s (2 Golden); a Golden piece banked for 5 |
| 2026-11-30 | Timeline.Rainstorm.Seconds | (new) | 45 | Tested at 30: every human reached a shelter, the Chef ignored a bird holding his soda for 6 s, all returned after |
| 2026-11-30 | Timeline.PestControl.Seconds, FlingEverySeconds, StunSeconds; FlingDistance, FlingFlightSeconds, FlingArcHeight, VanDriveSeconds, VanFrom | (new) | 45, 8, 4 (given); 14, 1.4, 12, 4, 70 (mine) | Tested with flings every 5 s: flings 5 s apart; a peck 3 s after a fling pushed the next one to 7.8 s; the visit lasted 45 s and the lock came back |
| 2026-11-30 | Timeline.GoldenHour.CrumbMultiplier, RareEverySeconds; ClockTime, TintColor, Saturation, TweenSeconds | (new) | 2, 30 (given); 17.8, (255, 214, 150), 0.15, 3 (mine) | Tested: a fry banked for 10, Lift cost exactly 40, locks refused, rares every 10 s (test value), light restored at the end |
| 2026-11-30 | Timeline.BannerSeconds, BannerFadeSeconds; Sounds.Banner, Tick, Crown | (new) | 2.5, 0.5; three free Creator Store sounds | Tested: five banners with the fanfare at their event times, countdown 10 to 1 with ticks, all three sounds load |
| 2026-11-30 | Match.AwardXp, Match.Awards | (new) | 10; Top Pecker, Biggest Heist, Master Thief, Biggest Flock | Tested: Player2 Biggest Heist (soda), Player1 Top Pecker (2 hits), Player3 Biggest Flock while Player1 had more pigeons |
| 2026-11-30 | Combat.BountyPairCooldown | (new) | 90 | Closes bounty farming: shutdown and leader bounties pay once per pecker-victim pair per 90 s. Tested: Player2's second peck on the leader 4.5 s later still hit but paid nothing ("No bounty ... (81s)"); Player3's peck on the same leader paid 25 |
| 2026-11-30 | Combat.* (peck) | (new) | WindupSeconds 0.25, HitRange 7, CooldownSeconds 4, DizzySeconds 1 (given); WindupLeanDegrees 25, DashSpeed 70, DashSeconds 0.15, BeakOffset 2, KnockbackScale 0.4, WhiffSeconds 0.6 (my starting values); DefenderRange 8, DefenderRadius 25 (the old nest swat's range and guard radius) | Competition pass. Tested: hit from 5 studs snatched a fry, victim dizzy 0.98 s; a bird flying sideways during the wind-up was missed ("whiff"); a second request inside 4 s was ignored; shielded late joiner untouched |
| 2026-11-30 | Raid.SwatRange, SwatWindupSeconds, SwatCooldown, DizzySeconds, GuardRadius | 8, 0.4, 1.5, 2, 25 | (removed) | The nest-only swat was replaced by the peck |
| 2026-11-30 | Combat.FeedLines, FeedSeconds, FeedFadeSeconds | (new) | 4, 6, 0.5 | Tested: five lines at once showed the newest four; all gone by 7 s |
| 2026-11-30 | Combat.StreakBanks, StreakWindowSeconds, RollBonus, ShutdownBonus | (new) | 3, 60, 0.1, 50 | Tested: roll on the 3rd bank in 17 s; 4th fry bank +1 (10% of 5, rounded); shutdown paid 50; a Vendor swat ended a roll |
| 2026-11-30 | Combat.LeaderPeckBounty, LeaderRaidBonus | (new) | 25, 0.25 | Tested: peck on the leader +25; raiding the leader's fry trophy +1 (25% of 5, rounded) |
| 2026-11-30 | Raid.SameVictimCooldownSeconds → Match.RepeatRaidSeconds | 600 | 90, cleared each match | Match fixes: 10 minutes is a whole match. Tested: second raid on Player1 refused with 1:28 left; the RaidCooldown_ attribute was gone at the next match |
| 2026-11-30 | Raid.RatingWindowDays, StatFloorPerLevel, RatingTickSeconds, TooSmallRatio, UnderdogRatio, UnderdogBonus | 7, 0.1, 1, 0.5, 2, 0.5 | (removed) | Raid Rating dropped: matches reset everyone. See [[Decisions]] |
| 2026-11-30 | Data.SnapshotSeconds | 5 | (removed) | Nothing left to snapshot: XP is written into the profile when earned |
| 2026-11-30 | Match.* | (new) | LengthSeconds 600, IntermissionSeconds 25, PodiumSeconds 8, CatchUpShare 0.5, Xp Place 100/70/50, Finish 20, PerBank 2, PerRaid 5, MaxVisiblePigeons 8, MinimapRange 260 | Match mode slice 1, [[Match Mode Design]]. XP values and minimap range are my starting guesses. Tested at LengthSeconds 90, then set back to 600 |
| 2026-11-30 | Stats.Lift.Effect | "+1 Lift" | "+1 Lift: recruit a pigeon" | Label only: Lift purchases are recruited pigeons now |
| 2026-11-30 | Data.DebugForceLoadFail | (new) | false | Testing aid. Tested true once: the player was kicked with KickMessage and their save was untouched |
| 2026-11-30 | Raid.SameVictimCooldownSeconds, InsuranceShare, RecoverySeconds | (new) | 600, 0.25, 60 | From [[Direction Decisions]]. Tested: second raid on the same victim refused with 9:47 left; revenge raid allowed through it; insurance +1 on a fry; highlight and arrow gone after 60 s |
| 2026-11-30 | Raid.RatingWindowDays, StatFloorPerLevel, TooSmallRatio, UnderdogRatio, UnderdogBonus, RatingTickSeconds | (new) | 7, 0.1, 0.5, 2, 0.5, 1 | From [[Direction Decisions]]; StatFloorPerLevel 0.1 is my starting guess (0.4 new bird, 6.5 fully upgraded). Tested: rating 6.5 blocked from a 0.72 nest; a 0.72 bird got +3 underdog on a Golden fry |
| 2026-11-30 | Rare.Kinds.Golden/Rainbow.Multiplier | 3, 6 | 1.5, 2 | From [[Direction Decisions]]: rarity buys prestige, not income. Tested: Golden fry paid 8 (7.5 rounded) and earned 1.5 Income |
| 2026-11-30 | Raid.IncomePerWeightPerSecond → Raid.IncomeUnit; Loot.*.Income | 0.2 per Weight | 0.2 per Income; fry 1, hot dog 2, soda 1.5, pizza 4, cake 8 | From [[Direction Decisions]]. Tested: 4 fries + hot dog at x0.8 earned 19 in 20 s (19.2 expected) |
| 2026-11-29 | Stats.* | (new) | CostGrowth 1.35; BaseCost Lift 40, Speed 30, Stamina 30, Grip 60; MaxLevel 25, 15, 15, 10; PerLevel +1 Lift, +3% speed, +8 stamina, +5% grip | Progression step 2, values from the plan. Tested: first buys cost 73 (Lift from level 3), 30, 30, 60, and every level matched the formula; caps refused; Speed 15 cruised at 65.3 vs 46.0; Grip 10 kept loot 44% of 20,000 rolls |
| 2026-11-29 | Lift.UpgradeBaseCost, Lift.Max | 20, 60 | (removed) | Replaced by Stats.Lift. Lift.Base stays 2 |
| 2026-11-29 | Data.* | (new) | StoreName "FlockHeist_Test_v1", SnapshotSeconds 5, KickMessage, SessionEndedMessage | Progression step 1. Change StoreName to wipe test saves |
| 2026-11-29 | NestSpots.* | (new) | BigTree 0.85, ChurchSteeple 0.8, WaterTower 0.8, FerrisTower 0.9, Lamppost 1.3, FountainStatue 1.25, Billboard 1.2, Chimney 1.2 | Raid round 2: high or far spots earn less, low spots near food more. Tested: Fountain 1 Weight = 0.25/s, Lamppost sign +0.3/s |
| 2026-11-29 | Raid.MoveCooldown | (new) | 60 | Raid round 2: seconds between "Move nest here" uses. Tested: second move refused with 51 s left |
| 2026-11-29 | Raid.TestStartTrophies | (new) | 0 | Testing aid: fry trophies each new nest starts with. Keep 0 for real play |
| 2026-11-29 | Lock.* | (new) | DurationSeconds 30, RechargeSeconds 90, BubbleRadius 10 | Raid round 2: Lock button. Tested: blocks grabs, knocks a raider loose mid-grab, recharge refused |
| 2026-11-29 | Rare.* | (new) | Interval 120 to 180 s, GoldenChance 0.8, Golden x3, Rainbow x6, ArrowSeconds 15, BeamHeight 60, SpawnOffset (3, 0, 0) | Raid round 2: announced rare spawns. Tested: Rainbow hot dog paid 120 and earned 2.9/s at x0.8 |
| 2026-11-29 | Revenge.* | (new) | Seconds 60, BonusMultiplier 2 | Raid round 2: revenge mark. Tested: +10 bonus per fry stolen back, twice, the second through the raid shield |
| 2026-11-29 | Seagull.CooldownSeconds | 20 | 35 | Before the friend test: at 20 it went after nearly every carry |
| 2026-11-29 | Seagull.AttackChance | (new) | 0.6 | Each carry is rolled once when the seagull is off cooldown. Tested: one carry was attacked, a later one was left alone |
| 2026-11-29 | Seagull.MinWeight | (new) | 2 | Fries are never targeted. Tested: a fry held in the air for 20 s past grace, seagull off cooldown, no attack |
| 2026-11-29 | Seagull.GraceSeconds | (new) | 90 | New players are left alone for 90 s. Tested: a six-pack held in the air from 24 to 44 s after joining, no attack |
| 2026-11-29 | Seagull.* | (new) | CircleRadius 110, CircleHeight 75, CircleSpeed 25, ApproachSpeed 50, ApproachTimeout 12, TelegraphSeconds 1, TelegraphDistance 28, TelegraphHeight 10, SwoopOvershoot 20, FleeSpeed 18, FleeSeconds 8, MinFleeHeight 30, CooldownSeconds 20 | Fun pass 2: the seagull bandit |
| 2026-11-29 | Seagull.SwoopSpeed | 75 | 55 | At 75 the swoop lasted about 0.33 s, and the server's lagged view of the bird ate the dodge: a sidestep that kept 8.7 studs away on the client was still a hit. At 55: a hard turn keeps 12.5 studs away, a dive 9.7, holding still 3.2 (stolen) |
| 2026-11-29 | Seagull.HitRadius | 5 | 4 | Same reason as SwoopSpeed |
| 2026-11-29 | Quirks.Slices.* | (new) | Count 8, LossPerSlice 10, TiltLimit 30, TiltPerTurnRate 0.25, TiltFollow 4, MinTurnSpeed 10, SliceGrace 0.6, FallenSliceSeconds 4 | Fun pass 2: pizza. Three left/right swerves cost one slice in testing |
| 2026-11-29 | Quirks.Quality.* | (new) | DiveSpeed 30, DiveLossPerSecond 15, BumpDeltaV 25, BumpLoss 8, BumpGrace 0.5, BumpWindow 0.15 | Fun pass 2: cake. A 2.5 s dive plus a hard landing took it from 100% to 79% |
| 2026-11-29 | Quirks.Fizz.* | (new) | MinSeconds 3, MaxSeconds 5, JetSpeed 40, WarnSeconds 1, ShowSeconds 0.6 | Fun pass 2: soda |
| 2026-11-29 | Loot.Soda | (new) | Weight 2, Value 15, on both cafe tables | Fun pass 2 |
| 2026-11-29 | Order.* | (new) | IntervalSeconds 60, Multiplier 3, Pool Fry/HotDog/Pizza/Soda, FilledShowSeconds 4 | Fun pass 2: Order Up. No cake in the pool: it is too rare to be a fair order |
| 2026-11-29 | Sounds.Screech, Sounds.Fizz | (new) | 346066990 "Gull Call", 9125805579 ProSoundEffects hiss | Fun pass 2 |
| 2026-11-29 | Snacker.* | (new) | WalkSpeed 6, FlailSeconds 2, FlailDegrees 18, FlailRate 18, GiveUpSeconds 4, RegrowSeconds 10 | Fun pass 1: Snackers. A robbed snacker chases for 4 s and gets a new snack 10 s after the theft |
| 2026-11-29 | Human.ShoutSeconds | (new) | 1.5 | Speech bubble time |
| 2026-11-29 | Shouts.* | (new) | 5 lines each for Spot, Swat, Miss, GiveUp, Robbed | Fun pass 1 |
| 2026-11-29 | Sounds.* | (new) | 8 sounds, volume 0.15 to 0.45 | Fun pass 1. The flap is quietest because it plays most |
| 2026-11-29 | Knockback.* | (new) | Speed 45, Up 32, SpinSpeed 18, SpinSeconds 0.6 | Fun pass 1. Measured: a 6.6-stud lift and an 8.8-stud push, landing after about 0.7 s |
| 2026-11-29 | Bank.* | (new) | Burst 30, BigBurst 90, BigWeight 6, FloatSeconds 1.2, FloatRise 6 | Fun pass 1. The pizza (Weight 6) is the first big loot |
| 2026-11-29 | Feel.* | (new) | DiveFovBoost 10, FovTweenSeconds 0.3, WindSpeed 40 | Fun pass 1. Measured FOV 70 → 80 in about 0.3 s |
| 2026-11-29 | Loot.Pizza.Weight | 8 | 6 | Two birds at Lift 3 can lift it together; neither alone. Value stays 70 |
| 2026-11-29 | Flight.FlapCost | 9 | 4 | Make climbing to the nest affordable. Result: a vertical climb from the ground to above the nest (y 6 → 85) uses about 42% stamina |
| 2026-11-29 | Lift.Base | 1 | 2 | A fry now flies at full speed (carry 1.0). A hot dog still needs one upgrade. See [[Decisions]] |
| 2026-11-29 | Human.CalmSeconds | (hardcoded 6) | 6 | Moved into Config. No behaviour change |
| 2026-11-29 | Human.StartleSeconds | (new) | 0.8 | The Vendor swatted a thief at the cart within 0.02 s. This gives a head start |
| 2026-11-29 | Human.SwatWindupSeconds | (new) | 0.4 | A visible tell so careful birds can dodge. Grab and hover is now swatted at 1.22 s |
| 2026-11-29 | Human.WindupTiltDegrees | (new) | 25 | How far he leans back during the wind-up, as the tell |
| 2026-11-29 | Human.MissMarkSeconds | (new) | 0.8 | Keeps "huh?" readable after a missed swat |
| 2026-11-29 | (starting values) | | | First draft, not yet played |

## Starting values and what to watch

| Setting | Starts at | Raise it if | Lower it if |
| --- | --- | --- | --- |
| Flight.FlapImpulse | 38 studs/s | Climbing feels like work | Birds rocket upward |
| Flight.GlideSinkSpeed | 9 studs/s | Staying airborne takes no effort | You lose height before reaching loot |
| Flight.CruiseSpeed | 46 studs/s | The park feels slow to cross | Steering between cafe tables is impossible |
| Flight.FlapCost | 4 of 100 stamina (was 9) | Nobody ever needs to land | Reaching the nest takes two rests |
| Cargo.MinCarrySpeed | 0.35 | Barely-lifted cargo is a boring crawl | Heavy loot escapes humans too easily |
| Human.ChaseSpeed | 17 studs/s | Nobody gets swatted | Nobody escapes |
| Human.SwatRange | 7.5 studs | Low-flying thieves are always safe | Birds get swatted from the sky |
| Human.StartleSeconds | 0.8 s | Theft at the cart is free | Nobody escapes from a standing grab |
| Human.SwatWindupSeconds | 0.4 s | Dodging the swat is trivial | The tell is too short to react to |
| Stats.Lift.BaseCost | 40 Crumbs (x1.35 per level) | Players out-level the park in minutes | The first hot dog takes too long |
| Stats.Grip.PerLevel | 5% per level | Grip never seems to matter | Swats stop being a threat |
| Timeline.Hawk.DiveTurnRate | 20 degrees/s (was 35; set by a dive simulation with the lead, 2026-12-04) | Turning as it dives never dodges | A late turn still dodges at cruise |
| Timeline.Hawk.LeadShare | 1 (the dive aims where the bird will be) | Fast birds outrun the dive in a straight line | The dive overshoots birds that slow down |

Related: [[Prototype 0 Plan]], [[Playtest Checklist]]

## Collection and saving values

`Config.Collection` (chick mode only, a record with no gameplay effect) and `Config.Data`. See [[Architecture]] "How saving and the album work".

| Setting | What it does | Safe range | Change it when |
| --- | --- | --- | --- |
| Chick.PriceMultiplier * | Every in-match Crumb price (Upgrades panel) x this while chick mode runs. Live from the admin Chick tab | 0.1 to 0.5 | Birds max their stats by mid-match: raise. Nobody can afford a level before the 5-minute mark: lower |
| Collection.MinScore | Score needed to hatch a bird at the whistle | 10 to 100 | Idle or late players get birds too easily: raise. Real players often leave with nothing: lower |
| Collection.TopFoods | Foods listed in a bird's story | 1 to 5 | Look only |
| Collection.Rarities Share | Share of the score from Rainbow (0.15), Golden-or-better (0.25), Shiny-or-better (0.30) for that rarity | 0.05 to 0.5 | One slot fills every match: raise its share. A rarity never shows in a week of play: lower |
| Collection.Sizes Below | Score / Chick.FullSizeScore cut-offs: Small 0.25, Plump 0.6, Chonky 1 | ascending, 0.1 to 1.5 | Almost every bird is Absolute Unit: raise the cut-offs (or FullSizeScore). Almost all are Small: lower |
| Collection.Kinds | Name and colour per food; album order | one per Config.Loot id (self-check) | A new food is added: see [[How to Add a Collectible Kind]] |
| Data.StoreName / StudioStoreName | Live store / Studio store | names | Only to start fresh: a new name abandons every save in the old one |
| Data.SchemaVersion | Version migrate() raises profiles to | +1 per change | The profile shape changes: add a migrate step |
| Data.NoSaveToastDelay | Seconds after entering the park before the "won't be saved" toast | 1 to 5 | The toast is lost under the start-of-match toasts: raise |
| Data.DebugForceLoadFail, DebugFailSeconds | Testing aid: every load fails after this wait | false; 1 to 5 | Keep false outside a test |

## Chick mode values

`Config.Chick`, used only while `Enabled` is true. The four marked * can be changed live in the admin panel's Chick tab (they apply to food banked from then on). See [[Chick Mode Design]].

| Setting | What it does | Safe range | Change it when |
| --- | --- | --- | --- |
| Enabled | The switch, read at each match start | true / false | You want the other mode next match |
| EatBaseSeconds * | Eat time for food worth nothing | 20 to 120 | Plates are always empty and nobody raids: raise. Food sits so long nobody's score moves: lower |
| EatSecondsPerValue * | Extra eat seconds per Crumb of value | 0.3 to 3 | Big food is eaten before anyone can raid it: raise. A cake blocks a plate for minutes: lower |
| EatMaxSeconds * | Cap on eat time | 30 to 300 | Rare or Order Up food is eaten too fast to steal: raise. One item lingers half the match: lower |
| FirstBankInstant | First bank of a match into each nest is eaten at once | true / false | New players' first bank feels like nothing happened: keep true |
| ShrinkTo | Size just before the gulp, as a share of full | 0.2 to 0.8 | You can't tell which food is nearly eaten: lower. Food looks broken or vanishes: raise |
| GulpAllAtWhistle | The final whistle eats every plate | true / false | Players hoard at the end and lose it all: keep true |
| LeaderEatMultiplier * | Leader's eat time x this | 1.0 to 2.0 | The leader runs away with it: raise (comeback lever). 1.0 is off |
| MinSize / MaxSize | Chick diameter at score 0 / at FullSizeScore | 1.5 to 3 / 6 to 10 | The chick is hard to see: raise. It covers the nest or the view: lower |
| FullSizeScore | Score at which the chick is full size (square-root curve) | 150 to 2000 | Winners' chicks are full size by mid-match: raise. Winners end small: lower. Bot soak winner: 94 in 5 min |
| HungryAfterSeconds | Empty-plate time before the first cheep | 10 to 60 | The cheep is noise: raise. Nobody notices an empty plate: lower |
| CheepRepeatSeconds | Time between cheeps while empty | 5 to 30 | Cheeping annoys: raise |
| TickSeconds | How often timers, shrink and sizes update | 0.1 to 0.5 | The shrink looks steppy: lower. Server time is high: raise |
| SizeTweenSeconds, PopScale, PopSeconds | Growth tween, gulp puff size and time | 0.3 to 1.5, 1.1 to 1.4, 0.08 to 0.3 | Look only |
| ChickGap | Studs between the nest edge and the chick | 0 to 3 | The chick overlaps the pad or another prop |

## First minute and analytics values

Not tuned by playtest yet. All in `Config.Guide` unless marked.

| Setting | What it does | Safe range | Change it when |
| --- | --- | --- | --- |
| AirStart | First-timers start mid-heist (false: on their nest) | true / false | The start confuses testers more than it helps |
| AirStartHeight | Studs above the nest top at the start | 15 to 50 | They hit the ground before reaching the nest: raise. They never see the ground: lower |
| AirStartMinDistance, AirStartMaxDistance | Flat distance from the nest at the start | 40 to 120 | Reaching the nest takes over 10 s: lower. It is reached without steering: raise |
| AirStartTries | Directions tried for a clear line to the nest | 8 to 32 | Starts behind trees or buildings: raise |
| AirStartLoot | The item carried at the start | any Weight-1 loot id | Never (must stay liftable at base Lift) |
| AirStartClearSeconds | The AirStart attribute is cleared after this | 1 to 5 | A slow client misses the start: raise |
| SnackerRadius | A Snacker this close to a start point gives the chase start | 10 to 40 | The "Hey! My fries!" start almost never happens: raise |
| FlapHintHeight | "Hold to flap" once a first-timer sinks below this height above ground without flapping (replaced FlapHintDrop/Seconds, 2026-12-05, Pavel's spec) | 10 to 30 | Players hit the ground before the hint: raise |
| NestNearDistance | "Land on the ring" inside this distance | 20 to 60 | The hint comes too late to steer: raise |
| RivalNestDistance | "Steal from their plate!" inside this distance of a rival nest | 20 to 60 | It never shows: raise |
| ShieldSeconds | A first-timer's nest shield | 60 to 180 | New players lose food before they understand raids: raise |
| BotRaidFreeSeconds | Bots skip a first-timer's nest this long after their start | 60 to 300 | Bots raid new players in their first match: raise |
| Analytics.Enabled | Every analytics call on or off | true / false | Analytics misbehave in a live server: false |
| Analytics.RecentCount | Events kept for the admin Analytics tab | 10 to 50 | Never needed |
| Analytics.RaidedRecentSeconds | LeftEarly: "raided just before" window | 15 to 60 | Rage-quits after raids look rare: try 60 |
| Analytics.TabletMinSide | A touch screen without a keyboard with this short side or more (pixels) is a Tablet | 500 to 800 | Tablets show as Phones in MatchEnd: lower |

## Shop and purchase values (2026-12-05, from Pavel's spec, not yet playtested)

| Setting | What it does | Range | Change when |
| --- | --- | --- | --- |
| Match.LateJoinSeconds = 30 | Late joiner (catch-up Crumbs, analytics) only after this long into a match | 15 to 90 | Early joiners still get catch-up: raise |
| Data.LiveStoreName = "FlockHeist_Live_v1" | Live servers' store (was StoreName "FlockHeist_Test_v1"); public test starts clean | - | Never, once public |
| Skills.Enabled = false | Skill tree off: button hidden, no perks | true / false | The tree is retuned and wanted back |
| Feast.Bonus = 0.5 | Feast XP and Feathers bonus | 0.25 to 1 | - |
| Products.RetrySeconds = 30, RetryTries = 5 | Failed pass check retries | 10 to 120, 3 to 10 | Owners report missing items: lower the wait |
| Products.SaveWaitSeconds = 15 | ProcessReceipt waits this long for the save | 5 to 30 | Many NotProcessedYet in logs: raise |
| TrailLook Lifetime 0.5, Transparency 0.35, Offset 0.6 | Trail look | - | Trails look too long or wide |
| Squawk Pack placeholder speeds 1.6, 0.7, 2.2, 0.5 | Placeholder squawks | - | Real sounds arrive |

## Snack power values (2026-12-05, from Pavel's spec, not yet playtested)

| Setting | What it does | Range | Change when |
| --- | --- | --- | --- |
| Powers.RarityScale Shiny 1.25, Golden 1.5, Rainbow 2 | Duration and Radius of a rarer power food | - | - |
| Powers.ByFood.Soda Radius 28, KnockbackScale 1.5 (x the peck's), StartleSeconds 1.5 | BURP | 16 to 40 | Burps clear the whole plaza: lower Radius |
| Powers.ByFood.Chilli Duration 5, SpeedScale 2.2, TurnScale 0.5, FovBoost 18 | ROCKET | 3 to 8 s, 1.6 to 3 | Too hard to steer: raise TurnScale |
| Powers.ByFood.Bubblegum Duration 10, SpeedScale 0.85, FallScale 0.6, Size 7 | BUBBLE | 6 to 15 s | Bubbles feel mandatory: shorten |
| Spawns.Weights Chilli, Bubblegum (0.6 to 1.1 per quarter) | Each about a tenth of Small spawns | - | Powers too rare or too common in hand-play |

## Cravings, named pigeons, funny feed (2026-12-05, from Pavel's spec, not yet playtested)

| Setting | What it does | Range | Change when |
| --- | --- | --- | --- |
| Cravings.CravingSeconds 45, RestSeconds 15 | One nest chick's craving and rest | 30 to 90, 5 to 30 | Bot soak: 10 of 35 cravings fed in 5 minutes. Too hard to feed in hand-play: raise CravingSeconds |
| Cravings.Multiplier 3 | The craved food's payout | 2 to 5 | Cravings decide every match: lower |
| Cravings.BubbleDistance 60 | Thought bubble range | 40 to 100 | - |
| Bots.CravingBias 3 | Bots weigh craved food at 3x its value | 1 to 5 | Bots feed far more cravings than players: lower |
| PigeonNames.ToastGapSeconds 4 | At most one name toast this often | 3 to 10 | Name toasts feel noisy: raise |
| Feed.GapSeconds 1.5, QueueMax 5 | Feed send rate and backlog | - | - |
| Feed.Seconds 6 -> 4 (was Combat.FeedSeconds), LinesPC 4, LinesTouch 2 | Line life and count | 3 to 6 | Lines vanish before they are read: raise |

## Decrees (2026-12-05, from Pavel's spec, not yet playtested)

| Setting | What it does | Range | Change when |
| --- | --- | --- | --- |
| Decrees.Cards = 3, ChoiceSeconds = 8 | The winner's cards and time to pick | 2 to 4, 5 to 15 | Winners miss the pick: raise the time |
| Decrees.RandomChance = 0.5 | No pick: chance of a random decree | 0 to 1 | Decrees feel too rare or too common |
| LowGravity.FallScale = 0.4 | Gravity and glide sink | 0.3 to 0.7 | Banking gets too easy |
| BigHeads.HeadScale = 2 | Bird and human head size | 1.5 to 3 | Heads hide the food |
| TinyHumans.Scale = 0.6 | Human size and swat reach | 0.4 to 0.8 | Humans become harmless |
| GoldenPark.ChanceScale = 5 | Shiny/Golden/Rainbow chances (Common 0.85 -> 0.25) | 2 to 6 | Scores balloon |
| PowerHour.SpawnScale = 3, DurationScale = 2 | Power food spawns and power length | 2 to 5, 1.5 to 3 | Powers swamp the match |

## Hats (2026-12-05, from Pavel's spec, not yet playtested)

| Setting | What it does | Range | Change when |
| --- | --- | --- | --- |
| Hats.SwoopDistance = 4 | Studs from the hat to the bird to take it | 3 to 8 | Swoops miss too often, or hats come too easily |
| Hats.SwoopSpeed = 25 | Least speed for a swoop (cruise 46) | 15 to 40 | Hovering birds take hats |
| Hats.Max = 5 | Hats on one bird | 3 to 8 | |
| Hats.RegrowSeconds = 60 | A human's new hat | 30 to 120 | Hats run out, or one human is farmed |
| Hats.BonusPerHat = 15 | Crumbs per hat at the whistle | 5 to 30 | Hats beat banking (a 5-hat head = 75) |
| Hats.DropSeconds = 20, PickupDistance = 5 | A knocked hat on the ground | 10 to 30, 3 to 8 | |

## Error guard (2026-12-05, security audit Part C)

| Setting | What it does | Range | Change when |
| --- | --- | --- | --- |
| Guard.WarnEverySeconds = 10 | A step that keeps failing warns at most this often (per step name) | 5 to 60 | The Output floods, or a repeat error hides |

## Performance caps (2026-12-05, security audit Part D; looks only)

| Setting | What it does | Range | Change when |
| --- | --- | --- | --- |
| Performance.FlockDrawDistance = 220 | No flock pigeons beyond this from the camera | 120 to 400 | Flocks pop in where players look |
| Performance.TrailDrawDistance = 180 | Trails off beyond this | 100 to 300 | |
| Performance.HatWobbleDistance = 80 | Hats farther away stop wobbling | 40 to 150 | |
| Performance.LowDetail.FlockPigeonsPerBird = 3 | Flock pigeons a bird in low detail | 1 to 5 | Phones still drop frames, or flocks look empty |
| Performance.LowDetail.DistanceScale = 0.5, ParticleScale = 0.4, SmallShadowSize = 4 | Low detail draw distances, particle rate, shadow cut-off | 0.3 to 0.8, 0.2 to 0.7, 2 to 8 | |

## Phone layout check (2026-12-05, emulator iPhone 7 667 x 375 and iPad 10th gen)

| Setting | What it does | Range | Change when |
| --- | --- | --- | --- |
| Hud.TouchMinScale = 1 (was 0.9) | The HUD never shrinks below its 375-point base, so 44-point targets stay 44 px (at 374 px tall they were 43) | 0.9 to 1 | Only if a phone shorter than 375 points must fit |
| UIStyle.Album Height = 300 (was 340), Close = 44 (was 28), TitleHeight = 32 | The album fits the 316 px safe area of a 375 px phone; Close is a 44 px target; the grid scrolls | | |
| UIStyle.Results.AlbumButtonHeight = 44 (was 34) | The results ALBUM button is a 44 px target | | |
| Feed.LowToastsKeepFeed = true | Hint and pigeon-name toasts leave the feed up (feed hidden 34% of its time before) | on / off | Toasts and feed lines read as clutter |

## Rap sheet (2026-12-05)

| Setting | What it does | Range | Change when |
| --- | --- | --- | --- |
| RapSheet.RowHeight = 30, TopFoods = 3 | One boxed row per lifetime stat; foods listed in "Most banked" | 26 to 40, 1 to 5 | Long food names shrink too far on phones: lower TopFoods |
