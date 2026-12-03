# UI Polish Spec v2

Written 2 December 2026; status updated after the batch 1 build (2 December) and the agent-team build (3 December, section 6). Replaces UI Polish Spec v1. **Where this conflicts with the [[UI Design Spec]], this doc wins.** It gets folded into the UI Design Spec once it looks right on a real phone.

Goal: a clean, modern HUD that still feels like a Roblox game kids want to play: calm while flying, juicy in the moments that matter.

---

## 1. How we got here

1. **UI review** (vault note "UI Review 2026-12-02"): no shared grid (margins of 8, 11, 13 and 190 px), the timer 81 px off centre, a tiny minimap, unclear icons, floating PC key letters, and elements colliding.
2. **v1** fixed the grid and sizes but kept the minimap and the button row.
3. **Pavel's redesign:** replace the minimap with a compass and move the ranking to the right.
4. **Gemini mockups,** 2 December 2026:
   - A first colourful version: too big and loud.
   - A clean, minimal version modelled on Assassin's Creed and Ghost of Tsushima: approved for layout, but too plain for kids.
   - Version C, "popular Roblox game": great moments (raid banner, "+25" pop), but square, brightly filled buttons covered too much and competed with the yellow Drop.
   - **Version D, the mix: approved.** C's top bar, banners and pops on the clean version's round buttons with coloured rings.

---

## 2. Tokens

All in design units, scaled by the existing UIScale.

| Token | Values |
| --- | --- |
| Edge margin | 12 everywhere. The top-left group sits 12 right of Roblox's top-bar buttons, using the real inset |
| Spacing | 4, 8, 12, 16, 24 only |
| Corner radius | 8 chips, rows, plates; 12 buttons and tiles; 16 panels; full circle for round buttons and pills |
| Text size | 12, 14, 18, 24 only; nothing under 12. Reward pops are the one exception (see section 3) |
| Font | Fredoka, bold for numbers and labels |
| Icons | White, bold and simple, one style |

---

## 3. Style (Version D)

**Two layers, as in the UI Design Spec:** the HUD uses dark pills; menus (Upgrades, results, the between-matches menu) keep the chunky cream panels.

**Top bar: dark pills.** Score (with income and the heat dots), the Order Up line, the timer and the standings all sit on the same dark translucent pill: charcoal at about 55%, fully rounded, a thin light outline, white bold text with a thin dark outline. The event feed uses the same pill, one line each.

**Action buttons: round, dark, with coloured rings.**

| Button | Ring | Fill |
| --- | --- | --- |
| Flap | Blue, thickest, largest button | Dark translucent |
| Peck | Orange | Dark translucent |
| Squawk | Purple | Dark translucent |
| Grab / Drop | None | **Solid yellow, the only filled button.** Drop shows the carried food's icon |
| Upgrades | None | Dark translucent, white double chevron |
| Lock | Teal, filling as it recharges; dimmed with a small house icon when too far from your nest | Dark translucent, white padlock |

Blue on Flap matches the blue stamina arc: flapping is what spends stamina.

**Moments:**
- **Danger banner:** a dark pill with a red outline and a red warning icon, top centre under the compass: "SkyBandit is raiding your nest!" while it happens. The compass's house marker flashes red at the same time. **One message per theft:** the banner names the raider and is tappable to track the trophy.
- **Reward pop:** when loot banks on landing, a golden bold number ("+25") with sparkles rises from the nest and flies into the score. This is the normal bank feedback; a toast is added only when Order Up multiplied the bank.
- Other toasts use the same pill, outlined yellow for rewards or plain for hints.

**Colour meanings:** yellow means you or "tap me", red danger, green income, blue stamina. Each action button's ring colour is its identity only.

**Labels** under buttons show only during a player's first match.

---

## 4. Layout

### Top (phone and PC)

| Zone | Contents |
| --- | --- |
| Top left | Score pill: score with the golden crumb icon, income in green, the heat dots. Under it, the Order Up pill: food icon, "x3", seconds left |
| Top centre | **The compass:** a thin line with ticks and N, E, S, W, turning with the camera. Markers float on it. The toast, banner or final countdown sits under it |
| Top right | The timer pill, and under it the standings pill: top 3 with a crown on first, plus "You" in yellow as a 4th row when you're lower. Tap or click to open the full list. The admin gear under it, admins only (PC too) |
| Centre | A small dot crosshair. Stamina as a thin blue arc beside the bird, hidden when full |

**Compass markers:** your nest (house with its distance; flashes red while raided), loose rares (star), the leader (crown), the active world event (hawk or bread), a tracked stolen trophy (with distance), a scattered flock, the nearest food during a player's first match, and the Treasure nose item for players with that skill. Markers outside the compass's range are pinned to its ends. **The compass is the only direction system:** no minimap, no edge arrows.

**Distance** shows in metres, converted from studs (1 stud = 0.28 m, rounded to 5): the far side of the park is about 200 m, which feels right for a park.

### Heat dots

In the score pill. None below 20 heat; 1 grey from 20; 2 yellow at Wary (40); 3 red and pulsing at Wanted (70). Details in [[Difficulty - Heat, Reach and Bots]].

