# Black Ridge (working title)

A realistic Roblox war shooter for ages 16+. Two armies of 12 fight over a 1440 x 960 stud valley in
three modes (Capture the Points with tickets, Frontline, Random Point), with revives, supply crates, FPV drones, artillery, tanks, gun trucks and three squads a side (spawn on your squad, V marks a spot its bots go to); bots fill empty places and are labelled `[BOT]`.

## Put it together
Code lives here; models do not. The place needs a `ReplicatedStorage.Assets` folder:

- `Guns`: `Rifle Smg Shotgun Lmg Sniper Dmr Pistol`. Second guns, offered once their model is there:
  `Battle Compact AutoShotgun HeavyDmr LightLmg Precision`. Model pivot: barrel along -Z, up +Y. `PrimaryPart` set.
  Attachments `Muzzle Sight Grip Foregrip`; a part named `Mag` moves during reloads.
- `Soldiers`: `A` (white uniform) and `B` (green), dressed R15 rigs with Motor6D joints and rig attachments. Optional
  looks per fighter: `A_Sniper`, `B_Smg` and so on, named by weapon.
- `Props`, `Nature`: any of `Sandbag Barrier Hesco BurntCar Tank Truck Crate Rubble Wire PowerPole Fence Tower`,
  `Pine Tree DeadTree Rock Bush Grass Poppy`. Number the variants (`Pine1`, `Pine2`). Missing ones are built from parts or left out.
- `Drone`: a quadcopter, nose toward -Z. `Vehicles`: `Tank_A` and `Tank_B`, front toward -Z, parts grouped in child models
  `Hull Turret Barrel`, attachments `TurretRing BarrelPivot Muzzle`. `Truck_A` and `Truck_B` the same way, the gun
  mount as `Turret`, plus attachments `DriverSeat GunSeat` where the two men sit. Without them, plain stand-ins are built.

The maps use `EditableImage`: before publishing, switch on Experience Settings > Security > Allow Mesh / Image APIs,
or they stay plain green.

`rojo build default.project.json -o BlackRidge.rbxl`, add `Assets`, then run this once in the command bar so the
battlefield is saved in the place (otherwise the server builds it at start-up):

    require(game.ServerScriptService.War.WorldBuilder).build(workspace, workspace.Terrain, game.ReplicatedStorage.Assets)

## Where things are
- `src/shared/Config.luau` every number; `Rules.luau` the pure rules; `Pose.luau` standing, crouching, lying and leaning, used by the server (hit checks) and every client
- `src/server` `WorldBuilder` map, `Match` front line, `Combat` damage and hit checks, `Support` revives, crates,
  drones, artillery and rockets, `Tanks`, `Bots`, `Soldiers` bodies,
  `Progress` pay, levels, Robux, `Profile` saves
- `src/server/Survey.luau` photographs the ground once from above; `src/client/Chart.luau` draws every map from it
- `src/client` `Gun` handling, `World` rounds, sound, effects, `Zones` sector walls, `Drone`, `Tank`, `Hud`, `Down`, `Menu`

## Keys
Mouse to aim and fire, Shift sprint or steady, C crouch, Z lie down, Q and E lean, Space jump or climb a low wall,
R reload, X switch gun, B fire mode, I look at the gun, G grenade, H bandage, T gadget, V mark, F use, M map, Tab soldiers.
Gamepads have no lean, inspect or fire mode yet; touch has no lean, inspect, fire mode or prone button (crouch cycles through lying down).

## Check
`lune run tests/run` (it lists sounds that still have no id; those play nothing)
`lune run tests/saves`: the save system with two servers, a store that fails and a server that dies

In Studio, in a copy of the place: `tests/players.luau` (two real players on one server: fighting, reviving, sharing a
truck, cheating, leaving; opens three more windows), `tests/bodies.luau` (bots getting up again), `tests/perf.client.luau` (slow frames). Each says at its top how to run it.

Robux ids in `Config.Passes` and `Config.Products` are 0 until the items exist; players don't see those offers.
