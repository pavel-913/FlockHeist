---
tags: [log, decisions]
updated: 2026-12-05
---

# Decisions

Choices that would be costly to reverse, newest first. Copy the [[Decision]] template for a new entry.

## 2026-12-05: First-timers skip the menu and start mid-heist; analytics funnel lives in the profile

**Decision:** A player whose saved guide flag is not set goes straight into a running match (no menu), gliding toward their nest with a fry. Their exceptions: a longer nest shield, no bot raids for 3 minutes, no seagull before their first bank. The onboarding funnel stores its highest step in the profile and logs steps strictly in order; players who finished the guide before this are left out of it.
**Why:** The goal is flying with food within 5 seconds; the menu would cost that. Roblox counts each onboarding step once anyway, but storing it saves rate limit and keeps the order exact.
**Trade-off:** A first-timer never sees the menu before their first match. Profiles carry a new `Analytics` table; the funnel cannot be restarted for a player without wiping it.

## 2026-12-05: Saves split by Studio and live; a failed load plays unsaved

**Decision:** Studio uses the store "FlockHeist_Studio_v1", live servers keep "FlockHeist_Test_v1". A failed load no longer kicks: the player plays on a copy that is never written, with one toast. Profiles carry a schema Version and a migrate() step; version 2 turns Stats into lifetime counters and drops the old stat levels.
**Why:** Studio tests must never touch live saves, and players should not be locked out by a DataStore outage.
**Trade-off:** Progress made in Studio before this lives in the old store only. Progress made while a load failed is lost. Dropping the old stat levels cannot be undone, but nothing has read them since match mode.

## 2026-12-05: The bird collection is a record only

**Decision:** Chick mode hatches one bird per real player with 30+ score at the whistle. Album slots are kind + rarity with a count, first date and best specimen only. Champion means first overall, bots included. XP values stay in `Config.Progress` (not moved to a new `Config.XP`).
**Why:** Collecting gives a reason to come back without any power; keeping the album small keeps saves small.
**Trade-off:** Renaming a food Id after release orphans its saved birds.

## 2026-12-05: Chick mode pays every carrier at the gulp

**Decision:** In chick mode, a banked item records the full payout for every bird that carried it, and all of them are paid when the chick swallows it. A thief's bank replaces the payouts with the thieves' at the multipliers of that moment. The "On a roll" bank bonus is off in chick mode.
**Why:** The spec said the value goes to the nest owner's score, but the project rule says every carrier gets the whole reward. The roll bonus pays Crumbs at banking, which chick mode forbids.
**Trade-off:** A co-carrier's score grows from food on someone else's plate, and loses it if that plate is raided. Streaks (and the shutdown bonus) cannot start while chick mode is on.

## 2026-12-04: Skill nodes cost their place in the branch; 3 points a level to 20

**Decision:** Node N of a branch costs N skill points (1, 2, 3, 4, 5: a branch is 15, the tree 60). A bird earns 3 points each level up to level 20, so 60 in all. Pavel's idea; he chose "more per level" over keeping 15 points.
**Why:** Deeper nodes are stronger, so they should cost more, and early points spread over several branches go further than one rushed branch.
**Trade-off:** A level-20 bird owns the whole tree, so builds differ only on the way up (and Reset is free). Old profiles can never be overspent: L nodes cost at most 3L. Knobs: `Config.Progress.PointsPerLevel`, `PointLevels`, `NodeCost`.

## 2026-12-04: Menu screens open while a match runs

**Decision:** Shop, Bird, Skills, Quests and Records open from the menu at any time, including while a match runs. Pavel chose this after testing.
**Why:** Bots start a match at once and it lasts 10 minutes, so a player who joined or sat a match out was locked out of every screen for the whole match. A bird in the menu is not in the match.
**Trade-off:** A purchase or skill made mid-match applies the moment the bird presses PLAY and joins that match, not only from the next one. Reverting means putting back the `running()` check in MenuClient's openTab and the hub button dimmers.

## 2026-12-04: Weekly quests reset Monday 00:00 UTC, saved only while switched on

**Decision:** Weekly quests (behind `Config.WeeklyQuests.Enabled`, off) are saved in a `Weekly` field: the week number (weeks start Monday 00:00 UTC, the same moment for everyone), progress, paid quests and the chest. Like the daily quests, the table resets when it is next touched, not on a timer. `Weekly` is not in the profile template, so profiles get it only once weekly quests are on.
**Why:** One reset moment for every player keeps the "New quests in ..." countdown the same for friends. Resetting on touch needs no scheduled job and copes with players who were away for weeks. Leaving it out of the template keeps the test store unchanged while the feature is off.
**Trade-off:** The week is UTC, so it turns on a Sunday evening or Monday morning depending on where the player is. Changing the reset day later moves every player's week at once.

## 2026-12-04: Bots are never marked as bots

