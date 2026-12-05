---
tags: [build, analytics]
updated: 2026-12-05
---

# Analytics events

Every call goes through `ServerScriptService.FlockHeist.Analytics` (see [[Architecture]] "How analytics works"). Switch: `Config.Analytics.Enabled`. In Studio nothing is sent: each event prints `[FlockHeist] Analytics ...` and shows in the admin panel's Analytics tab (last 20). No names, chat or other personal data are in any event.

Where to see them: Creator Hub → your experience → **Analytics**. Funnel steps: **Funnels → Onboarding**. Custom events: **Custom Events** (pick the event, then break down by Custom Field 1/2/3). Use **View Events** on those pages to check events arrive; charts fill about 24 hours after the first event.

## Onboarding funnel (LogOnboardingFunnelStepEvent)

Each step once per player ever, always in order (a step reached early waits for the ones before it). The profile keeps the highest step logged (`Analytics.Funnel`). Players who finished the guide before 2026-12-05 are left out.

| Step | Name | Fires when |
| --- | --- | --- |
| 1 | Joined | Their profile loads |
| 2 | Took control in the air | First flap, dive or boost input while flying (client reports it) |
| 3 | First bank | First item banked (the start fry counts) |
| 4 | First park grab | First grab of food from the park (not the start fry, not a trophy) |
| 5 | Second bank | Second item banked |
| 6 | Finished first match | Present at a final whistle |
| 7 | Started second match | Spawned into a match after step 6 |
| 8 | Came back on a later day | Loaded on a later UTC day than their first join |

## Custom events (LogCustomEvent)

| Event | Value | Fields | Fires when |
| --- | --- | --- | --- |
| anticheat_breach | 1 | 1: AntiCheat mode (Log or Correct) | A movement breach, at most one per player per `AntiCheat.LogEverySeconds` (AntiCheat). No name sent |
| power_used | 1 | 1: power name (Burp, Rocket, Bubble) | A player eats a power food (PowerService) |
| first_upgrade | 1 | none | First stat upgrade bought (once ever) |
| first_raid_done | 1 | none | First raid completed (once ever) |
| first_time_raided | 1 | none | Their nest raided for the first time (once ever) |
| first_album_open | 1 | none | First time the ALBUM opens (once ever) |
| MatchEnd | score | 1: "Chick on/off / Phone, Tablet, PC, Console" · 2: "Place 1, 2, 3, 4-6, 7+ / Start or Late" · 3: "Raids 0-3+ / Raided 0-3+" | Each real player at the final whistle. Place is overall, bots included |
| LeftEarly | match minute (1-10) | 1: "Raided just before" or not (30 s) · 2: "Chick on/off" | A player leaves the park while a match runs |

Roblox reads only three custom fields per event, so MatchEnd packs two facts in each. Nothing was dropped: all fields together make 1,280 value combinations (limit 8,000). The score bucket is the event's value (the dashboard shows its distribution) rather than a field.

## Limits (Roblox docs, checked 2026-12-05)

- One onboarding funnel per experience (it counts toward the 10-funnel limit); up to 100 steps; repeated steps are ignored; logging a step skips-completes earlier ones (we never do).
- 100 custom event names; 3 custom fields (CustomField01-03), string values; 8,000 unique field combinations.
- Rate: 120 + 20 × CCU requests per minute per server. We send a few per player per match.
- Server only; Studio and unpublished games record nothing.
