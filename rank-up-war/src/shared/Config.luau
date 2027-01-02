--!strict
-- Every number a designer would want to tune. No logic here (see Rules).
-- Scale: 1 stud = 0.28 m, so a 5.5-stud soldier is about 1.8 m with boots and helmet.
local rgb = Color3.fromRGB

export type Weapon = {
	Name: string,
	Class: string,
	Level: number, -- career level that issues it
	Damage: number, -- torso, up close
	MinDamage: number,
	Range: number, -- full damage up to here, falling to MinDamage at MaxRange
	MaxRange: number,
	Velocity: number, -- muzzle velocity, studs per second
	Rpm: number,
	Auto: boolean,
	Mag: number,
	Spare: number, -- magazines (or shells / 6) carried
	Reload: number,
	Pellets: number,
	Spread: number, -- hip-fire cone, degrees
	AimSpread: number,
	Kick: number, -- vertical recoil per shot, degrees
	Drift: number, -- sideways recoil per shot, degrees
	AimFov: number,
	AimTime: number, -- seconds to bring the sights up
	Weight: number, -- movement multiplier
	Length: number, -- overall length in studs
	Sound: string,
	Pitch: number,
	Works: string?, -- "BOLT" or "PUMP", where SEMI is not the word
	-- filled in by Rules.weapon, from the parts fitted to it
	Id: string,
	Parts: { [string]: string }, -- slot -> part, what it came with included
	Loud: number, -- how far it is heard, 1 as usual
	Flash: number, -- at the muzzle, 1 as usual
	Breath: number, -- how far the sights wander, 1 as usual
}
-- Builds: gun -> slot -> part, only where it differs from how the gun comes.
export type Setup = { Gun: string, Side: string, Gadget: string, Vest: string, Builds: { [string]: { [string]: string } } }
export type Item = { Name: string, Level: number, Army: string?, Gear: string?, Like: string?, Top: Color3?, Legs: Color3?, Glove: Color3? } -- to wear
export type Skin = { Name: string, Price: number, Tint: Color3 }
export type Reward = { Coins: number?, Skin: string?, Xp: number? }
export type Order = { Id: string, Stat: string?, Text: string, Goal: number, Coins: number, Xp: number, Team: boolean? }
export type Event = {
	Id: string, Name: string, Text: string,
	Cost: { [string]: number }?, Back: { [string]: number }?, Hour: number?, Weather: { string }?, Snow: boolean?,
	Task: { Stat: string, Text: string, Goal: number },
}

local Config = {}

Config.Title = "BLACK RIDGE" -- working title

Config.Match = {
	TeamSize = 12, -- bots fill each side up to this
	CaptureRadius = 46,
	RespawnTime = 6,
	SpawnProtection = 7, -- ends with your first shot
	Safe = 55, -- no enemy may be this close to where you deploy
}

-- One war, without rounds or a clock. The front runs through the five sectors, and a new server takes it up
-- where the last one left it.
Config.War = {
	CaptureTime = 90, -- for one soldier alone; more are faster, up to 3x
	Hold = 3, -- so many times longer for those who drive an attack off
	Regroup = 25, -- seconds after a sector falls before the next one can start to change hands
	-- the further an army is from home, the slower it is: this keeps the front moving both ways
	Stretch = 3, -- seconds longer to come back for every sector held beyond the middle
	Rally = 0.25, -- faster capture for every sector short of two, with your back to the wall
	-- supplies: what sectors bring in, and what vehicles and artillery use up
	Start = 180, Most = 400, Low = 40,
	Reserve = 10, -- a minute, from home, whatever an army holds
	Cost = { Tank = 60, Ifv = 45, Carrier = 35, Truck = 25, Lorry = 10, Heli = 40, Plane = 45, Fighter = 50, Artillery = 15, Strike = 30, Uav = 15, Drop = 12, Screen = 8 } :: { [string]: number },
	DugIn = 180, -- seconds an army holds a sector before its defences stand
	Switch = 600, -- seconds before you can change armies again
	PayEvery = 300, Pay = 25, PaySector = 10, -- seconds; and pay for your service, more for every sector your army holds
	SaveEvery = 120,
}
-- Every sector has a command post. While it works its owner can deploy there and gets its supplies.
Config.Post = { Reach = 10, Blow = 5, Fuse = 6, Repair = 6, Mend = 240, Burns = 25, Radius = 18, Damage = 160, Far = 220 } -- Mend: seconds until the engineers have done it for you. Burns: supplies lost. Far: from where a bot will go to one

Config.Teams = {
	Red = { Name = "FEDERATION", Color = rgb(214, 70, 56), Cloth = rgb(74, 80, 60), Gear = "B", Text = "Holds the west of the valley. Field green. Headquarters stand on the west road, behind the sawmill." },
	Blue = { Name = "COALITION", Color = rgb(64, 140, 230), Cloth = rgb(214, 216, 214), Gear = "A", Text = "Holds the east of the valley. Winter white. Headquarters stand on the east road, behind the rail yard." },
} :: { [string]: { Name: string, Color: Color3, Cloth: Color3, Gear: string, Text: string } }

-- Battlefield: half-lengths in studs. 1440 x 960 is about 400 m x 270 m.
Config.World = { HalfX = 720, HalfZ = 480, Pixel = 3 } -- Pixel: studs to a pixel on the map
Config.Sectors = { -- Supply: what its command post brings in, a minute. Say: its name on the radio
	{ Name = "FEDERATION HQ", Say = "Federation headquarters", X = -540, Z = -70, Supply = 8 },
	{ Name = "SAWMILL", Say = "the sawmill", X = -270, Z = 110, Supply = 8 },
	{ Name = "VARNA VILLAGE", Say = "Varna village", X = 0, Z = 0, Supply = 5 },
	{ Name = "RAIL YARD", Say = "the rail yard", X = 270, Z = -110, Supply = 8 },
	{ Name = "COALITION HQ", Say = "Coalition headquarters", X = 540, Z = 70, Supply = 8 },
}
-- Where an army comes from: tents, and the depot its vehicles leave from. The east is the same, turned half round.
Config.Base = { X = -604, Z = 4, Radius = 14, Depot = { X = -632, Z = 34, Heli = { 40, 114 }, Lorry = { 11, 18 }, Truck = { -2, 18 }, Tank = { -17, 18 }, Ifv = { -34, 18 }, Carrier = { -50, 18 } } }

-- The main road, west to centre. The east half is the same road turned half round.
Config.Road = { { -720, -40 }, { -540, -30 }, { -430, 10 }, { -330, 62 }, { -230, 56 }, { -120, 14 }, { -40, 6 }, { 0, 0 } }
for i = #Config.Road - 1, 1, -1 do
	table.insert(Config.Road, { -Config.Road[i][1], -Config.Road[i][2] })
end

-- The Varna stream, from the middle to the north edge; the south half is the same stream turned half round.
Config.Stream = { { 0, 0 }, { -9, -34 }, { -21, -72 }, { -24, -96 }, { -42, -134 }, { -46, -190 }, { -41, -235 }, { -44, -268 }, { -62, -330 }, { -84, -400 }, { -64, -480 }, { -60, -620 } }

-- One day in the valley: minutes of play from dawn to dusk, and through the night. A server starts at 8 in the morning.
Config.Day = { Start = 8, Dawn = 5.5, Dusk = 18.5, Light = 40, Dark = 8, Night = 0.6 } :: { [string]: number } -- Night: how far bots see in the dark
-- Cover and Thick: the clouds. Density and Haze: the air. Sun: how much of it gets through. Rain and Snow: 0 to 1. Wind: studs a
-- second. Sight: how far bots see, because you don't see further either. Grounded: headquarters sends nothing that flies.
-- Next: what may follow.
Config.Weather = {
	Clear = { Cover = 0.5, Thick = 0.45, Density = 0.27, Haze = 1.1, Sun = 1, Rain = 0, Snow = 0, Wind = 7, Sight = 1, Next = { "Cloudy", "Cloudy", "Fog" } },
	Cloudy = { Cover = 0.78, Thick = 0.75, Density = 0.31, Haze = 1.6, Sun = 0.62, Rain = 0, Snow = 0, Wind = 12, Sight = 0.95, Next = { "Clear", "Rain", "Rain", "Clear" } },
	Rain = { Cover = 0.92, Thick = 0.95, Density = 0.38, Haze = 2.1, Sun = 0.38, Rain = 0.65, Snow = 0, Wind = 16, Sight = 0.75, Next = { "Cloudy", "Storm", "Clear" } },
	Storm = { Cover = 1, Thick = 1, Density = 0.42, Haze = 2.5, Sun = 0.26, Rain = 1, Snow = 0, Wind = 26, Sight = 0.65, Grounded = true, Next = { "Rain" } },
	Fog = { Cover = 1, Thick = 0.6, Density = 0.86, Haze = 9, Sun = 0.55, Rain = 0, Snow = 0, Wind = 3, Sight = 0.45, Grounded = true, Next = { "Clear", "Cloudy" } },
	Snow = { Cover = 0.95, Thick = 0.8, Density = 0.42, Haze = 3.2, Sun = 0.5, Rain = 0, Snow = 1, Wind = 8, Sight = 0.7, Next = { "Cloudy" } }, -- special operations only
} :: { [string]: { Cover: number, Thick: number, Density: number, Haze: number, Sun: number, Rain: number, Snow: number, Wind: number, Sight: number, Grounded: boolean?, Next: { string } } }
Config.WeatherLasts = { 4, 8 } -- minutes
-- The light through the day; the hours between are mixed. Sun: Lighting.Brightness. Sky and Room: ambient light outdoors
-- and in. Air and Far: the atmosphere. Roblox's sun is up from 6 to 18.
Config.Light = {
	{ Hour = 0, Sun = 1.6, Lift = 0.75, Sky = rgb(58, 68, 94), Room = rgb(18, 21, 28), Tint = rgb(222, 236, 255), Air = rgb(30, 38, 58), Far = rgb(16, 20, 34) },
	{ Hour = 5, Sun = 1.6, Lift = 0.75, Sky = rgb(58, 68, 94), Room = rgb(18, 21, 28), Tint = rgb(222, 236, 255), Air = rgb(30, 38, 58), Far = rgb(16, 20, 34) },
	{ Hour = 6.3, Sun = 1.7, Lift = 0.15, Sky = rgb(88, 86, 98), Room = rgb(22, 21, 24), Tint = rgb(255, 242, 230), Air = rgb(186, 160, 148), Far = rgb(128, 108, 108) },
	{ Hour = 8, Sun = 2.7, Lift = 0, Sky = rgb(100, 107, 119), Room = rgb(25, 25, 28), Tint = rgb(255, 249, 238), Air = rgb(198, 206, 216), Far = rgb(142, 152, 170) },
	{ Hour = 13, Sun = 3, Lift = 0, Sky = rgb(102, 110, 122), Room = rgb(26, 26, 28), Tint = rgb(255, 251, 242), Air = rgb(199, 212, 224), Far = rgb(140, 158, 178) },
	{ Hour = 16, Sun = 2.8, Lift = 0, Sky = rgb(100, 105, 114), Room = rgb(25, 25, 27), Tint = rgb(255, 246, 230), Air = rgb(210, 202, 190), Far = rgb(156, 142, 130) },
	{ Hour = 17.6, Sun = 1.7, Lift = 0.12, Sky = rgb(82, 76, 88), Room = rgb(21, 19, 22), Tint = rgb(255, 232, 212), Air = rgb(188, 134, 110), Far = rgb(120, 82, 80) },
	{ Hour = 18.8, Sun = 1.6, Lift = 0.75, Sky = rgb(58, 68, 94), Room = rgb(18, 21, 28), Tint = rgb(222, 236, 255), Air = rgb(30, 38, 58), Far = rgb(16, 20, 34) },
	{ Hour = 24, Sun = 1.6, Lift = 0.75, Sky = rgb(58, 68, 94), Room = rgb(18, 21, 28), Tint = rgb(222, 236, 255), Air = rgb(30, 38, 58), Far = rgb(16, 20, 34) },
}

