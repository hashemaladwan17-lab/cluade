# Spellbound Ascension: visuals

World, screens, enemy models and spell effects. No game rules, saving or remotes live here.
Everything is built from parts and GUI shapes in code, with original names and no uploaded assets.

Build the whole game with `python3 build_place.py`, or with Rojo from `default.project.json`.

| Folder | Goes to |
|---|---|
| `Client/` | `ReplicatedStorage.SpellboundVisuals` |
| `Server/` | `ServerStorage.SpellboundVisuals` |

| Module | What it does |
|---|---|
| `World` | Builds the academy and three regions, and returns their positions |
| `Creatures` | Enemy models: `Wisp`, `Golem` and `Boss`, in any element |
| `EnemyView` | Draws a creature on each invisible enemy part the server moves |
| `Companion` | Each player's floating spellbook |
| `UI` | HUD, spellbook, travel, ascension, title screen and banners. Its `State`, `Spell` and `Callbacks` types are the exact contract |
| `VFX` | Spells, hits, attack warnings, deaths and camera shake |
| `Sounds` | Effects and zone music |
| `Floating` | Bobbing scenery |

- Everything here is display only. The server decides mana, damage, cooldowns, range, fusions and ascension.
- Locked fusions arrive with a blank name, so clients cannot read them early.
- `VFX.cast` skips casts past 12 at once, to protect phones.
- Keys: hold 1 to 4 to cast, hold F to train, B opens the spellbook. Everything also works by touch.
