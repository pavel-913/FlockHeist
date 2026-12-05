---
tags: [build, status]
updated: 2026-12-05
---

# State of the Build

Branch `experiment/match`. Start at [[START HERE]] for the switch table and How-to notes. The cloud place from version 270 on (purchases, cosmetic slots, skills off from 270) (chick mode fixes from 258; saving and the bird collection from 261). What is built, the switch for each, what is unfinished and the known bugs. Feature by feature test status: [[Match Mode Feature Status]]. How each works: [[Architecture]]. Tuning: [[Tuning Log]].

Nothing here has been hand-played by real people yet unless it says so.

## Built, and the switch for each

| Feature | Switch (Config) | Now | Notes |
| --- | --- | --- | --- |
| 10-minute matches, score, crown, results, awards | `Match` (LengthSeconds, Awards list) | on | Awards: Top Pecker, Biggest Heist, Master Thief, Biggest Flock. No on/off switch |
| Trophies, trophy income, raids, lock, shields, revenge | `Raid`, `Lock`, `Revenge` | on | Income is off while chick mode is on |
| **Chick mode** | `Chick.Enabled` | **off** | Banked food waits on the nest until the chick eats it; fattest chick wins. Eat timers freeze while paused and between matches. In-match prices x `Chick.PriceMultiplier` (0.2). Admin Chick tab. [[Chick Mode Design]] |
| Bird collection (album) | `Collection` (chick mode only) | on with chick mode | One grown-up bird per real player with 30+ score at the whistle; results reveal and ALBUM panel. A record only, no gameplay effect |
| Match log (both modes) | `Match.LogSampleSeconds`, `LogLeaderCheckSeconds` | on | `[FlockHeist] Log` lines in the server output at each match end |
| Upgrade shop (in-match stat levels) | `Growth.Mode = "Shop"` | on | Upgrades panel (U) |
| Wild pigeons and espresso | `Growth.Mode = "WildPigeons"` | off | `/growth wild` or the admin Growth tab, from the next match |
| Stamina as a boost tank | `Flight.StaminaMode = "Boost"` | on | `"Climb"` is the old stamina |
| **Snack powers** | `Powers.Enabled` | on | Eat a Soda (BURP), Chilli (ROCKET) or Bubblegum (BUBBLE) instead of banking it. Chilli and Bubblegum are grey-box foods, about a tenth of Small spawns each. Admin Powers tab. Not hand-played yet. [[Add a snack power]] |
| **Cravings** | `Cravings.Enabled` | on (chick mode only) | Each nest chick craves a loose food it can lift for 45 s, rests 15 s; the first one banked pays x3 when eaten. Thought bubble, HUD slot, green toast. Order Up is off while it runs. Admin Chick tab. Bot-soaked, not hand-played |
| **Decrees** | `Decrees.Enabled` | on | One silly rule per match: Big heads, Tiny humans, Golden park, Raid night, Power hour (Low gravity is out of the pool, `Decrees.OutOfPool`; admin can still force it). The winner picks from 3 cards after the podium; else 50% random. Never in a server's first match. Icon by the timer, green toast. Admin Decrees tab. Scripted tests and two 5-min soaks only. [[Add a decree]] |
| **Hats** | `Hats.Enabled` | on | Swoop past a human's head at speed to take their hat (no button); the human shouts and chases. Up to 5 stack on your head; a landed peck or swat knocks the top one off for anyone to pick up. 15 Crumbs per hat worn at the whistle (own results line). Mad Hatter award, lifetime HatsTaken. Bots never take hats. Admin Hats tab. Scripted tests only. [[Add a hat]] |
| **Named pigeons** | `PigeonNames.Enabled` | on | Each flock pigeon gets a name; low-priority join, move and leave toasts. [[Add a pigeon name]] |
| **Funny feed** | `Feed.Enabled` | on | Event lines (raid, seagull, hawk, net, burp, rare bank, craving fed) top right under the timer, outlined text, one per 1.5 s. Hint and pigeon-name toasts no longer hide it (`Feed.LowToastsKeepFeed`, 2026-12-05). Admin Feed tab. [[Add a feed line]] |
| **Anti-cheat** | `AntiCheat.Enabled` | on, `Mode` **"Log"** for the quiet test | Rate limits on every client remote (on). Server movement check: in "Log" it only logs breaches (`[FlockHeist] AntiCheat breach` line, `anticheat_breach` event), so the logs show how often real phones exceed `LagSeconds` (1); "Correct" also puts a too-fast bird back and refuses the grab, bank, peck, hat, eat or lock. Never kicks. [[Security audit]] |
| **Error guard** | (always on) | on | `Guard.run` wraps each per-bird, per-cargo, per-human and per-service step of the match loop: an error is warned (at most every `Guard.WarnEverySeconds`) and the match carries on. No rule changes. [[Architecture]] "How the match survives errors" |
| **Performance caps** | `Performance.Enabled` | on | Looks only. Flock pigeons drawn within 220 studs and cast no shadow; trails within 180; hats wobble within 80. Low detail (auto on touch devices without a keyboard; admin Info tab: Auto, On, Off): 3 flock pigeons a bird, particles x0.4, no small-part shadows or trails, distances halved. Tested in Studio, never on a phone. [[Security audit]] |
| **Player settings** | `Settings.Enabled` | on | Music and sound volume (5 steps), look speed (5 steps), invert look, detail (Auto, Low, High; the admin force still wins), funny feed on/off, Show tips again. Saved in the profile's Settings; work for the session on an unsaved profile. Settings button on the menu hub, the results screen and at the foot of the full standings in a match. Looks and sound only. Tested in Studio by clicks; never on a phone. [[Architecture]] "How settings work" |
| **Rap sheet** | `RapSheet.Enabled` | on | The Records screen lists the saved lifetime Stats: matches, wins, best score, top three foods, raids done and suffered, hats, cravings, powers, swats, hawk, seagull, heaviest haul. Labels in Config. Looks only |
| Saving | `Data.LiveStoreName` "FlockHeist_Live_v1" (live, new and empty), `StudioStoreName` "FlockHeist_Studio_v1" (Studio) | on | ProfileStore, schema version 2. Saves XP, Level, Feathers, Shinies (0), skills, species, looks (collar, trail, squawk), feast tokens, quests, lifetime Stats, Birds, Settings. A failed load plays unsaved with one toast |
| Bird Level, XP, Feathers, menu | `Progress` | on | Menu: Shop, Bird (collar, trail, squawk pickers), Album, Records, Invite |
| Skill tree | `Skills.Enabled` | **off** | Button hidden, no perks; nodes and points kept |
| Robux products | `Products` (Ids) | Ids 0: "Coming soon" | Fancy Flock pass (5 trails, 5 collars), Squawk Pack pass (4 squawks), Feast for All product (+50% XP and Feathers for a match). Admin: pretend ownership, feast token. [[Set up the products]] |
| Weekly quests | `WeeklyQuests.Enabled` | off | Placeholders |
| Bots fill the server | `Bots.Enabled`, `Bots.FillTo` | on (6) | Same rules as players |
| Match arc: Bread Lady, Hawk, Pest Control, Golden Hour, Order Up, rares | `Timeline` | on | Rainstorm is out of the random pool |
| Admin panel | `Admin.UserIds` | on | F2 or the hammer button; anyone in Studio |
| Analytics events | `Analytics.Enabled` | on | Onboarding funnel (8 steps), 4 one-time events, MatchEnd, LeftEarly. Prints in Studio; sends only from the published game. [[Analytics events]] |
| First minute (mid-heist start) | `Guide.AirStart` | on | First-timers skip the menu and start gliding toward their nest with a fry; chick-mode guide steps; shield, no bot raids and no seagull at first. Admin "Replay my first minute". [[Architecture]] "How the first minute works" |

