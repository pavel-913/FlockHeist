---
tags: [build, how-to, analytics]
updated: 2026-12-05
---

# Read the match log and analytics

## The match log (server Output, every match end)

MatchService prints it in both modes. In Studio: **View → Output**. In a live server: **F9** (Developer Console) → **Server** tab (admins only), or Creator Hub → your experience → **Error Report / Logs**.

```
[FlockHeist] Log: chick mode, 3 raids, leader at 5:00 Beaky, won
[FlockHeist] Log #1 Beaky: score 412, banked 380, eaten 412, lost 20, gained 45, raids 2/3, nest avg 1.4, cravings fed 4/9
```

| Field | Meaning |
| --- | --- |
| `chick mode` / `crumbs mode` | Which mode the match ran in |
| `N raids` | Trophies raided into nests, all birds |
| `leader at 5:00` | Who led half-way, and whether they won (a comeback measure) |
| `#1 Beaky` | Final place and name (bots included) |
| `score` | The score that decided the podium |
| `banked` | Crumbs from banking fresh food |
| `eaten` / `earned` | Chick mode: Crumbs the chick swallowed. Crumbs mode: the score |
| `lost` / `gained` | Value of trophies raided out of / into their nest |
| `raids 2/3` | Raids banked / trophies lifted off other nests |
| `nest avg` | Average items resting on their nest (chick mode: food waiting to be eaten) |
| `cravings fed 4/9` | Cravings fed / offered (chick mode with cravings) |

Before it, a longer `[FlockHeist] Report` block lists every bird's Crumbs sources, pigeons and upgrades time.

What to look for: one bird far ahead every match (balance), `nest avg` near 0 in chick mode (nothing to raid), `leader ... won` every time (no comebacks).

## Analytics (live servers only)

Every event and its fields are in [[Analytics events]]. Studio only prints `[FlockHeist] Analytics ...`; the admin panel's Analytics tab shows the last 20.

1. Creator Hub → your experience → **Analytics**.
2. **Funnels → Onboarding**: how many new players reach each of the 8 steps. A big drop between two steps = the guide loses them there.
3. **Custom Events**: pick an event (for example `power_used`, `MatchEnd`), then break down by Custom Field 1/2/3.
4. **View Events** on those pages shows raw events as they arrive; charts fill about 24 hours after the first event.
