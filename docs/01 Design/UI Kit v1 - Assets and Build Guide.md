# UI Kit v1: Assets and Build Guide

Written 4 December 2026; updated the same day with the Roblox asset IDs. Builds on [[UI Polish Spec v2]] (layout, rules, section 8 for the menu style) and [[Menu and Skill Tree Skeleton]] (menu flow). **Where this doc gives a look or an asset, it wins. Where the Polish Spec gives a layout rule, the Polish Spec wins.**

Claude Code can't read this project. Save a copy of this doc in the vault (`docs/01 Design/`) before building.

---

## 1. What was decided

1. **The look comes from image assets, not plain frames.** The HTML prototype in plain frames looked weak next to a ChatGPT mockup. Rebuilt with ForgeGUI art, the same layout looked strong.
2. **Who does what:** ForgeGUI makes the art pieces. Claude writes layout, states and rules, and builds the screens in Roblox from the pieces. The 3D scene behind the menu and results is Pavel's own art.
3. **Three screens are designed:** main menu, match HUD, results. The Upgrades panel waits for the friend test (shop or wild pigeons).
4. **The mockups are targets for the look, not for the scene.** Their backgrounds and birds are generated pictures. In the game they are the real park and the real faceted pigeon.

**Mockup files** (from the chat of 4 December; keep copies in `art/ui-prototype/`):

- `Flock Heist menu - Forge assets test.jpg`
- `Flock Heist HUD - flying with cargo.jpg`
- `Flock Heist HUD - being raided.jpg`
- `Flock Heist results screen.jpg`
- `Flock Heist UI kit v1 - asset sheet.jpg` (every piece as uploaded)

---

## 2. Status

| Step | Status |
| --- | --- |
| Menu, HUD and results mockups | Done, look approved in chat |
| Asset set generated in ForgeGUI | Done: 33 pieces (section 4) |
| Pieces cropped to the art and made smaller | Done |
| Pieces published to Roblox | **Done, 4 December 2026.** 33 images on Pavel's Roblox account (user 1006087597), all approved by Roblox moderation |
| Menu built in Roblox | **Done, 4 December 2026** (cloud version 210). Differences in the session log of that day |
| HUD re-skinned in Roblox | **Done, 4 December 2026** (cloud version 212). Differences in the session log of that day |
| Results re-skinned in Roblox | **Done, 4 December 2026** (cloud version 214). Differences in the session log of that day |
| Slice numbers checked in Studio | **Done:** stored sizes match section 5; UIScale scales the corners, so SliceScale stays as given |
| Real-phone check | Not done |
| Second asset batch (section 8) | Not started |

---

## 3. Style

### Colours

| Token | Value | Use |
| --- | --- | --- |
| Navy | `#222849` | Menu panels and buttons (in the art) |
| Outline | `#B7B3EE` | Thin lavender line on navy pieces |
| Navy lip | `#13172F` | Under navy buttons; also the text outline colour |
| Secondary text | `#C5C8E8` | Small labels on navy |
| Bar track | `#0E1126` | Progress bars |
| Yellow | `#F5B323`, lip `#D98312` | The one primary button per screen; "you" |
| Green | `#4FAE8E`, lip `#316874` | Ready, success, income |
| Red | `#D03A2F` | Danger only |
| HUD pill | Charcoal `#1E1E24` at about 58%, 1 px white line at about 38% | In-flight pills and round buttons |
| Ring colours | Flap `#6FB3FF`, Squawk `#9B6BFF`, Peck `#FF8A3D`, Lock `#22B8A5` | Identity of each action button |

### Rules that carry over

- Yellow means "tap me" or "you". One yellow button per screen.
- Red is for danger only.
- A raised lip means "you can press this". Information panels are flat.
- Feathers are teal to violet, never gold, and never have a "+" beside them.
- Margin 12 from every edge; gaps of 4, 8, 12, 16 or 24; touch targets at least 44.

### Text

All text is live TextLabels in the font the HUD already uses (Fredoka), never baked into images, except the logo, the three medal digits and the "XP" badge.

| Use | Size |
| --- | --- |
| PLAY | 36 (the one display size) |
| Ribbon title, CONTINUE | 24 |
| Button labels, score, timer, reward values, profile name | 18 |
| Panel titles, reward labels, banner text | 14 |
| Small labels, standings rows | 12 |

