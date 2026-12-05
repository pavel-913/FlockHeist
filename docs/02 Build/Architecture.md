---
tags: [build, code]
updated: 2026-12-02
---

# Architecture

The server owns the cargo and the humans. Each client only flies its own bird.

## Scripts

| Script | Studio path | Type | Job |
| --- | --- | --- | --- |
| Config | ReplicatedStorage.FlockHeist.Config | ModuleScript | Every tuning number, the loot table, shout lines and sound ids |
| PigeonModel | ReplicatedStorage.FlockHeist.PigeonModel | ModuleScript | Match experiment: the pigeon built from the imported meshes in `ReplicatedStorage.PigeonMesh` (Config.Bird.ModelScale), its Motor6D joints and the shared poses (folded, idle, flapping, gliding, diving). See "How the bird works" |
| Sfx | ReplicatedStorage.FlockHeist.Sfx | ModuleScript | Plays a sound from Config.Sounds at a part (server or client) |
| UIStyle | ReplicatedStorage.FlockHeist.UIStyle | ModuleScript | The UI kit from [[UI Design Spec]]: colour tokens, Fredoka One, text sizes, layout sizes, and builders for a lipped button, info chip, panel and toast (menus); the quiet HUD kit (hudText, roundButton, dotRing, the HUD scale rule from Config.Hud) and world labels (worldLabel, worldFit from Config.Labels); phone detection. All UI uses it |
| Main | ServerScriptService.FlockHeist.Main | Script | Players, remotes, squawk, wiring the services together |
| Greybox | ServerScriptService.FlockHeist.Greybox | ModuleScript | Reads the park saved in `Workspace.Map` at server start: nest spots, loot spawns, human posts, shelters and the Bread Lady points from Attachments in the map parts; makes the runtime `Workspace.FlockHeist` folder (Loot, Humans) |
| FirstMinute | ServerScriptService.FlockHeist.FirstMinute | ModuleScript | Match experiment: a first-timer's mid-heist start, their shelter (shield, no bot raids, no seagull) and the guide flag after the second bank. See "How the first minute works" |
| Analytics | ServerScriptService.FlockHeist.Analytics | ModuleScript | Match experiment: every AnalyticsService call (onboarding funnel, one-time and match events), the Analytics remote. See "How analytics works" and [[Analytics events]] |
| AntiCheat | ServerScriptService.FlockHeist.AntiCheat | ModuleScript | Per-player remote rate limits and the server movement check (Config.AntiCheat). See "How anti-cheat works" and [[Security audit]] |
| Guard | ServerScriptService.FlockHeist.Guard | ModuleScript | Runs one step (a bird's, a service's) in a protected call: the error is warned and counted, the match carries on. See "How the match survives errors" |
| CargoService | ServerScriptService.FlockHeist.CargoService | ModuleScript | Grab, combined Lift, carrying, land-to-bank, respawn (fresh rarity roll and post stock), the rarity roll and its look (Config.Rarity), snacks held by Snackers |
| LootSpawner | ServerScriptService.FlockHeist.LootSpawner | ModuleScript | Match experiment: random loose loot (Config.Spawns). Keeps 20 items on the map's random Loot points, replaces a taken one after 5 to 10 s at another free point in the quarter with the fewest, item drawn by quarter weights and point size. See "How the map works" |
| Celebration | ServerScriptService.FlockHeist.Celebration | ModuleScript | Bank burst, sound, floating "+value", server-wide message for big loot |
| CargoQuirks | ServerScriptService.FlockHeist.CargoQuirks | ModuleScript | Cargo personality: pizza slices, cake quality, soda fizz. The state text for the carrier's tag, payout, tilt |
| LootLook | ServerScriptService.FlockHeist.LootLook | ModuleScript | The modelled look of loot: welds a scaled clone of `ServerStorage.LootModels[Model]` inside the invisible cargo box, hides pizza slices, leans the cake and drops its topper, rarity outlines (Highlight; rainbow cycles). See "How loot models work" |
| SeagullService | ServerScriptService.FlockHeist.SeagullService | ModuleScript | The seagull bandit: circle, approach, telegraph, swoop, flee with stolen cargo |
| OrderService | ServerScriptService.FlockHeist.OrderService | ModuleScript | Order Up: a new ordered loot type every 60 s, pays x3 once |
| NestService | ServerScriptService.FlockHeist.NestService | ModuleScript | Raid experiment: 8 nest spots, move prompt, nest attributes for client labels, trophy income with spot multipliers, shields, Lock, raid alerts, revenge marks (the owner swat became the peck) |
| RareService | ServerScriptService.FlockHeist.RareService | ModuleScript | Raid/match experiment: spawns and announces a Golden or Rainbow rare when MatchTimeline calls it |
| HumanService | ServerScriptService.FlockHeist.HumanService | ModuleScript | Vendor, Chef, Guard and Snackers: chase, swat, distraction, shouts. Tags bodies FlockHeistHuman and sets State, TargetId and WindupEndsAt for client labels |
| HeatService | ServerScriptService.FlockHeist.HeatService | ModuleScript | Match experiment: heat 0 to 100 per bird (gains from CargoService and HumanService, cooling here), reset each match. Sets the `Heat` and `HeatLevel` player attributes and sends the first-Wanted toast |
| Birds | ServerScriptService.FlockHeist.Birds | ModuleScript | Match experiment: the roster of every bird. A bot is a Luau table that answers what services ask a Player (negative UserId, Get/SetAttribute, leaderstats, Character), mirrored on a Folder in `ReplicatedStorage.FlockHeist.Bots`. `Birds.all/onAdded/onRemoving/isBot/wire` |
| BotService | ServerScriptService.FlockHeist.BotService | ModuleScript | Match experiment: fills to `Config.Bots.FillTo` at match start, flies each bot's server-owned PigeonModel body, runs its jobs (Gather, Raid, Defend, Flee, Perch). Arrives by hovering in (`Config.Bots.Arrive*`) and holds a bank on its nest. Sets `Debug*` attributes for the admin panel's bot debug view (World tab). **On** since the 2026-12-03 soak test |
| BotBrain | ServerScriptService.FlockHeist.BotBrain | ModuleScript | Match experiment: pure job and loot choice per personality, with a self-check |
| BotRoutes | ServerScriptService.FlockHeist.BotRoutes | ModuleScript | Match experiment: bot waypoint graph from Greybox's points (nest approaches, loot points at cruise height, quarter centres) and clear-line checks |
| DataService | ServerScriptService.FlockHeist.DataService | ModuleScript | Raid/match experiment: loads and saves the profile with ProfileStore (Studio and live use separate stores). Saves Version, FirstJoin, the progress fields, Shinies, lifetime Stats, Birds and Settings; migrate() upgrades old profiles. A failed load plays on an unsaved copy. See "How saving and the album work" |
| AlbumService | ServerScriptService.FlockHeist.AlbumService | ModuleScript | Match experiment, chick mode: hatches the grown-up bird at the whistle (kind, rarity, size, champion, story) and files it in the saved album. No gameplay effect |
| ProgressService | ServerScriptService.FlockHeist.ProgressService | ModuleScript | Match experiment: XP, Bird Level, Feathers, skill nodes, species, the collar cosmetic, records, daily and weekly quests (weekly behind `Config.WeeklyQuests.Enabled`), and the between-matches menu state (InMenu, Ready). Owns the Menu and Progress remotes |
| StatService | ServerScriptService.FlockHeist.StatService | ModuleScript | Stat ladder (Lift, Speed, Stamina, Grip): levels, purchases, Grip rolls. Match mode: in-match upgrades, reset each match; a hit (swat, hawk, net) scatters about a third of the recruited pigeons (`scatterPigeons`) |
| ShopService | ServerScriptService.FlockHeist.ShopService | ModuleScript | Match experiment: Robux products (`Config.Products`): pass ownership (checked at join and after a prompt, retried on failure), prompts, ProcessReceipt for Feast for All tokens, the match feast, admin pretend ownership. Studio only: `ServerStorage.ShopServiceTest` hook for scripted tests |
| MatchService | ServerScriptService.FlockHeist.MatchService | ModuleScript | Match experiment: match loop and intermission, score, the leader (MatchLeader; LabelClient draws the crown), results (rewards come from ProgressService.reward), the Ready shortcut in the intermission, catch-up Crumbs for late joiners |
| ChickService | ServerScriptService.FlockHeist.ChickService | ModuleScript | Match experiment, chick mode (`Config.Chick.Enabled`, read at match start): eat timers on food resting on nests, the shrink, the gulp payout, the chick beside each nest, the hungry cheep, the whistle gulp. See "How chick mode works" |
| CravingService | ServerScriptService.FlockHeist.CravingService | ModuleScript | Match experiment, chick mode: each nest chick's craving cycle, the x3 claim at the bank, the HUD and bubble attributes. See "How cravings work" |
| FeedService | ServerScriptService.FlockHeist.FeedService | ModuleScript | Match experiment: the event feed's lines, variants from `Config.Feed.Lines` and the send rate. See "How the funny feed works" |
| CombatService | ServerScriptService.FlockHeist.CombatService | ModuleScript | Match experiment: the peck (wind-up, hit, snatch, whiff, cooldown, join-shield and defender reach), streaks and shutdowns, leader bounties |
| PowerService | ServerScriptService.FlockHeist.PowerService | ModuleScript | Match experiment: snack powers. The Eat remote, the checks (via CargoService.eat), one timed power per bird, rarity scaling, absorb (every hit path asks first), the end on a grab, admin give/toggle. See "How snack powers work" |
| Powers/Burp, Powers/Rocket, Powers/Bubble | ServerScriptService.FlockHeist.Powers.* | ModuleScript | Match experiment: one module per snack power, `start(power)` and `stop(power)`, registered by name |
| HatService | ServerScriptService.FlockHeist.HatService | ModuleScript | Hats: humans' hats, swoop to steal, the stack on the bird, knock-off and pickup, the whistle bonus. See "How hats work" |
| DecreeService | ServerScriptService.FlockHeist.DecreeService | ModuleScript | Decrees: the winner's cards, the pick, the start and undo of one decree per match, the toast, analytics, admin force. See "How decrees work" |
| Decrees/LowGravity, BigHeads, TinyHumans, GoldenPark, RaidNight, PowerHour | ServerScriptService.FlockHeist.Decrees.* | ModuleScript | One module per decree, `start(decree)` and `stop(decree)`, registered by name |
| MatchTimeline | ServerScriptService.FlockHeist.MatchTimeline | ModuleScript | Match experiment: the match arc. Fires the events in `Config.Timeline.Schedule` (calm over, rare, world event, Pest Control, Golden Hour, countdown) plus mid-match rares; runs Golden Hour; the debug jumps (`Jumps`, used by `/event` and the admin panel); pause (setPaused); stops everything at match end |
| WorldEvents | ServerScriptService.FlockHeist.WorldEvents | ModuleScript | Match experiment: the 4:00 world event from `WorldEventPool`: Hawk (Hawk module) or Bread Lady (bread at the bench); Rainstorm only when added to the pool or forced |
| Hawk | ServerScriptService.FlockHeist.Hawk | ModuleScript | Match experiment: the hawk world event. Circle, stalk, shadow and screech warning, slow-turning dive that pulls up at gaps it cannot fit, catch (drop, tumble, stun), leave |
| WildPigeons | ServerScriptService.FlockHeist.WildPigeons | ModuleScript | Match experiment: the WildPigeons growth mode (Config.Growth): perches of wild pigeons to recruit, lost pigeons going wild, espresso cups; setNextMode (admin panel, `/growth`) |
| LeafService | ServerScriptService.FlockHeist.LeafService | ModuleScript | Match experiment: hiding in leaves. Sets the `InLeaves` player attribute (root inside a Canopy box), plays the rustle and leaf burst on entering or leaving; `inLeaves(point, margin)` for the hawk's dive sweep |
| BirdService | ServerScriptService.FlockHeist.BirdService | ModuleScript | Match experiment: puts the pigeon in StarterPlayer as StarterCharacter, turns avatar loading off, removes the default Animate script from each bird |
| AdminService | ServerScriptService.FlockHeist.AdminService | ModuleScript | Match experiment: the admin panel's server side. Checks every request against `Config.isAdmin`, gives admins the panel GUI, runs and logs the actions, the `/event` and `/growth` chat commands, every bird's size (BirdScale). See "How the admin panel works" |
| PestControl | ServerScriptService.FlockHeist.PestControl | ModuleScript | Match experiment: the 6:00 R6 exterminator walks to the leader's nest: lock and shields off, slow dodgeable nets (cage, drop, lose a pigeon), peckable stun |
| RaidFairness | ServerScriptService.FlockHeist.RaidFairness | ModuleScript | Raid/match experiment: repeat-raid lock (90 s, cleared each match, revenge exception) and insurance. Raid Rating was removed |
| ProfileStore | ServerStorage.ProfileStore | ModuleScript | Third-party saving library, see "How saving works". Do not edit |
| FlightClient | StarterPlayer.StarterPlayerScripts.FlockHeist.FlightClient | LocalScript | Flight (with Speed and Stamina levels), input (R: peck wind-up lean and dash), the action cluster bottom right on phone and PC (Flap, Squawk, Peck, Dive in Classic, Grab/Drop with the hold ring and the food icon; PC at 80% with keycaps; first-match labels), the interact tag (rival trophy, too-heavy food, quirk state, PC key) and the reach highlight, the stamina ring, the edge pointers (tracking, raid, nest, food), swat knockback, dive FOV, wind |
| HudClient | StarterPlayer.StarterPlayerScripts.FlockHeist.HudClient | LocalScript | Layout v3, read at the top and press at the bottom. The top bar strip (FlockHeistTopbar, ScreenInsets TopbarSafeInsets): one score pill (UI Kit crumb, score, green income, heat dots), the timer, Order Up (food icon, yellow "x3", seconds), the standings. Icons and glyphs are the UI Kit v1 images (Config.Icons, UIStyle.Kit.Images). Under it: one-line toasts top centre, the top 5 and the feed top left (below the chat window on PC). Bottom left (FlockHeistHud): Upgrades with spendable Crumbs and Lock, right of the move stick zone on phone, with U and L keys on PC, never under chat. The Upgrades panel (FlockHeistMenu) slides in from the left; on phone it ends above the stick ring and its rows scroll. Health bar off, landscape lock |
| LabelClient | StarterPlayer.StarterPlayerScripts.FlockHeist.LabelClient | LocalScript | Match experiment: world labels on this screen (Config.Labels): at most one text tag (nearest other nest or bird, when the interact tag is not up), nest markers in owner colours, the leader's crown, the human threat icon with its wind-up ring, one shout at a time, Roblox name tags off |
| GuideClient | StarterPlayer.StarterPlayerScripts.FlockHeist.GuideClient | LocalScript | Match experiment: the first-minute guide (spec section 5) in a player's first match: five action-triggered steps and the dashed ring |
| MatchClient | StarterPlayer.StarterPlayerScripts.FlockHeist.MatchClient | LocalScript | Match experiment: the results screen (UI Kit v1: the top three as their own birds on a client-built 3D podium on the plaza, crown on first, kit name plates, the place ribbon, your rewards with a level-up row, CONTINUE with the next-match countdown) and the round minimap with icon blips and the tracked trophy; the compass on the top bar strip (at most 240 wide, centred on the screen when it fits, otherwise slid toward the wider side so it never covers the score pill or the timer) |
| PigeonClient | StarterPlayer.StarterPlayerScripts.FlockHeist.PigeonClient | LocalScript | Match experiment: draws every bird's recruited pigeons in a V (max 8, no count) and the scattered ones fluttering in `Workspace.ScatteredPigeons`, then flies expired ones away |
| HypeClient | StarterPlayer.StarterPlayerScripts.FlockHeist.HypeClient | LocalScript | Match experiment: rain around the camera, the final countdown badge with ticks, the crown ding |
| MenuClient | StarterPlayer.StarterPlayerScripts.FlockHeist.MenuClient | LocalScript | Match experiment: the between-matches menu (FlockHeistLobby): the UI Kit hub (UIStyle.Kit and UIStyle.Lobby: profile, buttons, quests, match panel, PLAY) over a pigeon idling on a perch on the plaza, and the Bird, Skills, Shop and Quests screens (UIStyle.Screens header) drawn from Config and the Progress state |
| MusicClient | StarterPlayer.StarterPlayerScripts.FlockHeist.MusicClient | LocalScript | Match experiment: background music from Config.Music: the Menu track while the InMenu attribute is set, the Match track otherwise, crossfaded; two looping Sounds in SoundService |
| BirdClient | StarterPlayer.StarterPlayerScripts.FlockHeist.BirdClient | LocalScript | Match experiment: animates every player's pigeon by code, colours its collar by nest, sets the camera distance to the bird's size |
| AdminClient | StarterPlayer.StarterPlayerScripts.FlockHeist.AdminClient | LocalScript | Match experiment: the admin panel (F2, or the gear button under the minimap on phone). Only admins get its GUI; for everyone else it waits. Rebuilds the Admin Panel v3 pages into Match, Growth, Chick, Powers, World, Players, Bird size, Info |
| PerformanceClient | StarterPlayer.StarterPlayerScripts.FlockHeist.PerformanceClient | LocalScript | Looks only (Config.Performance): trails stop drawing beyond a distance; low detail (touch devices, or forced by the admin) scales particles, turns off small-part shadows and shortens draw distances. See "How performance caps work" |
| SettingsClient | StarterPlayer.StarterPlayerScripts.FlockHeist.SettingsClient | LocalScript | The settings panel and applying the player's settings on this screen (Config.Settings). See "How settings work" |
| PowerClient | StarterPlayer.StarterPlayerScripts.FlockHeist.PowerClient | LocalScript | Match experiment: snack powers on screen. The phone Eat button left of Squawk, the F keycap on PC, the active-power ring above the stamina arc, the first-carries hint with the dashed ring |

