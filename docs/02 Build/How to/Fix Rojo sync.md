---
tags: [build, how-to, tools]
updated: 2026-12-05
---

# Fix a disconnected Rojo sync

Rojo copies `src/` into the open Studio place as files are saved. `default.project.json` says which folder goes where. The Rojo version is pinned in `rokit.toml` (rojo 7.7.1).

## Signs

- You saved a file but the script in Studio is unchanged.
- The Rojo plugin panel in Studio says "Disconnected" or shows an error.
- A `rojo-crash-*.log` file appears in the project folder.

## Fix

1. In a terminal in the project folder, run:

```powershell
rojo serve
```

   It should print `Rojo server listening on port 34872`. Leave that terminal open. If `rojo` is not found, run `rokit install` first.
2. In Studio: **Plugins → Rojo → Connect** (localhost, port 34872).
3. If it refuses or keeps dropping: close Studio's Rojo panel, stop `rojo serve` (Ctrl+C), start it again, connect again.
4. If a playtest is running, stop it first: Rojo edits the edit-mode place, not the running game.

## Check Studio matches `src/`

Compare one script you changed: open it in Studio and look for your edit. For every file at once, a coding assistant with the Studio MCP can hash both sides (it did this every session).

## Rules

- `src/` wins. If Studio and `src/` differ, the `src/` version is the right one, except for things that live only in the place (the map `Workspace.Map`, `Workspace.GrowthSpots`, `ServerStorage.FlockHeistAdminGui`, `ReplicatedStorage.PigeonMesh`).
- `src/ServerStorage/LootModels.rbxm` syncs only from disk to Studio. After editing loot models in Studio, export the folder over that file.
- Edits made in Studio's script editor are lost the next time Rojo syncs that file. Edit in `src/`.
