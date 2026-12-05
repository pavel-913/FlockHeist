---
tags: [home, handover]
updated: 2026-12-05
---

# START HERE

## The game in five lines

1. Flock Heist is a Roblox game where it is everyone for themselves, with co-operative lifts: players are city pigeons who steal snacks from park humans and fly them to their nest.
2. Food moves only when the combined Lift of the birds holding it meets its Weight; more pigeons in your flock lift heavier food.
3. A match is 10 minutes. Score = Crumbs banked this match. Crown, podium, awards; XP and Feathers are saved between matches.
4. Humans chase and swat, a seagull and a hawk steal, other birds peck you and raid your nest. Bots fill empty slots.
5. Optional modes sit behind Config switches (below): chick mode, cravings, snack powers, the funny feed, named pigeons, decrees, hats.

## Which note to read for what

| I want to... | Read |
| --- | --- |
| Know what is built and what is on | [[State of the Build]] |
| Know how a system works, which script owns what | [[Architecture]] |
| Change a number | `src/ReplicatedStorage/FlockHeist/Config.luau`, then add a line to [[Tuning Log]] |
| Add content | The How-to notes below |
| Know what is fake or unfinished | [[Placeholders]], [[Known issues and unfinished]] |
| Test a change | [[Run the tests]] |
| Ship it | [[Publish and roll back]] |
| Know why something is the way it is | [[Decisions]] |
| Start a coding assistant | `CLAUDE.md` in the project root (any assistant can read it) |
| Design intent | `01 Design/`, starting at [[Vision and Pillars]] and [[Match Mode Design]] |

## How-to notes (`02 Build/How to/`)

| Note | For |
| --- | --- |
| [[Add a food]] | A new loot item: model, Weight, value, spawns, album kind, cravings, optional power |
| [[Add a snack power]] | A power for a food (eat it instead of banking it) |
| [[Add a bot name or personality]] | Bot names and personality numbers |
| [[Add a human shout]] | Speech bubble lines |
| [[Add an award]] | End-of-match awards |
| [[Add a feed line]] | Funny feed lines |
| [[Add a pigeon name]] | Named pigeon names |
| [[Add a cosmetic]] | Collars, trails, squawks |
| [[Add a decree]] | A one-match silly rule |
| [[Add a hat]] | A hat look for a human role |
| [[Set up the products]] | Robux products and passes |
| [[Run the tests]] | Self-checks, the bot soak, what a pass looks like |
| [[Read the match log and analytics]] | The `[FlockHeist] Log` block and the analytics events |
| [[Publish and roll back]] | Publishing an update, undoing one |
| [[Fix Rojo sync]] | When Studio stops matching `src/` |

Older reference: [[How to Add a Collectible Kind]] (in `04 Reference`).

## Every Config switch

File: `src/ReplicatedStorage/FlockHeist/Config.luau`. Line numbers are as of 2026-12-05; if they have moved, search for the key.