Config.Body = { Head = 4, Torso = 1, Limb = 0.65 } :: { [string]: number } -- hit multipliers
Config.Health = { Max = 100, BandageHeal = 45, BandageTime = 3.2 }
Config.Move = { Walk = 11, Run = 21, Crouch = 6, Prone = 2.6, Wade = 0.6, Stamina = 9, StaminaBack = 0.7 } :: { [string]: number }
Config.Climb = { Low = 2.4, High = 7.4, Time = 0.65 } -- walls you climb with the jump key: height over your feet in studs, 2.1 m at most
-- Rounds passing within Near studs press a soldier down: his aim wanders and bots hit the dirt. 0 to 1, gone after about 3 s.
Config.Press = { Near = 9, Add = 0.1, Fade = 0.3, Blast = 0.6 }
Config.Frag = { Fuse = 4, Radius = 28, Damage = 150, Throw = 62 } -- Throw: about 20 m thrown level, 40 m in a high arc
-- Anyone can get a fallen teammate back on their feet; a medic does it in half the time.
Config.Revive = { Window = 60, Time = 4, Reach = 9, Health = 45, Bodies = 30 } -- Bodies: seconds a bot's body stays, longer than any wait to come back, because it is used again then
-- Each squad gets a different job from headquarters while its leader sets none. Places: the fighters of the bots in it;
-- players take the first places, so what the last ones bring stays. Two fireteams: places 1 and 2, 3 and 4.
Config.Squads = { "ALPHA", "BRAVO", "CHARLIE" }
Config.SquadText = { "Attacks: takes and holds the sector being fought over", "Line: repairs your command posts, then holds the front", "Raiders: blows up command posts behind the enemy's front" }
Config.Places = { { "Rifle", "Smg", "Lmg", "Compact" }, { "Rifle", "Smg", "Shotgun", "Dmr" }, { "Rifle", "Compact", "Shotgun", "Sniper" } }
Config.Mark = { Range = 900, Lasts = 45, Every = 1 } -- Every: seconds between two calls of one player
-- What you can tell your squad: a tap on the mark key for the first two, held down for all of them. Order: bots do it
-- when it comes from the squad's leader; Fire: only that fireteam. Needs: who can help with it, and everybody in your army
-- near you hears that one. Tag: what stands over the spot, Lasts: for how long.
Config.Calls = {
	Go = { Name = "GO THERE", Tag = "GO HERE", Text = "Move to my mark", Order = true, Aims = true, Lasts = 45, Sign = "Point" },
	Enemy = { Name = "ENEMY", Tag = "ENEMY", Text = "Enemy in sight", Aims = true, Lasts = 8, Sign = "Point" },
	Go1 = { Name = "FIRETEAM 1, THERE", Tag = "FIRETEAM 1", Text = "Fireteam 1, move to my mark", Order = true, Aims = true, Fire = 1, Lasts = 45, Sign = "Point" },
	Go2 = { Name = "FIRETEAM 2, THERE", Tag = "FIRETEAM 2", Text = "Fireteam 2, move to my mark", Order = true, Aims = true, Fire = 2, Lasts = 45, Sign = "Point" },
	Hold = { Name = "HOLD THERE", Tag = "HOLD HERE", Text = "Dig in at my mark and hold", Order = true, Aims = true, Lasts = 120, Sign = "Fist" },
	Follow = { Name = "FOLLOW ME", Tag = "FOLLOW", Text = "On me, follow", Order = true, Lasts = 120, Sign = "Rally" },
	Medic = { Name = "I NEED A MEDIC", Tag = "MEDIC", Text = "I need a medic", Needs = "Smg", Lasts = 25 },
	Ammo = { Name = "I NEED AMMUNITION", Tag = "AMMO", Text = "I need ammunition", Needs = "Lmg", Lasts = 25 },
	Repair = { Name = "I NEED REPAIRS", Tag = "REPAIR", Text = "I need an engineer", Needs = "Shotgun", Lasts = 25 },
	Yes = { Name = "UNDERSTOOD", Tag = "", Text = "Understood", Lasts = 0 },
	-- what a leader gets from headquarters, see Config.Requests: the whole army hears these
	Strike = { Name = "", Tag = "AIR STRIKE", Text = "Air strike on my mark. Stay clear", Aims = true, Army = true, Lasts = 20, Sign = "Point" },
	Uav = { Name = "", Tag = "SURVEILLANCE", Text = "Surveillance aircraft over my mark", Aims = true, Army = true, Lasts = 14, Sign = "Point" },
	Drop = { Name = "", Tag = "SUPPLY DROP", Text = "Supply drop at my mark", Aims = true, Army = true, Lasts = 40, Sign = "Point" },
	Screen = { Name = "", Tag = "SMOKE", Text = "Smoke screen on my mark", Aims = true, Army = true, Lasts = 10, Sign = "Point" },
} :: { [string]: { Name: string, Tag: string, Text: string, Order: boolean?, Aims: boolean?, Fire: number?, Needs: string?, Army: boolean?, Lasts: number, Sign: string? } } -- Sign: what his arm does, see Pose.Signs
Config.CallOrder = { Leader = { "Go", "Go2", "Hold", "Ammo", "Repair", "Medic", "Follow", "Go1" }, Others = { "Go", "Enemy", "Hold", "Ammo", "Repair", "Medic", "Follow", "Yes" } } -- round the wheel, from the top
Config.Help = { Near = 220, Hears = 200, Damaged = 80 } -- studs: how far a bot comes when asked, who in your army hears you, and how near a broken vehicle an engineer sees to it by himself
Config.Objective = { Near = 250, Since = 20 } -- who gets paid for a squad's objective: those within so many studs, when it was set at least so many seconds before
Config.Supply = { Time = 1.2, Reach = 11, Every = 25 }
Config.Drone = { Speed = 62, Battery = 40, Range = 850, Radius = 24, Damage = 190, Heard = 130, BotHit = 0.07 }
Config.Artillery = { Range = 1300, Near = 70, Delay = 5, Shells = 6, Scatter = 34, Radius = 34, Damage = 170, Every = 75 }
-- What the leader of a squad can ask headquarters for (server Command): he looks at the place, or his drone does. War.Cost
-- has the prices. Delay: seconds until it is there. Every: until the army can have the next one. Near: how close to
-- himself he can have it, in studs. Plane: the aircraft that brings it; not in fog or a storm, and it can be shot down.
Config.Requests = {
	Strike = { Name = "AIR STRIKE", Text = "Four bombs across the line to your mark", Plane = "Fighter", Delay = 12, Every = 180, Near = 110, Coming = "An air strike is on its way. Bombs in %d s", Say = "Fighter inbound. Stay clear of the mark." },
	Drop = { Name = "SUPPLY DROP", Text = "Ammunition, bandages and shells by parachute", Plane = "Plane", Delay = 14, Every = 120, Near = 0, Coming = "A supply drop is on its way. Over the mark in %d s", Say = "Supplies are on their way. Watch for the parachute." },
	Uav = { Name = "SURVEILLANCE", Text = "An aircraft that marks enemies in the open", Plane = "Uav", Delay = 14, Every = 150, Near = 0, Coming = "A surveillance aircraft is on its way. Over the mark in %d s", Say = "Surveillance aircraft is on its way. Watch your maps." },
	Screen = { Name = "SMOKE SCREEN", Text = "A wall of smoke across your view", Delay = 5, Every = 60, Near = 0, Coming = "The guns are laying smoke. First shell in %d s", Say = "Smoke is on its way." },
} :: { [string]: { Name: string, Text: string, Plane: string?, Delay: number, Every: number, Near: number, Coming: string, Say: string } }
Config.RequestOrder = { "Strike", "Drop", "Uav", "Screen" } -- round the wheel, from the top
-- High: how far over the ground they fly. Out: this far past the place they are gone. Speed: on the run to it.
Config.Sorties = { High = 260, Out = 1100, Speed = { Fighter = 235, Plane = 150, Uav = 95 } :: { [string]: number } }
Config.Strike = { Bombs = 4, Apart = 28, Slant = 1.13, Spared = 80 } -- Slant: how far off its army's way it comes in, in radians. Spared: nothing falls this close to the tents where the other army deploys
Config.Watch = { Radius = 150, Lasts = 75, Every = 2.5, Sees = 380, Spots = 4 } -- the circle it flies; seconds over it, and between two looks; how far it makes out a soldier; seconds he stays on the maps
Config.Crate = { Sink = 26, Uses = 16, Lasts = 240, Heal = 60, Near = 32 } -- Uses: how many soldiers it fills up. Near: vehicles this close to it get shells and smoke
Config.Wall = { Shells = 5, Apart = 27, Radius = 18, Lasts = 35 } -- the smoke screen
-- Each army's radar stands behind its headquarters. While it works the army's maps show every aircraft of the enemy's
-- higher than High studs, and his vehicles that move within Ground studs of it; the flak guns shoot as far as they reach in
-- any weather. Without it they only see Blind of that. Hurt: what takes how much of its Health.
Config.Radar = { Every = 1.5, High = 45, Ground = 620, Moves = 4, Blind = 0.65, Health = 300, Blow = 5, Fuse = 6, Repair = 8, Mend = 300, Warn = 45, Reach = 15,
	Hurt = { Bomb = 300, Shell = 170, Charge = 300, Drone = 150, Rocket = 130, HE = 150, AP = 100, Frag = 30 } :: { [string]: number } }
-- Headquarters without a player who leads a squad decides for itself: Think, seconds between two looks; Gap, between two
-- requests; Keeps, the supplies it leaves for vehicles; Crowd, so many enemies in sight within Within studs are worth a strike.
Config.Staff = { Think = 9, Gap = 75, Keeps = 90, Crowd = 3, Within = 40 }
-- The places in a vehicle. A bot takes any that no player is in, but for the passengers' (Rider1, Rider2...).
Config.Crew = {
	Driver = { Name = "Driver", Verb = "Drive" },
	Gunner = { Name = "Gunner", Verb = "Man the gun" },
	Commander = { Name = "Commander", Verb = "Take command" },
	Gunner2 = { Name = "Right gunner", Verb = "Man the gun" },
} :: { [string]: { Name: string, Verb: string, Rides: boolean? } }
for i = 1, 10 do
	Config.Crew["Rider" .. i] = { Name = "Passenger", Verb = "Get in", Rides = true }
end
-- A bot at the wheel gives those who want to come along so many seconds. One that only carries people and stands
-- somewhere empty for so long is brought back to the depot, when nobody is within Unseen of it.
Config.Ride = { Wait = 8, Back = 60, Unseen = 120 }
-- Getting out of an aircraft over the ground: from a hover lower than Rope you slide down a rope, from higher up you hang
-- on a parachute. Sink: studs a second. Start: seconds until a rotor turns fast enough. Crash: a knock that changes its
-- speed by more than this hurts it, by Hurt for every stud a second over that.
Config.Air = { Rope = 55, Still = 12, RopeSink = 24, Sink = 15, Start = 5, Crash = 15, Hurt = 11 }

-- Planes are not for the valley: behind the hills at each army's back is an airfield, and from there they have all this
-- sky, over land that is only there to be looked at (client Far). Main and Side: how far off its middle the two runways are.
Config.Airspace = { HalfX = 3600, HalfZ = 2000, Ceiling = 900 }
Config.Field = { X = -1900, Z = 0, Y = 16, HalfX = 480, HalfZ = 190, Long = 820, Wide = 56, Main = -96, Side = 0, Deploy = { -350, 62 }, Spots = { Plane = { -360, -96 }, Fighter = { -340, 0 } } :: { [string]: { number } } }
-- Stall: too slow to fly. Steep: how far up and down it can point. Lean and Roll: how far it banks, and how fast. Brake: on
-- its wheels, half of it in the air.
export type Wing = { Stall: number, Steep: number, Lean: number, Roll: number, Brake: number }