## Unfinished

- Bird collection: the placeholder bird is the UI Pack's white bird icon tinted; no 3D bird. Shinies are saved as 0 and earned nowhere.
- Saving: no stats screen shows the lifetime Stats yet (they are saved and sent to the client).
- Chick mode: hand-played once by Pavel (2026-12-05) before the fixes; plate icon is a placeholder (nest icon); Gulp and Cheep sounds are placeholders; the chick is a grey ball.
- First minute: not hand-played yet. Analytics: never sent from a live server yet (Studio prints only).
- "Longer lock" upgrade: not built.
- Purchases: no real product exists yet (Ids 0), so no real purchase has been tested. Trails are plain gradients; Squawk Pack sounds are the squawk at other speeds; shop icons are the UI Pack's.
- The two-player and phone tests from the Prototype 0 plan.

## Known bugs and risks

- In Studio the MatchEnd event always says "Late": the first match starts before the Studio player loads. Live, the first player of a fresh server is also "Late".
- The guide's food pin skipped every modelled item before 2026-12-05 (their box is invisible); it now uses the grab prompt.
- Bot stuck events: fixed (a bot landing on its own nest or perch flapped straight back up in Boost mode). Soaks after the fix: 0 with chick mode off, 1 with it on.
- Solved 2026-12-05: "ContentId rbxassetid://203785492 failed: Asset type does not match" is the Rojo Studio plugin's notification sound (Rojo `plugin/src/Assets.lua`), loaded once per DataModel in Studio. Nothing in the place uses it; live servers never show it.
- The match log's "leader at 5:00" is only meaningful in matches longer than 5 minutes.
- In chick mode with eat base 45 / max 150, plates averaged 1.5 items in a 5-min bot soak; not hand-played yet.
- Studio playtests now save to a separate store, so Studio profiles started fresh on 2026-12-05.
- `Raid.TestStartTrophies` is 0 (set 2026-12-05); keep it 0 for any public release.
- Latest bot soak (2026-12-05, security audit, 30 min, 3 matches, chick mode, cravings, powers, feed, names, hats, decrees, anti-cheat on): PASS, 0 errors, 0 warnings, 220 banks, 22 raids, 2 stuck. Instances and parts fall back near the start count at each break (59,800 and 59,752 against 59,779). How: [[Run the tests]].
