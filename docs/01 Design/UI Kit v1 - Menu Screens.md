# UI Kit v1: Menu Screens (Bird, Shop, Skills, Quests)

Written 4 December 2026; the Shop was redesigned the same day as one scrolling page (section 5). Continues [[UI Kit v1 - Assets and Build Guide]]: same style, same pieces, same text sizes. Content rules come from [[Menu and Skill Tree Skeleton]] and [[Match Mode Design]].

Claude Code can't read this project. Save a copy in the vault (`docs/01 Design/`) before building.

---

## 1. What was decided

1. **Four separate screens, not one panel with tabs.** Bird, Shop, Skills and Quests each open as their own full screen from their own button on the main menu, and each has a Back button. This replaces the single tabbed menu in the current build.
2. **The Shop is one scrolling page with jump tabs.** Every category is a section on the same page. Scroll down through them, or tap a tab to jump.
3. **Weekly quests are added** next to the daily ones, with a weekly chest for finishing all three. This is new design and its numbers are placeholders (section 7).
4. **Quests still pay automatically.** Nothing to claim, so nothing to miss.

**Mockup files** (from the chat of 4 December; keep copies in `art/ui-prototype/`):

- `Flock Heist screen - Bird select.jpg`
- `Flock Heist screen - Shop v2 (phone view).jpg`
- `Flock Heist screen - Shop v2 (full scroll).jpg`
- `Flock Heist screen - Skills.jpg`
- `Flock Heist screen - Quests.jpg`

`Flock Heist screen - Shop.jpg` is the first Shop layout and is superseded.

---

## 2. Status

| Step | Status |
| --- | --- |
| Bird, Skills and Quests mockups | Done |
| Shop v2 mockup: scrolling page, nine sections | Done |
| New art pieces generated in ForgeGUI | Done: 38 pieces (section 8) |
| New pieces published to Roblox | Done on 4 December 2026: 38 pieces, IDs in section 8 |
| Screens built in Roblox | All five steps done: navigation, shared header, Back (`glyph_back`); Quests; Bird select; Skills; Shop (Featured, Birds and Collars for sale; the other seven sections shown as "Coming later" previews) |
| Next-match reminder on these screens (section 3) | Built in step 1: chip in the header and "The match is on" toast |
| Weekly quests in the game | Built behind `Config.WeeklyQuests.Enabled`, off. Placeholder quests and numbers (section 7) |
| The features behind most shop sections | Not built (section 5) |

---

## 3. How the screens connect

| From the main menu | Opens |
| --- | --- |
| Bird button, or a tap on the profile | Bird select |
| Shop button | Shop |
| Skills button | Skills |
| Daily quests panel | Quests |

