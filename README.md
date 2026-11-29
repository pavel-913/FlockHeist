# Flock Heist

A Roblox co-op simulator: be a bird, form a flock, steal snacks from humans. The size of your flock decides what you can lift.

## Folder layout

```
Flock Heist/
  CLAUDE.md              Instructions Claude reads at the start of every session
  README.md              This file
  FlockHeist.rbxl        The Roblox Studio place
  default.project.json   Maps src/ to Studio services (Rojo format)
  src/                   Luau scripts, the source of truth
  docs/                  Obsidian vault: design, build plans, logs
  Skills/                Third-party reference packs (not part of the game)
```

## Open the notes in Obsidian

1. In Obsidian choose **Open folder as vault**.
2. Pick the `docs` folder inside this project.
3. Start at **00 Home**.

To use the templates: Settings, Core plugins, turn on **Templates**, and set its folder to `90 Templates`.

## Work on the game with Claude Code

1. Open Roblox Studio with `FlockHeist.rbxl` and make sure the Studio MCP server is enabled.
2. Open a terminal in this folder and run `claude`.
3. Claude reads `CLAUDE.md` automatically. Tell it what you want next.

A good first message:

> Read CLAUDE.md and docs/02 Build/Prototype 0 Plan.md. Install every script in src/ into the open Studio place at the mapped paths. Start a playtest, read the console output, fix any errors in src/ and Studio, then write the session log.

## Version control

Run `git init` here once you want history. The included `.gitignore` leaves out the zip files and Studio lock files.