Source files live in `src/` with the same folder layout. Rojo syncs `src/` into Studio through `default.project.json`.

## How they talk

```mermaid
flowchart LR
  subgraph Client[Each player's device]
    FC[FlightClient]
  end
  subgraph Server[Roblox server]
    M[Main]
    CS[CargoService]
    LSP[LootSpawner]
    HS[HumanService]
    GB[Greybox]
    CEL[Celebration]
    CQ[CargoQuirks]
    SG[SeagullService]
    OS[OrderService]
    NS[NestService]
    RS[RareService]
    DS[DataService]
    ST[StatService]
    RF[RaidFairness]
  end
  PS[(ProfileStore)]
  SFX[(Sfx)]
  CFG[(Config)]
  FC -- "Drop, Squawk (RemoteEvents)" --> M
  M -- "Swatted, Jolt (RemoteEvents)" --> FC
  MT[MatchTimeline] -- "rare, world event, Pest Control" --> RS
  MT --> WE[WorldEvents]
  MT --> PC[PestControl]
  PC -- "fling trophy" --> CS
  PC -- "lock off" --> NS
  WE -- "shelter" --> HS
  M -- "Countdown (RemoteEvent); Weather" --> HC[HypeClient]
  OS -- "Order* attributes on ReplicatedStorage.FlockHeist" --> HUD
  CS -- "label, payout, step" --> CQ
  CS -- "payout multiplier" --> OS
  SG -- "airborne carriers, steal, release" --> CS
  CS -- "recovered" --> SG
  CS -- "find nest, slots, can raid, raided" --> NS
  NS -- "trophy weight, remove trophies, force drop" --> CS
  FC -- "Peck (RemoteEvent)" --> M
  M --> CB[CombatService]
  CB -- "snatch (force drop + grab)" --> CS
  CB -- "Feed (RemoteEvent, via Main)" --> HUD
  CB -- "OnRoll, PeckReadyAt (player attributes)" --> FC
  M -- "RaidAlert, RevengeMark (RemoteEvents)" --> FC
  M -- "Notify, Feed, RaidAlert (RemoteEvents); Income, LockOff (player attributes)" --> HUD[HudClient]
  HUD -- "LockNest, BuyStat (RemoteEvents)" --> M
  RS -- "spawn rare" --> CS
  LSP -- "spawn loose loot" --> CS
  CS -- "loose loot taken" --> LSP
  NS -- "move trophies, add trophy" --> CS
  CS -- "Lift, CarrySpeed, DizzyUntil, Carrying (player attributes)" --> FC
  M --> ST
  ST -- "LiftLevel, SpeedLevel, StaminaLevel, GripLevel (player attributes)" --> FC
  CS -- "grip holds?" --> ST
  DS -- "nest of, add trophy, owned trophies, release nest" --> NS
  DS -- "stat levels" --> ST
  DS --> PS
  CS -- "may raider take this trophy?" --> RF
  NS -- "insurance and repeat-raid timers on a raid" --> RF
  RF -- "nest value, has revenge" --> NS
  MS[MatchService]
  MC[MatchClient]
  PC[PigeonClient]
  MS -- "reset world, reset stats, add XP" --> M
  MS -- "MatchResults; MatchLeader" --> MC
  MS -- "Match* folder attributes; leaderstats.Score" --> HUD
  ST -- "LiftLevel (pigeon count)" --> PC
  CS -- "banked, raided (via Main)" --> MS
  DS -- "peak Nest Value" --> RF
  RF -- "RaidCooldown_* (player attributes)" --> FC
  M -- "RaidAlert (RemoteEvent)" --> FC
  M -- "RaidAlert (RemoteEvent)" --> HUD
  DS -- "Guide (player attribute)" --> GC[GuideClient]
  GC -- "GuideStep, GuideText (local player attributes)" --> HUD
  GC -- "GuideStep" --> FC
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
| RemoteEvent | Notify | Server to client | A toast: (text, kind "Danger", "Reward", "Hint" or nil to guess from the words, icon name from UIStyle.Icons or FoodIcons). Also sent to everyone for big steals and match events |
| RemoteEvent | UpgradesPanel | Client to server | Match experiment: my Upgrades panel opened (true) or closed (false). MatchService times it for the match report only |
| RemoteEvent | Swatted | Server to client | You were swatted or pecked from this position: apply knockback, times an optional scale (a peck sends Config.Combat.KnockbackScale) |
| RemoteEvent | Jolt | Server to client | Fizzing soda: add this sideways push to the bird |
| RemoteEvent | Peck | Client to server | Match experiment: peck (R, gamepad R1 or the Peck button). The server checks cooldown and dizziness, times the wind-up and dash, and judges the hit |
| RemoteEvent | Feed | Server to every client | Match experiment: one line for the event feed (raids, peck snatches, rare banks, crown changes, rolls and shutdowns) |
| RemoteEvent | Countdown | Server to every client | Match experiment: the final countdown runs until this server time |
| Folder attribute | Weather | Server sets | Match experiment: "Rain" during the Rainstorm, otherwise unset |
| Part attribute | LockedUntil, JoinShieldUntil, RaidShieldUntil (nests) | Server sets | Server times the nest's lock and shields end (nil when over), for the interact tag's lock time and LabelClient's lock icon |
| Part attribute | Income (trophies) | Server sets | The trophy's Crumbs per second on its nest, for the interact tag |
| Part attribute | LiftNow, QuirkText (cargo) | Server sets | The carriers' total Lift (the client shows the Lift still missing) and the quirk state for the carrier's tag |
| Part attribute | State, TargetId, WindupEndsAt (humans, tagged FlockHeistHuman) | Server sets | Who the human chases and when its swat wind-up ends (server time), for the threat icon and for keeping danger toasts up |
| Part attribute | Multiplier (nests) | Server sets | The spot multiplier, for a free spot's tag |
| Player attribute | Guide | Server sets | True until the end of the player's first match (profile GuideDone): GuideClient runs the first-minute guide |
| Local attributes | GuideStep, GuideText (player); TrackUntil (trophy part); HintTarget, NoseTarget (player, FlightClient to the compass) | Client sets, never replicated | How the client scripts talk to each other |
| Player attribute | Income | Server sets | Match experiment: this player's nest income per second (NestService), for the score chip |
| Player attribute | LockOff | Server sets | Match experiment: true while this player's lock is off (Pest Control or Golden Hour); the Lock button shows grey "Off" |
| Player attribute | InLeaves | Server sets | Match experiment: true while the bird's root is inside a Canopy box (LeafService, every Config.Leaves.CheckSeconds). FlightClient slows flight to Config.Flight.LeafSpeed; Hawk and SeagullService will not target the bird; LabelClient keeps the crown on top |
| Player attribute | PeckReadyAt, OnRoll | Server sets | Match experiment: server time the next peck is allowed; true while the bird is on a roll |
| RemoteEvent | RaidAlert | Server to client | Raid experiment: your nest at this position is being raided |
| RemoteEvent | LockNest | Client to server | Raid experiment: lock my nest (HUD button or L) |
| RemoteEvent | RevengeMark | Server to the victim only | Raid experiment: mark this raider for this many seconds |
| RemoteEvent | BuyStat | Client to server | Raid experiment: buy one level of this stat (Upgrades panel). The server checks the name, cap and Crumbs |
| Player attribute | LiftLevel, SpeedLevel, StaminaLevel, GripLevel | Server sets | Raid experiment: stat levels, 1 to the cap in Config.Stats. The client applies Speed and Stamina to flight |
| Player attribute | DataLoaded | Server sets | Raid experiment: true once the save has loaded. Purchases wait for it |
| RemoteEvent | RaidAlert (theft) | Server to the owner | Since 2026-12-03 the one theft message (TrophyTaken is gone): (nestPosition, thief?, part?, seconds?, itemName?), sent when a resting trophy actually lifts (Thief3 delays it). HudClient shows "<name> is raiding your nest!"; when part is still there, a tap sets a local TrackUntil on it, and FlightClient (highlight) and MatchClient (compass target) follow it. The Guardian alarm sends nestPosition only, at most every `Config.Raid.AlarmCooldown` |
| Player attribute | RaidCooldown_<UserId> | Server sets | Raid experiment: server time until you may raid that player again (`n` before a negative test UserId; see Config.raidCooldownAttribute) |
| Part attribute | TrophyOwner | Server sets | Raid experiment: UserId of the trophy's owner, so the client can label its prompt |
| Player attribute | LockedUntil, LockReadyAt | Server sets | Raid experiment: server time the lock ends and the button is ready again |
| Player attribute | LockState | Server sets | Match experiment: the Lock button's state: Ready, Active, Recharging, TooFar (more than Lock.Range from your nest) or Off; nil without a nest. The HUD does not read it yet (batch 2) |
| Folder attribute | OrderLootId, OrderLoot, OrderEndsAt | Server sets | The live order and when it ends (server time) |
| Folder attribute | OrderFilledBy, OrderFilledAt | Server sets | Who filled the last order, for the HUD |
| Player attribute | Lift | Server sets | This bird's Lift |
| Player attribute | CarrySpeed | Server sets | Speed multiplier while carrying, 0.35 to 1 |
| Player attribute | DizzyUntil | Server sets | Server time until which the bird cannot flap |
| Player attribute | Carrying | Server sets | Name of the held loot, or empty |
| leaderstats | Crumbs, Lift, Score | Server sets | Shown on the player list. Score (match experiment) = Crumbs earned this match |
| RemoteEvent | MatchResults | Server to every client | Match experiment: the final ranking { UserId, Name, Score, Xp, Feathers, LevelUp, FirstToday, Award, Saved } for the results screen (LevelUp is the new Bird Level or nil) |
| RemoteEvent | Menu | Client to server | Match experiment: (action, id). Actions: State, Open, Ready, Play, BuyNode, ResetSkills, BuySpecies, SelectSpecies, BuyCosmetic, SelectCosmetic, SelectTrail, SelectSquawk, BuyProduct. Everything but State, Open and Play needs InMenu. ProgressService checks prices, points and ownership |
| RemoteEvent | Progress | Server to one client | Match experiment: that player's progress table { XP, Level, Feathers, Skills, Species, Cosmetics, Records, Quests } after every change |
| Folder attribute | MatchState, MatchEndsAt, NextMatchAt, MatchLeader | Server sets | Match experiment: "Running" or "Intermission", end and next-start server times, leader's UserId |
| Folder attribute | MatchPausedLeft | Server sets | Match experiment: seconds left while an admin has paused the match timer (nil when running); HudClient shows it instead of counting down |
| Folder attribute | BirdScale | Server sets | Admin panel: every bird character is scaled to this (nil = 1) |
| RemoteFunction | Admin | Client to server | Admin panel: (action, arg) returns the result text, or the panel state for "State". AdminService refuses anyone who is not an admin |
| Player attribute | XP | Server sets | Match experiment: saved XP total |
| Part attribute | OwnerId, NestIndex (nests) | Server sets | Match experiment: nest owner and spot index (owner colour on the minimap) |
| CollectionService tag | FlockHeistNest, FlockHeistTrophy, FlockHeistRare, FlockHeistMapShape (+ MapRound attribute) | Server sets | Match experiment: what the minimap draws |

## How carrying works

1. A grab adds the player to the cargo's carrier list and draws a rope (a Beam, visual only).
2. Every frame the server sums the carriers' Lift.
3. Below the Weight: the cargo stays put. Carriers who stray let go.
4. At or above the Weight: the cargo is anchored and eased toward the average carrier position, hanging below it.
5. Surplus Lift raises CarrySpeed from 0.35 toward 1. The client's flight reads it.
6. When a carrier stands on their own nest (grounded within `Raid.NestRadius`, not in the Physics, Freefall or Jumping state, and a short ray finds ground under the feet) for `Config.Bank.LandSeconds` (0.4 s), the cargo is banked and every carrier is paid in full. Flying through the nest does nothing. The same landing moves a trophy (a raid, or the owner bringing it home). The client draws a pulsing ring on your nest while you carry.
7. With no carriers left it falls, and returns home after 20 seconds.
8. Snacker food is cargo with a holder: it follows the snacker's head until a bird grabs it. The grab tells HumanService the snacker was robbed. The snacker gets a new snack 10 seconds after the theft, once nobody is carrying the old one.
9. Banking calls Celebration after the payout toasts, so the server-wide message for big loot is not overwritten.
10. The payout is CargoQuirks.payout (fewer slices or a lower cake quality pay less) times OrderService.claim (x3 for the ordered loot, once) times the announced rare's multiplier (Config.Rare) times the spawn's rolled rarity (Config.Rarity: Shiny x1.5, Golden x2, Rainbow x4). Every carrier still gets the whole amount. Trophy income ignores the rolled rarity.
13. Every spawn rolls a rarity in `createCargo` (`setRoll`): Shiny and up get a sparkle ParticleEmitter, Golden a foil gold colour and a light, Rainbow a Trail; the part's `Roll` and `Value` attributes show it. A trophy copies the roll for its look. A banked Rainbow is announced to the server (Main).
14. A banked food spot respawns as a new cargo (`spawnAt`): a new roll, and at the Vendor's and Camper's posts a Pretzel at `Config.Spawns.AltChance`. Snacks regrow in the snacker's hand with a new roll.
15. Loose loot (LootSpawner) is cargo with `Loose` set: the first lift marks it Taken and tells LootSpawner, which queues the replacement. Banked or abandoned, loose loot is removed rather than sent home.
11. CargoQuirks reads the carriers' average velocity every step while cargo is lifted. The cake compares against a 0.15 s running average because the server sees client velocity smoothed by the network.
12. The seagull steals by setting the cargo's Thief: the cargo dangles from the seagull and its prompt stays live, so a bird can grab it back. After 8 s the cargo goes home.

## How humans work

Anchored blocks slid along the ground by the server. States: Idle, Chase, Distracted, Return, plus Walk and Shocked for Snackers. A human who spots a theft is startled for 0.8 s, then chases whoever holds loot they guard. In range, a swat winds up for 0.4 s and lands only if the bird is still in range. They give up after nine seconds (four for Snackers) or 95 studs. A squawk within 45 studs distracts for four seconds, never the human you are robbing, and distracted humans never swat. Every human shouts a random line from Config.Shouts when they spot a theft, swat, miss, give up or are robbed. Snackers walk a loop around the picnic lawn; robbed, they flail for two seconds, then chase. Humans cannot fly, so height is safety.

- **Heat and the upward swing (3 December, [[Difficulty - Heat, Reach and Bots]] sections 2 and 3):** HeatService keeps each bird's heat (`Config.Heat`): +20 once per item when guarded food first lifts off its spot (every carrier at that moment; `LeftSpot`, cleared in resetHome), +15 for a snack, +10 per swat; it cools 4/s once the bird carries nothing and no human has chased it for 3 s, twice as fast in leaves. HumanService reads `HeatLevel`: Wary and Wanted shorten the startle to 0.5 s and stretch the chase to 12 s (guards; snackers keep 4 s) and 120 studs. At Wanted the guard who spots you whistles and free humans within 60 studs join (`human.Joined`), except those still calm after giving up. Hawk and SeagullService pick Wanted birds first. Guards (not snackers) also swat upwards, up to `Config.Human.UpSwingReach` (8) studs above their head, with the same wind-up and threat icon: height is safety again only above about 17 studs.

## How raids work (experiment/raid branch)

Every player gets a random free one of 8 nest spots on landmarks across the park (see [[Raid Mode]]); a "Move nest here" prompt on free spots moves the nest, its trophies, shields and lock, with a 60 s cooldown. Income is multiplied by the spot's Config.NestSpots value. Loot banks only in a nest belonging to one of its carriers. Fresh loot from the park pays every carrier as before, then a trophy copy is left on the nest and the park copy respawns. Trophies earn their owner Income (Config.Loot) x Config.Raid.IncomeUnit x the spot multiplier x the rarity multiplier per second, while resting on the nest; that total is the Nest Value shown on the sign. Any other bird can lift a trophy with the normal Lift rules; carried into the raider's nest it becomes theirs, with no instant payout (that would let friends farm by passing trophies back and forth). A nest is shielded for 60 s after its owner joins and 20 s after each successful raid. The owner gets a toast plus an on-screen arrow when a trophy is lifted. (Match branch: the nest-only swat is gone; any bird can peck anywhere, with a longer reach near their own nest. See "How combat works".) When an owner leaves, their trophies are saved and then removed with their nest (see "How saving works").

An owner who lifts their own trophy can carry it back: once it has been more than NestRadius from the nest, bringing it back puts it in a free slot (its old slot if no lower one is free), with no payout, shield or revenge mark. In the air it is normal cargo that others can knock loose and steal.

Round 2 additions:

- **Lock:** NestService.lock works only within `Config.Lock.Range` of the owner's nest (bird root to nest top) and sets nest.LockedUntil and the player's LockedUntil/LockReadyAt attributes for the HUD. canRaid refuses non-owner grabs of trophies resting on the nest while locked; a lifted or dropped trophy is not covered, and nothing is knocked loose. A Heartbeat loop sets the `LockState` player attribute (Off, Active, Recharging, TooFar, Ready, in that priority) every `Lock.StateTickSeconds`.
- **Shields:** two timers. ProtectedUntil is the join shield; RaidShieldUntil is the post-raid shield. Only resting trophies are shielded.
- **Rarity:** cargo.Rarity (Golden/Rainbow) multiplies the bank payout (rounded) and the trophy's Income (Golden x1.5, Rainbow x2), adds the label prefix, neon colour, light and beam, and is copied onto the trophy. A rare spawn is OneOff: removed after banking instead of respawning.
- **Revenge:** NestService.onRaided pays avengers 2x the trophy Value, then marks the thieves for the victim for 60 s (RevengeMark, drawn client-side so only the victim sees it). An avenger ignores the raider's RaidShieldUntil, not their join shield or lock.
- **Toast order:** a raider's "Raided" toast is sent before onRaided, so the revenge bonus toast is the last one they see. (The underdog bonus went with Raid Rating.)

## How matches work (experiment/match branch)

Design: [[Match Mode Design]]. MatchService runs a loop: match of `Config.Match.LengthSeconds` (600), then `IntermissionSeconds` (35), forever. Once every player in the menu is Ready (and `Progress.ResultsSeconds` have passed) the break shortens to `Progress.ReadyStartSeconds`. The first match starts when the server starts.

- **Start:** Main's ResetWorld runs CargoService.resetForMatch (removes every trophy and leftover rare spawn, sends other loot home) then NestService.resetForMatch (clears slots, locks, raid shields, lock recharge, revenge marks; owners keep their spots and join shields), then RaidFairness.resetForMatch (repeat-raid timers). Every player's Crumbs and Score go to 0, StatService.setLevels(player, {}) puts all stats at level 1, and LoadCharacter respawns them; CharacterAdded always pivots a character onto its owner's nest.
- **Score:** leaderstats.Score. MatchService watches each player's Crumbs: any rise while a match runs is added to the score, a drop (spending, the reset) is ignored. So every earning path (banking, income, bonuses, insurance, catch-up) counts with no hook in each service.
- **Leader:** every `LeaderTickSeconds` the highest score above 0 becomes leader (a tie keeps the current one); the `MatchLeader` folder attribute is set and a BillboardGui crown (AlwaysOnTop, fixed pixel size, no max distance) is kept on the leader's Head, rebuilt after respawns.
- **End:** ranking by score, ties by UserId (the same order the HUD uses). Rewards per player from ProgressService.reward: XP = (floor(score / `Progress.CrumbsPerXp`) + `FinishXp` + `PlaceXp[rank]`) x `FirstMatchXp` on the first scoring match of the UTC day (`Quests.Played`, which resets with the daily quests), Feathers = floor(score / `CrumbsPerFeather`) + `PlaceFeathers[rank]`; a score of 0 earns nothing. Results carry `FirstToday` for the "First match today: XP x2" line. The ranking goes to every client on MatchResults: MatchClient shows the podium for `PodiumSeconds`, then the full list until the next match starts.
- **Late join:** a player whose first join in this match comes while it runs gets `CatchUpShare` x the median score of the others, as Crumbs (so it also counts toward their score). MatchService remembers UserIds that joined this match (everyone present at the start included), so leaving and rejoining gives nothing. Their nest has the normal 60 s join shield.
- **The break:** OrderService and SeagullService read the `MatchState` folder attribute (rares now come only from MatchTimeline, which stops at match end): no new order, rare spawn or seagull approach unless it is "Running"; an open order is cleared and an approaching seagull gives up when the break starts. MatchService calls OnMatchEnd (CargoService.removeRares) as the match ends, so no rare spawn lasts into the break.
- **Pigeons:** each Lift level above 1 is a recruited pigeon. PigeonClient draws them on every client from the LiftLevel attribute (up to `MaxVisiblePigeons`, then "xN" on the last one). A hit calls StatService.scatterPigeons (see Losing pigeons); clients drop those pigeons from the V and draw the hovering ones instead.
- **Minimap:** MatchClient, top right (clear of the phone thumbstick and jump button; Roblox's player list is hidden so it does not cover it), a CanvasGroup with a round corner so blips clip to the circle. Up is the camera's look direction. Blips: your nest (⌂), owned nests in `NestColors[NestIndex]`, the leader (👑), loose rares (★), and your trophies more than NestRadius from your nest (!). Things beyond `MinimapRange` are pinned to the rim.
- **Test aid:** MatchService.endNow() ends the current match early (only from code running in the server's own scripts).

## How chick mode works (experiment/match branch)

Design: [[Chick Mode Design]]. Off by default; every hook below does nothing while it is off.

- **Switch:** ChickService.startMatch (end of Main's ResetWorld) reads `Config.Chick.Enabled` and sets the `ChickMode` attribute on ReplicatedStorage.FlockHeist. The admin Chick tab sets `Enabled` on the server copy, so it applies from the next match.
- **Plate = trophy:** banked food still becomes a trophy on the nest. In chick mode CargoService.bank pays no Crumbs, records each carrier's payout (quirks, Order Up, Golden Hour, rarity, roll, Big wings, fixed now) and calls ChickService.plate. A raid (moveTrophy into another nest) re-plates with payouts at the multipliers that apply then; a trophy flown or drifting back to its own slot (resetHome) re-plates with its old payouts. Lifting a trophy off its slot calls ChickService.unplate (timer stopped, full size).
- **Eat timer:** runs only while `MatchService.clockRunning()` (a match is on and not paused); while frozen, EatEndsAt is pushed forward each tick so the HUD ring holds. `Config.eatSeconds(value, leader)`; 0 for the nest owner's first fresh bank of the match. Each tick (`TickSeconds`) items still on the plate (CargoService.onPlate: resting, or gripped there by birds too weak to lift it; not lifted, dropped or in the seagull's beak) shrink (LootLook.setScale + CargoQuirks.refreshLook) and, at the end, are gulped: payouts added to Crumbs (so MatchService counts them into Score), "Your chick ate it!" toast, Gulp sound, chick puff, CargoService.swallow frees the slot and removes the item.
- **Income:** NestService pays 0 income while ChickService.isOn (Income attribute 0).
- **Whistle:** MatchService calls BeforeEnd before it stops counting Crumbs into scores; Main runs ChickService.gulpAll and waits one frame (Crumbs.Changed is deferred).
- **Chick:** a grey anchored ball with two eyes under each nest part, CanCollide/CanQuery/CanTouch off, hidden while the nest has no owner. Size `Config.chickSize(score)`, tweened. `PlateCount` on the owner; Cheep sound after `HungryAfterSeconds` of an empty plate, every `CheepRepeatSeconds`.
- **Clients:** HudClient shows the nest icon and PlateCount in place of income; FlightClient's trophy tag shows a dot ring of eat time left (EatEndsAt, EatSeconds on the item) in place of income; GuideClient step 4 says "Your chick is eating!".
- **"On a roll":** streaks start in chick mode too. A bank by a bird on a roll adds `Combat.RollBonus` of the bank value to that bird's plate payout for the item (CargoService.bank passes `payouts` through OnBanked to CombatService.onBanked), fixed at banking like the other multipliers and paid when the chick swallows it. Toast `Combat.RollChickText`.
- **Match log (both modes):** MatchService prints `[FlockHeist] Log:` (mode, total raids, the leader at `Match.LogLeaderCheckSeconds` and whether they won) and one `[FlockHeist] Log #n` line per bird: score, banked, eaten (chick) or earned, Value lost to and gained by raids, raids completed/attempted, average items resting on the nest sampled every `Match.LogSampleSeconds`.

