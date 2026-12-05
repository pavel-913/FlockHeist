---
tags: [build, security]
updated: 2026-12-05
---

# Security audit (2026-12-05)

Before strangers play. How the guard works: [[Architecture]] "How anti-cheat works". Switch: `Config.AntiCheat`.

## Every client-to-server remote

Every one below now goes through `AntiCheat.connect` (a per-player, per-remote rate limit, `Config.AntiCheat.Rates`). Server-to-client remotes (Notify, Swatted, Jolt, RaidAlert, RevengeMark, MatchResults, Feed, Countdown, Progress) take nothing from a client.

| Remote | Who may fire | What the server checks | What a cheater could do before | Fixed |
| --- | --- | --- | --- | --- |
| Drop (reason) | Any player | Only "Crash" means anything (costs the sender their own slices) | Spam (harmless) | Rate limit |
| Squawk | Any player | Human.SquawkCooldown | Nothing beyond the cooldown | Rate limit |
| Peck | Any player | Cooldown, dizzy, has a body, server positions after the wind-up | Peck on the results screen; peck from a teleported spot | Rate limit, match running, movement verify |
| LockNest | Nest owner | Lock off (Raid night), recharge, near own nest (server position) | Lock from a teleported spot | Rate limit, movement verify |
| BuyStat (stat) | Any player | Known stat name, profile loaded, Crumbs enough, max level | Buy between matches with leftover Crumbs | Rate limit, match running |
| UpgradesPanel (open) | Any player | Boolean, match running; match report timing only | Nothing | Rate limit |
| Menu (action, id) | Any player | Profile loaded; actions only while InMenu; ids looked up in Config lists; Feathers and ownership checked server-side | Buy or reset skill nodes while the tree is off (saved, no effect) | Rate limit; skill actions refused while `Skills.Enabled` is false |
| Eat | Carrier | Powers on, carrying alone a power food (not a trophy), not dizzy or caged | Eat (burp) from a teleported spot | Rate limit, movement verify |
| Decree (id) | The current winner | Open offer for this player, in time, id one of the dealt cards | Nothing | Rate limit |
| Analytics (what, value) | Any player | String; known words; device from a fixed list; shop_open cooldown | Spam funnel step 2 (logged once ever) | Rate limit |
| Admin (RemoteFunction) | Admins (`Admin.UserIds`; anyone in Studio) | `Config.isAdmin` on every call; each action in pcall; logged | Nothing (non-admins get "Not an admin") | Rate limit |

Not remotes but client-driven:

| Path | What the server checks | Before | Fixed |
| --- | --- | --- | --- |
| Grab (ProximityPrompt) | Server distance (GrabDistance + size + `AntiCheat.ReachSlack`), dizzy, raid locks | Grab right after a teleport | Movement verify; the +4 slack moved to Config |
| Bank (landing on own nest) | Server: grounded, within Raid.NestRadius of own nest | Teleport to the nest and bank | Movement verify on the bird that landed |
| Hat swoop and pickup | Server: speed between 25 and 200 studs/s, path distance | Teleport hops under 200 studs | Movement verify |
| Flight (character position) | Nothing before | Fly at any speed, teleport | Movement check (below) |

## Profiles (B5)

Nothing a client sends can add XP, Feathers, a cosmetic or a feast token:

- XP and Feathers come only from `ProgressService.reward` at the whistle (server scores), quests and admin actions.
- Menu buys spend Feathers the profile already has (`buy` checks `Price` and the balance); passes need real ownership (`ShopService.canUse`).
- Feast tokens come only from `ProcessReceipt` (Roblox calls it) and the admin.
- The Analytics remote writes only the profile's funnel step and once-flags, which change nothing in the game.
- Admin actions that grant (Give XP, Feathers, Grant test bird, Unlock all, pretend ownership) check `Config.isAdmin` first.

## Movement check (B3)

See [[Architecture]] "How anti-cheat works". Tested in Studio by driving the root from the client:

- Legal: 95 studs/s (the dive cap) for 4 s: 381 studs, no breach.
- Speed hack: 300 studs/s for 4 s: the server let 260 studs through (one second of budget), then held the bird there and logged one breach line and one `anticheat_breach` event. The cheating client still drew itself elsewhere; every server decision used the held position.
- Teleport of 300 studs from standing: about 220 studs got through, the rest was pulled back.
- A rocket dive (209 studs/s for 2.9 s, then slowing at FlyLook.Drag for 6 s): 1714 studs, no breach. The allowance after a rocket or espresso ends falls no faster than Drag (reviewer find).

Without the switch (`AntiCheat.Enabled = false`): no rate limits, no movement check, and the three new state checks (Peck and BuyStat only in a running match, skill buys only with the tree on) are off too, so the game is exactly as before.

What it does not catch: a hop up to one second of top speed (about 150 studs) after standing still, and steady flight just under the top speed. It cannot see what the client draws.

## Admin (B4)

- `AdminService.run` checks `Config.isAdmin` before anything; the chat commands check it too.
- The panel GUI (`ServerStorage.FlockHeistAdminGui`) is cloned only into admins' PlayerGui. Other players get the AdminClient script (all StarterPlayerScripts are public) but it waits forever for a GUI that never comes, so no button shows.
- `Admin.UserIds` holds one id (Pavel). In Studio everyone is admin; in a live server only that id.

## Crashes and edge cases (Part C)

