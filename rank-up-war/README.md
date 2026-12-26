# RANK UP WAR (working title)

A bright, fast Roblox war shooter. Two teams fight over three flags. **Everyone starts each battle as a
Private; every takedown and flag promotes you, up to General, who can call an airstrike.** A General who
falls is demoted, and whoever took them down gets a bounty.

Open `place/RankUpWar.rbxl` in Roblox Studio and press Play.

| Path | What it is |
|---|---|
| `place/RankUpWar.rbxl` | The Studio place, built from everything below |
| `src/shared/Config.luau` | Every number: guns, ranks, prices, quests, season, Robux ids |
| `src/shared/Rules.luau` | Pure rules, covered by `tests/run.luau` |
| `src/server` | Server: saving, battles, damage checks, bots, shop |
| `src/client` | First-person gun, HUD, menus, effects |
| `tools/build_maps.luau` | Draws both maps into `place/Maps.rbxm` |

## Build and test
```sh
lune run tools/build_maps
lune run tests/run
rojo build default.project.json -o place/RankUpWar.rbxl
```

## Before it goes live
1. Publish the place, set **max players to 16**, and turn on phone, tablet and console.
2. Create the passes and products listed in `Config.Passes` / `Config.Products` and paste their ids there.
   Until an id is filled in, that item stays hidden from players.
3. Fill in the maturity questionnaire: repeated, unrealistic violence, no blood.
4. Upload a custom icon and 3 to 5 thumbnails. Without a custom thumbnail Roblox won't show the game on Home.