**Decision:** Every bird shows by name only: the standings lost the grey "bot" mark, and world tags, the raid banner and the podium lost "(bot)". The pill is 184 wide (the kit's 156 cut most names to three letters).
**Why:** Pavel: nobody cares whether a bird is a bot or a player.
**Trade-off:** Players can't tell a bot from a person. Ties still rank players above bots.

## 2026-12-04: The pigeon is the imported mesh model, animated by code on the old joints

**Decision:** The grey-box pigeon is replaced by Pavel's low-poly model (`flock_heist_pigeon.blend`, 11 rigid meshes). The meshes live in the place as `ReplicatedStorage.PigeonMesh`, not in `src/`; PigeonModel clones them at 1.3x onto the same Motor6D joints and pose fields as before. The hitbox and HipHeight are unchanged. On the ground the folded-wing meshes show; anywhere else the spread wings show and flap by code. The collar mesh was re-uploaded white (asset 101568370451373) so nest and shop colours tint it.
**Why:** Keeps every system that poses or copies the bird (BirdClient, PigeonClient, the menu, the podium) working with no change. Rojo can't sync MeshParts, and passing a 19 KB .rbxm through by hand isn't worth it.
**Trade-off:** The keyframed clips in the .blend (Idle, Walk, Peck, Takeoff, Flap, Glide, Landing) are not used; the code poses only approximate them. `PigeonMesh` is not in Git: a backup is `ServerStorage.flock_heist_pigeon_import` and the source files are in `art/models/pigeon/`.

## 2026-12-04: Every player joins into the menu

**Decision:** Joining the game opens the between-matches menu for everyone, new players included, even while a match runs. PLAY ("The match is on") spawns the bird into the running match; in the break, Ready works as before. The guide waits until the new player's bird is in a match.
**Why:** Pavel wants the menu to be the front door: join, look at your bird and progress, then choose to play.
**Trade-off:** One more tap before playing, which may cost some first-time players who would have been dropped straight into the action. Catch-up Crumbs are still paid at join, so a late joiner who sits in the menu gets them at that moment's median, not when they press Play. Until the save loads, the bird may appear in the park for a moment before the menu removes it.

## 2026-12-04: Pizza slices fall from hits; rarity outlines are budgeted per client

**Decision:** Any hit on a pizza carrier (human swat, peck, crash, hawk) knocks off 1 to 2 slices, even when Grip keeps the pizza; a sharp turn above 70% of cruise speed has a small chance per second. The old tilt limit is gone. Each client shows the rarity outline on only the 20 nearest Golden or Rainbow items within 150 studs; Shiny never gets one.
**Why:** The tilt limit almost never fired in real flight. Hits are the moments players remember. Highlights are capped at 31 per client, and the grab target's outline must always show.
**Trade-off:** Slice loss is now luck plus hits, not a skill of smooth flying. A far-off Golden item shows only sparkles.

## 2026-12-04: Modelled loot is a look welded inside the grey-box part

**Decision:** Each modelled item keeps its invisible grey-box Part as the grab, weight and collision box, with the model welded inside and never colliding. Rarity on modelled items is shown with effects (outline, sparkles, glow, trail), never by recolouring the model. The Fry box changed from 0.7 x 0.7 x 2.4 to 1.5 x 2.4 x 1.08 to fit the carton standing up; the longest side stays 2.4, so its reach is the same.
**Why:** Gameplay numbers stay exactly as tuned, and an unmodelled item works the same way with no model. Mesh collision would make landings and grabs depend on the art.
**Trade-off:** The box can stick out past a thin model. Golden and Rainbow items use Highlights, which are capped at 31 per client.

## 2026-12-03: Bots hover in to land, and place among players only for rewards

**Decision:** Arriving at food, a trophy, a perch or its nest, a bot slows to a 10 studs/s hover within 25 studs and sinks straight down within 6, something a player's flight cannot do. A carrying bot in its bank zone never takes off before the bank completes. Players' place XP and Feathers use their rank among players only; bots still take podium places. Bots are on (`Config.Bots.Enabled = true`).
**Why:** Bots flying the player's glide overshot food and circled; they never banked. The hover is landing assistance, not a speed, Lift or grab bonus. Ranking rewards among players means bots never cost a player XP.
**Trade-off:** A sharp-eyed player can see bots hover. A player who finishes behind six bots still gets 1st-place rewards.

## 2026-12-03: Bots are birds that answer like Players

**Decision:** A bot is a Luau table that answers what the services ask a Player (Birds.luau), so every rule (grab, Lift, carry, bank, Lock, heat, humans, hawk) runs the same code on bots; services loop `Birds.all()` where a rule is physical or about scoring. Bots ship **off** (`Config.Bots.Enabled = false`) until they can land and bank.
**Why:** The spec forbids hidden bonuses; one code path keeps bots honest and avoids a second rule set.
**Trade-off:** Any Player-only call reachable by a bot errors only at runtime; Main decides bot vs player at every client-facing call. Ties rank players before bots.

## 2026-12-03: One message per theft, sent when the trophy lifts

**Decision:** TrophyTaken is removed; RaidAlert carries thief, part, seconds and item, and fires only when a resting trophy actually lifts (not on a grab). The per-nest alert cooldown is gone; only the Guardian alarm keeps one (`Config.Raid.AlarmCooldown` 8 s). Guarded-food heat is added once per item at the same lift.
**Why:** Pavel: one message per theft, tappable to track; failed grabs should cost nothing.
**Trade-off:** Two birds lifting and dropping a trophy at its slot can send one banner per real lift.

## 2026-12-03: The compass replaces the minimap and the edge pointers

**Decision:** The minimap, its Config keys (`Hud.Minimap*`, `Match.MinimapRange`) and FlightClient's nest, raid and track edge arrows are deleted. A top-centre compass carries their markers ([[UI Polish Spec v2]] section 4).
**Why:** Pavel's redesign: one strip shows direction and every marker, and frees the top right for the timer and standings.
**Trade-off:** No overhead view of the park. Bringing the minimap back means restoring it from git (commit before 2026-12-03).

## 2026-12-03: Heat makes humans escalate; guards swing upwards

**Decision:** Every bird has server-owned heat (HeatService); Wary and Wanted make humans react faster and chase longer, and Wanted calls in nearby humans and the hawk and seagull. Guards reach 8 studs above their heads, so hovering low over guarded food is no longer safe ([[Difficulty - Heat, Reach and Bots]] sections 2 and 3).
**Why:** The match felt easy: hovering just out of reach and repeated grabs had no cost.
**Trade-off:** Judgement calls not in the spec: snackers keep their 4 s chase; re-picking dropped food adds no heat; each failed grab of heavy guarded food at its spot adds +20 again; the seagull's random attack roll can still skip a Wanted bird. All change in HumanService, CargoService or SeagullService if the playtest disagrees.

## 2026-12-02: Lock only near your own nest, and only for resting trophies

**Decision:** The Lock works only within `Config.Lock.Range` (40 studs) of your own nest, lasts 45 s (recharge 90 s), and blocks only grabs of trophies resting on the nest. It no longer knocks a lifted trophy loose, and dropped trophies lying away from the nest are not covered. The server publishes the button state as the `LockState` player attribute (Ready, Active, Recharging, TooFar, Off).
**Why:** Defending should mean flying home, and a raid in progress should turn into a chase, not end on a key press.
**Trade-off:** A player raided far from home cannot react with the Lock; Pavel checks in hand play whether that feels helpless. Covering dropped trophies again is a two-line change in `NestService.canRaid`.

## 2026-12-02: Between-matches menu, Feathers and a skill tree

**Decision:** Match rewards are XP = floor(score / 10) + 40 for finishing + place bonus (40/25/15), doubled on the first scoring match of the UTC day, and Feathers = floor(score / 50) + place bonus; the old XP lines (finish, banks, raids, awards) are gone. Bird Level comes from total XP; each level up to 15, level 1 included, gives one skill point (15 in all) for a 20-node tree (4 branches of 5). After the results the bird's character is removed and the player sits in a menu until they press Ready or Play. The profile now also saves Level, Feathers, Skills, Species, Cosmetics, Records and Quests in the test store. Everything is listed in Config.
**Why:** Pavel's brief: a reason to come back between matches, with content he can change without code.
**Trade-off:** Skill nodes are permanent gameplay power from play time (never from Robux), so a veteran has an edge over a new player in the same match. A player who never presses Ready or Play sits out the match. Awards are titles only. Saved field names are now in players' test profiles; renaming them later needs a migration or a new store name.

## 2026-12-02: Loot banks on landing; random loose loot; rarity rolls

**Decision:** Carried loot (and a raided trophy) banks only when a carrier stands on their own nest for 0.4 s; the server checks the replicated Humanoid state (not Physics, Freefall or Jumping) plus a short ray under the feet. 20 loose items spawn on 50 map points (LootSpawner); taken loose loot is removed when banked or abandoned instead of going home. Bank value follows Weight (about 5 x Weight^0.9), and every spawn rolls Common, Shiny, Golden or Rainbow (x1, x1.5, x2, x4 on the payout only). See [[Loot Spawns and Banking]].
**Why:** Landing gives every chase a final moment a chaser can still win. Random spawns reward exploring over memorising one route. Value by weight makes heavy loot a real choice; the old values (pizza 70, cake 600) made Weight barely matter against the fry.
**Trade-off:** Every number dropped hard (cake 600 to 140), so match scores and upgrade prices feel different until retuned. The landing check trusts the client's Humanoid state, as flight already does. An abandoned loose item vanishes after 20 s rather than returning.

## 2026-12-02: Players are a code-built pigeon StarterCharacter

**Decision:** The Roblox avatar is replaced by a grey-box pigeon (PigeonModel) that BirdService puts in `StarterPlayer.StarterCharacter` at server start, with `LoadCharacterAppearance` off. Its HumanoidRootPart is the only collision box. Animation is code (Motor6D Transforms on each client), not Roblox animations; the default Animate script is removed.
**Why:** Hiding an R15 avatar and resizing its collision fights the Humanoid's own scaling and the forced head and torso collisions. A StarterCharacter makes the box the bird's size at every BirdScale with no extra code, and every service already uses only HumanoidRootPart and Head.
**Trade-off:** Players never see their own avatar. Remote birds' poses are guessed from velocity, spin and Humanoid state, so a remote splat depends on the Humanoid state replicating (not yet checked with two players).

## 2026-12-02: Admin panel uses the Admin Panel v3 look, not its code

**Decision:** The playtest admin panel reuses Admin Panel v3's GUI (saved as `ServerStorage.FlockHeistAdminGui`) with our own AdminService and AdminClient. The v3 asset's own scripts are not installed; the asset sits unused in `ServerStorage.Admin Panel v3`. Admins are `Config.Admin.UserIds`, plus anyone in Studio.
**Why:** v3's service is 1,400 lines of generic admin tools (economy, polls, bans, cross-server, kill and fling) that do not touch our systems. Our actions call the services directly in about 300 lines, and the server checks each one. Its whitelist also held someone else's UserId as Owner.
**Trade-off:** The GUI lives in the place, not in `src/`, so changing its look is a Studio edit. Studio playtests give every test player the panel.

## 2026-12-02: Food takes a hold by Weight; the guard reacts when the hold starts

**Decision:** Grabbing food is a hold of Weight x 0.08 s (at most 1 s, instant under 0.15 s, so fries stay instant). A bird holding the grab on guarded food counts as a thief from the first moment: an idle guard is startled then, and a snacker is shocked then, not again when the food comes away. Leaving reach cancels the hold.
**Why:** Pavel's call. Heavy loot should feel heavy, and the startle should buy time during the grab, not after it.
**Trade-off:** A bird that starts a hold and gives up still sets the human off. Snackers shout "Robbed" before the snack is gone.

## 2026-12-02: Pigeon Park layout v2

**Decision:** Nests on the edge (eight landmarks at 300 out), food and rares in the middle, a 760-stud lawn and the altitude cap at 120. The clock tower replaces the fountain statue as a nest; rares spawn only on the plaza blankets.
**Why:** Pavel's layout brief: about 15 s to cross, dense cover below 60 so low flight is a real choice, and players crossing paths at the centre.
**Trade-off:** Longer trips mean fewer banks per match. The v1 park is kept as `ServerStorage.MapBackup_v1` to compare or roll back.

## 2026-12-02: Pigeon Park is saved in the place, not built by code

**Decision:** The park lives in `Workspace.Map` in the cloud place. Greybox only reads it: nest spots, loot spawns, human posts, shelters and Bread Lady points are Attachments inside the map parts. The code that built the park is gone (in Git history before this commit).
**Why:** Pavel wants to see and edit the map in Studio's Edit mode before the layout pass.
**Trade-off:** The map is no longer in `src/` or Git; the cloud place's version history is its only history, as for `Workspace.GrowthSpots`. Perches and espresso cups do not move with their landmark.

## 2026-12-02: A hit scatters a third of the flock, and anyone can grab them

**Decision:** A swat, hawk catch or net scatters about a third of the recruited pigeons (at least 1) instead of one. They hover at the spot for 6 s, and any bird flying through one recruits it, the owner included after 1 s. Leftovers go to the nearest perch (WildPigeons) or fly away (Shop). Big scatters are announced and put on the minimap.
**Why:** Pavel wants a big flock breaking up to be a scramble for everyone, like a big snake dying in slither.io.
**Trade-off:** Hits now cost big flocks much more, and grabbing makes Lift free in Shop mode too.

## 2026-12-02: Two growth modes side by side; the hawk scatters a pigeon

**Decision:** Growth during a match has two versions behind `Config.Growth.Mode`: the Upgrades shop, and WildPigeons (recruit wild pigeons from perches, espresso for speed, Crumbs are only the score, Stamina and Grip absent). Perch and cup positions are parts in `Workspace.GrowthSpots`, saved in the place rather than in `src/`. The hawk's catch now scatters a pigeon in both modes, as swats and nets do. A grey-box clock tower was added to the park for a risky perch.
**Why:** Pavel wants to compare the two in playtests. Parts in the place can be moved in Studio without code. The brief lists the hawk among the things that scatter pigeons; doing it in both modes keeps the two versions under the same threats.
**Trade-off:** The Shop baseline changed slightly (hawk catches now cost a pigeon). `Workspace.GrowthSpots` is outside Git; if it is lost, the server rebuilds the default spots.

## 2026-12-02: Match arc slice 2: hawk in, nets instead of trophy flings, toasts instead of banners

**Decision:** The 4:00 world event draws from Hawk and Bread Lady (`Config.Timeline.WorldEventPool`); Rainstorm stays in the code but out of the draw. Pest Control is an R6 exterminator who nets birds near the leader's nest (cage, drop, lose a pigeon) instead of a van and trophy flings; `CargoService.flingTrophy` was deleted. Pest Control turns both shields off as well as the lock; Golden Hour turns off locks and the post-raid shield but keeps the late-join shield, and its x2 applies to banking only, not trophy income (Pavel, same day). Event announcements are top-centre toasts with a kind (danger, reward, hint); the centre-screen banner and its remote are gone. The schedule is one table, `Config.Timeline.Schedule`.
**Why:** Pavel's slice 2 brief: the hawk and Bread Lady as the two world events, nets at the leader's nest, toasts per the UI spec (one at a time, top centre, danger first).
**Trade-off:** Pest Control no longer moves the leader's trophies by itself; others must come and loot the unlocked nest. Rainstorm is untested by players since it left the draw. A caged bird is anchored on the server for 3 s, so its client briefly loses control of its own character.

## 2026-12-02: "Fly where you look" controls, Classic kept behind a flag

**Decision:** `Config.Flight.Scheme = "Look"` is the default on `experiment/match`. W (or the stick) flies where the camera faces; Space is one flap per tap; no dive key or Dive button; airborne on PC the cursor locks to the centre. Classic (hold to flap, Ctrl dives) stays in the code, and F7 swaps the two in Studio.
**Why:** Pavel asked for fewer keys and a smoother feel.
**Trade-off:** Two flight models to keep working until one is dropped. Look needs the camera aimed to fly level, so `FlyLook.AimPitchOffsetDegrees` aims above the camera's centre line. Whichever loses the comparison should be deleted, not left in.

## 2026-12-01: One results screen, and icons by name in Config

**Decision:** The match end shows one screen: the top three as their own birds on a podium, your rewards line by line, and a Next match countdown button. The full ranking list is gone. HUD icons are named in `Config.Icons`; each line is an image id or a placeholder glyph until art exists.
**Why:** Pavel's quiet HUD pass 2 brief. One screen is quicker to read between matches, and swapping art should be a one-line change.
**Trade-off:** Players below third see only their own place. The glyph placeholders depend on Roblox's fonts: some characters do not render at all (Peck looked like an empty button until it was changed), so each new glyph has to be checked on screen.

## 2026-12-01: A quiet HUD and one world tag

**Decision:** On `experiment/match` the in-match HUD is a quiet layer: outlined text, no plates or lips, round icon buttons, one HUD root with one UIScale (Config.Hud). In the world, at most one text tag shows at a time (the thing in reach, else the nearest nest or bird); everything else is an icon, a colour or nothing (Config.Labels). Cargo labels, human names, nest signs and landmark signs were removed from the server; the client draws tags from attributes (LiftNow, QuirkText, TargetId, WindupEndsAt, Multiplier).
**Why:** The old HUD covered about 15% of a phone screen and up to 24 food labels could float at once. Pavel asked for both to be much quieter.
**Trade-off:** Less information at a glance: food weight, owners of far nests and the cake's quality for helpers are no longer visible from afar. The old HUD is the git tag `hud-before-quiet-pass`. Menus keep the chunky look, so the game now has two visual registers. [[UI Design Spec]] has not been rewritten yet.

## 2026-12-01: The HUD uses the downloaded icon packs

**Decision:** Pavel chose to use all four packs in `art/` for HUD icons. 20 icons were uploaded to his Roblox account (15 from Free Icon Pack v3.1 Basic, 2 from Zxgly Icons v3, 2 from 20Free_icons), and 6 images from the Ui Pack Version 6 By Zxgly are used by their existing asset ids. UIStyle.Icons names the pack of each.
**Why:** Icons make the HUD readable at a glance (Drop shows the food, the minimap shows a house, a crown, a target), which the text-only part 1 could not.
**Trade-off:** Only v3.1 Basic has a licence file (commercial use allowed, no reselling). The other three packs have no terms on file, so their icons are a risk until checked; the uploaded assets stay on the account. Replacing an icon is one id in UIStyle.

## 2026-11-30: Every match follows a fixed arc

**Decision:** On `experiment/match`, events run on a fixed timeline from the match start (MatchTimeline): a rare at 2:00, a random world event at 4:00, Pest Control on the leader at 6:00, Golden Hour from 8:00 (Crumbs x2, locks off, rares every 30 s) and a 10-second countdown. Rare spawns no longer run on their own random timer. The leader is targeted on purpose (Pest Control, bounties), and every player gets at most one end-of-match award.
**Why:** A predictable rhythm gives each match a beginning, middle and finale, and the comeback tools (Pest Control on the leader, Golden Hour doubling) keep the race open to the end. Players learn when to be where.
**Trade-off:** Fixed times can feel scripted after many matches; random variety lives only in the world event pick for now. Fewer rares mid-match (none between 2:00 and 8:00). A leader can lose trophies to Pest Control through no mistake of their own; pecking the exterminator is the counterplay.

## 2026-11-30: Birds can peck each other anywhere

**Decision:** On `experiment/match`, the nest-only owner swat is replaced by a peck any bird can use anywhere (R or the Peck button): a visible 0.25 s wind-up, a dash, 7-stud reach, 4 s cooldown. A hit knocks loot loose (Grip never applies) and lets the pecker grab it at once. Around it: an event feed, streaks with shutdown bonuses, and bounties on the crown holder. See [[Match Mode Design]] section 11.
**Why:** Matches are a score race, and the race needs direct, readable interaction between birds, not only nest raids. The wind-up keeps it fair (dodgeable), and shutdowns and bounties pull the pack toward whoever is ahead.
**Trade-off:** This reverses "Humans are the victims, not other players" for match mode: birds now steal from each other in the air. The 60 s join shield and the short dizzy keep it from becoming griefing, but it needs watching in the friend test.
**Update, same day:** the bounty-farming risk is closed. Shutdown and leader bounties pay once per pecker-victim pair every 90 s (`Config.Combat.BountyPairCooldown`); inside that window the peck still works but pays nothing. The leader raid bounty was already limited by the 90 s repeat-raid lock. Pecking also ends the pecker's own join shield ("Shield dropped."), so a shielded bird can't attack from safety.

## 2026-11-30: Raid Rating dropped: matches reset everyone

**Decision:** On `experiment/match`, Raid Rating, its "Too small to bother" band and the underdog bonus are removed from code, Config and player attributes. Anyone may raid anyone. The repeat-raid lock stays, at 90 s instead of 10 minutes (`Config.Match.RepeatRaidSeconds`), cleared at each new match, with the revenge exception.
**Why:** Every bird starts a match at 0 with level-1 stats, so there is no long-term strength gap to protect against. A rating carried over from earlier matches only blocked fair raids.
**Trade-off:** A skilled bird can still farm one weaker bird within a match, limited to one banked raid per 90 s per victim. Old profiles keep a PeakNestValue field that nothing reads. This replaces the 30 November entry "Raid Rating decides who may raid whom" for the match branch.

## 2026-11-30: Experiment: match mode

**Decision:** On branch `experiment/match` (from `experiment/raid`), play is split into server-wide 10-minute matches with a 25 s intermission. Crumbs, stat levels (now in-match upgrades) and trophies belong to the match and reset at its start; score is Crumbs earned this match and spending never lowers it. Only XP (and the Raid Rating peak) is saved. Late joiners get half the median score as Crumbs. Each Lift level is a visible recruited pigeon; a human swat scatters one. Design: [[Match Mode Design]].
**Why:** Matches remove AFK farming, reset fairness every 10 minutes and give every session a winner and a story, which the open-world grind did not.
**Trade-off:** Long-term progress now rests on XP alone until Bird Level and the skill tree exist (slice 3). Old saved Crumbs, levels and trophies stay in the profiles, unused, so going back to the raid branch keeps them. The cloud place now runs this branch.

## 2026-11-30: Raid Rating decides who may raid whom

**Decision:** Each player has a hidden Raid Rating: the higher of their peak Nest Value in the last 7 days (saved) and 0.1 per stat level. You can't grab trophies from an owner rated below half yours ("Too small to bother"); raiding an owner rated above twice yours pays a 50% underdog bonus. The same raider can bank from the same victim once every 10 minutes unless they hold a revenge mark on that victim. Victims get 25% of a stolen trophy's Value as insurance and see the trophy for 60 s. Grip no longer helps against a nest owner's swat. From [[Direction Decisions]] section 3.
**Why:** Pillar 3, friendly rivalry: raids should create grudges, never helplessness. Big birds farming small nests, or one bird farming one victim, drives the victims away.
**Trade-off:** A strong bird has fewer targets. The band has no revenge exception: a much weaker raider can steal from a strong bird, who can't raid back (the underdog bonus is meant to reward exactly that). Revenge marks still chain, so two friends trading revenge raids can farm bonuses; watch for it in the friend test (Backlog).

## 2026-11-30: Trophy income comes from Income, not Weight

**Decision:** Every loot item has an Income value (fry 1, hot dog 2, soda 1.5, pizza 4, cake 8). A trophy earns Income x 0.2 x spot multiplier x rarity per second. Golden is x1.5 and Rainbow x2, for income and instant Value. From [[Direction Decisions]] section 2.
**Why:** Income per Weight made a cake worth 40 fries and a Rainbow worth six, so one lucky trophy decided everything. Compressed income keeps small nests relevant; rarity buys prestige instead.
**Trade-off:** Heavy loot is less rewarding to hold, so heists must pay in other ways (instant Value, prestige). Saved trophies earn the new amounts with no migration.

## 2026-11-29: Trophies leave the server with their owner

**Decision:** A player's trophies are saved with their profile. When they leave, their nest and every trophy on it leave the server with them; when they join, the trophies are rebuilt on whatever free nest spot they get. A trophy stolen while its owner is online belongs to the thief once banked, and stays theirs across rejoins.
**Why:** Offline raiding would let players lose progress while they cannot defend it, which feels unfair and drives people away. Saving only spot-free data (loot id and rarity) also means nests never need a fixed home.
**Trade-off:** A rich player can log off to protect their hoard, and there are fewer targets in quiet servers. A trophy in a raider's claws when its owner leaves is lost to the owner.

## 2026-11-29: Save progress with ProfileStore

**Decision:** Player saves use ProfileStore 1.0.3 (loleris, Apache 2.0), copied into `src/ServerStorage` from the official repository at a pinned commit. The store name lives in `Config.Data.StoreName`; a failed load kicks the player instead of starting them blank.
**Why:** Session locking and safe retries are hard to get right by hand, and lost saves are the fastest way to lose players. Pavel approved the dependency.
**Trade-off:** Saved data is shaped by its template; renaming or removing fields later needs a migration. Moving off ProfileStore later means converting every save.

## 2026-11-29: Paid items may never affect raiding or defending

**Decision:** Nothing sold for Robux may change raiding or defending: no extra locks, longer shields, stronger swats, faster nest moves, more income per trophy, revenge bonuses or protection from raids.
**Why:** Raids are player against player. Anything bought that tilts them is pay-to-win against another person, which is worse than the existing "no pay-to-win" rule for solo stats, and it would kill trust in the raid loop.
**Trade-off:** Raid mode can only be monetised with cosmetics (nest decorations, trophy stands, raid emotes) or convenience that does not touch the contest. Applies to any future species, items or passes.

## 2026-11-29: Raid mode: nests spread across the map with risk and reward spots

**Decision:** Player nests sit on 8 landmark spots across the park instead of around the Big Tree. High, far spots earn x0.8 to x0.9 income; low spots near food earn x1.2 to x1.3. Players start on a random free spot and can move to any free one (60 s cooldown), taking their trophies with them.
**Why:** Nests bunched on one tree made raids trivial and the map flat. Spread-out spots turn the park into the board: every bird chooses between safe-and-slow and exposed-and-rich, and raiders have routes to plan.
**Trade-off:** More flying between nests, and the layout is fixed in Greybox code. A bad spot can feel unfair; the move prompt and the multipliers are the levers.

## 2026-11-29: Experiment: player raids

**Decision:** On the `experiment/raid` branch, every player gets a nest, and banked loot stays there as a trophy that earns Crumbs per second. Other birds can steal trophies with the normal Lift rules. Nests are shielded for 60 s after the owner joins and 20 s after each raid, and the owner can swat intruders. `main` is untouched.
**Why:** Pavel's hand tests found the solo loop repetitive. Raids add a reason to come back (income), something to protect, and stories between friends, using systems that already exist: carrying, Lift, swats and alerts.
**Trade-off:** This reverses "Humans are the victims, not other players" for the experiment, which risks griefing. Shields, swats and the rule that re-banking a trophy pays nothing are the safety valves. Merge only if the friend test prefers it to `main`. The cloud place holds the experiment from version 19 on; version 17 is the last pre-raid save.

## 2026-11-29: Friend test decides keep or pivot

**Decision:** If friends laugh and want more in the friend test, keep building Flock Heist. If they are bored too, stop and move to Creature Movers, keeping the flight controller, carrying and human AI.
**Why:** Pavel's own hand tests after fun pass 1 ("still boring") and fun pass 2 ("it's repetitive, I don't think I would play more") were negative. One more fun pass without outside players would be guessing.
**Trade-off:** One small test decides the project. The code is kept either way, so a pivot loses the theme and park, not the systems.

## 2026-11-29: Birds start with Lift 2

**Decision:** `Lift.Base` is 2, not 1.
**Why:** At Lift 1 a fry (Weight 1) crawled at the minimum carry speed of 0.35, which made the first minute feel heavy. At Lift 2 a fry flies at full speed, and a hot dog (Weight 3) still needs one upgrade, so the upgrade still has a clear first goal.
**Trade-off:** The first upgrade now costs 40 Crumbs (20 × current Lift), which is 8 fries, up from 4. Two fresh birds have combined Lift 4, which still cannot lift a pizza (Weight 8). Every Weight and price is measured against a base of 2 from now on.
**Update, session 6:** pizza Weight lowered from 8 to 6, so two birds at Lift 3 can lift it together and neither can alone. The reasoning above still holds.

## 2026-11-29: Humans startle, then wind up before a swat

**Decision:** A human who spots a theft freezes for `Human.StartleSeconds` (0.8 s). Every swat starts with a `Human.SwatWindupSeconds` (0.4 s) wind-up: he leans back and shows "SWAT!", and the swat lands only if the bird is still in range when it ends. A miss shows "huh?" and still costs the full cooldown.
**Why:** Before this, a bird grabbing loot next to the cart was swatted on the first frame. The plan says the Vendor should catch careless birds and miss careful ones, and that needs a readable tell and a moment to react.
**Trade-off:** Unguarded-feeling theft is easier. Balance with ChaseSpeed, SwatRange and the two timers, not by removing the tell.

## 2026-11-29: Distracted humans never swat

**Decision:** A human lured by a squawk walks to the squawker but cannot swat anyone until the distraction ends.
**Why:** If squawking got you swatted, the squawk would punish the teamwork it exists for.
**Trade-off:** A squawking bird is completely safe for `Human.DistractSeconds`. The cooldown and radius are the levers if that is abused.

## 2026-11-29: A squawk does not distract the human you are robbing

**Decision:** `onSquawk` skips any human who guards loot the squawker is holding.
**Why:** The squawk is a decoy for a teammate's theft. Letting a thief squawk away their own pursuer would make the chase meaningless solo.
**Trade-off:** Solo players cannot use the squawk to escape. It only helps a group.

## 2026-11-29: This folder is the single home of the project

**Decision:** `D:\Projects\Roblox\Flock Heist` holds the place file, the source in `src/`, the notes in `docs/` and Claude's instructions in `CLAUDE.md`. `docs/` is opened in Obsidian as its own vault.
**Why:** Claude Code reads `CLAUDE.md` and the notes from the folder it runs in, and it is the client connected to Studio.
**Trade-off:** The original design document lives on as a Claude doc. The vault notes are the working copy from now on.

## 2026-11-29: `src/` is the source of truth, not Studio

**Decision:** Scripts are edited in `src/` first and then pushed to Studio.
**Why:** Files can be diffed, reviewed and versioned. Studio alone cannot.
**Trade-off:** Two copies must stay in step. Claude does both in the same change.

## 2026-11-29: Carrying is faked, not simulated

**Decision:** The server anchors cargo and eases it toward the carriers' average position. Ropes are visual only.
**Why:** Real rope physics with many players on different connections is unstable, and carrying is the whole game.
**Trade-off:** Cargo does not swing. Add fake sway later if it feels stiff.

## 2026-11-29: Every carrier gets the full payout

**Decision:** Rewards are never split between carriers.
**Why:** A split makes each extra bird cost the others. Full payouts make strangers help by default.
**Trade-off:** Big groups earn fast. Balance with Weight and price, never with a split.

## 2026-11-29: Humans are the victims, not other players

**Decision:** Stealing targets NPCs. Player-versus-player theft is limited to opt-in trophies.
**Why:** The popular steal games let players ruin each other's sessions. This keeps the loop without the grief.
**Trade-off:** Less rivalry. Brag Perch raids cover it for players who want it.

## 2026-11-29: Three ideas adopted from the second concept list

**Decision:** Cargo with personality, snack fusion and daily park disasters go on the backlog after Gate 1.
**Why:** Each multiplies existing content without new systems.
**Trade-off:** None yet. They are not scheduled.

## 2026-11-29: Build Flock Heist

**Decision:** Flock Heist was chosen from eight concepts, and kept after reviewing seven more.
**Why:** It is the only one where friends change what is physically possible, and one person can build it.
**Trade-off:** If it misses its targets after two tuning passes, Creature Movers reuses the carrying code.

Related: [[Market Notes]], [[Roadmap]]

## 2026-12-05: Live store moves to FlockHeist_Live_v1; three Robux products

- Live servers now save to `FlockHeist_Live_v1` (empty), so the public test starts clean. Saves in `FlockHeist_Test_v1` stay but are no longer read.
- Robux sells looks (Fancy Flock, Squawk Pack) and one server-wide treat (Feast for All: +50% XP and Feathers at the whistle). Nothing sold changes a match. The skill tree is off (`Config.Skills.Enabled`); if it comes back, Feast XP becomes skill points, so check the no-power rule again first.

## 2026-12-05: The feed's new look is the baseline

- The event feed sits top right under the timer and standings as outlined text with no plate, fading after 4 s, whether `Config.Feed.Enabled` is on or off. Off only silences the funny lines; the plain lines keep the new look. The old top-left pills are gone (Pavel's call after review).