| Case | How tested | Result | Changed |
| --- | --- | --- | --- |
| Leave mid-grab (holding the grab key) | A bot held the grab on all 8 guarded items, then left | **Failed before:** it stayed in every item's Holders, so guards could chase a bird that was gone. After: 8 → 0 | CargoService's leave handler ends every hold |
| Leave mid-eat | A bot ate a Chilli (rocket on) and left in the same frame | No error; the power stopped with the bird | none |
| Leave while carrying with another bird | Two bots on one Donut, one left | The other kept carrying | none |
| Leave while choosing a decree | The Studio player got the cards and was kicked | No error; the offer cleared (DecreeService) | none |
| Leave on the final whistle | `endNow` and a bot leaving in the same frame | Results and the next match ran | none |
| Leave during the first-minute air start | Replay queued, then kicked (and the 2026-12-05 first-minute test: kicked 18 s in) | No error; LeftEarly logged | none |
| An error in one step stops the match | Read: the match loop was one `while true` with no protection; one error ended matches for the server's life. Same for Order Up, cravings, hats; a failing cargo/human/bot stopped every item after it that frame | Not provoked on purpose | Guard (below) |
| 1 player, no bots | Bots off, the Studio player flying, 60 s | No error, Guard failures 0 | none |
| 8 birds | 7 bots and the player, 90 s | No error, heartbeat peak 1.8 ms | none |
| Shutdown | Stopping the playtest (BindToClose) | No ProfileStore error; sessions end with a save | none |
| Save errors | Read ProfileStore: every call retried with backoff 1 s doubling to 20 s, session lock against duplicates, warns `DataStore API error` | Not provoked (Studio cannot fake DataStore errors without editing ProfileStore) | none |

### 30-minute soak (C5)

`tools/Soak.server.luau` with `SAMPLE_SECONDS`, 2026-12-05: 5 bots and the Studio player, 3 matches, chick mode, cravings, powers, feed, names, hats, decrees (Big heads, Tiny humans) and anti-cheat on. **PASS:** 0 errors, 0 warnings, 220 banks, 22 raids, 5 pecks, 2 stuck, Guard failures 0.

| | Start (0 s) | Middle (900 s) | End (1800 s) |
| --- | --- | --- | --- |
| Instances (Stats) | 59,779 | 59,876 | 60,219 |
| Workspace parts | 906 | 947 | 1,036 |
| Memory, Studio process | 2,080 MB | 2,170 MB | 2,097 MB |
| Script memory | 285.2 MB | 285.2 MB | 285.2 MB |
| Signals memory | 17.2 MB | 20.0 MB | 23.9 MB |
| Server heartbeat | 0.57 ms | 1.15 ms | 0.78 ms |
| Sent by the server (one client) | 28 KB/s | 35 KB/s | 32 KB/s |

Instances and parts rise during a match (loot, chicks, events) and fall back after each whistle (59,800 and 59,752 at the two break samples). The Signals tag kept climbing during matches and not between them; in Studio it counts the whole process, so it is listed in [[Known issues and unfinished]] to check on a live server.

## Performance (Part D)

Measured 2026-12-05 in Studio: the Studio player and 6 bots (7 birds), every switch on. Studio runs server and client on one PC, so these are relative numbers; a phone will be slower.

**Server:** heartbeat 2.05 ms average, 2.6 ms peak over 20 s; sends about 35 KB/s to the one client; 59,910 instances, 933 workspace parts. The 30-minute soak: 0.5 to 1.7 ms, 28 to 35 KB/s.
**Client (late in a match):** 1,293 workspace parts, 1,122 shadow casters (677 of them smaller than 4 studs), 20 flock pigeons on screen (240 parts and 180 joints posed every frame; the most possible is 8 per bird, 56 pigeons and 672 parts), 14 particle emitters at 30 to 55 particles/s (rain adds 600/s), 0 trails (bots wear none), 22 billboards, about 13 attribute changes a second reaching the client (Heat, QuirkText, Step, bot Debug*).

| # | Cost | Before | After (`Config.Performance`) |
| --- | --- | --- | --- |
| 1 | Shadows from small parts | 1,122 casters, 677 small | Flock pigeons never cast shadows. Low detail: 796 -> 430 casters, small 366 -> 0 |
| 2 | Flock pigeons posed every frame | up to 56 pigeons, 672 parts, all casting shadows | None drawn beyond 220 studs; low detail: 3 per bird, none beyond 110 studs (at most 21) |
| 3 | Data from the server | about 35 KB/s per client (moving bots, humans, cargo) | Not changed (see below) |
| 4 | Particles | 55/s; rain 600/s | Low detail: x0.4 (55 -> 22/s; rain 240/s) |
| 5 | Per-frame client work (hat wobble, labels, HUD) and trails | every hat wobbles at any distance; trails always draw | Hats wobble within 80 studs (40 in low detail); trails off beyond 180 studs, none in low detail. Labels and HUD loops not changed |

Low detail turns on by itself on a touch device without a keyboard. The admin Info tab has Auto, On and Off for everyone in the server; Off and Auto put every Rate and shadow back (tested: 430 -> 798 casters, 22 -> 55/s). A bad value is refused ("Bad value").

**Not fixed, and why:**
- Data sent (3): most of it is the server moving bots, humans and loot. Sending less means fewer bots or a lower physics rate, which changes what the server decides. 35 KB/s is under Roblox's usual 50 KB/s guide; watch it with 8 real players.
- Collisions on small parts: turning them off could change where food lands or what a bird hits (a rule change).
- Bot `Debug*` attributes (about 1.5 changes a second) and the per-frame loops in LabelClient and HudClient: small; changing them is a refactor.
- Real phone numbers: never measured. Needs the F9 console on a phone during the quiet test.