- **Back** returns to the main menu. PLAY and READY live only on the main menu.
- **Next-match reminder (to add):** a player inside one of these screens can miss the match start. Show a small "Next match 0:20" chip in the header of every screen, and when the match starts show one toast, "The match is on", that takes them back to the main menu when tapped. This is not in the mockups. (Built as the chip only: Pavel removed the toast and the chip's "The match is on" text on 4 December 2026; the chip hides while a match runs.)
- These screens open from the menu at any time, a running match too: a bird in the menu is not in the match. Changed on 4 December 2026 from "never during a match", which locked a player who joined mid-match out of them for the whole match. See [[Decisions]].

### Shared header

Design units at 844 x 390, as in the main guide.

| Element | Piece | Position and size |
| --- | --- | --- |
| Back | `btn_navy` + `glyph_back` 24 | To the right of Roblox's buttons, top 4, 50 x 46 |
| Title | Text 24, white with outline | 10 to the right of Back |
| Feathers | `btn_navy` + `icon_feather` 22 + count 18 | Right 12, top 4, 104 x 46. No "+" |
| Background | The menu scene, blurred, under a navy shade of about 50% (about 30% on Bird select) | Full screen |

Content starts at top 60 and runs to bottom 12.

---

## 4. Bird select

| Element | Piece | Position and size |
| --- | --- | --- |
| Species list | Five `btn_navy` cards: portrait 40, name 14, status 12 | Left 56, 190 x 56 each, tops 60, 122, 184, 246, 308 |
| Preview | The bird's real 3D model on a perch. The mockup shows a portrait as a stand-in | Centre, between the list and the panel |
| Name and tagline | Text 24 and 14 | Under the preview |
| Detail panel | `panel_navy` | Left 572, top 60, 260 x 318 |
| Main button | 46 high, at the bottom of the panel | See states below |

**Card status line:** "Selected" in yellow, "Owned" in green, or a small padlock with the Feather price. The card being viewed gets a yellow outline.

**Detail panel, top to bottom:** PLAYSTYLE label; one strength (green up arrow) and one weakness (grey down arrow), from the sidegrade table in Match Mode Design; COLLAR label and collar swatches, the equipped one in a yellow box; for a locked bird, "Feathers to unlock" with a bar and "Earn N more by playing matches and quests".

**Main button states:**

| Bird is | Button |
| --- | --- |
| Locked, not enough Feathers | `btn_navy`, dimmed: padlock, "UNLOCK", price |
| Locked, enough Feathers | `btn_yellow`: "UNLOCK", price |
| Owned, not selected | `btn_yellow`: "SELECT" |
| Selected | `btn_green`, not pressable: "SELECTED" |

**To settle:** collars belong to the player, not to one species, so the collar row may read better on owned birds only. The mockup shows it on a locked bird.

---

## 5. Shop (v2: one scrolling page)

### Layout

| Element | Piece | Position and size |
| --- | --- | --- |
| Fairness line | Text 12: "Cosmetics only. Nothing here makes you stronger." | In the header, after the title |
| Jump tabs | Nine tabs down the left: icon 18 and label 12. The current one is `btn_yellow`, the others `btn_navy` | Left 56, top 58, 120 x 32 each, gap 4 |
| Scrolling page | A ScrollingFrame that scrolls up and down | Left 186, top 58, 646 x 320 |
| Scroll bar | Thin lavender bar | Right edge of the page, 5 wide |
| Section header | Icon 22, title 18, a thin line, then an optional note or bundle button on the right | 30 high |
| Item card | `panel_navy`, art 58, name 14, price button 30 high | 152 x 126, four per row, gap 8 |
| Wide card | `panel_gold` (featured) or `panel_navy`: art 92 on the left; tag, title 18, two lines of text 12 and the price button on the right | 312 x 126, the width of two cards |
| Tag | `tag_teal` with dark text 12: "NEW", "FOR THE WHOLE SERVER", "COMING LATER" | Top-left corner of a card, 20 high |
| Bundle button | Small `btn_yellow`, text 12: "All 4 · R$ 149" | Right end of a section header, 26 high |

The tabs sit on the left because nine don't fit across the top of a phone, and a side column stays under the left thumb while the right thumb scrolls.

### How it behaves

- One page holds every section, top to bottom, in the tab order.
- Tapping a tab scrolls smoothly to that section (about 0.3 s).
- While scrolling by hand, the highlighted tab follows the section at the top of the view.
- Opening the Shop always starts at Featured.
- **A section with no items is hidden, and so is its tab.**

### Price button

| Case | Look |
| --- | --- |
| Robux item | `btn_yellow`, Roblox's own Robux symbol and the price. The mockup writes "R$" |
| Feather item, enough Feathers | `btn_yellow`, `icon_feather` and the price |
| Feather item, not enough | `btn_navy`, dimmed |
| Owned | `badge_owned` 17 and green text "Owned" or "Equipped", no button |

Yellow on this screen marks every item the player can buy now. This is the one exception to "one yellow button per screen".

### Sections

All items, names and prices are placeholders.

| Tab | Section | Items in the mockup | Paid with |
| --- | --- | --- | --- |
| Featured | FEATURED | Feast for All as a wide gold card, then two "NEW" items | Mixed |
| Skins | BIRD SKINS | Gentleman, Pirate, Chef, Astronaut. Bundle: all four | Robux |
| Collars | COLLARS | Red, Blue, Green, Pink, White, Gold, Violet, Rainbow | Feathers |
| Squawks | SQUAWKS | Honk, Squeaky duck, Party blower, Opera. Bundle: all four | Robux |
| Trails | FLIGHT TRAILS | Sparkle, Bubbles, Confetti, Rainbow | Mixed |
| Flock | FLOCK LOOKS | Party hats, Shades, Tiny crowns | Robux |
| Nests | NEST THEMES | Classic (owned), Picnic, Disco, Golden | Mixed |
| Poses | VICTORY POSES | Dance, Flex, Bow | Mixed |
| Server | FOR THE WHOLE SERVER | Feast for All; Server Festival marked "coming later" | Robux |

### What exists and what doesn't

**The shop can only sell what the game can show.** Each section needs its feature built first.

| Section | Feature behind it | Status |
| --- | --- | --- |
| Collars | One cosmetic slot with collar colours | Built as a skeleton |
| Feast for All | XP and Feathers bonus for the server | In soft-launch scope, not built |
| Bird skins | A skin slot on the bird model | In soft-launch scope as one pack, not built |
| Squawks | Custom squawk sounds | In soft-launch scope as one pack, not built |
| Flight trails | A trail behind the flying bird | Not designed |
| Flock looks | Accessories on recruited pigeons | Not designed |
| Nest themes | Swappable nest models | Not designed |
| Victory poses | Podium animations | Not designed |
| Server Festival | A festival match | Planned for later |

**Suggested soft-launch shop:** Featured, Skins, Collars, Squawks and Server. The other four tabs stay hidden until their features exist.

### Rules that stand

- Feathers are never sold, and nothing in the shop changes a match.
- **Collars use one white image tinted in code** (`item_collar` with `ImageColor3`; a UIGradient for Rainbow), so a new colour needs no new art.
- Robux buttons use Roblox's own purchase prompt. The shop never handles payment itself.

---

## 6. Skills

| Element | Piece | Position and size |
| --- | --- | --- |
| Branch rows | Four rows, 78 apart, first at top 62 | |
| Branch label | Branch icon 44, name 14, "N of 5" 12 | Left 56 |
| Nodes | Round frames 46 (the fifth is 56), centres 76 apart starting at 214 from the left | On a track line 6 thick |
| Detail panel | `panel_navy` | Left 582, top 60, 250 x 318 |
| LEARN | `btn_yellow`, 48 high, "LEARN" 18 and "1 point" 12 | Bottom of the panel |
| Reset | Text 12, underlined: "Reset all skills (free)" | Under LEARN |

**Node states**, all built from frames with rings, no images except the padlock and star:

| State | Look |
| --- | --- |
| Owned | Filled in the branch colour, white ring, dark tick. The track behind it takes the branch colour |
| Can learn now | Navy, yellow ring, its number in yellow |
| Being viewed | The same, plus a soft yellow glow |
| Locked | Navy, faint lavender ring, small `glyph_lock` |
| Fifth node | Bigger, shows `icon_star`; grey until it can be learned |

**Branch colours:** Thief `#9B6BFF`, Guardian `#22B8A5`, Hauler `#FF8A3D`, Explorer `#6FB3FF`.

**Detail panel, top to bottom:** "SKILL POINTS" with the free count; one line on points spent; the viewed node's branch icon, name 18 and "Thief · 3 of 5"; its effect in one sentence, text 14; the next node's name.

Node names and effects come from Config.Skills. The 17-character effect lines fit the HUD; this panel has room for a full sentence, so add a longer description field.

---

## 7. Quests

| Element | Piece | Position and size |
| --- | --- | --- |
| Daily panel | `panel_navy` | Left 56, top 60, 382 x 318 |
| Weekly panel | `panel_navy` | Left 450, top 60, 382 x 318 |
| Panel header | Icon 22, title 18, "New quests in ..." 12 on the right | |
| Quest row | Icon 36, text 14, count 12, progress bar, reward 14 with `icon_feather` 16 | About 64 high, three per panel |
| Done row | Dimmed, green bar, "Done" with a tick, "Paid" in place of the reward | |
| Daily footer | Text 12: "Rewards are paid the moment a quest is done. Nothing to claim, nothing to miss." | Under a divider |
| Weekly chest | `icon_chest` 50, "Weekly chest" in yellow 14, "N / 3 quests" 12, bar, reward | Under a divider |

### Weekly quests: proposal

| Item | Proposal | Status |
| --- | --- | --- |
| How many | Three a week | To confirm |
| Reward | 100 Feathers each | Placeholder |
| Weekly chest | 150 Feathers for finishing all three | Placeholder; could be a cosmetic instead |
| Reset | Monday 00:00 UTC, the same moment for everyone | To confirm |
| Examples | Finish 15 matches; raid 25 nests; reach the podium 5 times | Placeholders |
| Daily, for comparison | Three a day, 20 Feathers each | Placeholder, as built |

**Check before building:** with these numbers quests give up to about 870 Feathers a week, against about 46 from one decent match. A first species at 300 would come inside the first week mostly from quests. Decide whether that is the pace you want, then set the species prices and the shop's Feather prices to match.

**Sizing rule:** a weekly quest should be reachable in about four evenings of play, so a player who misses three days can still finish.

---

## 8. New art pieces

Made in Pavel's ForgeGUI account (the artifact is `mcp-artifact:<job id>:0`). On 4 December 2026 each piece was cropped to its art and published to Roblox as an image owned by Pavel's account (user 1006087597); all passed moderation. Use the number as `rbxassetid://<Roblox image>`.

- Icons and portraits: cropped to the art, padded square, saved at 256 x 256 with the art centred.
- `panel_gold` and `tag_teal`: cropped to the art, then halved.

### Bird, Skills, Quests and the shared header

| Name | Use | ForgeGUI job | Roblox image |
| --- | --- | --- | --- |
| `species_seagull` | Bird select portrait | `90cd1d37-ab3d-48b3-a798-752db1a90369` | 96112768370705 |
| `species_crow` | Bird select portrait | `5cb45731-2052-4817-955e-39b76549e3a5` | 82440771059965 |
| `species_goose` | Bird select portrait | `1b0a6e7e-36d7-427a-bb52-a37cb3b5e620` | 83509501745806 |
| `species_magpie` | Bird select portrait | `2240f7c8-d06a-47f9-8933-62ebea4424d1` | 119541299521299 |
| `branch_thief` | Skills | `7ac05b2d-4eac-4eba-b51e-0849cdd5a932` | 122425185277413 |
| `branch_guardian` | Skills | `3831ff78-27d5-44aa-8e13-373a6c8a6ac7` | 96754223745250 |
| `branch_hauler` | Skills | `48be25cb-df1d-4e7c-b74f-b0b14fce7159` | 100141737661107 |
| `branch_explorer` | Skills | `a5b61f13-f52a-4786-ba8e-d47a8f691350` | 93566835246458 |
| `icon_chest` | Quests: weekly chest | `0be47dd2-8ead-4900-bd56-c78f64ac6973` | 99389505961362 |
| `glyph_back` | Back button on every screen | `04a32ff9-c00b-4e84-bd59-ca1739b33a2d` | 75374749030777 |

The Pigeon portrait is `icon_bird` from the main guide.

### Shop elements

| Name | Use | ForgeGUI job | Roblox image |
| --- | --- | --- | --- |
| `panel_gold` | Featured wide card. Stretchable, like `panel_navy` | `d4b08ba7-29db-4f99-8406-9caa888fce69` | 117790888889318 |
| `tag_teal` | Corner tags: "NEW", "FOR THE WHOLE SERVER" | `541df803-fd2b-4999-9651-6a97bd6b2b0f` | 88979091806645 |
| `badge_owned` | Green tick beside "Owned" and "Equipped" | `b9cf0bbb-386f-49b3-87dc-dd11e7665e74` | 118128842865435 |

- `panel_gold`: uploaded at 795 x 312. SliceCenter `Rect.new(62, 62, 733, 250)`: insets of 62, half the 124 of the source.
- `tag_teal`: uploaded at 682 x 217. The notch on the right starts near x 600. SliceCenter `Rect.new(24, 30, 592, 187)` keeps the notch out of the stretch; still keep text clear of the last fifth.
- Check both stored sizes in Studio before setting SliceCenter, as was done for the first kit pieces.
- Tabs, price buttons and bundle buttons reuse `btn_yellow` and `btn_navy` at small sizes.

### Shop items

| Section | Name | ForgeGUI job | Roblox image |
| --- | --- | --- | --- |
| Server | `item_feast` | `19af80b2-5e92-440a-b1b8-f07eeeed5a80` | 118288831979646 |
| Server | `item_festival` | `1c44612a-97dd-4d3f-a7c0-ab64dd45c6ca` | 116768517312466 |
| Skins | `skin_gentleman` (first made as the Fancy Birds pack) | `51bf61fe-811e-41b8-a35f-69af8273e796` | 112188637127686 |
| Skins | `skin_pirate` | `7bec022e-0072-4aae-a8d9-427c56602f41` | 101452995855789 |
| Skins | `skin_chef` | `8bd553e5-5bf5-4125-b508-d2f5377468a0` | 128477474236902 |
| Skins | `skin_astronaut` | `2992a93b-607c-4b46-81ae-16785876805d` | 136075773898845 |
| Collars | `item_collar` (white, tinted in code) | `275402d3-f3a0-4b4f-b3ec-9eecb05eda6d` | 112613373516919 |
| Squawks | `item_squawkpack` (section icon) | `86f81c96-1367-404f-96b2-9a7556aa9e68` | 92848381142249 |
| Squawks | `squawk_horn` | `711fc771-70ac-4030-a081-cee9d54a3ee3` | 76392837897563 |
| Squawks | `squawk_duck` | `acf91926-cff3-4736-9afa-3fc6b5e3f36c` | 71605223988477 |
| Squawks | `squawk_blower` | `65c75cef-4d98-412c-baf1-590fc6e15d43` | 115046643787098 |
| Squawks | `squawk_opera` | `ee53d886-9dcf-49f8-80ba-044083a4df0e` | 90872246726179 |
| Trails | `trail_sparkle` | `08ec90a6-1ec7-4e49-b93e-0eb51bc630b9` | 137213073854217 |
| Trails | `trail_rainbow` | `17f845be-f6d8-468e-91ab-0afb7161313a` | 107051857118761 |
| Trails | `trail_bubbles` | `8c395564-af63-4cc8-b95b-dc175b4dc02d` | 78980635880485 |
| Trails | `trail_confetti` | `4f62cbdb-abc3-4afb-ab0f-136e3c431646` | 103706367780741 |
| Flock | `flock_hats` | `2fb33c84-e618-478f-bd1e-dae13c14069d` | 123323503838772 |
| Flock | `flock_shades` | `adbd19a4-9078-4e20-92d2-1a521c1da698` | 127315795554763 |
| Flock | `flock_crowns` | `e53b7c25-66c7-4248-a5fa-3c011a13657d` | 75435605456488 |
| Nests | `nest_picnic` | `514b69a2-890d-4196-ab5d-94392017ea61` | 139111795505710 |
| Nests | `nest_disco` | `ad547cd0-790f-4a95-8115-ce7ab26485af` | 101701940849819 |
| Nests | `nest_gold` | `36af6e15-30bc-4569-b540-3a5e94940ac4` | 133513672796483 |
| Poses | `pose_dance` | `fb1afef7-31da-43d6-b75e-b617bb2e5fbb` | 97436077367698 |
| Poses | `pose_flex` | `0efaa3ad-3bbf-4437-bd00-5afda909bc25` | 99548217639760 |
| Poses | `pose_bow` | `c6caee42-abfc-4435-95b8-5b478358b9ef` | 87410515524452 |

The Classic nest is `icon_nest` from the main guide. These are shop pictures only: the skins, trails, nests and poses still need their real models, effects and animations.

---

## 9. Open questions

| Question | How to settle it |
| --- | --- |
| Which shop sections ship at soft launch? | Suggested: Featured, Skins, Collars, Squawks, Server. Pavel's call |
| Single items or packs for skins and squawks? | The mockup shows both: single prices and an "all four" bundle. Pick one model before setting prices |
| Should the collar row show on locked birds? | Simplest is owned birds only |
| Do skill nodes need their own icons, or are numbers enough? | Friend test: can testers tell nodes apart from the detail panel alone |
| Weekly quest numbers, species prices and Feather prices in the shop | Set together, after real match scores from the friend test |
| Is the weekly chest Feathers or a cosmetic? | A cosmetic is a stronger reason to finish, but needs art each week |
| Species, the skill tree and daily quests are outside the soft-launch scope | Decide whether the scope changes, or whether these screens ship later |

---

## 10. Prompt for Claude Code

Use after the new pieces are in Roblox and their IDs are added to section 8.

```
Split the menu into separate screens, following
docs/01 Design/UI Kit v1 - Menu Screens.md and the style and pieces in
docs/01 Design/UI Kit v1 - Assets and Build Guide.md. The "screen" mockups in
art/ui-prototype/ are the visual target.

Do it in this order, and stop after each step so I can look:

1. Navigation. The main menu's Bird, Shop and Skills buttons and the Daily quests
   panel each open their own full screen with the shared header and a Back button
   (section 3). Remove the old tab bar. Add the next-match chip to the header and the
   "The match is on" toast.
2. Quests screen (section 7) with the daily quests that already exist. Build the
   weekly panel behind a Config switch, off by default, with placeholder quests.
3. Bird select (section 4), using the species and collars already in Config.
4. Skills (section 6), using Config.Skills. Add a longer description field per node.
5. Shop (section 5): one ScrollingFrame with a section per category and the jump
   tabs on the left. Sections and items come from Config.Shop. A section with no
   items is hidden together with its tab. Tapping a tab tweens the scroll to its
   section; scrolling by hand moves the highlighted tab. Robux buttons stay disabled
   until products exist.

Rules:
- Same rules as the main guide: text is always a TextLabel; colours, sizes and asset
  IDs live in Config or the UI style module.
- Keep every existing behaviour: skills reset rules, server-owned purchases, quests
  paid automatically.
- Only list shop items whose feature exists in the game. Don't build trails, flock
  looks, nest themes or victory poses as part of this task.
- Weekly quests need saving and a weekly reset on the server. Tell me your plan for
  that before writing it.
- These screens never open during a match.

After each step give me emulator screenshots at 844 x 390, 667 x 375 and a tablet,
what you built differently from the guide and why, and what you could not check.
```