-- What turns on a vehicle: how far its gun tips and how fast it swings (radians), who aims it, the machine gun in it,
-- and the mount that carries it. Views: where each man looks from; the second one is a key away.
export type Mount = { By: string, Low: number, High: number, Swing: number, Lift: number, Gun: string, Coax: Vector3?, On: string?, Eye: Vector3?, Arc: { number }?, Stiff: boolean?, Seat: Vector3? } -- Seat: where the man behind it sits, from the pivot, with the gun pointing forward. Stiff: built in, the whole plane points it. Arc: for a gun in a door, the middle of what it can turn through and how far to either side. Coax: where the muzzle of that machine gun is, from the pivot, when it sits beside a bigger gun. Eye: where the gunner's sight is, from the pivot
export type Air = { Climb: number, Sink: number, Lift: number, Ceiling: number, Spin: number } -- studs a second up and down, and how fast that changes; how high it may go; how fast it turns without its tail rotor
export type Vehicle = {
	Name: string,
	Pilot: string?, -- what the driver of this one is called
	Air: Air?, -- flies, see Fly
	Wing: Wing?, -- and does it on wings, see Wing
	Sound: string?,
	Crew: { string }, -- in the order in which the places fill up
	Views: { [string]: { string } }, -- by place; Rider for all passengers
	Mounts: { [string]: Mount },
	Tracks: boolean, -- turns on the spot; wheels have to roll
	Fixed: boolean?, -- a gun on its tripod: it stays where it is
	Called: boolean?, -- comes when headquarters sends it, nobody gets into it
	Quiet: number?, -- seconds until the bots at the guns notice it
	Open: boolean, -- everybody in it can be seen and shot
	Slit: Vector3?, -- the driver's glass, from the middle of the body
	-- Room for the passengers: two benches along the sides of a space this big, its floor in the middle at At, as seen from
	-- the ground under the vehicle. A closed one is drawn for those who sit in it. A place with its own spot in the model
	-- (attachment Rider3Seat) is not on a bench.
	Hold: { At: Vector3, Size: Vector3, Sides: boolean?, Across: number? }?, -- Sides: the way in is through a door on either side, not the back. Across: so many men side by side on a bench at the front of it and one at the back instead
	Scale: number?, -- the model is made so much bigger
	Low: number?, -- and the driver sits so much lower in it than it says
	Hands: { [string]: Vector3 }?, -- where he has his, from the ground under the vehicle: DriverRight and DriverLeft
	Health: number, Speed: number, Accel: number, Turn: number,
	Ride: number, -- the hull frame's height over the ground
	Body: Vector3, -- what collides
	Bullet: number, -- how much of a bullet's damage gets through
	First: number, Respawn: number, -- seconds
	-- seconds; BotAfter: math.huge for one that only carries people, a bot then drives it as long as there are any in it
	BotAfter: number, BotStop: number, BotSight: number, -- one nobody wants goes to a bot crew
	Hurt: { [string]: number }, -- out of Health, from the front; see Rules.struck
	Parts: { [string]: number }, -- what can break on its own, and how much it takes
	Shells: { [string]: number }, -- rounds for the main gun
	Reload: number,
	Smoke: number, -- how often it can hide itself
}
Config.Tank = {
	Name = "Tank", Crew = { "Driver", "Gunner", "Commander" }, Tracks = true, Open = false,
	Views = { Driver = { "Chase", "Slit" }, Gunner = { "Sight", "Roof" }, Commander = { "Scope", "Hatch" } },
	Mounts = {
		Turret = { By = "Gunner", Low = -0.14, High = 0.32, Swing = 0.75, Lift = 0.5, Gun = "Coax", Coax = Vector3.new(0.9, 0.2, -2.6), Eye = Vector3.new(-1.4, 1.1, -3.2) },
		Roof = { By = "Commander", Low = -0.12, High = 0.7, Swing = 2.4, Lift = 2, Gun = "Heavy", On = "Turret" },
	},
	Health = 1000, Speed = 30, Accel = 12, Turn = 0.65,
	Ride = 3, Body = Vector3.new(11.4, 4.4, 23), Slit = Vector3.new(-3.4, 1, -11.3), Bullet = 0, -- under the barrel and well beside it
	First = 20, Respawn = 100, BotAfter = 40, BotStop = 95, BotSight = 420,
	Hurt = { Mine = 500, Rocket = 400, AP = 420, HE = 180, Drone = 450, Shell = 500, Frag = 40, Auto = 5, Bomb = 700, Cannon = 4 },
	Parts = { TrackL = 140, TrackR = 140, Engine = 300, Turret = 450, Gun = 450 },
	Shells = { AP = 14, HE = 18 }, Reload = 5, Smoke = 2,
} :: Vehicle
-- Two seats, and both men can be shot.
Config.Truck = {
	Name = "Gun truck", Crew = { "Driver", "Gunner" }, Tracks = false, Open = true,
	Views = { Driver = { "Cab" }, Gunner = { "Gun" } },
	Mounts = { Turret = { By = "Gunner", Low = -0.15, High = 0.7, Swing = 2.6, Lift = 2, Gun = "Heavy" } }, -- any lower and it shoots through its own roof
	Health = 450, Speed = 46, Accel = 16, Turn = 0.95,
	Ride = 2.4, Body = Vector3.new(7, 3.2, 17), Bullet = 0.35,
	First = 12, Respawn = 60, BotAfter = 30, BotStop = 75, BotSight = 380,
	Hurt = { Mine = 450, Rocket = 450, AP = 450, HE = 450, Drone = 450, Shell = 450, Frag = 160, Auto = 110, Bomb = 450, Cannon = 60 },
	Parts = {}, Shells = {}, Reload = 0, Smoke = 0,
} :: Vehicle
-- Takes a squad up to the fighting behind armour that stops rifles, not heavy guns, and gives fire when they are out.
Config.Carrier = {
	Name = "Armoured carrier", Tracks = false, Open = false,
	Crew = { "Driver", "Gunner", "Rider1", "Rider2", "Rider3", "Rider4", "Rider5", "Rider6" },
	Views = { Driver = { "Chase", "Slit" }, Gunner = { "Sight", "Roof" }, Rider = { "Hold", "Chase" } },
	Mounts = { Turret = { By = "Gunner", Low = -0.1, High = 0.9, Swing = 1.6, Lift = 1.2, Gun = "Heavy", Eye = Vector3.new(0.7, 0.5, -0.4) } },
	Health = 600, Speed = 42, Accel = 13, Turn = 0.8,
	Ride = 2.8, Body = Vector3.new(10, 4.6, 24.8), Slit = Vector3.new(-1.8, 2.6, -8), Bullet = 0,
	Hold = { At = Vector3.new(0, 2.3, 4.5), Size = Vector3.new(7, 5, 9) },
	First = 60, Respawn = 90, BotAfter = 60, BotStop = 85, BotSight = 400,
	Hurt = { Mine = 450, Rocket = 600, AP = 600, HE = 350, Drone = 600, Shell = 600, Frag = 60, Auto = 40, Heavy = 7, Bomb = 600, Cannon = 24 },
	Parts = { Engine = 220, Turret = 220 }, Shells = {}, Reload = 0, Smoke = 1,
} :: Vehicle
-- Its cannon eats trucks and carriers and scratches tanks; a tank or two rockets are the end of it.
Config.Ifv = {
	Name = "Fighting vehicle", Tracks = true, Open = false,
	Crew = { "Driver", "Gunner", "Commander", "Rider1", "Rider2", "Rider3", "Rider4" },
	Views = { Driver = { "Chase", "Slit" }, Gunner = { "Sight", "Roof" }, Commander = { "Scope", "Hatch" }, Rider = { "Hold", "Chase" } },
	Mounts = { Turret = { By = "Gunner", Low = -0.12, High = 0.7, Swing = 1.1, Lift = 0.9, Gun = "Auto", Eye = Vector3.new(-1, 0.8, -1.2) } },
	Health = 750, Speed = 36, Accel = 14, Turn = 0.8,
	Ride = 2.7, Body = Vector3.new(10.8, 4.2, 23), Slit = Vector3.new(-1.8, 2, -7), Bullet = 0,
	Hold = { At = Vector3.new(0, 2.1, 7.9), Size = Vector3.new(6.6, 4.8, 6.4) },
	First = 150, Respawn = 120, BotAfter = 60, BotStop = 90, BotSight = 420,
	Hurt = { Mine = 560, Rocket = 500, AP = 650, HE = 300, Drone = 600, Shell = 600, Frag = 50, Auto = 26, Heavy = 2, Bomb = 650, Cannon = 12 },
	Parts = { TrackL = 120, TrackR = 120, Engine = 250, Turret = 300, Gun = 300 }, Shells = {}, Reload = 0, Smoke = 2,
} :: Vehicle
-- An unarmed lorry with benches. Get in the back and a bot takes you to the front.
Config.Lorry = {
	Name = "Transport truck", Tracks = false, Open = true, Mounts = {},
	Crew = { "Driver", "Rider1", "Rider2", "Rider3", "Rider4", "Rider5", "Rider6", "Rider7", "Rider8", "Rider9" },
	Views = { Driver = { "Cab" }, Rider = { "Cab" } },
	Health = 400, Speed = 44, Accel = 13, Turn = 0.8,
	Ride = 2.8, Body = Vector3.new(8.4, 3.4, 25), Bullet = 0.3, Hands = { DriverRight = Vector3.new(-0.45, 7.1, -6), DriverLeft = Vector3.new(-1.95, 7.1, -6) },
	Hold = { At = Vector3.new(0, 5.3, 4.7), Size = Vector3.new(7.8, 5, 13.2) },
	First = 8, Respawn = 45, BotAfter = math.huge, BotStop = 130, BotSight = 0,
	Hurt = { Mine = 400, Rocket = 400, AP = 400, HE = 400, Drone = 400, Shell = 400, Frag = 130, Auto = 90, Bomb = 400, Cannon = 50 },
	Parts = {}, Shells = {}, Reload = 0, Smoke = 0,
} :: Vehicle
-- Takes six men over the front, and two guns in its doors cover them. Rifles wear it down, heavy guns make short work of it.
Config.Heli = {
	Name = "Transport helicopter", Pilot = "Pilot", Tracks = false, Open = true, Sound = "Rotor",
	Crew = { "Driver", "Gunner", "Gunner2", "Rider1", "Rider2", "Rider3", "Rider4", "Rider5", "Rider6" },
	Views = { Driver = { "Chase", "Cab" }, Gunner = { "Gun" }, Gunner2 = { "Gun" }, Rider = { "Cab", "Chase" } },
	Mounts = {
		Left = { By = "Gunner", Low = -1, High = 0.35, Swing = 2.4, Lift = 2, Gun = "Heavy", Arc = { math.pi / 2, 1.1 }, Seat = Vector3.new(0, -2.15, 2.5) },
		Right = { By = "Gunner2", Low = -1, High = 0.35, Swing = 2.4, Lift = 2, Gun = "Heavy", Arc = { -math.pi / 2, 1.1 }, Seat = Vector3.new(0, -2.15, 2.5) },
	},
	Air = { Climb = 24, Sink = 20, Lift = 22, Ceiling = 165, Spin = 2.1 },
	Health = 550, Speed = 82, Accel = 24, Turn = 1.3,
	Ride = 4.6, Body = Vector3.new(9.6, 8, 54), Scale = 1.2, Bullet = 0.2, Hands = { DriverRight = Vector3.new(-1.7, 5.4, -21.45), DriverLeft = Vector3.new(-2.75, 5, -21.1) },
	Hold = { At = Vector3.new(0, 3.5, -10.5), Size = Vector3.new(7.4, 4.7, 12.6), Sides = true, Across = 3 },
	First = 45, Respawn = 150, BotAfter = math.huge, BotStop = 0, BotSight = 420,
	Hurt = { Mine = 550, Rocket = 550, AP = 550, HE = 550, Drone = 550, Shell = 550, Frag = 130, Auto = 95, Heavy = 17, Coax = 9, Bomb = 550, Cannon = 50, Flak = 60 },
	Parts = { Engine = 200, Tail = 130 }, Shells = {}, Reload = 0, Smoke = 0,
} :: Vehicle
-- Brings ten men over the front from the airfield and is gone again. Nothing protects it but its height.
Config.Plane = {
	Name = "Transport plane", Pilot = "Pilot", Tracks = false, Open = true, Sound = "Propeller", Mounts = {},
	Crew = { "Driver", "Rider1", "Rider2", "Rider3", "Rider4", "Rider5", "Rider6", "Rider7", "Rider8", "Rider9", "Rider10" },
	Views = { Driver = { "Chase", "Cab" }, Rider = { "Hold", "Chase" } },
	Air = { Climb = 0, Sink = 0, Lift = 0, Ceiling = 900, Spin = 0 },
	Wing = { Stall = 78, Steep = 0.6, Lean = 0.7, Roll = 0.9, Brake = 24 },
	Health = 900, Speed = 170, Accel = 24, Turn = 0.5,
	Ride = 5.6, Body = Vector3.new(12, 11, 88), Bullet = 0.15,
	Hold = { At = Vector3.new(0, 3.3, -9), Size = Vector3.new(8, 7.4, 40) },
	First = 20, Respawn = 150, BotAfter = math.huge, BotStop = 0, BotSight = 0,
	Hurt = { Mine = 700, Rocket = 700, AP = 900, HE = 900, Drone = 700, Shell = 900, Bomb = 900, Frag = 130, Auto = 70, Flak = 45, Heavy = 15, Coax = 8, Cannon = 45 },
	Parts = { Engine = 320 }, Shells = {}, Reload = 0, Smoke = 0,
} :: Vehicle
-- One man, a gun that points where the plane does, and two bombs. Then it has to go home for more.
Config.Fighter = {
	Name = "Fighter", Pilot = "Pilot", Tracks = false, Open = true, Sound = "Jet",
	Crew = { "Driver" }, Views = { Driver = { "Chase", "Cab" } },
	Mounts = { Nose = { By = "Driver", Low = -0.05, High = 0.05, Swing = 3, Lift = 3, Gun = "Cannon", Arc = { 0, 0.05 }, Stiff = true } },
	Air = { Climb = 0, Sink = 0, Lift = 0, Ceiling = 900, Spin = 0 },
	Wing = { Stall = 100, Steep = 1.25, Lean = 1.25, Roll = 2.6, Brake = 34 },
	Health = 480, Speed = 310, Accel = 46, Turn = 1,
	Ride = 4, Body = Vector3.new(7, 7, 48), Bullet = 0.2, Low = 1.1,
	First = 90, Respawn = 180, BotAfter = 120, BotStop = 0, BotSight = 900,
	Hurt = { Mine = 480, Rocket = 480, AP = 480, HE = 480, Drone = 480, Shell = 480, Bomb = 480, Frag = 130, Auto = 75, Flak = 55, Heavy = 17, Coax = 9, Cannon = 50 },
	Parts = { Engine = 200 }, Shells = { Bomb = 2 }, Reload = 0.4, Smoke = 0,
} :: Vehicle
-- Nobody sits in it. It circles over the fighting and shows its army who stands in the open; see Config.Requests.
Config.Uav = {
	Name = "Surveillance aircraft", Tracks = false, Open = true, Called = true, Quiet = 45, Sound = "Uav", Mounts = {}, Crew = {}, Views = {},
	Air = { Climb = 0, Sink = 0, Lift = 0, Ceiling = 900, Spin = 0 },
	Wing = { Stall = 50, Steep = 0.4, Lean = 0.55, Roll = 1, Brake = 20 },
	Health = 220, Speed = 95, Accel = 14, Turn = 0.95,
	Ride = 3, Body = Vector3.new(4, 3, 20), Bullet = 0.5,
	First = 0, Respawn = 0, BotAfter = math.huge, BotStop = 0, BotSight = 0,
	Hurt = { Mine = 220, Rocket = 220, AP = 220, HE = 220, Drone = 220, Shell = 220, Bomb = 220, Frag = 120, Auto = 90, Flak = 40, Heavy = 30, Coax = 14, Cannon = 60 },
	Parts = {}, Shells = {}, Reload = 0, Smoke = 0,
} :: Vehicle
-- Two barrels against what flies. Its bot shoots at nothing else, and nobody gets it down to where men are.
Config.Flak = {
	Name = "Flak gun", Crew = { "Gunner" }, Tracks = false, Open = true, Fixed = true,
	Views = { Gunner = { "Gun" } },
	Mounts = { Turret = { By = "Gunner", Low = 0.05, High = 1.35, Swing = 1.7, Lift = 1.3, Gun = "Flak" } },
	Health = 220, Speed = 0, Accel = 0, Turn = 0,
	Ride = 1.6, Body = Vector3.new(5, 2.6, 6), Bullet = 0,
	First = 0, Respawn = 150, BotAfter = 20, BotStop = 0, BotSight = 950,
	Hurt = { Rocket = 220, AP = 220, HE = 220, Drone = 220, Shell = 220, Bomb = 220, Frag = 120, Auto = 50, Heavy = 12, Cannon = 24 },
	Parts = {}, Shells = {}, Reload = 0, Smoke = 0,
} :: Vehicle
-- The machine gun in a defence line. An army finds it there with the rest of what it has dug; a bot mans it when nobody does.
Config.Nest = {
	Name = "Machine gun", Crew = { "Gunner" }, Tracks = false, Open = true, Fixed = true,
	Views = { Gunner = { "Gun" } },
	Mounts = { Turret = { By = "Gunner", Low = -0.2, High = 0.45, Swing = 2.6, Lift = 2, Gun = "Tripod", Arc = { 0, 0.8 } } },
	Health = 150, Speed = 0, Accel = 0, Turn = 0,
	Ride = 1.4, Body = Vector3.new(2.6, 2.4, 2.4), Bullet = 0,
	First = 0, Respawn = 150, BotAfter = 40, BotStop = 0, BotSight = 300,
	Hurt = { Rocket = 150, AP = 150, HE = 150, Drone = 150, Shell = 150, Frag = 110, Auto = 50, Heavy = 12, Bomb = 150, Cannon = 24 },
	Parts = {}, Shells = {}, Reload = 0, Smoke = 0,
} :: Vehicle
Config.Vehicles = { Uav = Config.Uav, Plane = Config.Plane, Fighter = Config.Fighter, Flak = Config.Flak, Nest = Config.Nest, Heli = Config.Heli, Tank = Config.Tank, Truck = Config.Truck, Carrier = Config.Carrier, Ifv = Config.Ifv, Lorry = Config.Lorry } :: { [string]: Vehicle }
Config.Breaks = { TrackL = "Left track", TrackR = "Right track", Engine = "Engine", Turret = "Turret drive", Gun = "Main gun", Tail = "Tail rotor" } :: { [string]: string }
-- Inside: seconds for the crew to get a part going again, to that much of its strength, standing still.
-- Outside: seconds for a soldier beside it, and how much of its health that brings back.
-- Engineer: how much more of it he brings back.
-- Supply: how near a depot or a working command post it is loaded again, a round every so many seconds.
Config.Repair = { Engineer = 2, Inside = 10, Patch = 0.6, Outside = 5, Health = 0.2, Supply = 45, Every = 2 }
-- The painted box at headquarters. Long, Wide: studs. Time: seconds in it, standing still. Health: how much armour that
-- brings back. Lasts, Spared: for so many seconds after it a hit does only that share of its damage to parts.
-- Every: seconds until the same vehicle is looked over again.
Config.Inspect = { Long = 28, Wide = 17, Time = 12, Health = 0.5, Lasts = 600, Spared = 0.75, Every = 180 }
Config.Range = { Metres = { 25, 50, 75, 100 }, Group = 5 } -- the boards of the firing range; how many shots make a group
Config.Armoury = { Reach = 14, Every = 15 } -- studs to the counter; seconds until you can change again
-- Guards at the way into headquarters, while their army holds it and a player is within Near studs, until all are beyond
-- Far. Back: seconds until a fallen one is relieved, with nobody closer than Unseen. Sees: studs. Calls: seconds between
-- reports. Salute: seconds until they salute the same officer again; Officer: the career level that makes you one.
Config.Guard = { Near = 450, Far = 560, Unseen = 70, Back = 60, Sees = 230, Calls = 60, Salute = 40, Officer = 37, Gate = 55, Squad = 9 } -- Squad: no number of a real one
-- Supply runs: a transport truck loads at headquarters (Near: studs, Time: seconds) and unloads at a command post of
-- its army (Drop: studs). Each sector on the way is worth Stock supplies, Coins and Xp more. Every: seconds until that
-- post takes more.
Config.Haul = { Near = 20, Time = 5, Drop = 45, Base = { Stock = 8, Coins = 20, Xp = 50 }, Stock = 8, Coins = 15, Xp = 40, Every = 150 }
Config.Report = 30 -- seconds until command answers the same man again
Config.Lookout = 2.3 -- how far over the rim of his hatch a commander looks from: over the gun and the searchlight beside it
Config.Screen = { Spread = 30, Radius = 17, Lasts = 14 } -- a tank's smoke: how far off the clouds stand, how big, how long
Config.Shells = {
	AP = { Name = "Armour-piercing", Velocity = 1700, Drop = 20, Range = 1800, Radius = 7, Damage = 150, Size = 0.8 },
	HE = { Name = "High explosive", Velocity = 1300, Drop = 20, Range = 1600, Radius = 20, Damage = 210, Size = 1.4 },
	Bomb = { Name = "Bomb", Velocity = 0, Drop = 60, Range = 4000, Radius = 30, Damage = 260, Size = 2.2 }, -- as fast as the plane was
} :: { [string]: { Name: string, Velocity: number, Drop: number, Range: number, Radius: number, Damage: number, Size: number } }
Config.Rocket = { Velocity = 420, Drop = 14, Range = 1100, Radius = 15, Damage = 150, Size = 1 }
-- What the T key does. Count: how many a soldier carries, see also More in Config.Fighters.
Config.Gadgets = {
	Launcher = { Name = "Rocket launcher", Count = 1, Text = "For tanks, carriers and low helicopters" },
	Drone = { Name = "FPV drone", Count = 1, Text = "Fly it into a target" },
	Scout = { Name = "Recon drone", Count = 1, Text = "Shows what it sees on your army's maps" },
	Radio = { Name = "Artillery call", Count = 2, Text = "Shells where you look" },
	Frags = { Name = "More grenades", Count = 0, Frags = 2, Text = "Two more hand grenades" },
	Smoke = { Name = "Smoke grenade", Count = 2, Text = "Hides you from eyes and bots" },
	Mines = { Name = "Anti-tank mine", Count = 3, Text = "Waits for an enemy vehicle" },
	Ammo = { Name = "Ammunition box", Count = 2, Text = "Teammates load up at it" },
} :: { [string]: { Name: string, Count: number, Frags: number?, Text: string } }
-- A mine: Reach, how far off it can be laid; Arm, seconds until it is live; Most, how many of one soldier's may lie
-- at once. It only goes off under vehicles. Disarm: seconds for an enemy on foot.
Config.Mine = { Reach = 9, Arm = 2, Most = 6, Lasts = 900, Radius = 9, Damage = 110, Disarm = 3 }
-- Uses: how many soldiers can load up at a box before it is empty.
Config.Box = { Uses = 8, Lasts = 240, Most = 2 }
Config.SmokeFrag = { Fuse = 2.5, Radius = 15, Lasts = 20 }
-- Like the FPV drone, without the charge. Sees: how far it makes out a soldier. Spots: how long he stays on the maps.
Config.Scout = { Speed = 52, Battery = 80, Range = 1100, Sees = 170, Spots = 5, Heard = 90, BotHit = 0.04 }
Config.Spots = 5 -- seconds an enemy stays on the army's maps when somebody marks him
Config.Vests = { -- Torso: how much of a body hit gets through. Speed: on foot. Gear: what the others see, as in Config.Wear
	Light = { Name = "Light rig", Torso = 1.15, Speed = 1.06, Gear = "Rig" },
	Standard = { Name = "Plate carrier", Torso = 1, Speed = 1 },
	Heavy = { Name = "Heavy armour", Torso = 0.78, Speed = 0.92, Gear = "Heavy" },
} :: { [string]: { Name: string, Torso: number, Speed: number, Gear: string? } }
Config.VestOrder = { "Light", "Standard", "Heavy" }

