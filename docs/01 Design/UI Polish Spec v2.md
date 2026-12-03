# UI Polish Spec v2

Written 2 December 2026; status updated the same evening after the batch 1 build (section 6). Replaces UI Polish Spec v1. **Where this conflicts with the [[UI Design Spec]], this doc wins.** It gets folded into the UI Design Spec once it is built and looks right on a real phone.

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

**Top bar: dark pills.** Score (with income), the Order Up line, the timer and the standings all sit on the same dark translucent pill: charcoal at about 55%, fully rounded, a thin light outline, white bold text with a thin dark outline. One style across the whole top bar.

**Action buttons: round, dark, with coloured rings.**

| Button | Ring | Fill |
| --- | --- | --- |
| Flap | Blue, thickest, largest button | Dark translucent |
| Peck | Orange | Dark translucent |
| Squawk | Purple | Dark translucent |
| Grab / Drop | None | **Solid yellow, the only filled button.** Drop shows the carried food's icon |
| Upgrades | None | Dark translucent, white double chevron |
| Lock | Teal, filling as it recharges; the state rings from section 4 | Dark translucent, white padlock |

Blue on Flap matches the blue stamina arc: flapping is what spends stamina.

**Moments:**
- **Danger banner:** a dark pill with a red outline and a red warning icon, top centre under the compass. "SkyBandit is raiding your nest!" The compass's house marker flashes red at the same time.
- **Reward pop:** when loot banks on landing, a golden bold number ("+25") with sparkles rises from the nest and flies into the score along a sparkle trail. About 1.5 times the height of the timer digits.
- Other toasts (rewards, hints) use the same pill as the danger banner, outlined yellow or plain.

**Colour meanings (unchanged):** yellow means you or "tap me", red danger, green income, blue stamina. Each action button's ring colour is its identity only.

**Labels** under buttons (Upgrades, Lock, Peck, Squawk, Flap, Grab/Drop) show only during a player's first match.

---

## 4. Layout

### Top (phone and PC)

| Zone | Contents |
| --- | --- |
| Top left | Score pill: score with the golden crumb icon, income "+12/s" in green under it. Under it, the Order Up pill: food icon, "x3", seconds left |
| Top centre | **The compass:** a thin line with ticks and N, E, S, W, turning with the camera. Markers float on it. The toast or banner sits under it |
| Top right | The timer pill, and under it the standings pill: top 3 with a crown on first, plus "You" in yellow as a 4th row when you're lower. Tap or click to open the full list |
| Centre | A small dot crosshair. Stamina as a thin blue arc beside the bird, hidden when full |

**Compass markers:** your nest (house with its distance; flashes red while raided), loose rares (star), the leader (crown), the active world event (hawk or bread), a tracked stolen trophy (with distance), a scattered flock. Markers outside the compass's range are pinned to its ends. **The compass replaces both the minimap and the edge pointers.**

### PC bottom

- **Chat stays bottom left**, and nothing else goes there.
- **One row of key prompts centred at the bottom:** round keycaps with a label: Space Flap, E Grab, Q Squawk, R Peck, then U Upgrades and L Lock. Keycaps take the same ring colours as the phone buttons.
- Grab's keycap is yellow when something is grabbable. Lock shows its state as a ring: ready, active, recharging, too far from your nest. Upgrades shows spendable Crumbs and is hidden in WildPigeons mode.
- No touch buttons on PC.

### Phone bottom

- **Bottom left:** the move stick, then Upgrades and Lock as 44 round buttons to its right.
- **Bottom right, an arc for the thumb:** Flap 72 in the corner; Grab/Drop, Squawk and Peck 52 around it.

### Chat and the score

- **PC:** chat lives bottom left, so the score keeps the top left.
- **Phone:** chat is closed until the player taps Roblox's chat button, then opens over the top left. **While chat is open, the score group fades out; it fades back when chat closes.**

### Everywhere

- The admin gear only for admins, small, under the standings.
- Every group 12 from the edges; bottom elements on one line.

---

## 5. Menus (from v1, unchanged)

- **Upgrades panel:** height fits its content, at most 70% of the screen; 480 wide on PC. The close button inside the header, top right.
- **Results:** one centred group, 12 from the edges on phone and 48 on PC. The podium shows only as many places as there are players; each bird on its block, name plate under it. Rewards on the right, its top aligned with the tallest block. Next match centred 16 below both, never overlapping. Roblox's touch controls hidden while results show.

---

## 6. Status

Layout approved 2 December 2026 from the clean Gemini mockups; style approved from Version D. Measurements, screenshots and Claude Code's notes are in the vault note "UI Review 2026-12-02".

### Built

| Part | Cloud version | Notes |
| --- | --- | --- |
| Version D style: dark pills, ring colours, solid yellow Grab/Drop, danger toast, reward pop | 164 | Style only, on the old layout |
| Top bar layout: score, Order Up and feed top left; timer and standings top right | 176 (commit `c08d37b`) | Standings sit as a column left of the minimap |
| Phone thumb arc; Upgrades and Lock right of the stick | 176 | |
| PC keycap row, chat bottom left | 176 | Grab's keycap turns yellow when E would do something |
| First-match labels | 164 | |

Checked in Studio with the device emulator on PC (1920 x 1080) and phone (812 x 375). **Not yet checked on a real phone.**

### Built differently from the spec

| Spec | What exists | Why |
| --- | --- | --- |
| "SkyBandit is raiding your nest!" while it happens | "SkyBandit raided you! +9", after the theft | The server has no in-progress raid message |
| Reward pop alongside the bank toast | The pop replaces the "+N Crumbs" toast, so an Order Up's "(x3)" no longer shows at bank time | Both showed at once |
| Compass house marker flashes red | The minimap's house icon flashes on a red disc | No compass yet |
| Smooth ring arcs | Rings are 40 dots | Roblox UI has no arc stroke |
| Icons as art | Icons are drawn from GUI frames. The beak reads least well | Real images need uploads to the Roblox account |
| Phone Upgrades close button at touch size | 26 points, under the 44-point target | The panel must end above the move stick |

### Not built

- The compass. The minimap and the edge pointers are still in place.
- Lock's "too far from your nest" state.
- The Upgrades panel and results restyle (section 5), the event feed and the minimap keep the old look.
- Phone: the score group fading while chat is open.

### Open, waiting for a decision

| Issue | Detail |
| --- | --- |
| PC chat overlaps the Flap keycap on narrow screens | About 35 px at 1280 x 720, only when chat has messages, on screens narrower than about 1330 px |
| Phone nest pointer can sit under Flap's ring | When pinned to the right edge. Goes away when the compass replaces the pointers |

### Still to do after the build

The real-phone check, then fold this spec into the UI Design Spec.

**Side note for the art decision:** the Gemini mockups drew the pigeon in a faceted low-poly style and it read well from behind at flight distance. That's one data point for the faceted direction over KayKit.
