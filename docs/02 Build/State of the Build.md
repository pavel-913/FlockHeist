---
tags: [build, status]
updated: 2026-12-05
---

# State of the Build

Branch `experiment/match`, the cloud place from version 255 on (chick mode built behind its switch). What is built, the switch for each, what is unfinished and the known bugs. Feature by feature test status: [[Match Mode Feature Status]]. How each works: [[Architecture]]. Tuning: [[Tuning Log]].

Nothing here has been hand-played by real people yet unless it says so.

## Built, and the switch for each

| Feature | Switch (Config) | Now | Notes |
| --- | --- | --- | --- |
| 10-minute matches, score, crown, results, awards | `Match` (LengthSeconds, Awards list) | on | Awards: Top Pecker, Biggest Heist, Master Thief, Biggest Flock. No on/off switch |
| Trophies, trophy income, raids, lock, shields, revenge | `Raid`, `Lock`, `Revenge` | on | Income is off while chick mode is on |
| **Chick mode** | `Chick.Enabled` | **off** | Banked food waits on the nest until the chick eats it; fattest chick wins. Admin Chick tab. [[Chick Mode Design]] |
| Match log (both modes) | `Match.LogSampleSeconds`, `LogLeaderCheckSeconds` | on | `[FlockHeist] Log` lines in the server output at each match end |
| Upgrade shop (in-match stat levels) | `Growth.Mode = "Shop"` | on | Upgrades panel (U) |
| Wild pigeons and espresso | `Growth.Mode = "WildPigeons"` | off | `/growth wild` or the admin Growth tab, from the next match |
| Stamina as a boost tank | `Flight.StaminaMode = "Boost"` | on | `"Climb"` is the old stamina |
| Saving (test store) | `Data.StoreName` = "FlockHeist_Test_v1" | on | ProfileStore. No on/off switch; saves XP, Feathers, skills, species, collar, quests |
| Bird Level, XP, Feathers, skill tree, menu | `Progress` | on | No on/off switch |
| Weekly quests | `WeeklyQuests.Enabled` | off | Placeholders |
| Bots fill the server | `Bots.Enabled`, `Bots.FillTo` | on (6) | Same rules as players |
| Match arc: Bread Lady, Hawk, Pest Control, Golden Hour, Order Up, rares | `Timeline` | on | Rainstorm is out of the random pool |
| Admin panel | `Admin.UserIds` | on | F2 or the hammer button; anyone in Studio |
| Analytics events | none | **not built** | No AnalyticsService calls anywhere |

## Unfinished

- Chick mode: not hand-played; plate icon is a placeholder (nest icon); Gulp and Cheep sounds are placeholders; the chick is a grey ball.
- Chick mode: the "On a roll" streak cannot start (its bonus would pay at banking).
- Analytics events: not built.
- "Longer lock" upgrade: not built.
- The two-player and phone tests from the Prototype 0 plan.

## Known bugs and risks

- Bot stuck events are back: 49 in a 5-minute soak with chick mode off and 20 with it on (2026-12-05), against 0 on 2026-12-03. Mostly Sir Flaps and Professor Coo. Not caused by chick mode (the off run has more). Look at it with the World tab's bot debug view.
- The server output shows "ContentId rbxassetid://203785492 failed: Asset type does not match" during some world events. The id is not in `src/`: something saved in the place.
- The match log's "leader at 5:00" is only meaningful in matches longer than 5 minutes.
- In chick mode with the starting eat times, plates are nearly always empty (0.2 to 0.4 items on average), so there is little to raid.
- `Raid.TestStartTrophies` is 3 and must be 0 before any public release.