-- What a soldier can wear instead of what he is issued. Looks only: nothing here has a number that counts in a fight,
-- shots hit the body and never what hangs on it, and no uniform is much darker or lighter than the one its army
-- issues, so that nobody hides better and everybody can still tell friend from enemy.
-- Army: only that one has it. Gear: a model in Assets.Gear. Like: a piece another fighter of the army is issued.
-- Top, Legs: a tint over the issued cloth. Glove: the colour of the gloves.
Config.Wear = {
	NoHat = { Name = "Bare head", Level = 1 },
	Boonie = { Name = "Boonie hat", Level = 2, Like = "Dmr.Boonie" },
	Beanie = { Name = "Knitted cap", Level = 2, Army = "Blue", Gear = "Beanie" },
	Cap = { Name = "Field cap", Level = 2, Army = "Red", Gear = "Cap" },
	Helmet = { Name = "Combat helmet", Level = 4, Army = "Blue", Like = "Smg.Helmet" },
	Steel = { Name = "Steel helmet", Level = 4, Army = "Red", Gear = "Steel" },
	HighCut = { Name = "High-cut helmet", Level = 16, Army = "Blue", Gear = "HighCut" },
	Visor = { Name = "Helmet with visor", Level = 23, Like = "Shotgun.Helmet" },
	NoMask = { Name = "Face open", Level = 1 },
	Shemagh = { Name = "Shemagh", Level = 6, Army = "Red", Gear = "Shemagh" },
	GasMask = { Name = "Gas mask", Level = 20, Gear = "GasMask" },
	Glasses = { Name = "Ballistic glasses", Level = 3, Gear = "Glasses" },
	Goggles = { Name = "Dust goggles", Level = 10, Gear = "Goggles" },
	Headset = { Name = "Headset", Level = 13, Gear = "Headset" },
	Worn = { Name = "Field-worn white", Level = 5, Army = "Blue", Top = rgb(246, 238, 222), Legs = rgb(232, 220, 200) },
	Frost = { Name = "Frost", Level = 15, Army = "Blue", Top = rgb(228, 238, 252), Legs = rgb(228, 238, 252) },
	Ash = { Name = "White over ash grey", Level = 25, Army = "Blue", Legs = rgb(220, 222, 226) },
	Dry = { Name = "Dry grass", Level = 5, Army = "Red", Top = rgb(255, 238, 200), Legs = rgb(255, 238, 200) },
	Pine = { Name = "Pine", Level = 15, Army = "Red", Top = rgb(214, 242, 216), Legs = rgb(214, 242, 216) },
	Dust = { Name = "Green over dust brown", Level = 25, Army = "Red", Legs = rgb(255, 228, 204) },
	Black = { Name = "Black gloves", Level = 1, Glove = rgb(34, 34, 36) },
	Grey = { Name = "Grey gloves", Level = 4, Army = "Blue", Glove = rgb(112, 116, 120) },
	White = { Name = "Winter gloves", Level = 8, Army = "Blue", Glove = rgb(196, 196, 190) },
	Brown = { Name = "Leather gloves", Level = 4, Army = "Red", Glove = rgb(92, 66, 44) },
	Olive = { Name = "Olive gloves", Level = 8, Army = "Red", Glove = rgb(78, 82, 56) },
	NoPack = { Name = "No pack", Level = 1 },
	Patrol = { Name = "Patrol pack", Level = 3, Like = "Lmg.Backpack" },
	RadioPack = { Name = "Radio pack", Level = 14, Gear = "Radio" },
	Rucksack = { Name = "Rucksack", Level = 28, Gear = "Rucksack" },
	Holster = { Name = "Leg holster", Level = 6, Gear = "Holster" },
	KneePads = { Name = "Knee pads", Level = 7, Gear = "KneePads" },
} :: { [string]: Item }
Config.WearOrder = {
	Head = { "NoHat", "Boonie", "Beanie", "Cap", "Helmet", "Steel", "HighCut", "Visor" },
	Face = { "NoMask", "Shemagh", "GasMask" },
	Eyes = { "Glasses", "Goggles" },
	Ears = { "Headset" },
	Uniform = { "Worn", "Frost", "Ash", "Dry", "Pine", "Dust" },
	Gloves = { "Black", "Grey", "White", "Brown", "Olive" },
	Back = { "NoPack", "Patrol", "RadioPack", "Rucksack" }, -- a medic keeps his: the wounded have to know who to call
	Belt = { "Holster" },
	Knees = { "KneePads" },
} :: { [string]: { string } }
Config.WearNames = { Head = "Headgear", Face = "Face", Eyes = "Eyes", Ears = "Ears", Uniform = "Uniform", Gloves = "Gloves", Vest = "Vest", Back = "Backpack", Belt = "Belt", Knees = "Knees" } :: { [string]: string }
-- Looking and aiming. Steady: the share of the recoil the shoulder takes once the sights are up. Breath: how far
-- the sights wander, degrees. Focus: Shift with the sights up holds your breath and narrows the view to this share.
Config.Aim = { Fov = 74, Steady = 0.6, Breath = 0.25, Focus = 0.72 }
Config.Gravity = 35 -- real gravity at this scale, for bullets and what is thrown
-- Signs of cheating, see Watch: 1 is enough to be taken off the server, and all of it is forgotten after Fade seconds.
Config.Cheats = {
	Fade = 300,
	Weight = {
		Moved = 0.2, -- put back where he was last in order, on foot, at the wheel or with a drone
		Spam = 0.002, -- a message beyond the many a second that are allowed
		Broken = 0.05, -- a message the game never sends
		Behind = 0.01, -- a round that left his gun backwards
		Aim = 0, -- see Rules.tooGood
	} :: { [string]: number },
	Run = 60, -- shots that are looked at together
}
-- What to press, told the first time it is needed (client Advice). By: what he has to do once so that it never comes back;
-- without that it goes once it was read. The first that fits is told, and its place in the list is what is saved: add new
-- ones at the end. %s is what he brought.
Config.Advice = {
	{ Id = "Bandage", By = "Bandage", Text = "You are wounded. Get behind something, then <Bandage> to dress it." },
	{ Id = "Cover", By = "Crouch", Text = "They are shooting at you. <Crouch> to crouch: you are harder to hit, and your own aim is steadier." },
	{ Id = "Swap", By = "Swap", Text = "No rounds left. <Swap> for your sidearm, and fill up at an ammunition box or at headquarters." },
	{ Id = "Reload", By = "Reload", Text = "<Reload> to reload. What is left in the magazine is not lost." },
	{ Id = "Breath", By = "Breath", Text = "<Run> while you aim holds your breath, and the sight stays still." },
	{ Id = "Aim", By = "Aim", Text = "<Aim> to use the sights. From the hip you only hit what is close." },
	{ Id = "Take", Text = "You are where you are needed. Stay near the flag until it is yours: the more of you, the sooner." },
	{ Id = "Run", By = "Sprint", Text = "<Run> to run. It tires you, and firing stops it." },
	{ Id = "Gadget", By = "Gadget", Text = "<Gadget> for what you brought: %s." },
	{ Id = "Map", By = "Map", Text = "<Map> for the map: the front, your army and its vehicles, and what is fought over." },
	{ Id = "Frag", By = "Frag", Text = "<Frag> throws a grenade. Good against whoever sits in a trench or behind a wall." },
	{ Id = "Mark", By = "Mark", Text = "<Mark> shows your army what you look at. Hold it to ask for a medic, ammunition or support." },
	{ Id = "Glint", Text = "That flash is the sun in a scope, and it is pointed at you. Get behind something." },
} :: { { Id: string, By: string?, Text: string } }
-- What every player sets for himself. Words: for a choice of two, 0 and 1. Without a name it is nothing to choose.
Config.Settings = {
	{ Id = "Look", Name = "LOOKING AROUND", Text = "How fast the view turns", Low = 0.2, High = 3, Step = 0.05, Start = 1 },
	{ Id = "Sights", Name = "WITH THE SIGHTS UP", Text = "On top of that, while you aim", Low = 0.2, High = 2, Step = 0.05, Start = 1 },
	{ Id = "Scope", Name = "THROUGH A SCOPE", Text = "On top of that, with 3x and more", Low = 0.2, High = 2, Step = 0.05, Start = 1 },
	{ Id = "Fov", Name = "FIELD OF VIEW", Text = "In degrees, from top to bottom. More shows more, but smaller", Low = 62, High = 90, Step = 1, Start = Config.Aim.Fov },
	{ Id = "AimKey", Name = "AIMING", Text = "Hold the button, or press it once to aim and once to stop", Low = 0, High = 1, Step = 1, Start = 0, Words = { "HOLD", "PRESS" } },
	{ Id = "RunKey", Name = "SPRINTING", Text = "The same for the sprint key", Low = 0, High = 1, Step = 1, Start = 0, Words = { "HOLD", "PRESS" } },
	{ Id = "Radio", Name = "VOICES ON THE RADIO", Text = "What headquarters tells you, spoken. It is always there to read as well", Low = 0, High = 1, Step = 0.05, Start = 0.6 },
	{ Id = "Valley", Name = "WIND, RAIN AND DISTANT GUNS", Text = "What you hear when nothing happens near you", Low = 0, High = 1.5, Step = 0.05, Start = 1 },
	{ Id = "Shake", Name = "CAMERA SHAKE", Text = "From blasts, near misses and wounds", Low = 0, High = 1, Step = 0.05, Start = 1 },
	{ Id = "Advice", Name = "ADVICE", Text = "What to press, the first time you need it. Turned off and on again, it starts anew", Low = 0, High = 1, Step = 1, Start = 1, Words = { "OFF", "ON" } },
	{ Id = "Learned", Name = "", Text = "", Low = 0, High = 2 ^ 31, Step = 1, Start = 0 }, -- of Config.Advice, a bit each
} :: { { Id: string, Name: string, Text: string, Low: number, High: number, Step: number, Start: number, Words: { string }? } }

