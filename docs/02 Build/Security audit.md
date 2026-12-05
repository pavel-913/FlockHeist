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
