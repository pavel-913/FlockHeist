---
tags: [reference, setup]
updated: 2026-11-29
---

# Studio MCP Setup

How Claude reaches Roblox Studio. Official guide: https://create.roblox.com/docs/studio/mcp

## Current state

`claude mcp list` in this folder shows `Roblox_Studio` as connected. Claude Code on this PC can read and edit the open Studio place.

## If the connection drops

1. Open Roblox Studio with `FlockHeist.rbxl`.
2. Open **Assistant**, click **...**, choose **Manage MCP Servers**, and check **Enable Studio as MCP server** is on.
3. Under **Quick connect**, check **Claude Code** is on.
4. Restart Studio and the terminal running Claude Code.
5. Run `claude mcp list` and look for `Roblox_Studio` with a tick.

A green indicator under **Enable Studio as MCP server** in Studio means a client is connected.

## What Claude can do through it

| Area | Tools |
| --- | --- |
| Scripts | Read, search and edit scripts. An edit creates the script if the path is new. |
| Exploring | List the instance tree, inspect an instance's properties |
| Running code | Run Luau in Edit, Client or Server context |
| Playtesting | Start and stop play, read the output log, capture the screen |
| Input | Move the character, send keyboard and mouse input |
| Assets | Search and insert Creator Store assets, generate meshes and materials |
| Saving | Save the place. It never publishes. |

## Good habits

- Keep only one Studio window open, so commands cannot land in the wrong place.
- Save the place by hand once after creating it. The save tool needs that.
- Only connect AI clients you trust. A connected client can read and change the open place.
- Claude never publishes. Publishing stays manual.

Related: [[Architecture]], [[Prototype 0 Plan]]