local function weapon(w: any): Weapon
	return w
end
Config.Weapons = {
	Rifle = weapon({ Name = "R4 Carbine", Class = "Assault rifle", Level = 1, Damage = 36, MinDamage = 24, Range = 260, MaxRange = 1100, Velocity = 2700, Rpm = 720, Auto = true, Mag = 30, Spare = 5, Reload = 2.6, Pellets = 1, Spread = 3.4, AimSpread = 0.06, Kick = 0.85, Drift = 0.3, AimFov = 48, AimTime = 0.24, Weight = 1, Length = 3.1, Sound = "Rifle", Pitch = 1 }),
	Smg = weapon({ Name = "V9 Submachine Gun", Class = "Submachine gun", Level = 1, Damage = 27, MinDamage = 14, Range = 110, MaxRange = 500, Velocity = 1300, Rpm = 850, Auto = true, Mag = 30, Spare = 5, Reload = 2.2, Pellets = 1, Spread = 2.6, AimSpread = 0.2, Kick = 0.55, Drift = 0.28, AimFov = 54, AimTime = 0.18, Weight = 1.05, Length = 2.3, Sound = "Smg", Pitch = 1 }),
	Shotgun = weapon({ Name = "S12 Pump", Class = "Shotgun", Level = 2, Damage = 17, MinDamage = 4, Range = 40, MaxRange = 190, Velocity = 1350, Rpm = 65, Auto = false, Mag = 7, Spare = 4, Reload = 3.6, Pellets = 9, Spread = 4, AimSpread = 2.6, Kick = 4, Drift = 0.9, AimFov = 58, AimTime = 0.24, Weight = 1, Length = 3.4, Sound = "Shotgun", Pitch = 1, Works = "PUMP" }),
	Dmr = weapon({ Name = "DM-20", Class = "Marksman rifle", Level = 5, Damage = 56, MinDamage = 42, Range = 420, MaxRange = 1400, Velocity = 2900, Rpm = 280, Auto = false, Mag = 20, Spare = 4, Reload = 2.9, Pellets = 1, Spread = 4.6, AimSpread = 0.03, Kick = 1.9, Drift = 0.45, AimFov = 22, AimTime = 0.32, Weight = 0.95, Length = 3.7, Sound = "Dmr", Pitch = 1 }),
	Lmg = weapon({ Name = "MG-240", Class = "Machine gun", Level = 7, Damage = 40, MinDamage = 28, Range = 300, MaxRange = 1200, Velocity = 2800, Rpm = 650, Auto = true, Mag = 100, Spare = 2, Reload = 6.2, Pellets = 1, Spread = 6, AimSpread = 0.14, Kick = 0.95, Drift = 0.5, AimFov = 52, AimTime = 0.42, Weight = 0.82, Length = 4.2, Sound = "Lmg", Pitch = 1 }),
	Coax = weapon({ Name = "Tank machine gun", Class = "Vehicle", Level = 1, Damage = 34, MinDamage = 24, Range = 320, MaxRange = 1300, Velocity = 2800, Rpm = 620, Auto = true, Mag = 150, Spare = 0, Reload = 6, Pellets = 1, Spread = 0.4, AimSpread = 0.4, Kick = 0, Drift = 0, AimFov = 40, AimTime = 0.2, Weight = 1, Length = 4, Sound = "Lmg", Pitch = 1.05 }),
	Tripod = weapon({ Name = "Mounted machine gun", Class = "Vehicle", Level = 1, Damage = 40, MinDamage = 28, Range = 360, MaxRange = 1300, Velocity = 2800, Rpm = 600, Auto = true, Mag = 100, Spare = 0, Reload = 5, Pellets = 1, Spread = 0.35, AimSpread = 0.35, Kick = 0, Drift = 0, AimFov = 40, AimTime = 0.2, Weight = 1, Length = 5, Sound = "Lmg", Pitch = 0.95 }),
	Heavy = weapon({ Name = "Heavy machine gun", Class = "Vehicle", Level = 1, Damage = 46, MinDamage = 34, Range = 450, MaxRange = 1500, Velocity = 2900, Rpm = 480, Auto = true, Mag = 100, Spare = 0, Reload = 5, Pellets = 1, Spread = 0.3, AimSpread = 0.3, Kick = 0, Drift = 0, AimFov = 40, AimTime = 0.2, Weight = 1, Length = 5, Sound = "Lmg", Pitch = 0.8 }),
	Auto = weapon({ Name = "30 mm cannon", Class = "Vehicle", Level = 1, Damage = 95, MinDamage = 85, Range = 700, MaxRange = 1600, Velocity = 2600, Rpm = 210, Auto = true, Mag = 40, Spare = 0, Reload = 7, Pellets = 1, Spread = 0.3, AimSpread = 0.3, Kick = 0, Drift = 0, AimFov = 40, AimTime = 0.2, Weight = 1, Length = 6, Sound = "Sniper", Pitch = 0.72 }),
	Cannon = weapon({ Name = "20 mm cannon", Class = "Vehicle", Level = 1, Damage = 70, MinDamage = 55, Range = 700, MaxRange = 1600, Velocity = 2900, Rpm = 900, Auto = true, Mag = 90, Spare = 0, Reload = 7, Pellets = 1, Spread = 0.5, AimSpread = 0.5, Kick = 0, Drift = 0, AimFov = 40, AimTime = 0.2, Weight = 1, Length = 6, Sound = "Lmg", Pitch = 0.7 }),
	Flak = weapon({ Name = "23 mm twin cannon", Class = "Vehicle", Level = 1, Damage = 60, MinDamage = 50, Range = 900, MaxRange = 1600, Velocity = 2700, Rpm = 420, Auto = true, Mag = 50, Spare = 0, Reload = 6, Pellets = 1, Spread = 0.6, AimSpread = 0.6, Kick = 0, Drift = 0, AimFov = 40, AimTime = 0.2, Weight = 1, Length = 6, Sound = "Sniper", Pitch = 0.9 }),
	Sniper = weapon({ Name = "LR-308", Class = "Sniper rifle", Level = 9, Damage = 110, MinDamage = 88, Range = 600, MaxRange = 1600, Velocity = 3000, Rpm = 42, Auto = false, Mag = 5, Spare = 5, Reload = 3.4, Pellets = 1, Spread = 7, AimSpread = 0, Kick = 4.6, Drift = 0.8, AimFov = 11, AimTime = 0.4, Weight = 0.92, Length = 4, Sound = "Sniper", Pitch = 1, Works = "BOLT" }),
	-- second guns: each trades something for what it gains
	Battle = weapon({ Name = "B7 Battle Rifle", Class = "Battle rifle", Level = 6, Damage = 50, MinDamage = 36, Range = 340, MaxRange = 1300, Velocity = 2800, Rpm = 520, Auto = true, Mag = 20, Spare = 5, Reload = 2.8, Pellets = 1, Spread = 4.2, AimSpread = 0.05, Kick = 1.5, Drift = 0.45, AimFov = 44, AimTime = 0.3, Weight = 0.96, Length = 3.5, Sound = "Rifle", Pitch = 0.88 }),
	Compact = weapon({ Name = "K4 Compact", Class = "Compact carbine", Level = 3, Damage = 32, MinDamage = 20, Range = 170, MaxRange = 800, Velocity = 2300, Rpm = 760, Auto = true, Mag = 30, Spare = 5, Reload = 2.4, Pellets = 1, Spread = 3, AimSpread = 0.12, Kick = 0.85, Drift = 0.4, AimFov = 52, AimTime = 0.2, Weight = 1.02, Length = 2.6, Sound = "Rifle", Pitch = 1.1 }),
	AutoShotgun = weapon({ Name = "S8 Automatic", Class = "Shotgun", Level = 14, Damage = 12, MinDamage = 3, Range = 34, MaxRange = 170, Velocity = 1350, Rpm = 200, Auto = false, Mag = 8, Spare = 4, Reload = 3.2, Pellets = 9, Spread = 5, AimSpread = 3.4, Kick = 3, Drift = 0.9, AimFov = 58, AimTime = 0.24, Weight = 0.98, Length = 3.5, Sound = "Shotgun", Pitch = 1.08 }),
	HeavyDmr = weapon({ Name = "SV-7 Marksman Rifle", Class = "Marksman rifle", Level = 18, Damage = 70, MinDamage = 54, Range = 480, MaxRange = 1500, Velocity = 2700, Rpm = 190, Auto = false, Mag = 10, Spare = 5, Reload = 3, Pellets = 1, Spread = 5.4, AimSpread = 0.02, Kick = 2.7, Drift = 0.55, AimFov = 22, AimTime = 0.36, Weight = 0.92, Length = 3.9, Sound = "Dmr", Pitch = 0.9 }),
	LightLmg = weapon({ Name = "RP-74", Class = "Light machine gun", Level = 22, Damage = 35, MinDamage = 24, Range = 280, MaxRange = 1100, Velocity = 2750, Rpm = 620, Auto = true, Mag = 60, Spare = 3, Reload = 3.8, Pellets = 1, Spread = 4.6, AimSpread = 0.1, Kick = 0.85, Drift = 0.42, AimFov = 48, AimTime = 0.32, Weight = 0.92, Length = 3.9, Sound = "Lmg", Pitch = 1.12 }),
	Precision = weapon({ Name = "TR-10 Precision", Class = "Sniper rifle", Level = 27, Damage = 76, MinDamage = 62, Range = 560, MaxRange = 1500, Velocity = 2850, Rpm = 95, Auto = false, Mag = 10, Spare = 4, Reload = 3, Pellets = 1, Spread = 7, AimSpread = 0.01, Kick = 3.4, Drift = 0.7, AimFov = 13, AimTime = 0.38, Weight = 0.94, Length = 3.8, Sound = "Sniper", Pitch = 1.1 }),
	Pistol = weapon({ Name = "P17 Sidearm", Class = "Sidearm", Level = 1, Damage = 30, MinDamage = 15, Range = 70, MaxRange = 350, Velocity = 1250, Rpm = 380, Auto = false, Mag = 17, Spare = 3, Reload = 1.8, Pellets = 1, Spread = 2.4, AimSpread = 0.3, Kick = 1.5, Drift = 0.4, AimFov = 60, AimTime = 0.15, Weight = 1.05, Length = 0.75, Sound = "Pistol", Pitch = 1 }),
	Revolver = weapon({ Name = "M44 Revolver", Class = "Sidearm", Level = 11, Damage = 62, MinDamage = 30, Range = 90, MaxRange = 420, Velocity = 1500, Rpm = 140, Auto = false, Mag = 6, Spare = 5, Reload = 3, Pellets = 1, Spread = 3, AimSpread = 0.18, Kick = 4.2, Drift = 0.8, AimFov = 58, AimTime = 0.2, Weight = 1.02, Length = 1.1, Sound = "Pistol", Pitch = 0.72 }),
} :: { [string]: Weapon }
Config.SideOrder = { "Pistol", "Revolver" } -- anyone may carry any of these