- On navy and on the world: white text with a `#13172F` outline of about 1.5 (UIStroke).
- On yellow and green buttons: `#1E1E24` text, no outline.
- The mockups used a few in-between sizes (13, 16, 19, 22, 28). Build with the sizes above.

---

## 4. Assets

Use each piece as `rbxassetid://<Roblox ID>`. The uploaded files are cropped to the art. Icons, glyphs, medals, the XP badge and the burst are 256 x 256 with the art centred. All have transparent backgrounds.

The ForgeGUI job is the full-size source, kept in Pavel's ForgeGUI account, for regenerating or resizing.

### Menu

| Name | Use | Roblox ID | ForgeGUI job (source) |
| --- | --- | --- | --- |
| `icon_shop` | Shop button. Also the style reference for all colour icons | `106621794769881` | `276b5d13-77c4-4938-a518-40efd6d98f61` |
| `icon_bird` | Bird button, profile portrait stand-in | `75422316021645` | `d97ed6dc-b586-4fbf-8269-2a85f8e688d4` |
| `icon_skills` | Skills button, "+1 skill point" | `131070254739779` | `04a37c99-6085-4ccb-ba4d-d0d57ac2081e` |
| `icon_records` | Records button, award row | `99111866523054` | `1d44c424-9b20-4db7-be6b-837f5ed23786` |
| `icon_invite` | Invite button | `87768478250087` | `7abf25cb-6e36-4501-8d2f-b815f4620c8a` |
| `icon_settings` | Settings button | `121702999123224` | `d845e760-9fb3-46d5-b70d-f390017ad4e7` |
| `icon_quests` | Daily quests panel, quest row | `82881037305117` | `0b85fe7c-d032-4eb0-9fb2-36e6238192b8` |
| `icon_park` | Match panel (Pigeon Park) | `123002942624634` | `a93f3c02-5275-4a59-9184-ba0a3b2e9e07` |
| `icon_feather` | Feathers currency | `106857715284950` | `b3f5bd1c-a3af-41c4-87df-034302679af1` |
| `logo` | FLOCK HEIST wordmark, 777 x 427 | `133097054304290` | `798a5cfd-81bf-4d76-a97b-b15cc0cad606` (artifact `:0`; `:1` is an unused alternative) |

### Stretchable pieces (9-slice)

| Name | Use | Roblox ID | Uploaded size | ForgeGUI job (source) |
| --- | --- | --- | --- | --- |
| `btn_yellow` | PLAY, CONTINUE, the local player's name plate | `136526921120194` | 765 x 222 | `427b0504-ba92-4d9b-9d57-c5e969d1e901` |
| `btn_green` | READY confirmed | `70482758478055` | 764 x 224 | `4b2567a8-ddfb-4ea2-aacf-089b546c3f12` |
| `btn_navy` | Every navy menu button, profile pill, other players' name plates | `110304532236764` | 760 x 209 | `343c1638-fa77-4f2e-833c-f8d1f150293e` |
| `panel_navy` | Flat information panels (quests, match, rewards) | `132696068152123` | 773 x 286 | `2c9bcc56-1bda-4c39-8a2a-850fe3288c35` |

### HUD

