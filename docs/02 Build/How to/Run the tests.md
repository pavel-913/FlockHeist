---
tags: [build, how-to, test]
updated: 2026-12-05
---

# Run the tests

There is no unit-test runner. Testing is three layers: self-checks that run at every server start, a bot soak, and hand-play. Run 1 and 2 after every change; 3 before publishing.

## 1. Self-checks (every start)

`Config.luau`, `UIStyle.luau`, `AlbumService.luau` and others end with `assert(...)` or `selfCheck(...)` lines that test their own maths (boost curve, album hatch, every food has an album kind, every power food exists, layout spacing...).

1. In Studio press **Play** (F5).
2. Open **View → Output**.
3. **Pass:** no red lines and no orange lines that start with `[FlockHeist]` or contain `self-check`. Grey `[FlockHeist]` prints are normal.
4. **Fail:** a red `... self-check` error names the file and line. Fix the Config entry it complains about.

## 2. Bot soak (about 11 minutes)

The script is `tools/Soak.server.luau` (not synced into the game).

1. Open the file and set the two things at the top: `SOAK_SECONDS` (600 = one full match) and the `SWITCHES` list (which Config switches to turn on for the soak). **As shipped it soaks chick mode** (with cravings, powers, feed and names); remove the `Chick` line to soak what goes live with chick mode off. Powers are best switched with the admin Powers tab, not this list (the list skips the Eat button's attribute).
2. In Studio press **Play** and wait until the park loads.
3. On the **Test** tab click **Current: Client** so it reads **Current: Server**. In the Explorer right-click **ServerStorage → Insert Object → Script** (ServerStorage: a Script there does not run yet).
4. Paste the whole file into the new Script, then drag the Script into **ServerScriptService**. It starts there; within a second the Output shows `[Soak] restarting the match with the soak switches`. No such line: delete it and try again.
   - Do **not** paste it into the command bar: the command bar gets its own copies of the modules and breaks the running game.
5. Wait. It ends the current match, plays one match with your switches, then prints:

```
[FlockHeist] Log: chick mode, 4 raids, leader at 5:00 Beaky, won
[FlockHeist] Log #1 Beaky: score 412, banked ...
[Soak] PASS errors 0, warnings 0, banks 61, raids 4, pecks 30, stuck 1 (6 bots)
```

**Pass:** `PASS` (no error or warning from our scripts), banks above about 30 per 10 minutes with 6 bots, stuck under about 5. Last results are in [[State of the Build]] and the newest session log.
**Fail:** the `[Soak] error:` lines above the summary say which script and line.

**Leak check:** set `SAMPLE_SECONDS = 60` and `SOAK_SECONDS = 1800` (three matches). Every minute it prints `[Soak] sample`: instances, workspace parts, memory (with the Script and Signals tags; Signals stands in for the connection count, which Roblox does not expose), server heartbeat time, data sent (KB/s, all clients) and Guard failures. Instances and Signals should rise and fall with each match, not climb from match to match. Guard failures above 0 mean a step failed and was skipped: the `failed, the match carries on` warning names it.

Also scroll the Output for red lines from client scripts (`StarterPlayerScripts`): the soak only counts server lines.

## 3. Feature checks and hand-play

- [[Playtest Checklist]] lists what to see in a playtest; tick only what you saw work.
- Admin panel (F2, or the hammer on phone; anyone in Studio): end the match, shorten it, start events, give powers, toggle modes. Each How-to note ends with its own check.
- Two real players: Studio **Test → Clients and Servers → 2 players → Start**. Real phones: publish to a private test and join from the phone.

## Studio via a coding assistant

An assistant with the Roblox Studio MCP can do step 2 itself: start play, then run Luau in the **Server** datamodel that creates a `Script` in ServerScriptService with the soak file as its `Source`, then read the console after 11 minutes.