-- What can be fitted to a gun. The numbers multiply those of the bare gun (Fov replaces its AimFov); every part gives
-- something and takes something. Loud, Flash, Breath: see Weapon. Steady: recoil and sway once you lie down.
-- Seen: it gives you away. Laser and light: bots spot you from further off too. Scopes: a flash, by day and only for the
-- one they are pointed at.
Config.Parts = {
	Irons = { Slot = "Optic", Name = "Iron sights", Level = 1, AimTime = 0.87, Weight = 1.01, Breath = 1.35, Fov = 54 },
	RedDot = { Slot = "Optic", Name = "Red dot", Level = 1, Fov = 50 },
	Holo = { Slot = "Optic", Name = "Holographic", Level = 5, AimTime = 1.08, Weight = 0.99, Drift = 0.82, Fov = 50 },
	Prism = { Slot = "Optic", Name = "3x prism", Level = 11, AimTime = 1.16, Weight = 0.99, Fov = 28 },
	Scope = { Slot = "Optic", Name = "4x scope", Level = 17, AimTime = 1.3, Weight = 0.98, Fov = 22, Seen = true },
	LongScope = { Slot = "Optic", Name = "8x scope", Level = 20, AimTime = 1.5, Weight = 0.96, Fov = 11, Seen = true },
	FlashHider = { Slot = "Muzzle", Name = "Flash hider", Level = 2, AimTime = 1.03, Flash = 0.25 },
	Compensator = { Slot = "Muzzle", Name = "Compensator", Level = 7, Drift = 0.68, Kick = 0.92, Spread = 1.15, Flash = 1.4 },
	Brake = { Slot = "Muzzle", Name = "Muzzle brake", Level = 16, Kick = 0.75, AimTime = 1.05, Flash = 1.6, Loud = 1.35 },
	Suppressor = { Slot = "Muzzle", Name = "Suppressor", Level = 24, Velocity = 0.93, Range = 0.85, AimTime = 1.12, Weight = 0.98, Flash = 0, Loud = 0.3 },
	Choke = { Slot = "Muzzle", Name = "Full choke", Level = 6, Spread = 0.8, AimSpread = 0.65, Kick = 1.12 },
	Vertical = { Slot = "Grip", Name = "Vertical grip", Level = 3, Kick = 0.84, AimTime = 1.08 },
	Angled = { Slot = "Grip", Name = "Angled grip", Level = 9, AimTime = 0.89, Kick = 1.08 },
	Bipod = { Slot = "Grip", Name = "Bipod", Level = 12, Steady = 0.45, AimTime = 1.1, Weight = 0.97 },
	Skeleton = { Slot = "Stock", Name = "Skeleton stock", Level = 8, AimTime = 0.86, Weight = 1.03, Kick = 1.2, Breath = 1.2 },
	Marksman = { Slot = "Stock", Name = "Marksman stock", Level = 19, Kick = 0.86, Breath = 0.65, AimTime = 1.15, Weight = 0.97 },
	Pad = { Slot = "Stock", Name = "Recoil pad", Level = 2, Kick = 0.88, AimTime = 1.07 },
	Slim = { Slot = "Guard", Name = "Slim handguard", Level = 13, AimTime = 0.93, AimSpread = 0.6, Kick = 1.1 },
	Covers = { Slot = "Guard", Name = "Railed handguard", Level = 4, Kick = 0.94, Drift = 0.8, AimTime = 1.06, Weight = 0.98 },
	Laser = { Slot = "Laser", Name = "Aiming laser", Level = 10, Spread = 0.6, AimTime = 1.04, Seen = true },
	Light = { Slot = "Light", Name = "Weapon light", Level = 4, Weight = 0.99, AimTime = 1.03, Seen = true },
	Extended = { Slot = "Mag", Name = "Extended magazine", Level = 15, Mag = 1.5, Spare = 0.6, Reload = 1.2, AimTime = 1.07, Weight = 0.97 },
	Short = { Slot = "Mag", Name = "Short magazine", Level = 2, Mag = 0.67, Spare = 1.4, Reload = 0.78, AimTime = 0.93 },
} :: { [string]: { [string]: any } }
Config.SlotOrder = { "Optic", "Muzzle", "Guard", "Grip", "Laser", "Light", "Mag", "Stock" }
Config.SlotNames = { Optic = "Optic", Muzzle = "Muzzle", Guard = "Handguard", Grip = "Grip", Laser = "Laser", Light = "Flashlight", Mag = "Magazine", Stock = "Stock" } :: { [string]: string }

-- Which parts each gun takes; the first is what it comes with, "" is nothing there. A slot that is missing here
-- does not exist on that gun: nobody hangs a handguard on a pistol.
local MUZZLE, GRIP = { "", "FlashHider", "Compensator", "Brake", "Suppressor" }, { "", "Vertical", "Angled", "Bipod" }
local STOCK, GUARD = { "", "Skeleton", "Marksman", "Pad" }, { "", "Slim", "Covers" }
local LASER, LIGHT, MAG = { "", "Laser" }, { "", "Light" }, { "", "Extended", "Short" }
local DOT, LONG = { "RedDot", "Irons", "Holo", "Prism", "Scope" }, { "LongScope", "Irons", "RedDot", "Holo", "Prism", "Scope" }
Config.Fit = {
	Rifle = { Optic = DOT, Muzzle = { "FlashHider", "", "Compensator", "Brake", "Suppressor" }, Guard = GUARD, Grip = GRIP, Laser = LASER, Light = LIGHT, Mag = MAG, Stock = STOCK },
	Battle = { Optic = DOT, Muzzle = MUZZLE, Guard = { "", "Covers" }, Grip = GRIP, Laser = LASER, Light = LIGHT, Mag = MAG, Stock = STOCK },
	Smg = { Optic = DOT, Muzzle = MUZZLE, Guard = { "", "Covers" }, Grip = { "Vertical", "", "Angled" }, Laser = LASER, Light = LIGHT, Mag = MAG, Stock = STOCK },
	Compact = { Optic = DOT, Muzzle = { "Compensator", "", "FlashHider", "Brake", "Suppressor" }, Guard = GUARD, Grip = { "", "Vertical", "Angled" }, Laser = LASER, Light = LIGHT, Mag = MAG, Stock = { "", "Marksman", "Pad" } },
	Shotgun = { Optic = { "RedDot", "Irons", "Holo" }, Muzzle = { "", "Choke", "Brake", "Suppressor" }, Laser = LASER, Light = LIGHT, Mag = { "", "Extended" }, Stock = { "", "Pad" } },
	AutoShotgun = { Optic = { "RedDot", "Irons", "Holo" }, Muzzle = { "", "Choke", "Brake", "Suppressor" }, Guard = { "", "Covers" }, Grip = { "Vertical", "", "Angled" }, Laser = LASER, Light = LIGHT, Mag = MAG, Stock = STOCK },
	Lmg = { Optic = DOT, Muzzle = MUZZLE, Grip = { "Bipod", "", "Vertical" }, Laser = LASER, Light = LIGHT, Mag = MAG, Stock = { "", "Pad" } },
	LightLmg = { Optic = DOT, Muzzle = MUZZLE, Guard = { "", "Covers" }, Grip = { "Bipod", "", "Vertical", "Angled" }, Laser = LASER, Light = LIGHT, Mag = MAG, Stock = STOCK },
	Dmr = { Optic = { "Scope", "Irons", "RedDot", "Holo", "Prism", "LongScope" }, Muzzle = MUZZLE, Guard = GUARD, Grip = { "Bipod", "", "Vertical", "Angled" }, Laser = LASER, Light = LIGHT, Mag = MAG, Stock = { "", "Pad" } },
	HeavyDmr = { Optic = { "Scope", "Irons", "RedDot", "Holo", "Prism", "LongScope" }, Muzzle = MUZZLE, Guard = GUARD, Grip = GRIP, Laser = LASER, Light = LIGHT, Mag = MAG, Stock = STOCK },
	Sniper = { Optic = LONG, Muzzle = MUZZLE, Grip = { "", "Bipod" }, Laser = LASER, Light = LIGHT, Mag = { "", "Extended" }, Stock = { "", "Pad" } },
	Precision = { Optic = LONG, Muzzle = { "Suppressor", "", "FlashHider", "Compensator", "Brake" }, Guard = { "", "Covers" }, Grip = { "Bipod", "", "Vertical", "Angled" }, Laser = LASER, Light = LIGHT, Mag = MAG, Stock = { "", "Skeleton", "Pad" } },
	Pistol = { Optic = { "Irons", "RedDot" }, Muzzle = { "", "Compensator", "Suppressor" }, Laser = LASER, Light = LIGHT, Mag = { "", "Extended" } },
	Revolver = { Optic = { "Irons", "RedDot" }, Laser = LASER },
	Heavy = {}, Coax = {}, Auto = {}, Tripod = {}, Cannon = {}, Flak = {},
} :: { [string]: { [string]: { string } } }
-- What moves on a gun when it is fired and loaded, by the names of the parts in its model. Handle: what the bolt is pulled
-- by, from the grip (Right: with the right hand), and Back how far. Locks: the bolt stays back on an empty magazine.
-- Tap: one tap on a catch closes it again. Shells: no magazine, Port is where they go in. Axis: how high the bolt lies that is turned by hand.
Config.Action = {
	Rifle = { Moves = { "Bolt" }, Handle = Vector3.new(-0.13, 0.3, -0.42), Tap = true, Back = 0.28, Locks = true },
	Battle = { Moves = { "Bolt" }, Handle = Vector3.new(-0.14, 0.5, -1.15), Back = 0.3, Locks = true },
	Smg = { Moves = { "Bolt" }, Handle = Vector3.new(-0.1, 0.53, -1.15), Back = 0.28, Locks = true },
	Compact = { Moves = { "Bolt" }, Handle = Vector3.new(0.16, 0.36, -0.55), Right = true, Back = 0.3 },
	Shotgun = { Moves = {}, Port = Vector3.new(0, -0.02, -0.62), Back = 0.38, Shells = true },
	AutoShotgun = { Moves = { "gate_low" }, Handle = Vector3.new(0.17, 0.5, -0.7), Right = true, Back = 0.3 },
	Dmr = { Moves = { "Bolt" }, Handle = Vector3.new(-0.12, 0.25, -0.34), Tap = true, Back = 0.28, Locks = true },
	HeavyDmr = { Moves = { "Bolt" }, Handle = Vector3.new(0.15, 0.28, -0.6), Right = true, Back = 0.3, Locks = true },
	Lmg = { Moves = { "Bolt", "Slide" }, Handle = Vector3.new(0.25, 0.42, -0.45), Right = true, Back = 0.3 },
	LightLmg = { Moves = { "Bolt" }, Handle = Vector3.new(0.16, 0.4, -0.55), Right = true, Back = 0.3 },
	Sniper = { Moves = { "Bolter" }, Handle = Vector3.new(0.17, 0.14, -0.28), Right = true, Back = 0.4, Locks = true, Axis = 0.18 },
	Precision = { Moves = { "Bolt" }, Handle = Vector3.new(-0.12, 0.26, -0.3), Tap = true, Back = 0.28, Locks = true },
	Pistol = { Moves = { "Slide", "Slide Bits" }, Handle = Vector3.new(0, 0.25, 0), Back = 0.2, Locks = true },
	Revolver = { Moves = {}, Back = 0 },
} :: { [string]: { Moves: { string }, Handle: Vector3?, Port: Vector3?, Right: boolean?, Tap: boolean?, Back: number, Locks: boolean?, Shells: boolean?, Axis: number? } }
Config.Lit = 0.85 -- a laser or a light that is on: bots see its owner this far even at night, 1 as by day
Config.PrimaryOrder = { "Rifle", "Smg", "Shotgun", "Compact", "Dmr", "Lmg", "Sniper" }

-- Seven fighters. Each is built around one weapon, so that weapon's id is also the fighter's id, and its level the one
-- that unlocks him. Guns: what he may carry, his own first. Gadgets: what he may bring, his usual one first. More: how
-- many more of one he carries than others do. Quick: the work he is faster at, by the name of its prompt, in shares of
-- the usual time. Spots: seconds an enemy he marks stays on his army's maps.
Config.Fighters = {
	Rifle = { Name = "Assault", Text = "Takes ground and holds it. Good at any range, and the one to be while you learn. Flies an FPV drone into the enemy (<Gadget>).", Frags = 2, Bandages = 2, Gadgets = { "Drone", "Launcher", "Frags", "Smoke" }, Guns = { "Rifle", "Battle" } },
	Smg = { Name = "Medic", Text = "Keeps the squad alive: gets the fallen up in half the time, treats the wounded (<Bandage>) and throws smoke to work behind (<Gadget>).", Frags = 1, Bandages = 6, Heals = true, Gadgets = { "Smoke", "Frags" }, Quick = { Revive = 0.5 }, Guns = { "Smg", "Compact" } },
	Shotgun = { Name = "Engineer", Text = "Repairs vehicles and command posts, or blows them up, in half the time. Lays anti-tank mines (<Gadget>). Deadly indoors and in trenches.", Frags = 3, Bandages = 2, Gadgets = { "Mines", "Frags", "Smoke" }, Quick = { Repair = 0.5, Blow = 0.5, Disarm = 0.5 }, Guns = { "Shotgun", "AutoShotgun" } },
	Compact = { Name = "Anti-vehicle", Text = "Three rockets for tanks, carriers and low helicopters (<Gadget>). Two in the side or the back end a tank, the front takes three.", Frags = 1, Bandages = 2, Gadgets = { "Launcher", "Mines" }, More = { Launcher = 2 }, Guns = { "Compact", "Smg" } },
	Dmr = { Name = "Marksman", Text = "Follows the squad and picks off targets far away, shot after shot. Calls artillery where you look (<Gadget>).", Frags = 1, Bandages = 2, Gadgets = { "Radio", "Scout", "Smoke" }, Spots = 10, Guns = { "Dmr", "HeavyDmr" } },
	Lmg = { Name = "Support", Text = "A hundred rounds without stopping, and ammunition for everybody else: puts down a box your teammates can load up at (<Gadget>).", Frags = 1, Bandages = 2, Gadgets = { "Ammo", "Frags" }, Guns = { "Lmg", "LightLmg" } },
	Sniper = { Name = "Recon sniper", Text = "One round, one enemy. Flies a small drone that shows the enemies it sees on your whole army's maps (<Gadget>). So does marking them (<Mark>).", Frags = 0, Bandages = 2, Gadgets = { "Scout", "Radio" }, Spots = 15, Guns = { "Sniper", "Precision" } },
} :: { [string]: { Name: string, Text: string, Frags: number, Bandages: number, Heals: boolean?, Gadgets: { string }, More: { [string]: number }?, Quick: { [string]: number }?, Spots: number?, Guns: { string } } }
Config.Treat = { Reach = 10, Heal = 60, Time = 2 } -- a medic helping someone else

