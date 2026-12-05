---
tags: [build, handover]
updated: 2026-12-05
---

# Known issues and unfinished

As of 2026-12-05. Feature-by-feature test history: [[Match Mode Feature Status]]. What is on: [[State of the Build]].

**The big one:** nothing has been played by real players in a real server. Every test so far was in Studio, by script, with bots, or by Pavel alone.

## Bugs and risks

- `Raid.TestStartTrophies` is 0 (set 2026-12-05, security audit).
- Solved 2026-12-05: the "rbxassetid://203785492 Asset type does not match" line in Studio is the Rojo plugin's notification sound. Not in the place; harmless.
- MatchEnd analytics always says "Late" in Studio, and for the first player of a fresh live server (the first match starts before they load).
- The movement check (`Config.AntiCheat`) only logs during the quiet test (`Mode = "Log"`): a too-fast bird is not put back. In "Correct" it lets a hop of up to one second of top speed (about 150 studs) through after standing still, and cannot stop steady flight just under the top speed. A cheating client still draws itself where it likes; the server decides on its own held position ([[Security audit]]).
- HUD icon packs without a licence file are in use; confirm terms or replace before launch.
- Requiring server modules from Studio's command bar makes second copies and has broken bots mid-test. Use a temporary Script ([[Run the tests]]).
- Rojo has dropped its connection in several sessions without a clear sign ([[Fix Rojo sync]]).
- Decrees: Big heads and Tiny humans do not touch the Bread Lady or the exterminator (they are not HumanService humans). A Tiny snacker's snack stays at full-size height above them. If everyone in the menu is Ready the break can end before the winner's 8 s are up; a late pick then goes to waste (the random roll already ran); cards still open when the next match starts are closed, and none are sent once it has started. An admin who moves a Powers slider during Power hour loses that change at the whistle (the decree puts back the value from before it). Big heads does not grow the small flock pigeons drawn behind each bird.
- Hats: a snacker's sun hat sits just under the snack they hold. Bots never take or pick up hats, so Mad Hatter needs players. A hat on a pigeon follows the Head part, which may tilt with the head-bob animation on the server's copy only. Hats are lost on respawn (a new body). The admin's hat steppers apply at once, the on/off from the next match.
- Leak check (30-min soak, 2026-12-05): instances, parts, script memory and the client Lua heap stay flat, but Studio's "Signals" memory tag rose 17.2 -> 23.9 MB (about 0.25 MB a minute during matches, flat between them). In Studio the tag counts the whole process (server, client and Studio together), so it is not pinned to our code. Check the server's Signals line in the F9 console (Memory, Server) during the quiet test; if it climbs there too, it is ours.
- Performance: low detail and the caps were measured in Studio only; nothing has run on a real phone. Server data is about 35 KB/s per client (bots, humans, loot moving); not reduced. A player Detail setting exists (2026-12-05); the admin force still beats it.
- Leaving the server: a player who leaves mid-grab, mid-eat or while carrying with others is now cleaned up (their hold on every item ends; the partner keeps carrying). DataStore failures were not injected (ProfileStore retries; see [[Security audit]]).
- Champion in the album counts bots (first overall). Stories store the victim's display name.

## Tested only by script or with bots (never hand-played)

- Snack powers (feel of rocket steering, burp radius, bubble).
- Cravings (is x3 worth chasing; bubble readable at 60 studs).
- Funny feed (are the lines funny; hawk, net and burp lines seen only through FeedService directly).
- Named pigeon toasts.
- Player settings: look speed and invert were checked by a scripted camera turn (invert turned +0.1 rad into -0.1), volumes by the SoundGroup values; nobody has felt them with a real mouse or thumb. An unsaved profile was not tested (same code path).
- First minute (mid-air start) for a real new player.
- Saving and the album end to end with a real chick match (a hatched bird after a real bank).
- Decrees: the winner's tap, toasts, icon and every decree's start and undo were tested by script; never hand-played. The pick was sent by script, not by a real tap.
- Hats: swoop, stack, sixth refused, knock and pickup, payout, switch off: tested by script (positions and calls, not a flown swoop). Never hand-played: is the swoop distance fair, is 15 Crumbs a hat worth it.
- Purchases: no real product exists (Ids 0); ProcessReceipt tested by script only.
- Awards: Master Thief; insurance and move nest in match mode; seagull's calm-opening hold.
- Hold bar and Grab hold ring during a real press; swat-warning disc by eye; raid pointer.

## Never tested on a real phone

- The whole HUD at phone size. The emulator check (2026-12-05, iPhone 7 and iPad) found no overlapping round buttons and every target 44 px or more, but nothing has been tapped by a thumb: the Eat button (now left of Squawk), the feed against toasts, the countdown, the menu, album, settings and rap sheet. The action buttons sit inside the dynamic move-stick's frame (its frame covers the bottom-left half of the screen; the HUD is above it, so taps land): check a thumb on the stick never presses Upgrades or Lock.
- Flap and Squawk: their square hit boxes overlap by 7 x 7 px at the corners, outside both drawn circles (the circles are 16 px apart). Roblox does not clip taps to UICorner, so a tap in that corner goes to one of them.
- The settings panel's dim covers the screen, so the move stick does not work while it is open mid-match.
- Shop tabs and price buttons are 30 px tall at the smallest phone (120 and 141 px wide); every other menu, panel and HUD target is 44 px or more. Raising them needs the tab column to scroll: left for a real-phone check.
- Not checked at phone size (2026-12-05): the results screen with the bird reveal, its ALBUM and Settings buttons (a 4-second test match counts as sat out, so no results showed). The numbers say it fits; check after a real chick-mode match.
- In Studio, switching the emulated device during a play test leaves Upgrades and Lock placed for the old move-stick ring (HudClient remembers the ring per screen size before Roblox moves it). A fresh start lays them out right.

## Never tested with two real players

- Carrying one item together (combined Lift) in a real server with lag.
- Pecking, raids and revenge between two people.
- Feast for All shared bonus, trails and squawks seen by another player (a bot stood in).
- Late joining a running match.

## Unfinished

- Bird collection: placeholder bird art; Shinies saved as 0 and earned nowhere; no screen shows lifetime Stats.
- "Longer lock" upgrade: not built. Skill tree: off. Weekly quests: off.
- Species have no looks or abilities.
- Art: see [[Placeholders]].
