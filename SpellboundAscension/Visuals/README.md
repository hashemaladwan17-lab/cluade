# Spellbound Ascension: visuals

World, screens, enemy models and spell effects. No game rules, saving or remotes live here.
Everything is built from parts and GUI shapes in code, with original names and no uploaded assets.

## Install

| Folder | Goes to |
|---|---|
| `Client/` | `ReplicatedStorage.SpellboundVisuals` |
| `Server/` | `ServerStorage.SpellboundVisuals` |
| `Demo/` | Only for the demo. Leave it out of the real game. |

`demo.project.json` shows the mapping. Build the demo with `rojo build demo.project.json -o demo.rbxlx`.

## Server

```lua
local anchors = World.build(workspace) -- call once; also sets Lighting
local enemy = Creatures.make("Wisp", "Ember") -- "Wisp", "Golem" or "Boss"
enemy:PivotTo(anchors.enemySpawns[1])
enemy.Parent = workspace
```

`anchors` has `spawn`, `crystals` (each part has an `Element` attribute), `enemySpawns` (8), `bossSpawn`,
`altar` and `fusionTable`. Creatures are anchored, have no Humanoid, and pivot at the feet.
`World.build` adds its own SpawnLocation.

## Client

```lua
Floating.start() -- once; bobs the crystals and the great book
local ui = UI.mount(playerGui, callbacks)
ui.render(state) -- on every state change, a few times a second at most
ui.notify("Not enough mana")
ui.fusionReveal("Spell name", "Ember", "Gale") -- when the server confirms a NEW fusion
VFX.cast("Ember", "Gale", from, to) -- second element is nil for a basic spell
VFX.hit(position, damage, "Ember")
```

- The `State`, `Spell` and `Callbacks` types at the top of `Client/UI.luau` are the exact contract.
- `spell.readyAt` is optional. Set it to a `workspace:GetServerTimeNow()` time to show the cooldown.
- `state.canAscend` is optional. Set it when ascending needs more than mana, such as trial wins.
- List every fusion in `state.spells`, with `unlocked = false` until it is found. Locked names are hidden on
  screen, but a client can still read them, so send a blank name if they must stay secret.
- Callbacks are only requests. The server must check mana, cooldowns, range, damage, fusions and ascension.
- `VFX.cast` skips casts past 12 at once, to protect phones.
- Keys: 1 to 4 cast, F trains, B opens the spellbook. Everything also works by touch.
