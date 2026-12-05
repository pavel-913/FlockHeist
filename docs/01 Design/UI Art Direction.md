---
tags: [design, ui, art-direction]
status: draft, waiting on Pavel
updated: 2026-12-04
---

# UI Art Direction: "Crumb Caper"

Phase 1 of the game UI brief of 4 December 2026 (research, art direction and design system; no screens yet). It **builds on** the approved [[UI Design Spec]] and [[UI Polish Spec v2]] (Version D) and does not replace them: the HUD rules, the compass and the colour meanings stay. What is new is a stronger menu identity, a display font, a signature shape, event colours, rarity and motion rules.

Style board: `art/ui-direction/style-board.html` (open it in a browser).

## 1. What the game has to say

A 10-minute free-for-all where small birds steal, bank, raid and grow. The UI has to say **mischief** (we are thieves, but cheeky ones), **race** (who's winning, how long is left), **growth** (my flock is getting bigger) and **risk** (someone is after me or my nest). Audience 9 to 15, Mild.

## 2. What we take from the references

| Reference | Principle we take | What we do with it |
| --- | --- | --- |
| Brawl Stars | Lobby = the character, big and alive, centre stage. PLAY is the largest, warmest thing, bottom right under the thumb. Everything else is small round buttons on the edges | Bird and flock centre-left on a rooftop ledge; gold PLAY bottom right; edges hold small buttons |
| Hole.io | Score race readable in one glance: short list, a crown on the leader in the world and on the list, a timer, nothing else | Standings pill top right (top 3 + You), the crown above the leader's bird and on the compass |
| Crowd City | Growth shown in the world, not in a number | The recruited flock flies behind you; no "flock size" counter on the HUD |
| Sky: Children of the Light | Energy as a light arc near the character, hidden when full | The stamina arc beside the bird (already built) |
| Untitled Goose Game, Sea of Thieves | The world is the inventory: you see what you carry | Loot is held in the beak; the only HUD hint is the Drop button showing that food |
| Fortnite, Splatoon, Mario Kart | One short line for a phase change, colour does half the work, a final-minute switch in tone | One banner at a time, each event owns a colour; the last minute turns the timer red and pulses it |
| Fall Guys, Stumble Guys | Fast intro and results, big podium, "next" straight away | 3 s intro card, podium with only as many blocks as players, Next match always visible |
| Flee the Facility, Dead by Daylight | Roles read from the colour of the screen edge and one icon | A red edge glow when something hunts you; a cage icon over caught birds |
| Jailbreak | Server-wide robbery alerts as a short feed line with a name | The event feed: "SkyBandit raided Pip's nest", one line, 6 s |

Caveat: I could not open current screenshots of these games in this session; the principles above are well-known patterns and should be checked against real screenshots before Phase 2 if we copy any layout detail.

## 3. The direction

**"Crumb Caper": a sunny park heist drawn in ink and sticker paper.** The world is warm and daylight; the UI looks like stickers, bakery tickets and tape slapped on a lamp post by cheeky birds. It is ours because it comes from the birds and the snacks, not from a hero shooter.

Three signatures, used sparingly so they stay special:

1. **The bite.** Hero panels and the PLAY button have one corner bitten out (a round notch), as if a bird took a peck. Only on hero elements: PLAY, the results card, the selected bird card.
2. **Pigeon neck sheen.** The teal-to-violet shine on a pigeon's neck is our brand accent: selection glow, premium and Epic items, the pass, menu highlights. No other game in our references owns it.
3. **Tape and tilt.** Event banners and announcements are strips of tape, tilted 2 to 4 degrees. Calm UI is never tilted; only moments are.

### Two languages (from the brief, kept from Version D)

| | Gameplay HUD: "quiet" | Menus: "chunky" |
| --- | --- | --- |
| Surfaces | Dark ink pills at about 55%, no lip | Cream paper panels, ink outline, hard shadow |
| Buttons | Round, dark, coloured rings; only Grab/Drop is solid gold | Lipped, chunky, PLAY gold and bitten |
| Motion | Fades and small pops only | Bounces, squash, confetti, feathers |
| Fonts | Fredoka only | Luckiest Guy headlines + Fredoka |
| Tilt | Never (except event tape banners) | Hero titles and tags may tilt |

## 4. Design system

### Colour

Existing tokens keep their names and meanings ([[UI Design Spec]] section 2). New ones are marked.

| Token | Hex | Use |
| --- | --- | --- |
| Ink (Charcoal) | `#1E1E24` | Outlines, text, HUD pills |
| Paper (Cream) | `#FFF4E0` | Menu panels, secondary buttons |
| Crumb Gold (Yellow) | `#F5B323`, lip `#D98312` | Tap me, you, PLAY, progress |
| Danger Red | `#D03A2F`, lip `#96231B` | Danger only |
| Income Green | `#4FAE8E`, lip `#316874` | Income, success, protected |
| Stamina Blue | `#6FB3FF` | Stamina |
| Grey | `#B9B4A8`, lip `#8F8A7F` | Disabled, cooling down |
| **Slate** (new) | `#3B3D5A`, deep `#24253A` | Menu background, the pigeon's body colour |
| **Sheen** (new) | `#22B8A5` to `#8B5CF6` | Brand accent, selection glow, Epic, the pass |
| **Sky** (new) | `#9ED8FF` to `#FFE6B8` | Menu sky behind the bird |

Event colours (new): **Hawk Attack** red `#D03A2F` with ink, **Pest Control** caution lime `#C6E03A` with ink stripes, **Golden Hour** sunset `#FFC23D` to `#FF7A3D`, **Bread Lady** cream with green, **Rainstorm** blue `#4A8BD8`.

Rarity (new, for birds and cosmetics; loot keeps Shiny, Golden, Rainbow): Common grey `#B9B4A8`, Rare blue `#3F8CFF`, Epic Sheen, Legendary gold with a moving sheen.

### Type

| Role | Font | Size (phone points) |
| --- | --- | --- |
| Display: PLAY, VICTORY, countdown, event names | **Luckiest Guy** (new; in Roblox's font list) with a 3 px ink stroke | 32 to 72, menus and moments only |
| Numbers: score, timer, rank | Fredoka Bold, ink stroke | 18 to 24 |
| Labels, toasts | Fredoka Bold | 14 |
| Body | Fredoka | 12 |

Keep the existing sizes 12, 14, 18, 24 for the HUD; display sizes are menu-only.

### Shape and depth

- Corners: 8 chips, 12 buttons and tiles, 16 panels, full for round buttons (unchanged).
- Outline: 3 px ink on menu elements, none on HUD pills (a thin light rim only).
- **Shadow: hard, not blurred**, ink at 35%, 4 px down. It reads as a sticker and is cheap in Roblox (an offset frame).
- **Lip = pressable** (unchanged). Nothing else gets a lip.

### Icons

Filled, white or cream with a 2 px ink outline and one accent colour, rounded ends, drawn to the same 24-point grid. The Zxgly pack icons still have no licence; the new set should be drawn for us.

### Motion

| Moment | Motion | Time |
| --- | --- | --- |
| Button press | Squash to 0.92, release with overshoot to 1.06, settle | 80 ms down, 180 ms up |
| Panel in | Drop 24 points with back-out | 250 ms |
| Banner | Slam in from 1.2 scale, 2 px shake, hold, slide out | 300 ms in, 2 s hold |
| Number change | Pop 1.15 and count up | 300 ms |
| Reward | Feather and crumb burst, icons fly to their counter | 600 ms |
| Countdown | Each digit punches in at 1.5 scale and shrinks | 1 s each |
| HUD in calm play | Fade only, no bounce | 150 ms |

Rules: nothing over 800 ms except the podium; motion never blocks a tap; respect a reduced-motion setting later.

## 5. Layout decisions

- **Landscape everywhere.** Roblox phones play landscape and switching orientation between menu and match would jar.
- Safe areas: 12 points from the edges plus the notch inset; keep clear of Roblox's top-left buttons, the move stick bottom left and the jump/flap area bottom right (as in v2).
- Touch targets 44 points minimum, Flap 72.

## 6. Gaps between the brief and the game

| The brief asks | The game today | Suggestion |
| --- | --- | --- |
| A "Bird Heist" UI | The game is Flock Heist | Use Flock Heist |
| A top-five leaderboard on the HUD | Approved: top 3 + You, tap for the full list | Keep the approved one (quieter); the results screen shows the top 5 |
| Hunter and Prey roles, rescue | No role mode. The Hawk and Pest Control hunt birds; Pest Control cages a bird for `CageSeconds`, nobody can free it | Treat "Hunter" as the Hawk or Pest Control targeting you and "Prey" as the crown holder with the bounty. A rescue (peck the cage open) is a new mechanic: Pavel decides |
| Battle pass, social, bird collection in the lobby | Menu has Play, Bird, Skills, Shop; species and collar exist; a cosmetic pass is in [[Monetization]] only | Show them as buttons; the pass and social are mock-ups until designed |
| React + TypeScript prototype | No web toolchain in this project | See section 7 |

## 7. Open question: how to build the prototype

1. **One HTML file, no build step** (recommended): a landscape phone frame with all nine screens, the same tokens, real timers and buttons. Nothing to install; then port the approved look into `UIStyle.luau`.
2. React + TypeScript with Vite: a new tool in the project (needs Pavel's OK), more setup, same result on screen.
3. Skip the web prototype and build Phase 2 straight in Studio.

Related: [[UI Design Spec]], [[UI Polish Spec v2]], [[Match Mode Design]], [[Vision and Pillars]]
