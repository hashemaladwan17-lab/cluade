# SOLD!

A premium mystery-auction game for Roblox. Players gather in a central auction warehouse,
walk into exploration locations to preview a lot, then bid on it on the auction floor.

- **World design and plan:** [docs/WORLD_PLAN.md](docs/WORLD_PLAN.md)
- **Stage 1 report:** [docs/STAGE1_REPORT.md](docs/STAGE1_REPORT.md)
- **Screenshots:** [docs/screens](docs/screens)

## Layout
| Path | What it is |
|---|---|
| `place/SOLD.rbxlx` | The Studio place (world + scripts). Open it in Roblox Studio. |
| `src/` | Every script in the place, Rojo layout (`default.project.json`). |
| `src/ServerStorage/SOLD_WorldBuilder` | Edit-time builder that generates the static world. Not run in game. |
| `src/ReplicatedStorage/SOLD/Shared` | Palette (colours, fonts) and Zones (areas + lighting presets). |
| `src/ReplicatedStorage/SOLD/Client` | Client visuals: Displays, ZoneController, Ambient. |
| `src/ServerScriptService/SOLD` | Server-authoritative auction schedule. |

## Rebuilding the world from code
In Studio (Edit mode), run in the command bar:
```lua
loadstring(game.ServerStorage.SOLD_WorldBuilder.Build.Source)()()          -- everything
loadstring(game.ServerStorage.SOLD_WorldBuilder.Build.Source)()({"Storage"}) -- one section
```
Each section replaces its own model under `workspace.SOLD_World`.
Note: `Lighting.Technology` must be **Future** (set in the place file; scripts cannot set it).