-- Finishes tint the whole gun. Muted, real-world paint jobs only.
Config.Skins = {
	Standard = { Name = "Factory Black", Price = 0, Tint = rgb(255, 255, 255) },
	Tan = { Name = "Flat Dark Earth", Price = 2500, Tint = rgb(206, 176, 132) },
	Olive = { Name = "Olive Drab", Price = 2500, Tint = rgb(142, 152, 104) },
	Grey = { Name = "Wolf Grey", Price = 4000, Tint = rgb(168, 176, 182) },
	Forest = { Name = "Forest Green", Price = 4000, Tint = rgb(98, 126, 90) },
	Winter = { Name = "Winter White", Price = 8000, Tint = rgb(236, 240, 244) },
	Bronze = { Name = "Burnt Bronze", Price = 10000, Tint = rgb(172, 126, 88) },
	-- not sold for coins: earned or in a pack
	Service = { Name = "Service Worn", Price = -1, Tint = rgb(190, 184, 170) },
	Recon = { Name = "Recon Slate", Price = -1, Tint = rgb(120, 134, 150) },
	Veteran = { Name = "Veteran Brown", Price = -1, Tint = rgb(150, 112, 80) },
	Reserve = { Name = "Reserve Navy", Price = -1, Tint = rgb(96, 112, 146) },
} :: { [string]: Skin }
Config.SkinOrder = { "Standard", "Tan", "Olive", "Grey", "Forest", "Winter", "Bronze", "Service", "Recon", "Veteran", "Reserve" }
Config.DailyShopSize = 2

Config.Coins = { Kill = 10, Assist = 5, Capture = 40, Revive = 25, Tank = 100, Ifv = 80, Carrier = 60, Truck = 50, Lorry = 30, Heli = 80, Plane = 90, Fighter = 100, Uav = 40, Flak = 30, Nest = 20, Post = 40, Repair = 10, Supply = 8, Objective = 60, Win = 250, Loss = 100 }
Config.Xp = { Kill = 100, Headshot = 25, Assist = 40, Capture = 250, Revive = 100, Tank = 300, Ifv = 250, Carrier = 200, Truck = 150, Lorry = 100, Heli = 250, Plane = 300, Fighter = 300, Uav = 120, Flak = 80, Nest = 60, Post = 150, Repair = 60, Supply = 40, Objective = 200, Service = 100, Win = 750, Loss = 300 }

-- Robux. Id = 0 means "not created yet": hidden from players. Nothing random and no weapons for sale.
Config.Passes = {
	Vip = { Id = 0, Robux = 299, Name = "Supporter", Text = "Reserve Navy finish and 50% more pay" },
	DoubleCoins = { Id = 0, Robux = 349, Name = "Double Pay", Text = "Twice the pay from every battle" },
	Season = { Id = 0, Robux = 399, Name = "Campaign Pass", Text = "The second row of all 20 campaign tiers" },
} :: { [string]: { Id: number, Robux: number, Name: string, Text: string } }
Config.Products = {
	Starter = { Id = 0, Robux = 49, Name = "Enlistment Pack", Text = "Recon Slate finish and 1,000 pay. One time only", Coins = 1000, Skin = "Recon", Once = true },
	Coins1 = { Id = 0, Robux = 79, Name = "1,000 Pay", Text = "", Coins = 1000 },
	Coins2 = { Id = 0, Robux = 299, Name = "4,500 Pay", Text = "12% extra", Coins = 4500 },
	Coins3 = { Id = 0, Robux = 799, Name = "13,000 Pay", Text = "29% extra", Coins = 13000 },
} :: { [string]: { Id: number, Robux: number, Name: string, Text: string, Coins: number, Skin: string?, Once: boolean? } }
Config.PassOrder = { "Season", "Vip", "DoubleCoins" }
Config.ProductOrder = { "Starter", "Coins1", "Coins2", "Coins3" }
Config.VipSkin = "Reserve"

Config.Daily = {
	{ Coins = 100 }, { Coins = 150 }, { Coins = 200 }, { Coins = 300 }, { Coins = 400 }, { Coins = 500 }, { Coins = 1000, Skin = "Service" },
} :: { Reward }
Config.Playtime = {
	{ Minutes = 10, Coins = 100 }, { Minutes = 25, Coins = 200 }, { Minutes = 45, Coins = 400 },
}
-- A campaign lasts twelve weeks and the next one starts with empty tiers. First: the week the first began, see Rules.week.
Config.Season = { First = 2974, Weeks = 12, XpPerTier = 8000, Free = {} :: { [number]: Reward }, Gold = {} :: { [number]: Reward } }
for tier = 1, 20 do
	Config.Season.Free[tier] = { Coins = if tier % 5 == 0 then 1000 else 300 }
	Config.Season.Gold[tier] = { Coins = if tier % 5 == 0 then 2500 else 800 }
end
Config.Season.Free[10] = { Skin = "Olive" }
Config.Season.Gold[1] = { Skin = "Grey" }
Config.Season.Gold[10] = { Skin = "Winter" }
Config.Season.Gold[20] = { Skin = "Veteran" }
Config.FriendBonus = 0.1

-- Ranks, the same in both armies. Level: the career level that earns it. Chevrons, Bars and Stars: its badge.
Config.Ranks = {
	{ Level = 1, Name = "Recruit", Short = "RCT", Chevrons = 0, Bars = 0, Stars = 0 },
	{ Level = 2, Name = "Private", Short = "PVT", Chevrons = 1, Bars = 0, Stars = 0 },
	{ Level = 4, Name = "Private first class", Short = "PFC", Chevrons = 1, Bars = 1, Stars = 0 },
	{ Level = 7, Name = "Corporal", Short = "CPL", Chevrons = 2, Bars = 0, Stars = 0 },
	{ Level = 11, Name = "Sergeant", Short = "SGT", Chevrons = 3, Bars = 0, Stars = 0 },
	{ Level = 16, Name = "Staff sergeant", Short = "SSG", Chevrons = 3, Bars = 1, Stars = 0 },
	{ Level = 22, Name = "First sergeant", Short = "1SG", Chevrons = 3, Bars = 2, Stars = 0 },
	{ Level = 29, Name = "Warrant officer", Short = "WO", Chevrons = 0, Bars = 2, Stars = 0 },
	{ Level = 37, Name = "Lieutenant", Short = "LT", Chevrons = 0, Bars = 0, Stars = 1 },
	{ Level = 46, Name = "Captain", Short = "CPT", Chevrons = 0, Bars = 0, Stars = 2 },
	{ Level = 56, Name = "Major", Short = "MAJ", Chevrons = 0, Bars = 1, Stars = 1 },
	{ Level = 68, Name = "Lieutenant colonel", Short = "LTC", Chevrons = 0, Bars = 1, Stars = 2 },
	{ Level = 82, Name = "Colonel", Short = "COL", Chevrons = 0, Bars = 1, Stars = 3 },
	{ Level = 100, Name = "Brigadier general", Short = "BG", Chevrons = 0, Bars = 2, Stars = 1 },
	{ Level = 130, Name = "Major general", Short = "MG", Chevrons = 0, Bars = 2, Stars = 2 },
	{ Level = 170, Name = "General", Short = "GEN", Chevrons = 0, Bars = 2, Stars = 3 },
}
Config.RankPay = 250 -- for a promotion

-- What a soldier is asked to do: three things a day and three a week, one of each that you do for others (Team), and one
-- while a special operation runs. Id, or Stat where it is given: what is counted, see Progress.count.
Config.Orders = {
	Quests = {
		{ Id = "Kills", Text = "Eliminate %d enemies", Goal = 20, Coins = 200, Xp = 300 },
		{ Id = "Captures", Text = "Secure %d sectors", Goal = 3, Coins = 200, Xp = 300 },
		{ Id = "Headshots", Text = "Eliminate %d enemies with headshots", Goal = 5, Coins = 250, Xp = 300 },
		{ Id = "Minutes", Text = "Serve %d minutes at the front", Goal = 30, Coins = 200, Xp = 300 },
		{ Id = "Posts", Text = "Blow up or repair %d command posts", Goal = 2, Coins = 250, Xp = 300 },
		{ Id = "Frags", Text = "Eliminate %d enemies with grenades", Goal = 3, Coins = 250, Xp = 300 },
		{ Id = "LongShots", Text = "Eliminate %d enemies beyond 60 metres", Goal = 4, Coins = 250, Xp = 300 },
		{ Id = "Vehicles", Text = "Destroy %d enemy vehicle", Goal = 1, Coins = 250, Xp = 300 },
		{ Id = "Revives", Text = "Get %d teammates back on their feet", Goal = 3, Coins = 250, Xp = 300, Team = true },
		{ Id = "Objectives", Text = "Complete %d objectives with your squad", Goal = 2, Coins = 250, Xp = 300, Team = true },
		{ Id = "Repairs", Text = "Repair vehicles of your army %d times", Goal = 3, Coins = 250, Xp = 300, Team = true },
		{ Id = "Spotted", Text = "Mark %d enemies that teammates then eliminate", Goal = 4, Coins = 250, Xp = 300, Team = true },
		{ Id = "Assists", Text = "Help teammates eliminate %d enemies", Goal = 6, Coins = 250, Xp = 300, Team = true },
		{ Id = "Hauls", Text = "Bring %d truckloads of supplies to command posts", Goal = 2, Coins = 250, Xp = 300, Team = true },
	},
	Weekly = {
		{ Id = "Kills", Text = "Eliminate %d enemies", Goal = 120, Coins = 900, Xp = 2000 },
		{ Id = "Captures", Text = "Secure %d sectors", Goal = 15, Coins = 900, Xp = 2000 },
		{ Id = "Minutes", Text = "Serve %d minutes at the front", Goal = 150, Coins = 900, Xp = 2000 },
		{ Id = "Vehicles", Text = "Destroy %d enemy vehicles", Goal = 8, Coins = 1000, Xp = 2000 },
		{ Id = "LongShots", Text = "Eliminate %d enemies beyond 60 metres", Goal = 20, Coins = 1000, Xp = 2000 },
		{ Id = "Posts", Text = "Blow up or repair %d command posts", Goal = 10, Coins = 900, Xp = 2000 },
		{ Id = "Revives", Text = "Get %d teammates back on their feet", Goal = 20, Coins = 1000, Xp = 2000, Team = true },
		{ Id = "Objectives", Text = "Complete %d objectives with your squad", Goal = 12, Coins = 1000, Xp = 2000, Team = true },
		{ Id = "Spotted", Text = "Mark %d enemies that teammates then eliminate", Goal = 25, Coins = 1000, Xp = 2000, Team = true },
		{ Id = "Hauls", Text = "Bring %d truckloads of supplies to command posts", Goal = 10, Coins = 1000, Xp = 2000, Team = true },
	},
	Special = {},
} :: { [string]: { Order } }
Config.OrdersGiven = 3
Config.LongShot = 60 -- metres, as the orders and the medal say. In worked-out battles 2 of 100 fall beyond it, and nobody beyond 100

-- Special operations: from Friday noon to Monday noon (UTC) the war is different, in this order week after week. Cost and
-- Back: shares of the usual supplies and the usual wait. Hour: it stays that time of day. Weather: only these. Task: what
-- there is to do, see Config.Orders.
Config.Events = {
	{ Id = "Steel", Name = "STEEL SPEARHEAD", Text = "Tanks, fighting vehicles and carriers cost half the supplies and come back twice as fast. Bring rockets and mines.",
		Cost = { Tank = 0.5, Ifv = 0.5, Carrier = 0.5 }, Back = { Tank = 0.5, Ifv = 0.5, Carrier = 0.5 },
		Task = { Stat = "Vehicles", Text = "Destroy %d enemy vehicles", Goal = 4 } },
	{ Id = "Night", Name = "NIGHT OFFENSIVE", Text = "The fighting goes on in the dark. Nobody sees far, and everybody sees your weapon light.",
		Hour = 22, Task = { Stat = "Kills", Text = "Eliminate %d enemies at night", Goal = 30 } },
	{ Id = "Winter", Name = "WINTER FRONT", Text = "Snow lies in the valley and more is falling. The front has to move all the same.",
		Snow = true, Weather = { "Snow", "Cloudy", "Snow", "Fog" }, Task = { Stat = "Captures", Text = "Secure %d sectors in the snow", Goal = 5 } },
	{ Id = "Air", Name = "AIR BRIDGE", Text = "Everything that flies costs half the supplies and is ready again twice as fast, and so is what headquarters sends by air. Man the flak guns.",
		Cost = { Heli = 0.5, Plane = 0.5, Fighter = 0.5, Strike = 0.5, Uav = 0.5, Drop = 0.5 }, Back = { Heli = 0.5, Plane = 0.5, Fighter = 0.5, Strike = 0.5, Uav = 0.5, Drop = 0.5 },
		Task = { Stat = "Objectives", Text = "Complete %d objectives with your squad", Goal = 4 } },
	{ Id = "Storm", Name = "STORM FRONT", Text = "Rain and thunder for three days. Little is heard and less is seen: get close.",
		Weather = { "Rain", "Storm", "Rain" }, Task = { Stat = "Kills", Text = "Eliminate %d enemies in the storm", Goal = 30 } },
	{ Id = "Guns", Name = "ARTILLERY DUEL", Text = "Artillery and smoke screens cost a third of the supplies and are ready again in half the time. Dig in, or keep moving.",
		Cost = { Artillery = 0.34, Screen = 0.34 }, Back = { Artillery = 0.5, Screen = 0.5 }, Task = { Stat = "Posts", Text = "Blow up or repair %d command posts", Goal = 3 } },
} :: { Event }
Config.EventXp = 1.25 -- experience while one runs
for _, e in Config.Events do
	table.insert(Config.Orders.Special, { Id = e.Id, Stat = e.Task.Stat, Text = e.Task.Text, Goal = e.Task.Goal, Coins = 600, Xp = 1500 })
