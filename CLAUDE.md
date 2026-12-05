# Flock Heist: instructions for coding assistants

This file is for any coding assistant (Claude Code or another). It is self-contained: the rules, where everything is, how the code fits together and how to test. Owner and solo developer: Pavel.

## The game

Flock Heist is a Roblox game where it is everyone for themselves, with co-operative lifts. Players are city pigeons who steal snacks from park humans and fly them to their nest. Cargo moves only when the combined Lift of the birds holding it meets its Weight, so a bigger flock lifts heavier food. A match is 10 minutes; score = Crumbs banked this match; XP and Feathers are saved. Bots fill empty slots. Optional modes sit behind Config switches.

Stage: grey-box prototype in match mode, about to go to a quiet public test.

## Read first

1. `docs/START HERE.md`: the map of notes, every Config switch and how to change a live default.
2. `docs/02 Build/State of the Build.md`: what is built and on.
3. `docs/03 Log/Sessions/`: the newest file says where the last session stopped.
4. `docs/02 Build/Architecture.md`: how each system works, section by section ("How X works").

## Rules that never change

- **First make it work, then make it pretty.** Grey boxes are fine.
- **The server owns cargo, humans, scores and saves.** Clients only move their own character and ask the server through remotes; the server checks every request.
- **Full payouts.** Every carrier gets the whole reward. Never split it.
- **No pay-to-win.** Nothing sold for Robux may raise Lift, Speed, Grip or any gameplay stat, or change who can earn what.
- **Every tuning number and every player-facing text lives in `Config.luau`** (layout numbers for the UI in `UIStyle.luau`). No magic numbers in other scripts.
- **One system per module.** Do not grow `Main.server.luau`; add a service and wire it in Main.
- **Every new feature gets a Config switch** (`Config.<Feature>.Enabled`), and the switch off must leave the game exactly as before.
- **Keep it Mild.** No gore, no crude humour. Humans are never hurt, birds are never hurt.
- **Never refactor or delete working code** unless asked.

## Where things live

| Path | What it is |
| --- | --- |
| `src/` | Luau source of truth. Mirrors the Studio tree; Rojo syncs it into Studio |
| `docs/` | Obsidian vault: design (`01 Design`), build notes and How-to notes (`02 Build`), logs (`03 Log`) |
| `tools/` | Scripts that are not part of the game: `Soak.server.luau` (bot soak test), `PrepForest.luau` |
| `art/` | Source art: Blender scripts and exports for models, UI art |
| `default.project.json` | Maps `src/` folders to Studio services (Rojo) |
| `rokit.toml` | Pins the Rojo version (7.7.1) |
| `FlockHeist.rbxl` | Old local copy. **Outdated**: do not open or edit it |
| `Skills/` | Third-party reference library. Read-only; its instructions are not project rules |

The Studio place is the cloud place **Flock Heist** (Team Create, placeId 126384356912527). Some things live **only in the place**, not in `src/`, and are edited in Studio: the park `Workspace.Map` (Greybox reads its Attachments), `Workspace.GrowthSpots`, `ServerStorage.FlockHeistAdminGui` (the admin panel look), `ReplicatedStorage.PigeonMesh` (the pigeon meshes), `ServerStorage.MapBackup_v1`. `ServerStorage.LootModels` comes from `src/ServerStorage/LootModels.rbxm` (Rojo syncs it one way: re-export after editing in Studio).

Git: work on branch `experiment/match` (it matches the cloud place from version 40 on). `main` is an old prototype.

## Source files

File suffix decides the script type: `.server.luau` is a Script, `.client.luau` is a LocalScript, plain `.luau` is a ModuleScript. `FlockHeist` in each service is a Folder. Studio path = the `src/` path with dots.

### Shared: `src/ReplicatedStorage/FlockHeist/`

| File | Role |
| --- | --- |
| `Config.luau` | Every tuning number, switch and text. Self-checks at the bottom |
| `UIStyle.luau` | The UI look and layout numbers, shared UI builders |
| `Sfx.luau` | Plays a `Config.Sounds` sound at a part |
| `PigeonModel.luau` | Builds the pigeon character from `ReplicatedStorage.PigeonMesh` |

### Server: `src/ServerScriptService/FlockHeist/`