| Name | Use | Roblox ID | ForgeGUI job (source) |
| --- | --- | --- | --- |
| `icon_crumb` | Score, name plates | `125144666908964` | `e035762d-6e89-4519-aeae-4dbb6c430aab` |
| `icon_fries` | Loot: Drop button, Order Up | `96471876901517` | `6d9bc987-0daf-48ee-985c-edb2022378f6` |
| `icon_hotdog` | Loot: Drop button, Order Up | `70900686817525` | `e490e8b7-7340-4b44-87c1-d810e2e3c213` |
| `icon_crown` | Leader: standings, compass | `97698832800095` | `49b5b094-c453-482c-b93e-69447867ef04` |
| `icon_nest` | Compass marker for your nest | `139402522588588` | `00cb8753-d9c2-4f2a-ac61-f9a1a5dddc8f` |
| `icon_star` | Compass marker for rare loot | `83544025040308` | `29dd6eec-19b4-49e9-a569-688de4b32176` |
| `icon_warning` | Danger banner | `77156463028638` | `30fc198c-eace-45f4-869a-de01b80c3125` |
| `glyph_flap` | Flap button (white wing) | `77739317315072` | `d8b82619-d3ee-4f1d-8a57-9246da6dbcfe` |
| `glyph_peck` | Peck button (white bird head) | `139848351261272` | `d3b40675-d41e-4332-a78c-c72f11013afb` |
| `glyph_squawk` | Squawk button (white megaphone). Also the style reference for glyphs | `109251914254699` | `1b1c8583-cea1-4cfa-8e83-dcd610f7ef7f` |
| `glyph_upgrades` | Upgrades button (white double chevron) | `104083283172718` | `9bce5b04-5550-462f-829f-09638815a4bb` |
| `glyph_lock` | Lock button (white padlock) | `80646373082736` | `cce43146-ff7f-4827-afd1-8f06c4c2c9a7` |
| `glyph_grab` | Grab button (dark bird foot, for the yellow button) | `87040401964647` | `7c3d2392-515d-4a16-a5d9-c6cc127e9851` |

The spec named an open hand for Grab. A bird foot fits the game better, and it reads as a claw; change it back if testers don't read it.

### Results

| Name | Use | Roblox ID | ForgeGUI job (source) |
| --- | --- | --- | --- |
| `ribbon` | Title ribbon ("2ND PLACE!"), 773 x 227 | `106480247321420` | `61857295-cd68-4407-aa79-c20b9184192e` |
| `medal_gold` | First-place name plate | `124210539719178` | `348c9eff-70d1-47ff-a335-7903fb06ff74` |
| `medal_silver` | Second-place name plate | `124416752977061` | `d802da56-524d-49d4-8272-41984cce1940` |
| `medal_bronze` | Third-place name plate | `104582102376905` | `0e72fcad-278f-432b-8c1f-02d78547880a` |
| `icon_xp` | XP reward row | `103525975968080` | `afa06e17-f02d-4b05-a653-98c17bfaf81e` |
| `burst` | Behind the new level number on level-up | `80037110802441` | `3c4d832f-458d-48ec-bc86-97c6425326df` |

### Not for the game

| Piece | ForgeGUI job |
| --- | --- |
| Mockup scenes: menu park, flight, podium | `d86bc0ab-626a-4dd6-adde-a589de811122`, `cf1a4dbf-2b7c-4f85-8f73-b82cb89d0c05`, `b326be28-fbc6-4bf3-862e-48cb6087afd2` |
| Superseded: first panel (seams when stretched), first peck glyph (too small) | `e179a0c3-1936-4cb0-9c14-6412b6aaad45`, `09d36ba5-bea7-4e53-9a23-4acdafdc1f57` |
| Failed job, outcome unknown: do not retry | `b88fe955-b574-4d88-9e3d-7c04ab94de70` |

---

## 5. Stretching the pieces (9-slice)

Numbers are for the uploaded files. **Insets** mark the corners that must not stretch, measured from each edge. **SliceCenter** is the same thing as Roblox wants it: left, top, right, bottom of the stretching middle.

| Piece | Uploaded size | Insets: left, top, right, bottom | SliceCenter |
| --- | --- | --- | --- |
| `btn_yellow` | 765 x 222 | 60, 56, 60, 73 | `Rect.new(60, 56, 705, 149)` |
| `btn_green` | 764 x 224 | 60, 56, 60, 73 | `Rect.new(60, 56, 704, 151)` |
| `btn_navy` | 760 x 209 | 64, 59, 64, 75 | `Rect.new(64, 59, 696, 134)` |
| `panel_navy` | 773 x 286 | 60 on every side | `Rect.new(60, 60, 713, 226)` |

Not stretched by 9-slice (scale them whole): `ribbon`, `burst`, `logo`.

**SliceScale** sets how big the corners are drawn. These values gave the right border in the mockups, in design units at 844 x 390:

| Piece and use | Border wanted: top, sides, bottom | SliceScale |
| --- | --- | --- |
| `btn_navy`, 48 high buttons | 12, 13, 15 | 0.20 |
| `btn_yellow` or `btn_green`, PLAY and CONTINUE (about 80 high) | 20, 22, 26 | 0.36 |
| `btn_yellow` or `btn_navy`, name plates (42 high) | 11, 12, 14 | 0.20 |
| `panel_navy` | 12 | 0.20 |