| Switch | Line | What it does | Default now | Quiet public test |
| --- | --- | --- | --- | --- |
| `Chick.Enabled` | 898 | Chick mode: banked food waits on the nest until the chick eats it; fattest chick wins | false | **Decide after the friend test** |
| `Cravings.Enabled` | 1630 | Chick mode only: each chick craves a food; the first one banked pays x3 | true | true (does nothing while chick mode is off) |
| `Powers.Enabled` | 1689 | Snack powers: eat a Soda, Chilli or Bubblegum for BURP, ROCKET or BUBBLE | true | true |
| `Feed.Enabled` | 1665 | The funny feed under the timer | true | true |
| `PigeonNames.Enabled` | 1645 | Each flock pigeon gets a name and toasts | true | true |
| `Decrees.Enabled` | search `Config.Decrees` | One silly rule per match, picked by the last winner | true | true |
| `AntiCheat.Enabled` / `AntiCheat.Mode` | search `Config.AntiCheat` | Remote rate limits (always on with Enabled) and the server movement check. Mode "Log" only logs; "Correct" also puts the bird back | true / "Log" | true / "Log". **Switch to "Correct" after reading a week of breach logs** (`anticheat_breach` events, `[FlockHeist] AntiCheat breach` lines): if real phones rarely exceed `LagSeconds` 1, go "Correct"; if often, raise LagSeconds first |
| `Performance.Enabled` | search `Config.Performance` | Draw-distance caps for flock pigeons, trails and hat wobble, and low detail (auto on touch devices; admin Info tab forces it). Looks only | true | true |
| `Settings.Enabled` | search `Config.Settings` | Player settings (volumes, look speed, invert, detail, feed, Show tips again) and their Settings buttons. Off: no buttons, everyone on the defaults (the old game) | true | true |
| `RapSheet.Enabled` | search `Config.RapSheet` | The Records screen's rap sheet of lifetime Stats. Off: the old one-line records | true | true |
| `Feed.LowToastsKeepFeed` | search `Config.Feed` | Hint and pigeon-name toasts in the top-centre gap leave the feed up. Off: every toast hides the feed (the old game) | true | true |
| `Hats.Enabled` | search `Config.Hats` | Steal humans' hats by swooping; 15 Crumbs per hat worn at the whistle | true | true |
| `Bots.Enabled` | 305 | Bots fill the server up to `Bots.FillTo` | true | true |
| `Bots.FillTo` | 306 | Birds per server (bots + players) | 6 | 6 |
| `Guide.AirStart` | 817 | First-timers start mid-heist in the air with a fry | true | true |
| `Analytics.Enabled` | 838 | Analytics events (prints in Studio, sends live) | true | true |
| `Skills.Enabled` | 1002 | The skill tree and its perks | false | false |
| `WeeklyQuests.Enabled` | 1161 | Weekly quests (placeholders) | false | false |
| `Growth.Mode` | 201 | `"Shop"` (Upgrades panel) or `"WildPigeons"` (recruit on perches) | "Shop" | "Shop" |
| `Flight.StaminaMode` | 37 | `"Boost"` (stamina is a boost tank) or `"Climb"` (old stamina) | "Boost" | "Boost" |
| `Match.LengthSeconds` | 927 | Match length | 600 | 600 |
| `Timeline.WorldEventPool` | 1277 | World events that can be drawn | Hawk, BreadLady | same |
| `Raid.TestStartTrophies` | 526 | Open-world test aid (unused in match mode) | 0 | 0 |
| `Products.*.Id` | 1132-1134 | Robux product Ids; 0 shows "Coming soon" | 0 | Real Ids, or leave 0 |
| `Admin.UserIds` | 1751 | Who gets the admin panel in live servers | Pavel | Pavel only |
| `Data.DebugForceLoadFail` | 754 | Test aid: every save load fails | false | **keep false** |
| `Guide.ForceShow` | 812 | Test aid: the guide every match | false | **keep false** |
| `Timeline.ForceWorldEvent` | 1278 | Test aid: always this world event | nil | **keep nil** |
| `Data.LiveStoreName` | 748 | The live save store. Changing it wipes everyone | FlockHeist_Live_v1 | do not change |

## Changing a default for the live game

1. Open `src/ReplicatedStorage/FlockHeist/Config.luau` and change the value on the line in the table (for example line 898: `Enabled = false,` under `Config.Chick = {` becomes `Enabled = true,`).
2. Save the file. Rojo copies it into Studio (`ReplicatedStorage.FlockHeist.Config`). Check in Studio that the line changed; if not, see [[Fix Rojo sync]].
3. Playtest in Studio once and read the Output for red errors ([[Run the tests]]).
4. Save the place (Ctrl+S), then publish ([[Publish and roll back]]). New servers use the new default; running servers keep the old one until they close.
5. Add a line to [[Tuning Log]] and commit: `git commit -am "Config: <what> <from> to <to>"`.

**Admin panel toggles are different.** The admin panel (F2, or the hammer button on phone) changes the Config table in memory **on that one server only**. It is gone when the server shuts down, other servers never see it, and nothing is saved to `Config.luau`. Use the panel to try a setting; change `Config.luau` and publish to keep it. Some toggles apply at once (Feed, Cravings, Powers), others from the next match (Chick mode, Decrees, Hats, Growth).