- **Prices:** ChickService sets `ChickPrice` (`Config.Chick.PriceMultiplier`) on ReplicatedStorage.FlockHeist while chick mode runs; `Config.statCost` multiplies by it, so the Upgrades panel, bots, the guide and the server all see the same price.

## How saving and the album work (experiment/match branch)

- **Store:** DataService opens `Config.Data.StudioStoreName` in Studio and `StoreName` in live servers. One profile per player ("Player_<UserId>"), session-locked by ProfileStore. Bots are not Players, so they have no profile.
- **Load:** Reconcile fills missing keys from the template, then `migrate()` steps the profile up to `Config.Data.SchemaVersion` (2: Stats becomes lifetime counters; the old stat levels go). FirstJoin is set on the first load.
- **Failed load:** the player plays on a blank copy that is never written (`SaveOff` attribute). Once the bird first enters the park they get one toast (`Config.Data.NoSaveMessage`). Results show "Not saved this time".
- **Saves:** ProfileStore's auto-save, `DataService.save` right after the match-end rewards, and the session end when the player leaves. Leaving before the whistle earns nothing from that match.
- **Rewards and stats:** MatchService counts per player and match (banks by food, raids, raided, swats, hawk, seagull, heaviest bank, and in chick mode swallowed value by food and rarity and value raided per victim). At the whistle ProgressService.reward adds XP, Feathers and the lifetime Stats, and in chick mode asks AlbumService for a bird.
- **Album:** `Birds["Food_Rarity"] = { Count, First, Best = { Size, Champion, Story } }`. The Progress remote sends it; MatchClient draws the reveal on the results and the ALBUM panel (FlockHeistAlbum ScreenGui, DisplayOrder 7, over the menu).
- **Admin:** Progress tab "Grant test bird" (random kind and rarity) and "Wipe my profile" (both press twice to confirm).

## How the first minute works (experiment/match branch)

- **Who:** a player whose saved `GuideDone` is false. They skip the menu into a running match (ProgressService.onLoaded) and are never kept in the menu at a match start.
- **Start:** MatchService.spawnAtNest asks FirstMinute.spawn first. It picks a point `Guide.AirStartMin/MaxDistance` from the nest with a clear line to it (a spot over a Snacker first), `AirStartHeight` up, facing the nest, and sets the `AirStart` CFrame attribute; FlightClient puts the bird there and starts gliding. `CargoService.giveCarried` makes the fry in its beak (one-off, `Given`: not counted by LootSpawner, no heat, stays where it falls). A Snacker under the start shouts "Hey! My fries!" and chases (`HumanService.onRobbed` with the FirstFry lines).
- **Exceptions for first-time players:** their nest's join shield lasts at least `Guide.ShieldSeconds`; bots skip their nest as a raid target until `RaidFreeUntil` (`BotRaidFreeSeconds`); the seagull ignores them while `FirstTimer` is set (until their first bank). All other rules are the same.
- **Guide:** chick mode runs GuideClient's chick steps (GuideStep 11 to 17); off, the old steps 1 to 5. `SessionBanks` (server) counts banks. The second bank saves `GuideDone` and the guide keeps showing for the match; the whistle saves it too. `GuidePin` (local) makes FlightClient pin the nearest liftable food.
- **Admin:** Progress tab "Replay my first minute" clears `GuideDone`; the next spawn (the next match start) is a first-timer's again. The whistle does not undo it.