**To check in Studio:** these numbers stretched cleanly in a browser test, not in Roblox. Confirm each stored image has the size above, and check whether the HUD's UIScale also scales the corners; if it doesn't, multiply SliceScale by the UIScale factor.

---

## 6. Building it in Roblox

- **Images:** ImageLabel or ImageButton. Stretchable pieces use `ScaleType = Slice` with the `SliceCenter` and `SliceScale` from section 5. Icons use `ScaleType = Fit`.
- **Text:** TextLabels over the images, sizes from section 3, outline by UIStroke.
- **Round HUD buttons:** a circle Frame (UICorner) in the HUD pill colour, a UIStroke in the ring colour, and the white glyph as an ImageLabel at about 58% of the button (70% for Peck). No image for the ring.
- **Grab and Drop:** a solid yellow circle with a dark outline and an amber shadow under it. Grab shows `glyph_grab`; Drop shows the carried food's icon at about 74%.
- **States by tint:** white glyphs take `ImageColor3`, so disabled is grey and the raided Lock needs no new image. Lock's ring turns red and pulses while raided.
- **Pills, bars, dots, badges, the compass line:** plain Frames, as now.
- **Preload** the menu images when the results screen appears, so the menu never shows empty boxes.
- **Scenes:** the menu shows the player's own bird on a perch in the park; results show the real birds on a real podium. Frame the camera so the bird's head stays clear of the logo and the top-left stays clear for Roblox's buttons.

---

## 7. Screen layouts

Design units on a phone at 844 x 390, scaled by the existing UIScale. The left safe area is 44, so the left margin starts at 56. Use Roblox's real top-bar inset, not the 56 to 136 guessed here for its two buttons.

### Main menu

| Element | Piece | Position and size |
| --- | --- | --- |
| Logo | `logo` | Centred, top 0, 104 high |
| Settings | `btn_navy` + `icon_settings` (30) | Right 12, top 8, 48 x 50 |
| Profile | `btn_navy` | Left 56, top 52, 250 x 54. Portrait circle 38, yellow level badge 20, name 18, `icon_feather` 20 with the count, XP bar 9 high, XP text 12 |
| Shop, Bird, Skills | `btn_navy` + icon 34 + label 18 | Left 56, 156 x 48, tops 116, 172, 228 (gap 8). Yellow badge 22 on Skills when points are free |
| Records, Invite | `btn_navy` + icon 34 + label 18 | Right 12, 156 x 48, tops 68 and 124 |
| Daily quests | `panel_navy` + `icon_quests` 44 | Left 56, bottom 12, 232 x 76. Title 14, count 12, bar, next quest 12 |
| Match panel | `panel_navy` + `icon_park` 50 | Left 300, bottom 12, 284 x 76. Map name 18, status line 14, eight player dots with a count 12 |
| PLAY | `btn_yellow` or `btn_green` | Right 12, bottom 10, 236 x 82. Label 36, second line 12 |

The four PLAY states are in [[UI Polish Spec v2]] section 8. No News button. No matchmaking screen.

### Match HUD

Layout as in [[UI Polish Spec v2]] section 4. Sizes used in the mockup:

| Element | Position and size |
| --- | --- |
| Score pill | Right of Roblox's buttons, top 10, 30 high. `icon_crumb` 22, score 18, income 12 in green, heat dots 7 |
| Order Up pill | Under the score pill, top 44, 26 high. Food icon 20, "x3" 14 in yellow, time 12 |
| Compass | Centred, top 20, 240 wide. Markers 20 above the line, distance 12 under the nest marker |
| Danger banner | Centred, top 62, 32 high, 2 px red outline, `icon_warning` 22, text 14 |
| Timer | Right 12, top 10, 30 high, text 18 |
| Standings | Right 12, top 46, 156 wide, rows 17 high, text 12, `icon_crown` 14 on first place, "You" row in yellow |
| Upgrades, Lock | 44 round, bottom 18, to the right of the move stick |
| Flap | 72 round, right 12, bottom 12, ring 5 |
| Grab / Drop | 52 round, right 96, bottom 16 |
| Squawk | 52 round, right 76, bottom 80, ring 3.5 |
| Peck | 52 round, right 14, bottom 96, ring 3.5 |

