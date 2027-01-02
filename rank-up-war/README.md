# Black Ridge (working title)

A realistic Roblox war simulator for ages 16+. Two armies of 12 fight one ongoing war over a 1440 x 960 stud valley:
no rounds and no clock. Players choose an army and keep it. The front runs through five sectors and moves as they fall;
a new server takes it up where the last save left it. Every sector has a command post: while it works its owner can
deploy there and gets supplies, and the enemy can blow it up, also far behind the front. Supplies pay for tanks, trucks
and artillery. An army that has all five wins the operation, and the war goes on. With revives, supply crates, FPV
drones, artillery, tanks, gun trucks, helicopters, planes, seven classes and three squads a side. The player longest in a
squad leads it: its bots do what he orders, in two fireteams, and he sets its objective. He can also ask headquarters for an
air strike, a supply drop, a surveillance aircraft or a smoke screen; each costs supplies, takes time to arrive and to be
ready again, and what flies can be shot down and stays away in fog and storms. Each army has a radar station that puts
enemy aircraft and moving vehicles on its maps and guides its flak guns, until somebody destroys it. Bots fill empty places
and are labelled `[BOT]`.

Between fights there is a headquarters: an armoury to change guns and equipment at, a command tent with reports and a map
board, guards who check whoever comes through the gate, an inspection bay (an inspected vehicle takes less damage for a
while), supplies to drive to the front by lorry, a firing range that measures the group, and people at work. Twelve papers left
behind in the valley tell what happened there. Progress is saved: ranks, daily and weekly orders, medals, a season, a contest
between the armies and events that change with the calendar. Levels open classes, guns and looks; what Robux buys is pay and looks only.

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
  `Hull Turret Barrel`, attachments `TurretRing BarrelPivot Muzzle`; the machine gun on the turret in the groups
  `Roof` (turns) and `RoofGun` (tips), attachments `RoofRing RoofPivot RoofMuzzle`, and `Hatch` at the rim of the
  commander's hatch. A group that is missing means that gun is not offered. `Truck_A` and `Truck_B` the same way, the gun
  mount as `Turret`, plus attachments `DriverSeat GunSeat` where the two men sit. Without them, plain stand-ins are built.
  Also `Carrier`, `Ifv` (groups as the tank's) and `Lorry` (only `Hull`, attachment `DriverSeat`, and `Rider1Seat` for the
  man beside the driver), each `_A` and `_B`; these are on the battlefield only once their model is there. Size and places
  of the benches inside are in `Config` (`Hold`), the room around the passengers is drawn by `src/client/Hold.luau`.
  `Heli`: `Hull`, `Rotor` and `TailRotor` with attachments `RotorHub TailHub` in the middle of each, and two door guns,
  both pointing to the front in the model: `LeftMount` (turns) and `LeftGun` (tips) with attachments `LeftRing LeftPivot
  LeftMuzzle`, the same with `Right`; attachment `DriverSeat`. The gunners go round with their guns; where they sit is in `Config.Heli.Mounts`.
  `Plane`: `Hull`, `Prop1` to `Prop4` with attachments `Prop1Hub` and so on, `DriverSeat`, and `Gear` (wheels and legs, hidden
  in flight). `Fighter`: `Hull`, `Gear`, `DriverSeat` and `NoseMuzzle`, where its gun fires from. Both stand on the airfields
  behind the hills. The flak guns (`Flak`) and machine guns (`Nest`) are built from parts, and so is the surveillance aircraft
  while there is no `Uav_A` and `Uav_B` (only `Hull`, and `Prop1` with its hub). Without a `Fighter` model there is no air strike, without a `Plane` no supply drop.

The maps use `EditableImage`, the country around the valley `EditableMesh`: before publishing, switch on Experience Settings > Security > Allow Mesh / Image APIs,
or both stay plain green.

`rojo build default.project.json -o BlackRidge.rbxl`, add `Assets`, then run this once in the command bar so the
battlefield is saved in the place (otherwise the server builds it at start-up):

    require(game.ServerScriptService.War.WorldBuilder).build(workspace, workspace.Terrain, game.ReplicatedStorage.Assets)

## Where things are
- `src/shared/Config.luau` every number; `Rules.luau` the pure rules; `Pose.luau` standing, crouching, lying and leaning, used by the server (hit checks) and every client; `Land.luau` the shape of the land; `Drive`, `Fly` and `Wing` how vehicles, helicopters and planes move; `Guns.luau` puts attachments on the gun models: what fits where is in `Config.Fit`, what each part does in `Config.Parts`, where it sits in `Guns.luau`; `Dress.luau` puts clothes and equipment on the bodies: what there is, for which army, is in `Config.Wear`, looks only
- `src/server` `WorldBuilder` map, `Match` armies and front line, `Campaign` the saved war, `Posts` command posts and defences, `Sky` weather, `Combat` damage and hit checks, `Watch` signs of cheating, `Support` revives, crates,
  drones, artillery, rockets and smoke, `Tools` mines and ammunition boxes, `Squads` leaders, fireteams, orders, calls and objectives, `Rig` puts a vehicle together, `Tanks` crews, armour, guns and repairs of the vehicles, `Bots`, `Soldiers` bodies,
  `Progress` pay, ranks, orders, medals, papers, Robux, `Calendar` seasons and events, `Profile` saves, `Base` everything that can be done at a headquarters, `Command` what headquarters sends and the radar
