---
tags: [build, how-to]
---

# Add a feed line

The funny feed is `Config.Feed` (FeedService). See [[Architecture]] "How the funny feed works".

## A new variant for an existing event

1. Open `src/ReplicatedStorage/FlockHeist/Config.luau`, find `Config.Feed.Lines`.
2. Add a string to the event's list. Keep 3 to 5 variants per event (a self-check at the end of Config fails otherwise).
3. Use only the fields that event fills: `{A}` and `{B}` are bird names, `{food}` a lower-case food name, `{rarity}` a lower-case rarity label. A field the event does not fill stays as written, braces and all.
4. Keep it Mild: short, no gore, no crude jokes, nobody hurt.

## A new event

1. Add `NewEvent = { "...", "...", "..." }` to `Config.Feed.Lines`.
2. Where it happens on the server, call `FeedService.post("NewEvent", { A = bird.DisplayName, ... })`. Names come from `DisplayName` (players and bots); never pass text a player typed.
3. `post` returns false while the feed is off. If the event already had a plain feed line, send that with `FeedService.line(text)` in that case, so switching off changes nothing.
4. Playtest: the line shows top right under the timer, and bursts are held to one line per `GapSeconds`.