**While raided:** the banner shows, the nest marker and its distance turn red, and Lock's ring turns red and pulses.

### Results

| Element | Piece | Position and size |
| --- | --- | --- |
| Podium | The real 3D scene | Left 70% of the screen, podium bottom at about 335 |
| Name plates | `btn_yellow` for the local player, `btn_navy` for others; medal 30, name 12, `icon_crumb` 14 with score 14 | 118 x 42, top 338, one centred under each block |
| Title ribbon | `ribbon`, text 24 | Left 606, top 4, 220 x 66 |
| Rewards | `panel_navy` | Left 600, top 68, 232 x 226. Rows 29 high: icon 24, label 14, value 18 |
| Level-up row | `burst` 46 with the new level, "LEVEL UP!" 14 in yellow, bar, "+1 skill point" 12 | Bottom of the rewards panel, only when a level was gained |
| CONTINUE | `btn_yellow`, label 24, countdown 12 | Left 600, top 300, 232 x 80 |

**Two changes from the older spec, to confirm in play:**

- The button sits bottom right, where PLAY sits in the menu, not centred under the podium.
- It reads "CONTINUE" with the next-match countdown, because results lead to the menu.

Show only the podium places that have players, and only rewards that exist in the build.

---

## 8. Still to make

**Second asset batch,** once the first is in the game:

- The other loot icons (about ten more, for Drop and Order Up).
- Compass markers for the hawk and the Bread Lady, and for a tracked stolen trophy.
- A shield icon for protection timers and the small house icon for the dimmed Lock.
- Species portraits for the profile, once species exist.
- Pieces for the Bird, Skills and Shop screens, after those screens are designed.

**How new pieces get into Roblox:** generate in ForgeGUI with `icon_shop` (colour icons) or `glyph_squawk` (glyphs) as the style reference, crop to the art, resize (256 for icons, half size for stretchable pieces), then publish through ForgeGUI's Roblox connection. Add the Roblox ID to section 4.

**Sample values in the mockups, not real balance:** the Feathers placement bonus, the award name "Top Raider", prices, and all scores.

---

## 9. Open questions

| Question | How to settle it |
| --- | --- |
| Do the round HUD buttons need image art, or are frames with rings enough? | Look at it on a real phone |
| Is the HUD still under 10% of the screen with the new icons? | Measure in the build |
| Does the bird-foot Grab icon read? | Friend test, no instructions |
| Is navy at full strength right, or should menus be about 85% see-through as first planned? | Compare both over the real park scene |
| Does the Upgrades panel survive? | Friend test: shop against wild pigeons. Restyle it only if it stays |

---

## 10. Prompt for Claude Code

```
Build the new UI look from docs/01 Design/UI Kit v1 - Assets and Build Guide.md.
The mockups in art/ui-prototype/ are the visual target. Their backgrounds and birds
are stand-ins: use our real scene and our real pigeon.

All images are already uploaded to Roblox. Their IDs are in section 4 of the guide.

Do it in three steps, and stop after each one so I can look:

1. Main menu. Rebuild MenuClient's first screen to section 7 "Main menu" with the
   uploaded images. Keep the four PLAY states and the existing Play, Bird, Skills and
   Shop behaviour. No matchmaking screen, no News button.
2. Match HUD. Keep the current layout and logic. Swap the frame-drawn icons for the
   uploaded icons and glyphs, and apply the sizes in section 7 "Match HUD".
3. Results. Restyle to section 7 "Results".

Rules:
- Read sections 3, 5 and 6 first. All colours, sizes and asset IDs go in Config or
  the existing UI style module, not inline.
- Text is always a TextLabel. Never bake text into an image.
- For every stretchable piece, confirm the stored image size in Studio matches
  section 5, then set SliceCenter and SliceScale from it. Check whether UIScale
  scales the corners. Tell me the final numbers if they differ from the guide.
- Don't restyle the Upgrades panel yet.
- Don't change gameplay, scoring or the server.

After each step give me: emulator screenshots at 844 x 390, 667 x 375 and a tablet;
anything you built differently from the guide and why; and what you could not check.
```