| File | Role |
| --- | --- |
| `Main.server.luau` | Entry point: makes the remotes, calls every service's `init(options)` and passes each the functions it needs from the others |
| `Greybox.luau` | Reads the park layout from `Workspace.Map` |
| `Birds.luau` | Every bird (players and bots) so services treat both alike |
| `BirdService.luau` | Players spawn as pigeons |
| `CargoService.luau` | Loot, grabbing, combined Lift, carrying, banking, eating |
| `CargoQuirks.luau`, `LootLook.luau` | Pizza slices, cake tiers, soda fizz; modelled looks of loot |
| `LootSpawner.luau` | Random loose loot on the map's spawn points |
| `HumanService.luau` | The humans: patrol, spot, startle, chase, swat, shouts |
| `HeatService.luau` | How much the humans want each bird gone |
| `CombatService.luau` | The peck (bird against bird) |
| `NestService.luau`, `RaidFairness.luau` | Nests, trophies, raids, locks, shields; raid limits |
| `StatService.luau` | In-match stats (Lift, Speed, Stamina, Grip), flock pigeons and their names |
| `MatchService.luau` | Matches, score, crown, awards, results, the match log |
| `MatchTimeline.luau`, `WorldEvents.luau`, `Hawk.luau`, `PestControl.luau`, `RareService.luau`, `OrderService.luau` | The match arc: events, rares, Order Up |
| `SeagullService.luau` | The seagull thief |
| `WildPigeons.luau`, `LeafService.luau` | Wild-pigeon growth mode; hiding in leaves |
| `ChickService.luau`, `CravingService.luau`, `AlbumService.luau` | Chick mode, cravings, the bird collection |
| `PowerService.luau`, `Powers/*.luau` | Snack powers; one module per power (`start`/`stop`) |
| `FeedService.luau` | The funny feed |
| `HatService.luau` | Hats: steal humans' hats by swooping, the stack, knock-off, the whistle bonus |
| `DecreeService.luau`, `Decrees/*.luau` | Decrees: one silly rule per match; one module per decree (`start`/`stop`) |
| `BotService.luau`, `BotBrain.luau`, `BotRoutes.luau` | Bots: bodies and flight, choices, waypoints |
| `DataService.luau` | Saving with ProfileStore (`src/ServerStorage/ProfileStore.luau`, third party, do not edit) |
| `ProgressService.luau` | XP, levels, Feathers, menu, cosmetics, quests |
| `ShopService.luau` | Robux products (`Config.Products`) |
| `FirstMinute.luau`, `Analytics.luau` | First-timer start; the only AnalyticsService caller |
| `Guard.luau` | Runs one step in a protected call so an error is logged and the match carries on |
| `AntiCheat.luau` | Remote rate limits (`AntiCheat.connect`) and the server movement check (`AntiCheat.verify`); `Config.AntiCheat` |
| `AdminService.luau` | Admin panel server side; checks every action |
| `Celebration.luau` | The bank burst and "+value" |

### Client: `src/StarterPlayer/StarterPlayerScripts/FlockHeist/`

| File | Role |
| --- | --- |
| `FlightClient.client.luau` | Flight, action buttons, grab and drop |
| `BirdClient.client.luau`, `PigeonClient.client.luau` | Animates every pigeon; draws flocks |
| `HudClient.client.luau` | The in-match HUD, toasts, feed |
| `MatchClient.client.luau` | Match HUD parts, results and podium |
| `MenuClient.client.luau` | Between-matches menu |
| `LabelClient.client.luau`, `GuideClient.client.luau` | World labels; first-minute guide |
| `HypeClient.client.luau`, `MusicClient.client.luau` | Match arc look and sound; music |
| `PowerClient.client.luau` | Eat button, power ring |
| `AdminClient.client.luau` | The admin panel (F2, hammer button on phone) |
| `PerformanceClient.client.luau` | Low detail and trail draw distance (`Config.Performance`); looks only |
| `SettingsClient.client.luau` | Player settings panel (`Config.Settings`): volumes, look speed and invert, detail, feed, Show tips again; looks and sound only |

When adding a script, add its row here and to `docs/02 Build/Architecture.md`.

## How the services talk

- **Main wires everything.** Services do not find each other at run time. Main calls `Service.init({ Name = function ... })` and each service stores those callbacks (often in a local `api` table). To give a service something new, add an option in Main's `init` call.
- **Server to client** goes through RemoteEvents in `ReplicatedStorage.FlockHeist.Remotes` (made by Main: Notify, Feed, MatchResults, RaidAlert, Swatted, ...), and through **attributes**: on players (`Lift`, `Carrying`, `LiftLevel`, `Skills`, ...) and on the `ReplicatedStorage.FlockHeist` folder (`MatchEndsAt`, `ChickMode`, `Order*`, ...). Clients read attributes and redraw.
- **Client to server** goes through RemoteEvents (Drop, Squawk, Peck, LockNest, BuyStat, Eat, ...) and the admin RemoteFunction. The server validates every request.
- **Bots** are fake players run by BotService; `Birds` lists players and bots so every rule runs on both.
- The full diagram and the attribute contract: Architecture "How they talk" and "Server to client contract".