## How the match survives errors (experiment/match branch)

- Guard (`Guard.run(label, fn, ...)`, `Config.Guard.WarnEverySeconds`): runs one step in xpcall; an error is warned once per label per 10 s with a traceback and counted in `Guard.failures`; the caller carries on.
- Guarded: the MatchService loop (start, leader tick, match log, end, the ready check), each bird's match-start reset and each player's reward at the whistle (a failed reward gives 0 XP and "not saved" for that player only), every service call in Main's ResetWorld, OnMatchStart, BeforeEnd and OnMatchEnd, and the per-item steps of the busy loops: each cargo (CargoService), each human (HumanService), each bot's flight and think (BotService), hats, cravings and Order Up.
- A player who leaves mid-hold is taken out of every cargo's Holders (CargoService), so a guard never chases a bird that is gone.
- Saving is ProfileStore's: session-locked (no duplicate progress across servers), every DataStore call retried with exponential backoff (1 s doubling to 20 s), and BindToClose ends every session with a save on shutdown. XP and Feathers are written into the profile when earned, so a retried save carries them.

## How analytics works (experiment/match branch)

- Analytics is the only script that calls AnalyticsService; every call is in a pcall and `Config.Analytics.Enabled` turns all off. In Studio it prints instead of sending. It keeps the last 20 events for the admin Analytics tab.
- The profile holds `Analytics = { Funnel, Reached, Once }`: the highest funnel step logged, steps reached early, one-time events sent. Wipe my profile clears it.
- Clients send three facts on the `Analytics` remote (validated): "Control" (first flight input), "Album" (opened), "Device" (Phone, Tablet, PC, Console). Everything else is seen by the server.
- Events and where they show: [[Analytics events]].

## Match report (experiment/match branch)

At every match end MatchService.printReport prints one line per player to the server output (F9 on a live server), ranked:
`[FlockHeist] Report #1 Name (UserId): growth WildPigeons, score 219, banking 10, income 9, active 53%, pigeons +5 -1, espresso 2, raids 0, raided 0, upgrades open 0s`.
Banking = fresh-loot bank payouts (MatchService.onBanked value). Income = trophy income (NestService OnIncome). Active % = banking / (banking + income); peck bonuses, raid bonuses, insurance and catch-up count in the score only. Growth: the mode in play (GrowthMode). Pigeons: LiftLevel rises (bought in Shop, recruited in WildPigeons) and falls (swat, hawk, net) while the match runs. Espresso: cups grabbed (MatchService.onEspresso). Raids made and times raided: MatchService.onRaided. Upgrades open: the UpgradesPanel remote from HudClient. A player who leaves mid-match loses their counts.

## How growth works (experiment/match branch)

Two ways to grow in a match, to compare in playtests: `Config.Growth.Mode` = "Shop" or "WildPigeons". All numbers are in `Config.Growth`.

- **Mode:** WildPigeons.onMatchStart (called from MatchService's OnMatchStart, before MatchTimeline) copies the pending mode to the `GrowthMode` attribute on ReplicatedStorage.FlockHeist. Admins (anyone in Studio) set the pending mode with chat `/growth shop|wild` or the admin panel, so it applies from the next match. Clients read GrowthMode: HudClient hides the Upgrades button, U key and spendable Crumbs in WildPigeons (Lock moves left); GuideClient's step 5 shows the hint with no ring. StatService.buy refuses in WildPigeons.
- **Spots:** `Workspace.GrowthSpots` is saved in the place (not in `src/`), so the parts can be moved in Studio: `Perches` (3x0.4x3 parts, attribute `Risky`; yellow safe, red risky, half see-through in Edit, invisible in play) and `EspressoCups` (small brown cylinders). If the folder is missing, WildPigeons.buildDefaultSpots makes it from its default table (10 perches, 2 cups on the cafe tables). The park itself is saved in `Workspace.Map` (see "How the map works"); perches and cups do not follow a moved landmark, so move them too.
- **Recruiting:** every `TickSeconds` the server checks each bird's root against each perch. Within `RecruitRadius` of a perch with wild pigeons, and off that group's per-player `RecruitCooldown`, it takes 1 (`RiskyTake` from a risky perch) through StatService.addPigeons (+1 Lift level each, capped at `MaxFlock` pigeons). The perch's `Wild` attribute drops; it refills one every `RefillSeconds` while below `GroupSize`.
- **Losing pigeons (scatter, both modes):** Main's scatterPigeons (human swat, hawk catch, net) calls StatService.scatterPigeons: `ScatterFraction` of the recruited pigeons, rounded, at least 1, never below Lift level 1. WildPigeons.onScattered then puts one invisible anchored part per pigeon in `Workspace.ScatteredPigeons`, within `ScatterSpread` of where the bird was hit, with a feather burst and Flap + Squawk sounds. Every Heartbeat, after `ScatterGrabDelay`, any bird within `ScatterGrabRadius` of one recruits it (+1 Lift via StatService.addPigeons, so `MaxFlock` applies; the owner too; match report `scatter grabs`). After `ScatterHoverSeconds` the rest get `Expired = true` and are removed 0.5 s later: PigeonClient flies them to the nearest perch (WildPigeons, which gets +1 Wild after the flight time at `ScatterFlySpeed`) or away (Shop). A scatter of `ScatterBigCount` or more, or of the leader's flock, toasts everyone else ("X's flock scattered!", Reward) and tags the burst part `FlockHeistScatter` so MatchClient shows a bird on the minimap while they hover. The owner's own hit toast says how many scattered and is red (Danger).
- **Espresso:** within `EspressoRadius` of a ready cup the server hides it (Ready false), sets the player's `EspressoUntil` (server time) and brings the cup back after `EspressoRespawnSeconds`. FlightClient's speedBonus multiplies by `EspressoSpeed` until then and jitter() adds a small fast wobble to the body.
- **The Guard defends the bandstand (WildPigeons only):** his post carries `Defends` (the bandstand's centre, from Greybox). HumanService.targetsOf adds any bird within `Config.Human.DefendRadius` of it to the thieves he may chase, so a bird at the bandstand perch gets the normal startle, chase and wind-up. Leaving the radius ends the chase. The Vendor's perch is safe (`Risky` false): he still only chases thieves.
- **Drawing:** PigeonClient draws each perch's Wild count as idle pecking pigeons (same parts as the flock), flies a lost pigeon to the nearest perch, and spawns a recruit at the perch beside the bird so it flies in.

## How the match arc works (experiment/match branch)

Design: [[Match Mode Design]] section 4. The schedule is `Config.Timeline.Schedule` (time to event name); every event number is in the rest of `Config.Timeline` (Hawk, BreadLady, Rainstorm, PestControl, GoldenHour).

- **Schedule:** MatchService calls MatchTimeline.start (OnMatchStart) and MatchTimeline.stop (OnMatchEnd). start() builds this match's plan from the schedule plus the mid-match rares and starts a task.delay timer for each; stop() bumps the run and schedule ids so a waiting timer does nothing, then ends whatever is running (WorldEvents.stop, which also stops the hawk, PestControl.stop, Golden Hour). Each event logs one "[FlockHeist] Timeline:" line.
- **Debug jump (admins, AdminService):** a TextChatCommand or the admin panel's Match tab: `/event calm|rare|world|hawk|bread|rain|pest|golden|countdown` in chat. A future event: the match clock moves forward to it (MatchTimeline's start time and MatchService.skipClock, which also moves `MatchEndsAt`), the events before it are skipped (CalmOver still runs), and the timers restart. An event that already ran runs again now. hawk, bread and rain force that world event.
- **Rares:** the Rare event (2:00) and the mid-match rares call RareService.spawnNow, which toasts "RARE SPAWN! ..." to everyone as a reward with a star; the minimap shows a star on it. Golden Hour spawns one every `RareEverySeconds`.
- **4:00 world event:** WorldEvents.start picks from `WorldEventPool` (Hawk, BreadLady; `ForceWorldEvent` or the debug command picks one).
  - Hawk (Hawk module): an anchored server part like the seagull, tagged FlockHeistMapEvent. Circle, Stalk to `StalkHeight` above the target (nearest bird, carriers `CarrierBonus` studs closer), Warn for `WarnSeconds` (a dark disc grows on the ground under the target, screech), Dive at `DiveSpeed`, aimed where the bird will be if it keeps flying (`LeadShare` of its velocity times the time to get there), turning at most `DiveTurnRate` (20) degrees/s: a straight line, boost or not, cannot outrun it, and a sharp turn as it dives dodges it. Every dive step sweeps a `BodyRadius` sphere (ignoring birds, loot and humans): a hit means it pulls up, so the hedge arch, tables and roofs are cover. A catch calls Main's Catch: CargoService.forceDrop with `StunSeconds` dizziness (Grip does not apply), the Swatted knockback at `KnockbackScale`, a red toast. After `Seconds` it leaves.
  - Bread Lady: an anchored NPC walks from `BreadLadyPath[1]` to Greybox's `BreadBench` at `WalkSpeed`, drops `Pieces` one-off Bread pieces over `Seconds` within `Scatter` of the bench, then walks to `BreadLadyPath[2]` and is removed. Minimap icon: the bread.
  - Rainstorm (out of the pool, still works): `Weather = "Rain"`, a RainGloom ColorCorrection, and HumanService.setRaining sends every human to shelter.
- **6:00 Pest Control:** PestControl.start takes MatchService.leader() at that moment (no leader: nothing happens). An R6 rig (Players:CreateHumanoidModelFromDescription, green overalls, an orange net gun, server network owner) walks from `StartDistance` out to 20 studs outside the nest's foot (MoveTo, re-issued each second; teleports after `WalkTimeout`). NestService.setLockOff(leader) turns the leader's lock and shields off from the start. Once there he stays `Seconds`: every `ReloadSeconds`, unless stunned by a peck, he faces the current leader if they are within `Range` of the nest, otherwise the nearest bird within `Range`, and fires a Neon net in a lob (PestControl.launchVelocity, `NetSpeed`, `NetGravity`) at where the bird was. A net passing within `NetRadius` of any bird cages it: Main's Netted (forceDrop with `CageSeconds` dizziness, StatService.scatterPigeons, a red toast), the root anchored on the server and a see-through box with a SelectionBox around it for `CageSeconds`, then `NetGraceSeconds` of no nets. The leader gets a red toast, everyone else a hint toast.
- **8:00 Golden Hour:** MatchService.setCrumbMultiplier(2): MatchService.bankMultiplier() doubles bank payouts (Main's PayoutMultiplier, times Order Up), the revenge bonus (NestService) and the leader raid bounty (Main's OnRaided); trophy income is not doubled. NestService.setLockOff(nil, reason) turns every lock and post-raid shield off; the late-join shield stays (Pest Control turns both shields off). A GoldenHour ColorCorrection and ClockTime 17.8 tween in, and `MusicId` loops in SoundService until the match ends.
- **Final countdown:** the Countdown event sends the end time; HypeClient shows the number and ticks each second.
- **Toasts:** Main's announce(text, kind, icon) always feeds; with a kind it is also a toast for everyone (Notify with kind and icon) plus the Banner fanfare sound. Notify(text, kind, icon): HudClient uses the kind if given, else guesses it from the words. One toast at a time, top centre, danger before reward before hint. The old centre-screen banner is gone.
- **Crown ding:** HypeClient plays Crown whenever MatchLeader changes to someone.
- **Awards:** MatchService counts PeckHits (CombatService.OnPeckHit), BiggestBank (Weight, from OnBanked) and Raids per player; pigeons are LiftLevel - 1 at the end. Config.Match.Awards are given in order, each to the best player without an award (ties to the higher rank), titles only (no XP since the menu update). Results carry `Award`; MatchClient adds "★ <award>" to the results list.

## How combat works (experiment/match branch)

Design: [[Match Mode Design]] section 11. All numbers in `Config.Combat`.

- **Peck:** FlightClient binds R and gamepad R1 (ContextActionService) and the Peck button to one action. It checks `PeckReadyAt` and dizziness locally, fires Peck, leans the bird back for `WindupSeconds`, then dashes it forward at `DashSpeed` for `DashSeconds` (starting flight if it was on the ground). CombatService.peck checks the cooldown and dizziness again, sets `PeckReadyAt`, adds a white Highlight to the pecker for the wind-up (everyone sees the flash), and resolves after wind-up + dash on the server's view of positions.
- **Hit:** every other bird within `HitRange` (or `DefenderRange` while the pecker is within `DefenderRadius` of their own nest) of the beak (`BeakOffset` in front of the root, on the level) and not inside their nest's join shield. Pecking ends the pecker's own join shield at once (NestService.dropJoinShield, toast "Shield dropped."); the lock and the post-raid shield protect the nest, not the bird, and stay. CargoService.snatch force-drops the victim's loot with `DizzySeconds` (never a Grip roll) and runs the normal grab for the pecker if their claws are free; a victim carrying nothing gets knockback only. Knockback is the Swatted remote with `KnockbackScale`. A miss shows "whiff" over the pecker.
- **Feed:** Main's `feed(text)` fires the Feed remote; HudClient keeps at most `FeedLines` lines (`FeedLinesTouch` on phones) under the Lock button, each fading after `FeedSeconds`. Sources: Main (nest raids, rare banks via OnBanked's rarity), CombatService (snatches, rolls, shutdowns), MatchService (crown changes, which replaced the old "takes the lead" toast).
- **Streaks:** CombatService.onBanked (from OnBanked in Main, after the payout) keeps each bird's bank times; `StreakBanks` inside `StreakWindowSeconds` sets `OnRoll`, a RollGlow Highlight (put back after respawns) and a feed line. While on a roll each fresh-loot bank pays `RollBonus` of its payout on top. A peck hit or a human swat (CombatService.onSwatted from Main) clears the count and the roll. Hitting a bird on a roll pays the pecker `ShutdownBonus`. Trophy raids do not count as banks. Streaks reset at match start.
- **Leader bounty:** MatchService.leader() is the crown holder. A peck hit on them pays `LeaderPeckBounty`; shutdown and leader peck bounties pay once per pecker-victim pair every `BountyPairCooldown` (the peck still lands; the pecker gets a "No bounty" toast); a trophy from their nest banked by a raider pays `LeaderRaidBonus` of its Value (rounded) on top, checked at the moment it is banked. All bonuses are Crumbs, so they count toward the score.

## How the menu and skill tree work (experiment/match branch)