### PC bottom

- **Chat stays bottom left**, and nothing else goes there. **The chat window's width is limited so it ends before the keycap row** on narrower screens.
- **One row of key prompts centred at the bottom:** round keycaps with a label: Space Flap, E Grab, Q Squawk, R Peck, then U Upgrades and L Lock. Keycaps take the same ring colours as the phone buttons.
- Grab's keycap is yellow when something is grabbable. Lock shows its state as a ring: ready, active, recharging, too far from your nest. Upgrades shows spendable Crumbs and is hidden in WildPigeons mode.
- No touch buttons on PC.

### Phone bottom

- **Bottom left:** the move stick, then Upgrades and Lock as 44 round buttons to its right.
- **Bottom right, an arc for the thumb:** Flap 72 in the corner; Grab/Drop, Squawk and Peck 52 around it.

### Chat and the score

- **PC:** chat lives bottom left, so the score keeps the top left.
- **Phone:** while chat is open, the score group fades out; it fades back when chat closes. Roblox may not report the newer chat window; if the fade doesn't happen on a real phone, that's why.

### Everywhere

- Every group 12 from the edges; bottom elements on one line.

---

## 5. Menus

- **Upgrades panel:** height fits its content, at most 70% of the screen; 480 wide on PC. The close button inside the header, top right.
- **Results:** one centred group, 12 from the edges on phone and 48 on PC. The podium shows only as many places as there are players; each bird on its block, name plate under it. Rewards on the right, its top aligned with the tallest block. Next match centred 16 below both, never overlapping. Roblox's touch controls hidden while results show.
- Menus keep the cream panels (section 3); they are not restyled into dark pills.

---

## 6. Status

Layout approved 2 December 2026 from the clean Gemini mockups; style approved from Version D. Measurements, screenshots and Claude Code's notes are in the vault note "UI Review 2026-12-02".

### Built

| Part | Cloud version | Notes |
| --- | --- | --- |
| Version D style: dark pills, ring colours, solid yellow Grab/Drop, danger toast, reward pop | 164 | |
| Top bar layout: score, Order Up and feed top left; timer and standings top right | 176 (commit `c08d37b`) | |
| Phone thumb arc; Upgrades and Lock right of the stick | 176 | |
| PC keycap row, chat bottom left | 176 | Grab's keycap turns yellow when E would do something |
| First-match labels | 164 | |
| **Compass** replacing the minimap and the nest, raid and trophy edge arrows; countdown under the compass | 179 (commit `b8c61ba`) | Size and distance label were the ui agent's guesses |
| Timer and standings on the right margin; admin gear under the standings | 179 | |
| Lock dimmed when too far from the nest | 179 | |
| Phone: score fades while chat is open | 179 | May not trigger with Roblox's newer chat window |
| Heat dots in the score pill | 179 | |
| Raid banner "<name> is raiding your nest!" while it happens | 179 | |

Scripted tests and the Studio device emulator only. **Not yet checked on a real phone.**

### Built differently from the spec

| Spec | What exists | Why |
| --- | --- | --- |
| Smooth ring arcs | Rings are 40 dots | Roblox UI has no arc stroke |
| Icons as art | Icons are drawn from GUI frames. The beak reads least well | Real images need uploads to the Roblox account |
| Phone Upgrades close button at touch size | 26 points, under the 44-point target | The panel must end above the move stick |

### Still to build (decisions of 3 December, section 7)

- Distance in metres instead of studs.
- Heat dots: 1 grey from 20 heat.
- The house icon on the dimmed Lock.
- The food hint and Treasure nose as compass markers; remove their remaining arrows.
- One message per theft: merge "stolen! Tap to track" into the raid banner.
- The event feed in the dark HUD pill.
- PC: limit the chat width so it never overlaps the keycap row (about 35 px at 1280 x 720).

### Still to do after that

The real-phone check (compass, distance label, button reach, chat fade, heat dots), a two-player check (raid banner, countdown position), then fold this spec into the UI Design Spec.

---

## 7. Decisions from the agent-team build (3 December 2026)

| Question | Decision |
| --- | --- |
| Compass size, distance label | Keep the size until the phone check. Distance in metres, converted (section 4) |
| Heat dots at Wary | 1 grey from 20, 2 yellow at Wary, 3 red at Wanted, so rising heat shows early |
| Dimmed Lock | Dimmed plus a small house icon |
| Bank toast only with Order Up | Yes: the "+N" pop is the normal feedback |
| Admin gear on PC | Fine: admins only |
| Upgrades panel, results, feed in Version D | Menus keep the cream panels; the feed uses the dark HUD pill |
| Food hint and Treasure nose arrows | Become compass markers; no arrows anywhere |
| Two red messages for one theft | One message: the raid banner names the raider and is tappable to track the trophy |
| PC chat overlapping the Flap keycap on narrow screens | Limit the chat window's width |

**Side note for the art decision:** the Gemini mockups drew the pigeon in a faceted low-poly style and it read well from behind at flight distance; faceted was confirmed on 3 December.