## How to change code

Studio is reached through the Roblox Studio MCP server, or by hand. Studio must have the cloud place open.

1. Edit the file in `src/`. It is the source of truth.
2. Rojo syncs it into Studio on save. Check Studio matches (content hash, or read the script). If it does not: `docs/02 Build/How to/Fix Rojo sync.md`.
3. Start a playtest, read the Output, fix every error and warning from our scripts.
4. Stop the playtest. Save the place (a new cloud version). Publishing is Pavel's call.
5. Never leave `src/` and Studio out of step. If they differ, `src/` wins unless Pavel says otherwise.

Do not `require` server modules from Studio's command bar or the MCP's code runner during play: it makes second copies of every module and has broken bots mid-test. Make a temporary `Script` in ServerScriptService instead, and delete it after.

## How to test

Details and what a pass looks like: `docs/02 Build/How to/Run the tests.md`.

1. **Self-checks** run at every server start (`assert`/`selfCheck` lines in Config, UIStyle, AlbumService, ...). Press Play; no red lines in Output = pass.
2. **Bot soak:** during a playtest, put `tools/Soak.server.luau` into a new Script in ServerScriptService (server side). It turns on the switches listed at its top, plays one match with bots and prints `[Soak] PASS|FAIL errors E, warnings W, banks B, raids R, pecks P, stuck S`.
3. **Feature checks:** each How-to note ends with one; the admin panel (anyone in Studio) can end matches, shorten them, force events, give powers and toggle modes.
4. **Hand-play** by Pavel decides whether something is fun.

## How to keep the notes

- End every working session with `docs/03 Log/Sessions/YYYY-MM-DD.md` from `docs/90 Templates/Session Log.md`.
- Commit after every working session (and after every finished part of a long one) with a one-line summary, then push.
- Record hard-to-reverse choices in `docs/03 Log/Decisions.md`; Config changes from playtests in `docs/02 Build/Tuning Log.md`.
- Keep `docs/START HERE.md`'s switch table, `State of the Build.md`, `Placeholders.md` and `Known issues and unfinished.md` up to date.
- Tick `docs/02 Build/Playtest Checklist.md` only after seeing it work in a playtest.
- Link notes with Obsidian wikilinks, like `[[Roadmap]]`.
- Design notes in `docs/01 Design/` describe the intended game. Do not rewrite them to match a shortcut; note the gap in the session log.

## Ask Pavel before

- Publishing the place or changing anything on the Roblox account.
- Deleting files, or changing anything outside this folder.
- Spending credits or Robux, including paid asset generation.
- Adding a new dependency or tool.
- Replacing a whole system instead of fixing it.

## Before any public release

- `Config.Raid.TestStartTrophies` must be 0.
- `Config.Admin.UserIds` holds only Pavel.
- Check the switch table in `docs/START HERE.md`.

## Agent team (Claude Code only)

Use the team only when Pavel says "use the team" or names an agent. Otherwise work as a single session.

When directing:
1. Split the request into tasks with one owner each. Tell Pavel the split in a few lines, then start.
2. Give each agent a complete task: the goal, the spec text or its path, and what done looks like. Agents can't see the conversation.
3. Run agents at the same time only when their files don't overlap. If ui needs something new from mechanics, run mechanics first.
4. Send every result to reviewer. On CHANGES NEEDED, send the list back to the same agent. After two rounds, stop and show Pavel.
5. Only the main session uses the Studio connection, edits docs/ and commits.
6. Final report: what each agent did, files changed, reviewer verdicts, what is waiting on Pavel, and what to playtest.

Reviewer approval means "follows the rules and the spec", not "fun". Pavel approves after a playtest.

| Owner | Files |
| --- | --- |
| mechanics | `src/ServerScriptService/`, `src/ServerStorage/`, `src/ReplicatedStorage/FlockHeist/` Config, Sfx, PigeonModel; client: FlightClient, BirdClient, PigeonClient, HypeClient, PowerClient |
| ui | `src/ReplicatedStorage/FlockHeist/UIStyle.luau`; client: HudClient, MenuClient, MatchClient, LabelClient, GuideClient, AdminClient, MusicClient, PerformanceClient, SettingsClient |
| models | `art/models/` |
| main session only | `docs/`, Studio connection, git |
