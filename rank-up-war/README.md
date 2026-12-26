# Black Ridge (working title)

A realistic Roblox war shooter for ages 16+. Two armies of 12 fight over a 1440 x 960 stud valley in
three modes (Frontline, Capture the Points, Random Point), with revives, supply crates, FPV drones, artillery and tanks; bots fill empty places and are labelled `[BOT]`.

## Put it together
Code lives here; models do not. The place needs a `ReplicatedStorage.Assets` folder:

- `Guns`: `Rifle Smg Shotgun Lmg Sniper Dmr Pistol`. Model pivot: barrel along -Z, up +Y. `PrimaryPart` set.
  Attachments `Muzzle Sight Grip Foregrip`; a part named `Mag` moves during reloads.
- `Soldiers`: `A` (white uniform) and `B` (green), dressed R15 rigs with Motor6D joints and rig attachments. Optional
  looks per fighter: `A_Sniper`, `B_Smg` and so on, named by weapon.
- `Props`, `Nature`: any of `Sandbag Barrier Hesco BurntCar Tank Truck Crate Rubble Wire PowerPole Fence Tower`,
  `Pine DeadTree Rock Bush`. Number the variants (`Pine1`, `Pine2`). Missing ones are built from parts or left out.
- `Drone`: a quadcopter, nose toward -Z. `Vehicles`: `Tank_A` and `Tank_B`, front toward -Z, parts grouped in child models
  `Hull Turret Barrel`, attachments `TurretRing BarrelPivot Muzzle`. Without them, plain stand-ins are built.

`rojo build default.project.json -o BlackRidge.rbxl`, add `Assets`, then run this once in the command bar so the
battlefield is saved in the place (otherwise the server builds it at start-up):

    require(game.ServerScriptService.War.WorldBuilder).build(workspace, workspace.Terrain, game.ReplicatedStorage.Assets)

## Where things are
- `src/shared/Config.luau` every number; `Rules.luau` the pure rules
- `src/server` `WorldBuilder` map, `Match` front line, `Combat` damage and hit checks, `Support` revives, crates,
  drones, artillery and rockets, `Tanks`, `Bots`, `Soldiers` bodies,
  `Progress` pay, levels, Robux, `Profile` saves
- `src/client` `Gun` handling, `World` rounds, sound, effects, `Drone`, `Tank`, `Hud`, `Menu`

## Check
`lune run tests/run`

Robux ids in `Config.Passes` and `Config.Products` are 0 until the items exist; players don't see those offers.