- `WorldBuilder` puts invisible marks in `Map.Spots` where something can be used or someone works; `Base` on the server and `People` on the client read them
- `src/server/Survey.luau` photographs the ground once from above; `src/client/Chart.luau` draws every map from it
- `src/client` `Gun` handling, `World` rounds, sound, effects, `Zones` sector walls, `Drone`, `Tank` (seats, views, guns and keys in a vehicle), `Panel` (what its crew sees on the screen), `Hold` (the room for passengers), `Far` (the country around the valley, for those who fly), `Lasers` (and the flash of a scope), `Hud`, `Squad` (its list, the wheel of calls and their marks), `Down`, `Menu`, `Bench` (attachments), `Wardrobe` (equipment), `Base` (barrier, map board, range card), `People` (who works at the headquarters; only on this screen, they can't be shot), `Papers`

## Keys
Mouse to aim and fire, Shift sprint or steady, C crouch, Z lie down, Q and E lean, Space jump or climb a low wall,
R reload, X switch gun, B fire mode, I look at the gun, G grenade, H bandage, T gadget, F use, K laser, L light, M map, Tab soldiers, N salute, O settings. V marks what you look at; hold it for the wheel of orders
and calls and let go over one. The leader of a squad clicks a sector on the map (M) to set its objective, and holds J (or HEADQUARTERS on the
wheel of orders) for air strikes, supplies, surveillance and smoke.
T, by class: FPV drone, rocket launcher, smoke (G is the hand grenade), anti-tank mine, ammunition box, recon drone, artillery.
In a vehicle: 1 to 3 change places, C other view (the commander opens his hatch), F climb out, R repair, G smoke, V mark
(an order to the bots of the crew). Driver W A S D; gunner left button main gun, Space machine gun, right button zoom,
X other shell; commander left button the gun on the roof. Passengers get in at the back; a bot driver waits 8 seconds for
them and sets off for the front.
The machine guns in the defence lines work the same way (F, then the mouse); a bot mans one nobody uses and can be shot.
Helicopter: the nose follows the mouse, W A S D fly, Space up, Shift down, right button looks about without turning; F gets
out, in the air by rope from a low hover or by parachute. A bot pilot takes passengers over the front and comes back.
Planes (deploy at the airfield): the nose follows the mouse, W more power, S less and brakes on the ground, Space drops a bomb,
left button fires, right button looks about; F jumps out. Too slow and it falls. Back on the runway it gets new bombs and repairs.

Gamepad: right trigger fires, left trigger aims, A jump, B crouch and lie down, X reload, Y switch gun, left stick in sprint or steady,
R1 grenade, D-pad up bandage, left gadget, down use, right mark (hold: orders and calls), View map, L1 (hold) a wheel with the rest:
salute, lean, fire mode, inspect, laser, light, soldiers, settings. In the menu L1 and R1 turn the pages, the right stick turns the gun or figure.
Phone and tablet: round buttons for the right thumb (`src/client/Touch.luau`), MORE opens the same wheel, the small map opens the
large one. Every button also turns the view while the thumb slides on it. The view turns slower with an enemy by the aim point, for thumbs only.

New players are told what to press the first time they need it, never again once they have done it (`Config.Advice`, `client/Advice`).

## Check
`lune run tests/run` (it lists sounds that still have no id; those play nothing)
`lune run tests/wear <Assets.rbxmx>`: every fighter dressed in every piece, with the body that gets hit unchanged; lists the equipment models still missing  
`lune run tests/sights <Assets.rbxmx>`: every part on every gun model builds and none blocks the sights
`lune run tests/vehicles <Assets.rbxmx>`: every vehicle put together, its seats, guns and views; says which guns and models are missing  
`lune run tests/wings`: planes take off, turn, stall and land  
`lune run tests/gait`: soldiers walk and run over flat ground, slopes and stairs without sliding feet or snapping knees  
`lune run tests/hands`: reloading, bolt and pump for every gun: no hand jumps, and everything is back in place at the end  
`lune run tests/command`: air strikes, surveillance, supply drops and smoke over the real ground, who may ask for them, and the radar  
`lune run tests/bots`: bots find cover, duck, keep firing where an enemy hid, throw grenades that reach him, and smoke before they help a fallen man  
`lune run tests/front [minutes] [seed]`: a battle of 24 bots on the real map: how long they live, how often attacks win and how the front moves, to compare versions  
`lune run tests/saves`: the save system with two servers, a store that fails and a server that dies; the saved war  
`lune run tests/career`: ranks, orders, medals, season, events and contest over many days  
`lune run tests/screens/run <folder> && node tests/screens/shot.js <folder>`: draws every menu page and the field screen as pictures, without Studio (fonts and models differ from Roblox); with a screen size behind the folder (`844 390` a phone, `1280 720 pad` a console)

In Studio, in a copy of the place: `tests/players.luau` (two real players on one server: choosing an army, taking a
sector, command posts, fighting, reviving, sharing a truck, cheating, leaving; opens three more windows), `tests/crew.luau` (one player and the tank: every seat, guns, armour, repairs, smoke), `tests/squad.luau` (one player and the squad: orders, calls, objectives, chat channels, what T does), `tests/bodies.luau` (bots getting up again), `tests/perf.client.luau` (slow frames), `tests/battle.luau` (who wins a long battle with what, and how hard the server works), `tests/rack.luau` (all guns with all parts on a wall, for pictures). Each says at its top how to run it.

Robux ids in `Config.Passes` and `Config.Products` are 0 until the items exist; players don't see those offers.