end

-- The contest of the week: an army gets a point for every player who helps take a sector, and Operation for every one who
-- is there when it wins the valley, on all servers together. Need: the experience to have earned in it that week to be
-- paid when it is over.
Config.Contest = { Operation = 5, Need = 2000, Won = 1500, Lost = 500 }

-- Medals, each in three grades. Nothing to buy and nothing to collect: they come by themselves. Id: what is counted.
Config.Medals = {
	{ Id = "Kills", Name = "Combat infantry medal", Text = "%s enemies eliminated", Goals = { 50, 500, 4000 } },
	{ Id = "Headshots", Name = "Sharpshooter's medal", Text = "%s enemies eliminated with headshots", Goals = { 25, 200, 1500 } },
	{ Id = "LongShots", Name = "Marksman's medal", Text = "%s enemies eliminated beyond 60 metres", Goals = { 10, 100, 600 } },
	{ Id = "Longest", Name = "Long shot", Text = "An enemy eliminated at %s metres", Goals = { 120, 200, 300 } },
	{ Id = "Streak", Name = "Last man standing", Text = "%s enemies eliminated in one life", Goals = { 5, 12, 25 } },
	{ Id = "Frags", Name = "Grenadier's medal", Text = "%s enemies eliminated with grenades", Goals = { 15, 120, 800 } },
	{ Id = "Vehicles", Name = "Armour hunter's medal", Text = "%s enemy vehicles destroyed", Goals = { 5, 50, 300 } },
	{ Id = "Revives", Name = "Lifesaving medal", Text = "%s teammates back on their feet", Goals = { 10, 100, 750 } },
	{ Id = "Treated", Name = "Field medic's medal", Text = "%s wounded teammates treated", Goals = { 20, 200, 1500 } },
	{ Id = "Supplies", Name = "Quartermaster's medal", Text = "%s teammates resupplied from your boxes", Goals = { 15, 150, 1000 } },
	{ Id = "Hauls", Name = "Supply column medal", Text = "%s truckloads of supplies delivered", Goals = { 5, 50, 400 } },
	{ Id = "Repairs", Name = "Mechanic's medal", Text = "%s vehicle repairs", Goals = { 20, 200, 1500 } },
	{ Id = "Posts", Name = "Sapper's medal", Text = "%s command posts blown up or repaired", Goals = { 5, 50, 400 } },
	{ Id = "Spotted", Name = "Reconnaissance medal", Text = "%s marked enemies eliminated by teammates", Goals = { 20, 200, 1500 } },
	{ Id = "Captures", Name = "Assault medal", Text = "%s sectors secured", Goals = { 10, 100, 800 } },
	{ Id = "Objectives", Name = "Squad citation", Text = "%s squad objectives completed", Goals = { 10, 100, 700 } },
	{ Id = "Wins", Name = "Valley cross", Text = "Operations won: %s", Goals = { 1, 10, 60 } },
	{ Id = "Special", Name = "Special operations medal", Text = "Special operations served in: %s", Goals = { 1, 6, 24 } },
	{ Id = "Campaigns", Name = "Campaign medal", Text = "Campaigns with every tier reached: %s", Goals = { 1, 3, 8 } },
	{ Id = "Papers", Name = "Chronicler's medal", Text = "%s papers found in the valley", Goals = { 3, 7, 12 } },
	{ Id = "Minutes", Name = "Long service medal", Text = "%s minutes at the front", Goals = { 60, 1200, 9000 } },
} :: { { Id: string, Name: string, Text: string, Goals: { number } } }
Config.Grades = { "THIRD CLASS", "SECOND CLASS", "FIRST CLASS" }
Config.MedalPay = { { Coins = 150, Xp = 250 }, { Coins = 750, Xp = 1000 }, { Coins = 3000, Xp = 4000 } }

-- What people wrote and left lying in the valley, for those who look around. Each lies in both halves of it. Where: the
-- hint for one you have not found. Print: not written by hand. WorldBuilder puts them down by their Id.
Config.Paper = { Coins = 60, Xp = 120, Reach = 8 } -- for finding one
Config.Papers = {
	{ Id = "Letter", Name = "A letter from home", Where = "Where those off duty sit at headquarters", Text = "Dear Jonas, the hens still lay and the roof holds. Your sister drives the bus now, because nobody else is left who can. People ask me when you are coming back, and I say: for the harvest. Nobody asks which one. Wear the socks. Your mother" },
	{ Id = "Ledger", Name = "The armourer's book", Where = "On the counter of an armoury", Text = "Rifle 0417, handed out three times, came back three times. Rifle 0388, bent, shot straight anyway. Rifle 0512 came back without its owner. I cleaned it twice that night. If you are given 0512, bring it back yourself. That is the only order I am allowed to give." },
	{ Id = "RadioLog", Name = "Page from the radio log", Where = "In a command tent", Text = "0210 quiet. 0325 somebody on our frequency plays a mouth organ. 0331 the same tune from the other side, better. 0340 nobody has fired. 0400 command asks why we did not report contact. 0401 reported: no contact." },
	{ Id = "Graves", Name = "The list", Where = "Beside the graves, far behind the front", Text = "Fifteen places, fourteen names. We don't know who the last one was, or from which army. His boots had been mended with wire, carefully, by somebody who meant to walk a long way. We gave him the place with the view." },
	{ Id = "Cart", Name = "Nailed to a handcart", Where = "On a cart that somebody had to leave", Text = "To whoever finds this cart. The sewing machine is heavy and the axle is not strong. Take the blankets, take the pans, you need them more than the road does. Please leave the photographs. We are coming back for the photographs." },
	{ Id = "School", Name = "Exercise book", Where = "In a house of the village", Text = "What I did in the holidays, by Mila, class four. We counted planes. Petar says the loud ones are ours. I say you can't hear whose they are. The teacher gave me full marks, and then we went down to the cellar again." },
	{ Id = "Shift", Name = "The foreman's last page", Where = "In a hall, between the machines", Text = "Saturday. Eleven men came to work out of sixty. We oiled the machines, covered them and swept the floor, because that is how you leave a workshop. The key is where it always is. Whoever opens up again: the big belt slips when it rains." },
	{ Id = "Farm", Name = "A farmer's calendar", Where = "In the farmhouse beside the track", Text = "March: soldiers from the west bought milk, and paid. April: soldiers from the east bought milk, and paid. May: both came on the same morning. June: no milk. I sold the cow to a man who promised to take her over the mountains." },
	{ Id = "Bunker", Name = "Pencilled on a ration box", Where = "In a bunker", Text = "Day 1, they said three days. Day 3, they said a week. Day 19, Bruno teaches us chess with cartridges, the long ones are bishops. Day 24, he beats everybody. Day 31, relieved at last. Left the board standing for you. White to move." },
	{ Id = "Leaflet", Name = "A leaflet", Where = "At the barrier on the way into the village", Print = true, Text = "PEOPLE OF VARNA. Leave the valley by the south road before nightfall. Take water, papers and warm clothes. You will be able to return within a few days.\n\nOn the back, in pencil: that was in October." },
	{ Id = "Register", Name = "From the parish book", Where = "In a house on the hill behind the front", Text = "Married in this room while the roof was still on: two. Born in the cellar: one, a girl, very loud. Her father asked me to write down that the guns stopped for a whole hour that night. I doubt it was for her. I wrote it down." },
	{ Id = "Crew", Name = "Note for the next crew", Where = "Beside a tank that will not drive again", Text = "The left track throws itself off in soft ground, so don't turn hard near the stream. The heater works if you kick it. The gunner's seat is stuck because Ivo likes it that way. We walked home from here, all three of us. Bring a better tank." },
} :: { { Id: string, Name: string, Where: string, Print: boolean?, Text: string } }

-- The radio. Minute: how many new lines one player's machine may have made in a minute; Roblox allows six for every
-- player in the game. Keep: lines it remembers. Stale: seconds after which news is old. Voices: of Roblox's speech.
Config.Radio = { Minute = 5, Keep = 45, Stale = 9, Mates = 4, Voices = { Red = "1", Blue = "3", Mate1 = "5", Mate2 = "4", Mate3 = "7", Mate4 = "6" } :: { [string]: string } }

local function id(n: number): string
	return "rbxassetid://" .. n
end
-- Creator Store recordings; confirmed to load in Studio, not yet judged by ear.
Config.Sounds = {
	Rifle = { Id = id(9113028250), Volume = 0.9 },
	Pistol = { Id = id(9117396996), Volume = 0.8 },
	Shotgun = { Id = id(9112910429), Volume = 1 },
	Lmg = { Id = id(9114701324), Volume = 0.9 },
	Explosion = { Id = id(9114224354), Volume = 1.6 },
	Reload = { Id = id(5652257395), Volume = 0.6, Near = 5, Far = 60 }, -- all of it in one, while the five below have no recording
	MagOut = { Id = "", Volume = 0.6, Near = 5, Far = 60 },
	MagIn = { Id = "", Volume = 0.7, Near = 5, Far = 60 },
	Bolt = { Id = "", Volume = 0.7, Near = 5, Far = 60 },
	Pump = { Id = "", Volume = 0.8, Near = 5, Far = 80 },
	ShellIn = { Id = "", Volume = 0.6, Near = 5, Far = 60 },
	Smg = { Id = id(80438596065725), Volume = 0.8 },
	Sniper = { Id = id(98063753863205), Volume = 1 },
	Dmr = { Id = id(133904008738767), Volume = 0.9 },
	Crack = { Id = id(5689401424), Volume = 0.7 },
	Whiz = { Id = id(7842439101), Volume = 0.6 },
	Battle = { Id = id(9116353775), Volume = 0.22 },
	Drone = { Id = id(126833629049087), Volume = 0.6 },
	Shell = { Id = id(121988421012553), Volume = 1 },
	TankEngine = { Id = id(101816818437264), Volume = 0.7 },
	Rotor = { Id = id(9113417561), Volume = 0.9, Near = 60, Far = 1100, Part = NumberRange.new(4.5, 13.5) },
	Propeller = { Id = id(9113536629), Volume = 0.9, Near = 70, Far = 1300, Part = NumberRange.new(67, 79) },
	Uav = { Id = id(9113536629), Volume = 0.35, Near = 50, Far = 520, Part = NumberRange.new(67, 79) },
	Jet = { Id = id(9119413602), Volume = 1, Near = 80, Far = 2000 },
	Cannon = { Id = id(70858440279746), Volume = 1.4 },
	Rocket = { Id = id(153230666), Volume = 1 },
	Wind = { Id = id(5516579371), Volume = 0.25 },
	Click = { Id = "rbxasset://sounds/clickfast.wav", Volume = 0.25 },
	Hit = { Id = "rbxasset://sounds/clickfast.wav", Volume = 0.35 },
	-- Near and Far: studs. Full volume up to Near, silence at Far; 28 and 1600 where not given.
	-- Part: the seconds of the recording that are used, where it holds more than one step or click.
	StepSoil = { Id = id(9114523358), Volume = 0.4, Near = 6, Far = 95 },
	StepStone = { Id = id(9114523161), Volume = 0.4, Near = 6, Far = 110 },
	StepWood = { Id = id(9114523636), Volume = 0.45, Near = 6, Far = 110 },
	StepMetal = { Id = id(9118240078), Volume = 0.35, Near = 6, Far = 120, Part = NumberRange.new(0.13, 0.49) },
	StepWater = { Id = id(9117942768), Volume = 1, Near = 6, Far = 130, Part = NumberRange.new(0, 0.25) },
	Gear = { Id = id(9113241463), Volume = 0.3, Near = 5, Far = 70, Part = NumberRange.new(0.11, 0.41) },
	ImpactSoil = { Id = id(9118598279), Volume = 1, Near = 8, Far = 170 },
	ImpactStone = { Id = id(9113632248), Volume = 0.6, Near = 8, Far = 200 },
	ImpactWood = { Id = id(9120962232), Volume = 0.6, Near = 8, Far = 170 },
	ImpactMetal = { Id = id(9116684733), Volume = 0.55, Near = 8, Far = 230 },
	ImpactWater = { Id = id(9120589933), Volume = 0.6, Near = 8, Far = 170 },
	River = { Id = id(9119646409), Volume = 0.5, Near = 14, Far = 110 },
	Fire = { Id = id(9112780212), Volume = 0.5, Near = 8, Far = 90 },
	Rain = { Id = id(9112852465), Volume = 1.4 },
	Thunder = { Id = id(9120016483), Volume = 1.2, Near = 1200, Far = 7000 },
	Crows = { Id = id(9118065645), Volume = 0.4, Near = 40, Far = 500 },
	Handling = { Id = id(9114702107), Volume = 0.4, Part = NumberRange.new(0, 0.12) },
	Switch = { Id = id(9119717950), Volume = 0.35 },
} :: { [string]: { Id: string, Volume: number, Near: number?, Far: number?, Part: NumberRange? } }

return Config