All content is data in Config: `Progress` (formula numbers, `LevelXp`, menu sizes), `Skills` (4 branches of 5 nodes: Id, Name, Text, Description, Value, Icon), `Species`, `Cosmetics`, `Quests`, `Shop` (the Shop's sections in tab order: each lists all of `From`, Species or Cosmetics, and/or `Items`, refs like "Cosmetics.Gold" or Robux items).

- **Flow:** results show; Continue (or the server after `ResultsSeconds`) fires Menu "Open": ProgressService sets the `InMenu` player attribute and removes the character. That "Open" only works between matches; joining the game opens the menu for every player, mid-match too (ProgressService.onLoaded), and Play spawns them into the running match. The guide (GuideClient) waits while InMenu is set. At match start MatchService asks ProgressService.onMatchStart for each player: Ready players leave the menu and spawn; the others stay in it and spawn when they press Play, with no catch-up Crumbs (everyone present at the start counts as joined).
- **Skills:** ProgressService.apply copies the owned node ids to the `Skills` player attribute (comma-joined) at match start or on Play, so a purchase applies from the next match. `Config.skill(player, id)` returns the node's Value or nil, on server and client. Server-side users: NestService (Guardian1, 3, 4, 5), CombatService (Thief2, Thief5, Guardian2), CargoService (Thief1 and Thief4 through `Config.grabSeconds`, Hauler1, 4, 5), CargoQuirks (Hauler5), StatService (Hauler3), WildPigeons (Explorer4), Main (Thief3, Hauler5), ProgressService (Hauler2). FlightClient reads the attribute for its own bird: prompt hold times, max stamina (Explorer1), leaf speed (Explorer2), sparkle size (Explorer3), the Treasure nose pointer (Explorer5).
- **Points:** `Config.skillPoints(level)` = min(level, `PointLevels`) x `PointsPerLevel` (level 1 counts: 3 points at level 1, 60 at level 20); node N of a branch costs N x `NodeCost` (`Config.SkillNodes[id].Cost`); free points = earned minus `Config.pointsSpent(skills)`. Reset is free and clears every node.
- **Quests:** `Quests.Day` is the UTC day number; a new day clears progress. ProgressService.addQuest (Main's OnBanked and OnRaided, and match end) counts and pays the Feathers once, with a toast; there is no claim button.
- **Weekly quests:** only while `Config.WeeklyQuests.Enabled` (off by default). The saved `Weekly` table holds `Week` (`Config.weekOf`: weeks start Monday 00:00 UTC), `Progress`, `Paid` and `ChestPaid`. Like the daily table it resets when it is next touched (addQuest or a Progress push), so nothing runs on a timer. addQuest counts the same Stats into both lists; when every weekly quest is paid, the chest (`ChestFeathers`) pays once by itself. `Weekly` has no entry in DataService's template: it is written only while weekly quests are on, and the admin profile reset removes it. The Progress remote carries `Weekly` only while they are on.
- **Species and collar:** `Species` and `Collar` (Color3 or nil) player attributes. Species have no look or ability yet. BirdClient colours the collar from `Collar`, else the nest colour.
- **Hub (UI Kit v1):** the first screen. PLAY sends Ready (intermission; again to cancel) or Play (match running). Bird (also the profile and Records), Skills, Shop and the quests panel each open their own full screen (UI Kit v1 - Menu Screens): a navy shade over the scene, blurred by a `FlockHeistMenuBlur` BlurEffect on the camera, and the shared header from `UIStyle.Screens` (Back `BackGap` right of Roblox's buttons, title, a "Next match m:ss" chip that hides while a match runs, Feathers). The menu gui scales with `UIStyle.menuScaleFor`: the 844 x 390 layout grows until it fills the width or height of a bigger screen, at most 2x (a 1080p PC); Quests and Skills centre down the spare height. `fitted` labels keep their size cap in step with that scale. Back returns to the hub. The screens open from the menu at any time, a running match too (a bird in the menu is not in the match; what it buys applies when PLAY puts it in). Quests (step 2) has its own layout (`UIStyle.Screens.Quests`): navy Daily and, with weekly quests on, Weekly panels side by side and centred, at most 382 x 318 and smaller to fit, each with a "New quests in ..." countdown from `Workspace:GetServerTimeNow()` (next UTC midnight; next `Config.weekStarts`), rows of icon (`Icon` in Config.Quests, a `UIStyle.Kit.Images` name), text, count, bar and Feathers ("Paid" and a green bar once done), then the daily note or the weekly chest. Bird select (step 3, `UIStyle.Screens.Bird`): the species cards from Config.Species on the left (portrait from `Portrait`, a `UIStyle.Kit.Images` name, else the pigeon's; "Selected", "Owned" or padlock and price); a tap shows that species in the detail panel and outlines its card. Between the cards and the panel, the viewed species' portrait (at most `Preview` 190, smaller to fit) stands on a dark oval shadow (a UIGradient fades its ends), with the species' name and `Tagline` under it; the block is centred down the screen. The scene is blurred as on the other screens: the portrait is the mockup's stand-in until each species has a 3D model. Detail panel: PLAYSTYLE (`Strength` and `Weakness` when a species has them, else a "no ability yet" line), the collars from Config.Cosmetics (the white `item_collar` tinted; owned ones send SelectCosmetic, locked ones are dimmed with a padlock and bought in the Shop), for a locked species the Feathers bar, then the main button: UNLOCK (BuySpecies; dimmed navy without the Feathers), SELECT (SelectSpecies) or SELECTED. The hub's Records button opens a Records screen: level and XP, then the rap sheet (`Config.RapSheet`, on): one boxed row per saved lifetime counter in `Stats` (and `Records.BestScore`), labels from Config; "Most banked" is the top three foods of `Stats.Banked` by count, "Heaviest haul" names the banked food whose Weight equals `Stats.HeaviestBank` (else "Weight N"). Off: the old one-line records. The Album button sits third under Records and Invite; when the match panel moves above PLAY (narrow screen) it moves left of Invite. Skills (step 4, `UIStyle.Screens.Skills`): a row per branch (branch icon from `UIStyle.Kit.Images.Branch<Id>`, name, "N of 5"), its nodes as round frames on a track: owned (branch colour, white ring, a drawn tick; the track lit towards the next node), can learn now (yellow ring and number), next but no point free (faint ring, grey number), locked (faint ring, padlock); the last node is bigger with the star. A tap views a node (yellow glow); the viewed node defaults to the first that can be learned. The detail panel on the right: free points, points spent, the node's name, branch and "N of 5", its `Description` (Value put in), the next node, then LEARN (BuyNode; LEARNED, or dimmed with why not) and an underlined "Reset all skills (free)" (ResetSkills). On a narrow screen the panel narrows to 210, then the nodes close up to 58 apart; on a wide one the tree is centred left of the panel. Shop (step 5, `UIStyle.Screens.Shop`): a fairness line in the header after the title; jump tabs down the left (icon and label; the highlighted one yellow); one ScrollingFrame of sections from Config.Shop, each a header (icon, title, a thin line) and navy item cards (art, name, price button) that widen to fill the row. A section with no items is hidden with its tab. Items still to come (`Soon` in Config.Shop: skins, squawks, trails, flock looks, nest themes, victory poses, Feast for All, Server Festival) show their picture and a `tag_teal` "COMING LATER" in place of a price, and are never sold. Tabs shrink to fit a short screen. They are built once per draw; scrolling only relights them in place (yellow piece, dark text without its outline), because rebuilding them on each highlight change reloaded their images and flickered. A tab tap tweens the page to its section (0.3 s); scrolling by hand moves the highlight to the section at the top (the last one once the page is at its end). Price buttons: yellow with feather and price when affordable (BuySpecies or BuyCosmetic), dimmed navy when not; Robux items dimmed navy with Roblox's Robux symbol until their products exist; owned items show `badge_owned` and "Owned", "Selected" or "Equipped". A redraw (after a purchase) keeps the scroll and highlight; opening starts at the top. The page's CanvasPosition is in pixels, which the menu's UIScale grows, so MenuClient converts it to points. MatchClient skips the results for a player who sat the match out in the menu. Invite opens Roblox's invite prompt. While the menu shows, MenuClient builds a client-only pigeon on a perch (`Workspace.FlockHeistMenuScene`, from `UIStyle.Lobby`), posed every frame before physics with `PigeonModel.idle` (head bob, a peck about every `Config.Bird.PeckEvery` seconds), and holds the camera Scriptable on it; on close it removes both and sets the camera back to Custom. The gui uses the device safe area; the profile goes under Roblox's top bar (`GuiService.TopbarInset`); the match panel moves above PLAY when the screen is too narrow for it beside the quests, and the Album button moves left of Invite.
- **Admin:** GiveXp, GiveFeathers, ResetProfile (DataService.resetProgress, also brings the first-match guide back), UnlockNodes.

## How saving works (experiment/raid branch)

**Match branch:** DataService loads and saves only the progress fields (see "How the menu and skill tree work"); there is no periodic snapshot (XP is written when earned) and SnapshotSeconds is gone. Old profiles may still hold PeakNestValue; nothing reads it. The saved Crumbs, Stats and Trophies fields stay in each profile untouched; nothing reads or writes them. TestStartTrophies is unused. The rest of this section describes the raid branch.

DataService uses **ProfileStore 1.0.3** by loleris (MadStudioRoblox), Apache 2.0. Source: the official repository `MadStudioRoblox/ProfileStore`, commit `45c9847cbcf1fc260369c50eb335aba7c35aecdd` (the repository has no tagged releases). The file is `src/ServerStorage/ProfileStore.luau` with its licence beside it; Rojo maps it to ServerStorage.ProfileStore. Upgrade by replacing the file from a newer commit and updating this line.

- **Store:** `Config.Data.StoreName` ("FlockHeist_Test_v1"). Changing the name starts everyone fresh, which is how test data is wiped.
- **Key:** `Player_<UserId>`, session-locked, so two servers can never write the same save.
- **Saved:** Crumbs, the four stat levels, and the trophies the player owns as `{ Id, Rarity }`, plus `Initialized` and `PeakNestValue` ({ Value, Time } with os.time(), for Raid Rating). Not saved: nest spot, lock, shields, timers.
- **Join:** load the profile, set Crumbs and levels, then rebuild the trophies on whatever spot NestService assigned. `Config.Raid.TestStartTrophies` fry trophies are added only when `Initialized` is false (a brand-new profile).
- **While playing:** every `Config.Data.SnapshotSeconds` the live state is copied into the profile; ProfileStore writes it every 300 s.
- **Leave:** snapshot, then NestService.release removes the nest and its trophies (offline nests can't be raided), then the session ends and saves.
- **Owned trophies** are the ones whose owner is the player and that no other bird or the seagull is holding. A trophy a raider has in the air when its owner leaves is lost to the owner; if the raider banks it, it is theirs.
- **Failed load:** the player is kicked with `Config.Data.KickMessage`. They never get a blank profile that could overwrite their real save. `Config.Data.DebugForceLoadFail = true` makes every load fail, to test this; keep it false.

## How stats work (experiment/raid branch)

StatService keeps each stat's level in a player attribute. Every stat starts at level 1; the next level costs `BaseCost * 1.35^(level - 1)` Crumbs, rounded (Config.Stats). Effects: Lift +1 per level (also written to the `Lift` attribute that cargo reads), Speed +3% cruise and dive speed, Stamina +8 max stamina, Grip +5% chance per level above 1 that a human's swat does not knock the loot loose. Speed and Stamina are applied by FlightClient. Grip is rolled in CargoService.forceDrop only when the caller passes gripApplies (the human swat in Main); a peck and a plain drop never roll. The Upgrades button (U) opens a panel with each stat's level, effect and next cost; usable anywhere.

## How raid fairness works (experiment/match branch)

Raid Rating, its bands ("Too small to bother") and the underdog bonus were removed: matches reset everyone (see [[Decisions]]).

- **On every grab of someone else's trophy** (resting, loose, already carried or in the seagull's beak), CargoService asks RaidFairness.check first: a banked raid on that victim less than `Config.Match.RepeatRaidSeconds` (90) ago gives "You raided X recently. Again in m:ss", unless you hold a revenge mark on them. The lock and shield checks come after. RaidFairness.resetForMatch clears every timer and RaidCooldown_ attribute at match start.
- **On a banked raid**, NestService.onRaided pays the revenge bonus, then RaidFairness.onRaided starts each thief's repeat-raid timer on that victim and pays the victim `InsuranceShare` of the Value, which goes into the victim's toast.
- **Recovery window:** lifting a resting trophy that isn't yours fires RaidAlert (with the part) to its owner. A tap on the banner tracks it: FlightClient adds a client-only Highlight and the compass shows it for `RecoverySeconds`.
- **Prompt labels:** FlightClient tracks the shown prompt (ProximityPromptService); when its RaidCooldown_ attribute blocks a trophy (and no revenge mark it was sent allows it), the Grab button turns grey with "Wait" and the time left. The server checks everything again on the grab.

## How the seagull works

One anchored part with welded wings, moved by the server. It circles at 75 studs. When cooldown allows, it picks the nearest bird whose cargo is in the air, flies to a point behind and above it, glows and screeches for 1 s, then swoops in a straight line aimed where the bird is heading (lead aim). A pass within HitRadius steals the cargo. Dodging means changing course after the swoop starts: a hard turn or a dive. The server judges the hit on the bird's replicated position, which lags; SwoopSpeed and HitRadius are tuned so a real dodge still registers.

## How the HUD works (experiment/match branch)

Built to [[UI Design Spec]] with UIStyle: frames, corners and outlines from code, plus icons from the packs in `art/` (UIStyle.Icons, FoodIcons, StatIcons; each entry names its pack). FlockHeistHud (HudClient) and FlockHeistControls (FlightClient) are at DisplayOrder 2, FlockHeistGuide (GuideClient, the dashed ring) at 3, FlockHeistMatch (MatchClient: minimap, podium and results, which cover the HUD) at 4, and FlockHeistHype (HypeClient) at 5. FlockHeistPop (HudClient, DisplayOrder 4, ignores the inset) holds the reward pop: on a "+N Crumbs" message a golden "+N" rises from the nearest nest, flies into the score along a sparkle trail, and the score counts up when it lands (`Config.Hud.Pop*`, `ScoreTickSeconds`). It replaces that toast, and hides the server's Celebration "+N" billboard on the carrier's own screen.

Version D style (2 December): every top-bar pill and toast is charcoal at `Hud.ChipOpacity` (0.55), fully rounded, with a thin light outline (`UIStyle.infoChip`, child "Outline") and white Fredoka text with a thin charcoal outline (`UIStyle.chipText`). The score pill has two lines (score then crumb, income under it). Toasts recolour the outline: red danger, yellow reward. Action buttons are dark with coloured rings (`Hud.FlapRing`, `PeckRing`, `SquawkRing`, `LockRing`); Grab/Drop is the only solid fill; Upgrades has no ring. While you are raided the minimap's house flashes on a red disc.

- **Compass (Polish Spec v2, 3 December, replaces the minimap and the nest, raid and track edge pointers):** MatchClient draws a compass in `FlockHeistTopbar.Strip.Compass`, top centre (`UIStyle.Layout.Compass*`): N at −Z, E at +X, turning with the camera. Markers: your nest with distance (flashes red on RaidAlert), loose rares, the leader's crown, the world event's MapIcon, a tracked trophy with distance, a scatter; out-of-range markers pin to the ends. Toasts and HypeClient's countdown sit under it. The timer and standings column now sits on the right margin, and the admin gear under the standings. FlightClient draws no edge arrows any more: the guide food hint and the Explorer nose are compass markers (pin, star) from its local `HintTarget`/`NoseTarget`. Distances read in metres (studs x `UIStyle.Layout.MetresPerStud` 0.28, nearest 5). RaidAlert is the one theft banner, "<name> is raiding your nest!" (bots by name only; nil thief, the Guardian alarm: "Your nest is being raided!"), tappable to track while the trophy exists. The score pill shows three heat dots (none under 20 heat, 1 grey, 2 yellow at Wary, 3 red pulsing at Wanted). The Lock shows `LockState` TooFar as a faint ring with a small house. Feed lines sit in dark pills. On PC HudClient narrows chat (`ChatWindowConfiguration.WidthScale`) so it ends left of the Flap keycap. Bots (when on) show by name only, like players, everywhere: standings, world tags, raid banner, podium (Pavel, 4 December; `UIStyle.birdName` and `BotMark` are gone; the standings pill is 184 wide so names fit); ties list players before bots, as MatchService ranks them. Phone chat opens top left and the left column (a CanvasGroup) fades while it is open; PC chat is bottom left.
- **Polish Spec v2 layout (batch 1, replaces the Layout and PC lines below where they differ):** top left, 12 right of Roblox's buttons: score pill (score, crumb, income), Order Up, feed. Top right: timer pill and standings pill (top 3, crown, "You"; tap for up to `UIStyle.Layout.StandingsMaxRows`) as a column left of the minimap. Phone: FlightClient places Flap, Peck, Squawk and Grab at `UIStyle.ThumbArc` (Dive, Classic only, left of Peck); HudClient puts Upgrades and Lock right of the stick. PC: no touch buttons; one centred keycap row from `UIStyle.KeyRow`/`keyRowOffset` (FlightClient: Flap, Grab, Squawk, Peck; HudClient: Upgrades, Lock); Upgrades leaves the row in WildPigeons. HudClient sets chat to bottom left. The Upgrades panel hides Order Up and the feed.
- **Layout:** phone first, landscape only (HudClient sets `LandscapeSensor`). Top left: score chip (rank, score, income), then Upgrades (coin icon) and Lock (lock icon, a shield while protected), then the feed. Top right: minimap, timer under it (stopwatch icon), Order Up chip left of the timer (the food's icon when it has one). Bottom right: Flap (80), Dive, Squawk above Dive, Peck left of Dive, and Grab/Drop above Flap in one fixed spot. Bottom left stays empty for the move stick. Roblox's jump button is hidden (`JumpHeight` 0); Space still flies.
- **PC:** the same layout, scaled by `UIStyle.attachScale` (UIScale = min(height / 560, width / 1000), clamped 1 to 1.6). Buttons show their key on a second line. Chat moves to bottom left. E is the one grab/drop key.
- **Phone detection:** `UIStyle.isTouch()` reads `UserInputService.PreferredInput`, because the Studio simulator also reports a keyboard.
- **Upgrades panel:** 340 wide on the left half (top left, over the score chip and Lock), so Flap and Dive stay usable. A row per stat: icon, name and level, effect, and a price button with a coin (yellow when affordable, grey when not, a check at MAX). While it is open the toast moves into the gap between the panel and the minimap.
- **Grabbing:** FlightClient switches every ProximityPrompt to the Custom style with unused keys (F15, ButtonL3; not Unknown, which matches every tap), so only the Grab button and E grab. Food's HoldDuration is Weight x `Config.Cargo.GrabSecondsPerWeight`, at most `GrabMaxSeconds`, and 0 under `GrabInstantBelow` (fries are instant). Another player's trophy has `Config.Cargo.TrophyHoldSeconds` (0.6 s, set by CargoService); the Grab button's ring fills while held. On PC a small "E" key chip (`Config.Labels.KeyChip`, fixed pixels, AlwaysOnTop) sits just above the grab target and its ring fills instead. The one target gets a local Highlight: white outline and faint fill, or a grey outline when too heavy or a trophy you can't take yet. Leaving reach (the prompt hides) or another prompt taking over ends a hold. CargoService keeps the birds holding a grab in `cargo.Holders` (from PromptButtonHoldBegan/Ended); `getGuardedCarriers` returns them too, so a guard is startled when the hold starts, and a snacker is shocked then rather than at the take. The hold follows the touch itself, so lifting the finger off the button also ends it. Your own trophy is instant. Drop shows the carried food's icon, or its name when it has none.
- **Raiding (spec 4):** near a rival's resting trophy FlightClient draws a raid label (a BillboardGui on your own client, AlwaysOnTop) with the owner, the trophy's icon, name and income (its `Income` attribute) and a hold bar; that nest's own sign is hidden locally meanwhile. A locked or shielded nest (its `LockedUntil`, `JoinShieldUntil` and `RaidShieldUntil` attributes; a post-raid shield does not count against a bird with a revenge mark) shows "Locked for Ns" or "Protected for Ns" and no Grab. Lifting it: the server toasts "Got it! Fly it home" (or "Revenge! Fly it home") and the nest pointer shows while you carry. The owner gets the red raid banner; tapping it starts tracking (highlight, compass target) for the recovery window.
- **Pointers:** one at a time, in priority order: tracking (target icon), raid (warning), nest (house, while carrying, hidden within 2 x NestRadius of home), food (pin, guide step 1). Each is a chip with an icon and a small arrow that turns toward the target, on an ellipse around the bird clear of the side columns.
- **Toasts:** one at a time, top centre, with an icon (warning for danger, coin for reward, or the caller's). Danger beats reward beats hint; a higher one cuts in, others queue (max 3). The kind is guessed from keywords in the text. A message's second line (after "
") shows only the first 3 times for each hint. Toasts wait while a banner or the final countdown shows. A toast can carry an action (the stolen banner) and then takes taps.
- **First-minute guide (spec 5):** GuideClient, while the server's `Guide` attribute is set (profile `GuideDone` false; Main marks it done at the end of each player's first match) and a match runs. Steps move on actions: food in reach, carrying, a bank (score went up), income started, Lift affordable, Lift bought. It sets `GuideStep` and `GuideText`; HudClient shows the text as a hint whenever no other toast needs the slot (any toast cuts in) and turns the income pill yellow in step 4; FlightClient shows the food pointer in step 1. The dashed ring (18 dashes, slowly turning) circles Grab in step 2 and Upgrades, then Lift's price, in step 5. `Config.Guide.ForceShow` shows it every match for testing.
- **Results (UI Kit v1, `UIStyle.Results`):** MatchClient builds a podium on this client only (folder `FlockHeistResultsScene` in Workspace, at `PodiumAt` on the plaza, gold, silver and bronze blocks with the place number on a SurfaceGui) and stands an anchored copy of each of the top three birds on it, posed by PigeonModel (wings folded; first place cheers with `WinnerPose`) and laid out by walking the joints from HumanoidRootPart with C0 * Transform * C1. The camera is Scriptable, level, framed for three blocks so the feet sit just above the plates and the podium centres left of the right column; the framing is reapplied every frame while it shows, and on close the camera goes back to Custom unless the menu has taken it. Name plates (kit navy, yours yellow, medal, name, crumb and score) sit under each block where the camera projects it (viewport points minus `GuiService:GetGuiInset()`). Right column: the ribbon ("2ND PLACE!"), the rewards panel (Crumbs when you are off the podium, XP, first match today, Feathers, award, "Not saved", and a level-up row with the burst, the XP bar in your new level and "+1 skill point"), CONTINUE with "Next match in m:ss". The gui uses the device safe area. While it shows, FlockHeistHud and FlockHeistTopbar are disabled and the world tags and stamina ring hide.
- **Banners and countdown:** the banner is a yellow plate (CanvasGroup, so it fades as one) with an icon, 380 x 60 at 55% height in the band between the top-left buttons and the action buttons (fits the Galaxy A06), popping in with a UIScale. The countdown is a 56-point round badge at the top centre, in the toast slot (toasts wait while it shows; lower, it would cover the bird on a 280-point-tall phone), yellow, red for the last three seconds, pulsing on each tick.
- **Top 5 and feed:** the top 5 opens to the right of the score chip (Upgrades and Lock stay clear); while it or the Upgrades panel is open, the toast moves into the gap before the minimap. It stays shut during the countdown. Feed lines sit on info chips (charcoal at 74%) as wide as their text.
- **Nest signs:** NestService builds each sign from UIStyle chips: the full sign (owner, income, lock or shield) for an owned nest, one small "Free spot x1.2" chip for a free one, and a one-line Compact chip. The sign shows within `Config.Raid.SignDistance` (60 studs); its bottom edge sits `SignHeight` (8 studs) above the nest, clear of a bird standing there. Your own sign is managed on your client (FlightClient.updateOwnSign): within `OwnSignCompactDistance` (15 studs) it is the one-line chip, placed beside your bird on screen; further away it takes the first of six spots around the nest (above, right, left, up-left, up-right, under) that is clear of the toast slot (a two-line toast, shown or not), your bird, the HUD, the pointers and Roblox's move stick, the full sign first, then the one-line chip; with no clear spot it hides. It also steps aside while a banner or a tracking, raid or nest pointer shows. A rival's sign is hidden on your screen while your raid label is up.
- **Minimap:** faint outlines of the parts Greybox tags `FlockHeistMapShape` (the tree's crown, bandstand, cafe area, hot dog cart, and the snackers' path loop; round when `MapRound` is set), grey dots for free nest spots, then the blips.
- **The 12-thing budget:** the feed hides while a toast, pointer or banner shows (a toast hides it at once, not a frame later; with `Feed.LowToastsKeepFeed` a hint or pigeon-name toast in the top-centre gap leaves it up); the Order Up chip hides while a toast or banner shows; only one pointer at a time; the stamina arc beside the bird is always shown (it replaced the ring that hid when full). Busiest measured: 12 on PC (part 1); on the Galaxy A06, sampled every frame with your nest label counted, 12 at most while flying, carrying, with a raid pointer, toast and banner.

## How flight works

Client-side. After the first flap the Humanoid is held in the Physics state (with PlatformStand) and driven by a LinearVelocity and an AlignOrientation. Holding jump keeps flapping. A Swatted event throws the bird away and up, and frees the AlignOrientation for a short spin. Diving widens the camera FOV, and wind streaks show above 40 studs/s. Airborne birds always glide. Flaps set upward speed and cost stamina. Diving raises speed and sink rate. A short downward raycast, which ignores loot, decides landing.

**Boost** (`Config.Flight.StaminaMode = "Boost"`, Look scheme only; "Climb" keeps the old stamina rules). See [[Flight Boost Design]].

- The stamina tank is a boost tank. Hold Left Shift, ButtonL2 or the phone Boost button (in the Dive button's slot) while steering. Speed then rises toward `Config.boostTarget(cruise, CarrySpeed)`: cruise plus `Boost.Extra` (60%) of it, scaled down as cargo Weight nears your Lift (never below `HeavyShare`), and capped at `Boost.MaxSpeed`.
- The tank drains `Boost.Drain`/s and refills `RegenDelay` s after the last boost. Run dry, it locks until `RecoverShare`.
- Climbs and flaps are free in Boost mode. Climbs are slower: `Config.climbSpeedShare` lowers the cruise target down to 60% at the steepest climb. There is no Tired state.
- The arc beside the bird (a BillboardGui in PlayerGui, `ResetOnSpawn` off) is always shown. It turns red under `LowShare` and while locked.
- Bots (BotService) run the same tank and speed maths. `wantsBoost` decides when a bot boosts: fleeing; chasing a raider within `Bots.BoostChaseRadius`; carrying home after a danger; racing to `Roll` or `Rare` loot down to `BoostRaceShare` of the tank, then not again until full. `DebugBoost` and `DebugTank` on the bot's Folder show it.
- Shift-lock is off in Boost mode (BirdService sets `StarterPlayer.EnableMouseLockOption`), so Shift is free for Boost.

## How the bird works (experiment/match branch)

Every player is a pigeon, not their Roblox avatar. BirdService builds `PigeonModel.build(true)` into `StarterPlayer.StarterCharacter` at server start and sets `LoadCharacterAppearance` off, so no hats, clothes or face load. A player already spawned before that (Studio's first player) is respawned once.

- Collision and hitbox: the invisible HumanoidRootPart, `Config.Bird.BodySize` (2 x 1.6 x 2.8 at 1x), plus `HipHeight` 0.8 of legs. Every other part is Massless with CanCollide, CanQuery and CanTouch off. The head is a part named "Head" (squawk bubble, labels use it).
- Size: AdminService's BirdScale calls `Model:ScaleTo`, which scales the box and HipHeight together. FlightClient scales its landing ray, wall-impact sphere and splat stars by `character:GetScale()`; CargoService hangs the rope from the root's belly.
- Look: the low-poly model from `art/models/pigeon/flock_heist_pigeon.blend`. Its 11 MeshParts (Body, Head, Collar, Tag, Tail, LegL/R, WingL/R spread, WingFoldedL/R) are the template `ReplicatedStorage.PigeonMesh`, saved in the place and not in `src/` (Rojo can't sync MeshParts; a backup is `ServerStorage.flock_heist_pigeon_import`). Colours are vertex colours, so the parts are white. `build` clones them at `Config.Bird.ModelScale` (1.3), feet on the ground under the root box, and joins them with Motor6Ds at the pivots from the .blend: Hop, Neck, WingL/R and FoldL/FoldR at the shoulders, Tail, LegL/R; Collar and Tag are welded to the body. The body part is named `PigeonBody`.
- Wings: the pose field `Folded` (set by `PigeonModel.folded()`) shows the folded-wing meshes and hides the spread ones; every other pose shows the spread wings, which the Raise, Sweep and Twist fields move. The swap is a local Transparency change, like the Transforms.
- Animation: BirdClient sets each Motor6D's Transform before physics every frame, for every bird on its screen, from what it can see: body spin (tumble), Physics state still on the ground (splat), a jump in upward speed or climbing (flap), fast sinking (dive), otherwise glide; on the ground wings folded, hops and head bob when walking, pecks when idle (`PigeonModel.idle`, shared with the menu's bird). Nothing is replicated; each client works it out.
- Collar: the `Collar` mesh is white (a re-upload, asset 101568370451373, of the .blend's collar) so its Color shows true; it takes `Config.Match.NestColors` of the nest whose OwnerId is the player (client-side), body grey without a nest.
- Camera: BirdClient zooms Roblox's camera to `Config.Bird.CameraDistance` x scale whenever the local bird's scale changes, then gives back StarterPlayer's zoom limits.
- Flock: PigeonClient builds the same model with no Humanoid, anchored root, scaled to `Config.Bird.FlockScale`, and poses it with the shared poses.

## How the map works

Pigeon Park is saved in the place as `Workspace.Map` (since 2026-12-02; before that Greybox built it from code at every server start). It is not in `src/` and Rojo does not sync it, like `Workspace.GrowthSpots`. Edit it in Studio and save the place.

- Layout v2 (cloud version 139; see [[Pigeon Park Map]]). The v1 park is kept unused as `ServerStorage.MapBackup_v1`.
- Folders: `Ground` (Lawn, ParkSpawn, `Street` band and lamp posts, `EdgeWalls`: invisible, CanQuery off, up past the altitude cap), `Paths` (PathLoop, Plaza, `Walkways`), `Trees` (BigTree, the four HedgeArch models, `HedgeRing`, `Avenues`, `AxisTrees`, `Grove`, single big trees), `Props` (blankets, HotDogCart, Cafe, Bench, `Market` stalls, `RingBenches`), `Buildings` (Church, House, the three rain shelters), `Landmarks` (WaterTower, FerrisWheel, Fountain, Billboard, ClockTower, Lamppost, Bandstand, BandstandRoof, Pond with its Bridge), `City` (pavement and skyline blocks). Things made of several parts are Models, so they move as one. Trees, hedges and rocks are clones from `ServerStorage.Assets.Forest` (see "How map art works").
- Gameplay points are Attachments inside the part they belong to, so they move with it. Greybox reads them by name: `NestSpot` (Id, Name, Order; Order picks `Config.NestColors`), `NestCentre`, `Loot` (Kind, Guard, Place, RareSpot: a fixed food spot; RareService spawns rares only at spots marked RareSpot, or at every food spot if none are), `Loot` with Quarter, Size and no Kind (a random spawn point for LootSpawner; Hidden marks the hidden ones), `HumanPost` (Id, Name, Color, Defends), `Shelter`, `BreadSpot`, `BreadLadyPath` (Order 1 in, 2 out; both can be the same point). The snackers walk a circle the size and place of `Paths.PathLoop`. Ground height is the Lawn's top.
- Random spawn points (cloud version 158): 50 `Loot` attachments with Quarter (NW, NE, SE, SW, Centre), Size (Small, Medium, Large) and Place; 18 are Hidden: five grey-box bins (`Props.BinCentre`, `BinNW`, `BinNE`, `BinSE`, `BinSW`), under the market awnings, the bus shelter, the gazebo, the bandstand roof, the bridge (on the water) and tree canopies in the grove. Large points are on open lawn only. Centre has 6 points, each quarter 11.
- To add a loot spawn or nest spot, copy an existing Attachment into the new part. A new nest Id also needs a `Config.NestSpots` entry. Greybox warns (does not stop) if two nest spots are under 80 studs apart or one is outside 20 to 70 studs up.
- Minimap outlines: parts tagged `FlockHeistMapShape` (round with `MapRound`); the tags are saved with the parts.
- Not tied to the map: `Workspace.GrowthSpots` perches and cups. Move them by hand with their landmark.

## How loot models work

Loot with a `Model` in `Config.Loot` (every item: Fry, HotDog, Pizza, Soda, Bread, Cake, Pretzel, Watermelon, PicnicBasket, Donut) looks like its imported model.

- **Templates:** `ServerStorage.LootModels` holds one Model per item (fries_carton_v2, hot_dog, pizza, soda_six_pack, bread_piece, wedding_cake, donut, pretzel, watermelon, picnic_basket; the last four uploaded through Open Cloud). The watermelon has parts `Melon` and `Wedge` (the wedge sits raised in a cut on top); the basket `Basket`, `Lid` and `Handle`. Its source is `src/ServerStorage/LootModels.rbxm`, mapped in `default.project.json`, so Rojo syncs it. Rojo does not sync a .rbxm back: after changing a model in Studio, export the folder again (SerializationService:SerializeInstancesAsync) over that file. Pizza has parts `slice_1` to `slice_8`; the cake has `tier_bottom`, `tier_middle`, `tier_top` and `topper` (names in `Config.LootLook`). Each WorldPivot is the bounding-box centre.
- **The box stays the item:** CargoService still makes the cargo Part at the Config size, so grab range, weight, collision and carrying are unchanged. LootLook.build makes it invisible and welds a clone named `Look` inside it, scaled uniformly so the model fits the box. Look parts are Massless, never collide, touch or take raycasts, and are white so the painted colours show.
- **Pizza slices:** any hit on a carrier knocks off `HitSlicesMin` to `HitSlicesMax` slices (CargoService.hit, called before the drop by the human swat even when Grip holds, the peck, the hawk, a player's wall crash through the Drop remote's "Crash" reason, and a bot's crash). A turn of at least `SharpTurnRate` degrees/s above `SharpTurnSpeed` of FlyLook.CruiseSpeed drops a slice at `TurnChancePerSecond`. The tilt is only the look now.
- **Quirks:** CargoQuirks.refreshLook hides slices past the current count (a dropped slice falls as a loose copy for `FallenSliceSeconds`), leans the cake's middle and top tiers by up to `CakeLeanMaxDegrees` as quality falls, and drops the topper below `CakeTopperBelow`. A trophy copy keeps the state it was banked with.
- **Rarity:** modelled items keep their colours. Shiny only sparkles (no Highlight); Golden adds a gold Highlight outline with its sparkles and light; Rainbow a colour-cycling outline (tag `FlockHeistRainbowOutline`, cycled by LootLook every `RainbowStepSeconds`) and its trail. A rare spawn gets an outline instead of the Neon recolour. Grey-box items keep the old recolour.
- **Client:** FlightClient's reach and track highlights adorn the `Look` when there is one.
- **Outline budget:** Roblox draws at most 31 Highlights per client. LootLook makes every rarity outline disabled and tagged `FlockHeistRarityOutline`; FlightClient turns on only the `OutlineMax` (20) nearest within `OutlineRadius` (150 studs), every `OutlineRefreshSeconds` and whenever the reach glow changes. On the grab target the rarity outline is off so the reach glow shows. Items without an outline keep their sparkles.

## How map art works

`ServerStorage.Assets.Forest` holds the KayKit Forest pack, prepared by `tools/PrepForest.luau` (run in Studio Edit mode; numbers in `Config.Map.Forest`; safe to re-run). It is not in `src/` and Rojo does not sync it. Every model pivots on the centre of its base (for trees, the trunk base). Each model's MeshPart is Anchored, uses Box fidelity, and has CanCollide, CanQuery and CanTouch off, so raycasts and landings see only the invisible boxes:

- `Role` attribute on every model: BigTree, Tree, YoungTree, Hedge, Shrub, Rock, Pebble or Grass, by final height (`Config.Map.Forest.RoleMinHeight`).
- `Collider`: solid boxes (CanQuery on), one per trunk and per Rock (Pebbles get none). Bare trees also get a chain of thin boxes that follows the trunk, bends included, to full height.
- `Canopy`: a non-colliding box over a leafy tree's crown or a whole Hedge, tagged `Canopy` in CollectionService, with CanQuery off (landing rays pass through) and CanTouch on. LeafService uses it to hide birds in leaves and slow them (see "How leaves work").
- Grass casts no shadow. Shrubs have no boxes or tags.

## How leaves work (experiment/match branch)

All numbers in `Config.Leaves`, plus `Config.Flight.LeafSpeed` and `Config.Sounds.Rustle`.

- **Check:** LeafService (init from Main) tests every bird's root against every Canopy box in the Workspace every `CheckSeconds` (point inside the box, any rotation) and sets the `InLeaves` player attribute. It reads the root position the client replicates, so the flag lags a little behind the bird (about 0.2 s in the playtest, 9 studs at cruise).
- **Effects:** when InLeaves changes, the server puts an invisible anchored part there with a burst of `BurstCount` leaf particles and the Rustle sound (everyone sees and hears it), at most once per `EffectCooldown` per bird; Debris removes it after 3 s.
- **Speed:** FlightClient's speedBonus multiplies by `LeafSpeed` while InLeaves, so cruise and top speed drop; in Look the speed is also capped to that cruise at once, so a dive cannot carry speed through leaves. Stamina is untouched.
- **Hawk:** `huntable` refuses a bird in leaves, so it is never picked, a Stalk or Warn on it gives up, and a Dive on it pulls up. The dive sweep also asks `LeafService.inLeaves(next point, BodyRadius)`: Canopy boxes have CanQuery off, so the Spherecast cannot see them.
- **Seagull:** never picks a bird in leaves, drops an Approach or Telegraph when the target enters leaves, and a Swoop cannot steal from a bird in leaves.
- **Crown:** LabelClient sets the crown's AlwaysOnTop while the leader is in leaves, so the canopy mesh does not hide it.
- Humans, pecks and Pest Control nets ignore leaves.

## How the admin panel works (experiment/match branch)

- **Who:** `Config.isAdmin(userId)`: `Config.Admin.UserIds`, or anyone in Studio (so Studio test players can use it). AdminService checks every request on the server; the client is never trusted.
- **GUI:** the look is the third-party Admin Panel v3 (`art/Admin Panel v3.rbxm`). Its ScreenGui, without its scripts and Open button, is saved in the place as `ServerStorage.FlockHeistAdminGui` (not in `src/`, like `Workspace.Map`). AdminService clones it into an admin's PlayerGui on join; nobody else gets it. AdminClient keeps v3's frame, header, tab, header label, green and red button and key/value row as templates and builds its own pages from them. The v3 asset itself (with its own 1,400-line service, Economy, Polls, Ban and cross-server code) is kept unused in `ServerStorage.Admin Panel v3`.
- **Open:** F2 on PC; a round gear button under the minimap on touch screens. End match, Reset and Kick need a second press within `ConfirmSeconds`.
- **Actions:** Match (end now, the `/event` jumps, length 2/5/10/15 min, pause and resume), Growth (next match's mode), World (rare, Hawk, Bread Lady, Rainstorm, Pest Control, Golden Hour now; Canopy and Collider boxes shown on the admin's own screen), Players (go to a player, a nest or a quarter; +/- pigeons; reset; kick), Bird size (0.75, 1, 1.5 for every bird), Info (FPS, ping, players, the last match report as a table).
- **Log:** every action prints `[FlockHeist] Admin <name> (<UserId>): <action> <arg> -> <result>` in the server output. Refused requests warn.
- **Pause:** MatchService stops the end clock (`MatchPausedLeft`) and MatchTimeline stops its waiting timers; running events carry on. A jump is refused while paused. End match still works.
- **Match length:** sets `Config.Match.LengthSeconds` on the server copy and moves the running match's end. The schedule is not scaled: a match shorter than an event's time never reaches it.
- **Reset:** drops their loot, stat levels and pigeons back to 1, respawns them at their nest. Crumbs and score stay.

## How cosmetics and purchases work (experiment/match branch)

- Three slots: Collar (`Config.Cosmetics`), Trail (`Config.Trails`), Squawk (`Config.Squawks`). An item is free (Price 0), bought with Feathers (Price), or owned with a pass (Product = a `Config.Products` key). Saved in `Cosmetics` (Owned, Selected = collar, Trail, Squawk).
- ProgressService applies looks at once (also mid-match): `Collar` (Color3), `Trail` (id) and `Squawk` (a `Config.Sounds` name) player attributes. A saved item the player cannot use now falls back to the slot's default; the saved choice stays. BirdClient draws every bird's trail on every client; Main plays the squawk sound on the server (everyone hears it). Radius, cooldown and humans are the same for all squawks.
- ShopService: passes are checked with `UserOwnsGamePassAsync` at join and after `PromptGamePassPurchaseFinished`; a failure counts as not owned and is retried. The menu sends `BuyProduct`; the server prompts. Prices are read by MenuClient with `GetProductInfoAsync`. Id 0 shows "Coming soon".
- Feast for All: ProcessReceipt adds a token (os.time) to `Feasts.Tokens` and the PurchaseId to `Feasts.Receipts` (newest 50), then saves and waits for the save to hold it before PurchaseGranted. At match start the earliest token among present players is used (one per match); at the whistle ProgressService.reward adds `Config.Feast.Bonus` of XP and Feathers for every real player scoring above 0, after all other bonuses. Results show the bonus and thank the host.
- Skills: `Config.Skills.Enabled` false hides the Skills button and leaves the `Skills` attribute empty, so no node applies; nodes stay saved.
- Analytics custom events: shop_open (client "Shop"), buy_prompt, buy_done (field 1 = product key).

## How snack powers work (experiment/match branch)

- **Eat it or bank it:** a bird carrying a `Config.Powers.ByFood` food alone, not dizzy or caged, eats it (F, or the Eat button; the `Eat` remote). `CargoService.eat` removes it through the same respawn path as banking (`retire`): no Crumbs, no heat. A raided trophy is swallowed (its slot frees).
- **Powers:** one module per power in `ServerScriptService.FlockHeist.Powers` with `start(power)` and `stop(power)`, plus optional flags `Absorbs` and `EndsOnGrab`. PowerService registers them by name, runs at most one timed power per bird (eating another stops it), scales Duration and Radius by rarity (`RarityScale`) and stops powers on respawn, at each match reset and when switched off.
- **Hits:** every hit path asks `PowerService.absorb(bird)` first: the peck (`CombatService.hit`), the human swat (`HumanService.finishSwat`, before heat), the net (`PestControl.cage`), the hawk (Main's `Catch`) and the burp. True means the bubble took it; the attacker's cooldown is already spent.
- **Burp:** Main's `Knock` drops carried loot with the peck's dizziness and knocks back at `KnockbackScale` x the peck's; `HumanService.startle` freezes humans (`BurpedUntil`). First-timers (`FirstTimer`) and join-shielded birds are skipped.
- **Movement:** FlightClient reads the `Power`, `PowerEndsAt` attributes and the power's Config entry: `SpeedScale` in `speedBonus`, `TurnScale`, `NoBoost`, `FovBoost`, `FallScale`. Bots never eat, so this is players only.
- **Wire:** `Power`, `PowerEndsAt`, `PowerSeconds` on the bird; `PowersOn` on ReplicatedStorage.FlockHeist. Analytics `power_used` (field: the power's name); lifetime `Stats.PowersUsed`.
- **Add one:** [[Add a snack power]].

## How hats work (experiment/match branch)

- **Switch:** `Config.Hats.Enabled`, read at each match reset (HatService.resetForMatch, in Main's ResetWorld). Off: no hats on humans, no checks, no bonus, no Mad Hatter. The `HatsOn` attribute on ReplicatedStorage.FlockHeist says what this match has.
- **Humans:** one Part per human from `Config.Hats.Looks[<post Name>]` (Chef, Guard, Vendor, Camper, Snacker; snackers take the role's looks in turn), welded to the human's Head and resized with it (Tiny humans, Big heads). HumanService.hatHeads gives HatService the heads; the list is built at the first reset after HumanService.init (Main inits the matches first).
- **Swoop:** every `CheckSeconds` the server checks each player (never bots). Speed is measured from the move since the last check (the flight controller sets no physics velocity), and the distance is to the path flown since then, so a fast bird cannot skip a hat: at least `SwoopSpeed` (moves faster than `MaxTrackSpeed` are teleports) and within `SwoopDistance` of a hat takes it. No button, no claws. HumanService.onHatTaken: the same heat as a snack from the hand (`Heat.Gain.Snacker`), a "Hat" shout, startled (snackers flail first), then a chase of the thief (`HatThief`, like `Joined`: he holds none of the human's food). The human regrows a hat after `RegrowSeconds`. Feed event "Hat".
- **Stack:** up to `Max` hats welded on the bird's Head (`BirdScale` of the human size), Massless, no collision, query or touch: no effect on speed, Lift or hitbox. Restacked when the Head is resized (Big heads). Tagged `FlockHeistHat` with `Stack` and `BaseC0`: BirdClient wobbles them locally. A full head gets a hint toast.
- **Knock:** CombatService.hit (after the bubble check) and Main's Swat (called only when a swat lands) call HatService.knock: the top hat falls (tween to the ground below), any player within `PickupDistance` picks it up after it lands (the bird that lost it waits `LoserWaitSeconds`), and it vanishes after `DropSeconds`.
- **Whistle:** MatchService's BeforeEnd calls HatService.payout: `BonusPerHat` Crumbs per hat worn, into the score; MatchService.onHatBonus puts `Hats = { Count, Crumbs }` on the player's results entry (MatchClient: its own line). OnMatchEnd clears every bird and ground hat, and no hat can be taken until the next reset. A body that goes (CharacterRemoving) takes its hats with it.
- **Counts:** MatchService `HatsTaken` (swoops only; pickups would let two birds farm one hat by pecking): the "Mad Hatter" award (last in `Config.Match.Awards`) and the lifetime `Stats.HatsTaken` (ProgressService.reward).
- **Admin:** Hats tab: on/off from the next match; steppers for SwoopDistance, BonusPerHat, RegrowSeconds (`Config.Admin.HatSliders`, live).
- **Add one:** [[Add a hat]].

## How decrees work (experiment/match branch)

- **One per match:** `Config.Decrees` (switch `Enabled`). DecreeService.startMatch runs at MatchService's OnMatchStart, after every reset; stopMatch at OnMatchEnd (the final whistle), before anything else. A server's first match never has one.
- **Choosing:** Main's SendResults calls DecreeService.offer: a real winner (not a bot) gets `Cards` random Ids through the `Decree` remote after `Progress.ResultsSeconds` (the podium), for `ChoiceSeconds` (+ `ChoiceGraceSeconds`). MatchClient shows the cards (ScreenGui FlockHeistDecree, DisplayOrder 7, over the menu); a tap fires the Id back. The server checks it is that player, in time, and one of the offered Ids. No pick: `RandomChance` of a random decree. An admin's force (Decrees tab) wins over both.
- **Modules:** `Decrees/<Id>.luau` with `start(decree)` and `stop(decree)`. `decree.Set(target, key, value)` and `decree.SetAttribute(instance, name, value)` record the old value; after stop, DecreeService puts every one back in reverse order. Api: Config, Birds, SetHumanLook (HumanService.setLook), SetLocksOff (NestService.setDecreeLocksOff), Notify, NotifyAll.
- **The six:** Low gravity (`Workspace.Gravity` x FallScale for loose food and walking; `DecreeFallScale` attribute read by FlightClient's glide/dizzy sink and BotService's, dives unchanged). Big heads (HumanService.setLook head scale, swat reach unchanged; every pigeon's Head part and Neck C1 scaled, re-checked every second for respawns; the root hitbox is untouched). Tiny humans (setLook body scale, feet kept on the ground; `Config.Human.SwatRange` and `UpSwingReach` x Scale). Golden park (Shiny, Golden, Rainbow chances x5, Common takes the rest). Raid night (NestService's own decree lock-off: Lock does nothing, raid shields stay, Golden Hour's lock-off is independent). Power hour (power foods' spawn weights x3, timed powers' Duration x2).
- **Showing:** the `Decree` attribute (Id) on ReplicatedStorage.FlockHeist: HudClient's icon left of the timer. A green toast (kind "Decree") to every player in the park at the start, and once to a player who enters later from the menu (MatchService's OnEntered). Analytics custom event `decree_started` (field: the Id), once per player in the server.
- **Safety:** a decree module's start and stop run in pcall: a broken decree warns and is undone, and the match loop carries on.
- **Admin:** Decrees tab: on/off from the next match, "Force next decree" (or None).
- **Add one:** [[Add a decree]].

## How cravings work (experiment/match branch)

- **Switch:** `Config.Cravings.Enabled` (on), live; only while chick mode runs. OrderService's loop treats "cravings on and `ChickMode`" as not running, so there is no Order Up then.
- **Cycle:** CravingService ticks every `TickSeconds`. Each owned nest has its own state: a new owner starts at a random point of a rest, then a craving (`CravingSeconds`) and a rest (`RestSeconds`). The pick: loot ids from CargoService.looseFood (Active, not a trophy, not carried, held or in the seagull's beak), Weight <= the owner's `Lift`, not the last craving. Nothing fits: the whole cycle is skipped.
- **Payout:** CargoService's payout multiplier now receives the nest (bank: the nest banked on; raid: the trophy's new nest). Main multiplies by CravingService.claim(nest, lootId), which returns `Multiplier` once and starts the rest. The plate's payouts are fixed at that bank, as Order Up was.
- **Wire:** `CravingLoot` (food name) and `CravingEndsAt` (server time) on the owner: HudClient shows them in the Order Up slot. `Craving` on the chick's body (tagged `FlockHeistChick`): LabelClient's icon bubble, `MaxDistance` `BubbleDistance`. The owner's toast has kind `Craving` (green outline).
- **Bots:** BotService.food scores the craved food at `Config.Bots.CravingBias` x its value.
- **Logs:** match log "cravings fed X/Y" (MatchService.onCraving); lifetime `Stats.CravingsFed`; feed line `CravingFed`. Admin Chick tab: on/off and the three steppers (`Config.Admin.CravingSliders`).

## How named pigeons work (experiment/match branch)

- **Switch:** `Config.PigeonNames.Enabled` (on).
- StatService keeps a name list per bird (weak table, server only). Every Lift level change goes through setLevel: new pigeons get StatService.pickName (unused in that flock), lost ones leave at random. setLevels (load, reset, admin reset) is quiet. movePigeon (Pickpocket) moves the name across when the new flock has no pigeon of that name.
- Toast kind `Flock` (HudClient priority 0): shown only on a free slot, at most one per `ToastGapSeconds`, otherwise dropped. No name ever appears in the world. Add one: [[Add a pigeon name]].

## How the funny feed works (experiment/match branch)

- **Switch:** `Config.Feed.Enabled` (on), live (admin Feed tab).
- FeedService owns the `Feed` remote's sending. `line(text)` for plain server lines (world events, pecks, the crown; raids and rare banks when off); `post(event, fields)` picks a `Config.Feed.Lines[event]` variant and fills `{A}`, `{B}`, `{food}`, `{rarity}` (display or bot names, lower-case food). On: one line per `GapSeconds`, oldest dropped past `QueueMax`. Off: line() sends at once and post() returns false (callers send their old line).
- Callers: Main (raid, rare bank, hawk, net, craving fed), SeagullService (theft), Powers/Burp (first bird hit).
- HudClient: the feed sits in the top-right column under the timer and standings, outlined text at `Hud.SmallText`, no plate, `LinesPC` or `LinesTouch` lines, each fading after `Seconds`; it hides while a toast shows, except a hint or pigeon-name toast that sits in the top-centre gap (`Config.Feed.LowToastsKeepFeed`; a dropped, full-width toast still hides it). Add one: [[Add a feed line]].

## How anti-cheat works (experiment/match branch)

- AntiCheat (Config.AntiCheat, `Enabled`; off = no limits and no checks, as before). Never kicks or bans.
- Rate limits: every client-to-server remote is connected through `AntiCheat.connect(remote, handler)`; each player has a token bucket per remote name (`Rates`, `Burst` and `PerSecond`). Calls over it are dropped. The admin RemoteFunction uses `AntiCheat.allow` and returns nil when over.
- Movement: flight is client-driven. Every Heartbeat each player's root is sampled. A distance budget refills at the bird's top legal speed (`BaseSpeed` x Speed stat x espresso x rocket `SpeedScale`, x `Tolerance`) and holds `LagSeconds` of it plus `SlackStuds`. A move larger than the budget is a breach: one print line (no name) and one `anticheat_breach` analytics event per `LogEverySeconds`; in `Mode = "Correct"` the bird is pivoted back to its last legal CFrame with zero velocity.
- Gates: `AntiCheat.verify(player)` samples at once and returns false on a breach in Correct mode. Called before a grab (CargoService.tryGrab), a bank (landedNest), a peck's resolve, a hat swoop or pickup, eating and locking.
- Grace: a new body skips the check for `SpawnGraceSeconds` (nest spawn, the first-minute air start); Main's knockback calls `AntiCheat.knock` (swat, peck, burp, hawk); AdminService's teleport calls `AntiCheat.trust`. An anchored root (caged) is never a breach. Bots are tables, never checked.
- Main gates Peck and BuyStat to a running match. This and the skill-buy refusal while `Skills.Enabled` is false are skipped when the switch is off.
- After a rocket or espresso ends the allowance falls at FlyLook.Drag (x Tolerance), as the bird really slows.

## Known shortcuts

| Shortcut | Replace when |
| --- | --- |
Checked against the code on 2026-12-05.

| Shortcut | Replace when |
| --- | --- |
| Humans walk straight lines and loops with no pathfinding | If they get stuck on new map pieces |
| The client flies its own bird (Speed and Stamina levels too). The server movement check (`Config.AntiCheat`) only logs during the quiet test (`Mode = "Log"`); "Correct" puts a too-fast bird back | After a week of breach logs: switch to "Correct" ([[START HERE]]) |
| Repeat-raid timers live in server memory (RaidFairness): a new server forgets them | If players hop servers to dodge them |
| The bank "+value" tween runs on the server, so it can look steppy on a laggy connection | If it looks bad in the phone test |
| Some particle styling numbers sit in Celebration and FlightClient, not Config | If they need tuning |
| Seagull hits are judged on the server's lagged view of the bird | If dodging feels unfair on phones or high ping |
| ProximityPrompts only show for loot on screen; big cargo must be looked at to grab | Fine for players; tests must aim the camera |
| HUD: toast kind (danger, reward, hint) is guessed from words in the text unless Notify sends the kind | If a toast shows the wrong colour: send the kind with Notify |
| HUD icons come from packs without a licence file (all but v3.1 Basic), by Pavel's choice | Before public launch: confirm the terms or replace those icons |
| Several foods have an emoji glyph for an icon ([[Placeholders]]) | When food art is made |
| The chick is a grey ball; the album bird is a tinted UI Pack icon | When art is made |

Gone since the first prototype: the avatar flying (pigeon meshes, PigeonModel), the park built from code (Greybox reads `Workspace.Map`), the emoji crown (LabelClient draws an icon), the test save store (live `FlockHeist_Live_v1`, Studio `FlockHeist_Studio_v1`, on this branch).

Related: [[Prototype 0 Plan]], [[Core Loop and Mechanics]]

## How performance caps work (experiment/match branch)

- Config.Performance (`Enabled`; off = every client draws as before). Looks only: nothing here changes a rule or what the server decides.
- PigeonClient: a bird farther than `FlockDrawDistance` from the camera draws no flock pigeons; flock pigeons cast no shadow. In low detail at most `LowDetail.FlockPigeonsPerBird` per bird.
- BirdClient: hats farther than `HatWobbleDistance` stop wobbling (they stay on the head).
- PerformanceClient: every `CheckSeconds` a Trail beyond `TrailDrawDistance` is turned off and one within it back on (a trail that was off when it appeared is never touched). In low detail no trails, every ParticleEmitter's Rate x `ParticleScale`, parts smaller than `SmallShadowSize` cast no shadow, and every draw distance x `DistanceScale`. Leaving low detail puts each emitter's Rate and each shadow back.
- `Config.lowDetail()` (client only): the `LowDetail` attribute on `ReplicatedStorage.FlockHeist` when set (the admin Info tab: Auto, On, Off; AdminService's `LowDetail` action); else the player's Detail setting (Low or High; the `SettingDetail` attribute SettingsClient sets on this client only); else (Auto) on for a touch device without a keyboard (`LowDetail.AutoOnTouch`).

## How settings work (experiment/match branch)

- `Config.Settings` (`Enabled`; off = no Settings buttons, the server ignores changes, every client keeps the defaults). Each entry in `List` has a Key, Label, Kind (Steps, Toggle, Choice) and Default; every Default is the game as it was before settings. Looks and sound only: nothing changes a rule or anything the server decides.
- **Saved:** the profile's `Settings` table, `[Key] = value` (a step number, a boolean or an option). ProgressService handles `Menu` remote `("Setting", key, value)` at any time (in a match too) through the existing rate limit (`AntiCheat.Rates.Menu`): `Config.settingValid` checks it, then it is stored. No push back: the client already applied it. The client sends `SendDelaySeconds` after a tap with the latest value of each key, so a held button stays under the limit and the last value is the saved one. An unsaved profile (failed load) stores it in its session copy, so it works until the player leaves. `push` sends `Settings` with the progress.
- **Show tips again:** `Menu` `("ShowTips")` sets the `Guide` attribute only, so GuideClient (and the first-match button labels) run for the rest of this match, or the next one if tapped between matches; Main clears it at the whistle. `GuideDone` stays true, so there is no first-timer start, free fry, longer shield or seagull grace.
- **SettingsClient** (client): takes the saved values from the first Progress push (and asks for one with "State" at start), then trusts its own taps. Apply: Looped sounds straight under SoundService (MusicClient's tracks, Golden Hour music) join the `FlockHeistMusic` SoundGroup (Sfx never loops, so a banner or tick played under SoundService counts as a sound), every other Sound joins `FlockHeistSounds`; their Volume is the step value. Look speed and invert: a render step just after Roblox's camera (`RenderPriority.Camera + 1`) scales the turn the camera made this frame and flips its up-down; a turn bigger than `LookResetRadians` in one frame, or a new CameraSubject (respawn), is a reset and is left alone; the whole camera turns about its focus, so Roblox's offsets stay; at speed 1 and invert off it does nothing. FlightClient's crosshair step runs after it (Camera + 2). Detail and Feed: `SettingDetail` and `SettingFeedOff` attributes on the LocalPlayer, set on this client only (read by `Config.lowDetail` and HudClient's feed).
- **Panel:** `FlockHeistSettings` ScreenGui (DisplayOrder 8), chunky kit pieces, sizes in `UIStyle.SettingsPanel`; the list scrolls when the screen is short. Opened by `UIStyle.openSettings()` from the menu hub's square button (top right, Kit guide section 7), the results screen (left of the ribbon) and the Settings button at the foot of the full standings in a match (HudClient). FlightClient frees the mouse while it is open.
