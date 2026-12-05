# One-Week Build Sprint

Written 5 December 2026. Pavel has Claude for about one more week and wants to build as much as possible in that time. Builds on [[Soft Launch Scope and Update Plan]] and [[Chick Mode Design]].

**Status:** a plan, not yet started. The order below is my recommendation. Each session's prompt gets written once the report from the one before it is in.

---

## 1. The idea behind the order

**Spend the week on what only Claude can do, which is code.** Art, playtests, tuning from Config, Roblox paperwork and publishing can all happen after the week ends.

That gives three rules:

1. **Everything goes behind a Config switch,** with an admin panel toggle. Decisions can then be made by playtest later, with no code changes.
2. **Soft launch code comes before toys.** Saving, the first minute, analytics and purchases can't be added later without help, and the game can't launch without them.
3. **Build frameworks, not single features.** A framework for powers, cravings, decrees and hats lets new content be added later by copying a Config entry.

**What this changes from earlier advice:** the friend test no longer gates the build. Build both versions this week, and let the test choose between them afterwards.

---

## 2. The sessions

About one session a day, each ending in a hand-play. Sizes are guesses.

| # | Session | What gets built | Why now |
| --- | --- | --- | --- |
| 1 | **Chick mode** | The switch, the plate, eat timers, the placeholder chick, logging in both modes. Prompt is in [[Chick Mode Design]], section 10 | The big bet. Everything after builds on it |
| 2 | **Snack powers** | An Eat button, a power framework, and three powers: soda burp, chilli rocket, gum bubble. Two new grey-box foods | Makes food differ. Later powers become Config entries |
| 3 | **Cravings** | Each chick craves a food that is in the park now; craved food counts triple. Replaces Order Up when chick mode is on | Gives players different targets at the same moment |
| 4 | **Saving and the collection** | Finish saving. At match end the chick grows up into a bird you keep, shaped by what it ate. A simple album list | The reason to return. Needs code that can't be added later |
| 5 | **First minute and analytics** | Start mid-heist. The funnel events from the soft launch plan | Two soft launch must-haves |
| 6 | **Menu and purchases** | Play, Bird and Shop menu. The three products wired up with placeholder art | Soft launch must-haves |
| 7 | **Cheap toys** | Hats to steal and stack, named pigeons (Kevin), funny feed verbs, a decree framework with six decrees | High fun per hour, and the decree framework feeds weekly drops |
| 8 | **Handover** | See section 3 | Makes the game tunable and extendable without Claude |

**If the week runs short, cut from the bottom of this list upwards, but never cut session 8.** Sessions 4, 5 and 6 are the ones the soft launch can't do without.

**If chick mode feels wrong in the first hand-play,** sessions 2, 5, 6, 7 and 8 still apply to the current mode. Session 3 is dropped and session 4 becomes Bird Level and level rewards, as in the soft launch plan.

---

## 3. The handover session

The last session makes the project usable without Claude.

| Item | What it is |
| --- | --- |
| Admin panel | A toggle for every switch and a slider for every number that playtests are likely to change |
| Tuning guide | A note in the vault: each Config value, what it does, a safe range, and the symptom that says to change it |
| How-to notes | Step by step, with a template for each: add a food, add a snack power, add a decree, add a hat, add a bot name, add a collectible bird |
| Test scripts | One command for the scripted tests and one for a bot soak, with what a pass looks like |
| State of the build | What is built, what is behind which switch, what is unfinished, known bugs |
| Clean commit | Everything committed and synced to the Team Create place |

---

## 4. Things to do yourself, in parallel

These don't need Claude Code and shouldn't wait.

- **Copy the project docs into the vault.** These planning docs live in the Claude project. Put a copy of each in `docs/` so you still have them if project access ends. Claude Code can do the copying if you export them.
- **Phone test** on a real device, as soon as session 1 is hand-played.
- **Friend test** whenever friends are free: one match in each mode. It no longer blocks the build.
- **Two-factor authentication** and the under-16 fee check from the soft launch plan.

---

## 5. Risks of building this fast

| Risk | How to limit it |
| --- | --- |
| A week of features nobody has playtested | Every feature has a switch, and all start off except the one being tested |
| Bugs pile up between sessions | Each session ends with the scripted tests, a bot soak and a hand-play before the next starts |
| Usage limits on Claude Code | Use the agent team only for sessions that split cleanly between mechanics and UI. Small ones run as a single session |
| Code that is hard to change later | The handover session, and the rule that every number lives in Config |
| Building the wrong thing | Section 2 says what survives if chick mode is dropped |

---

## 6. How to run it

1. Paste the session's prompt into Claude Code.
2. Hand-play the result.
3. Bring the report and your impressions back to this project.
4. The next prompt gets written from what the report says.
