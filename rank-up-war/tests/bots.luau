-- `lune run tests/bots`: what bots do in a fight, without Roblox: where they stand, when they duck, what they shoot at when
-- nobody is in sight, how far grenades fly and when a medic throws smoke. Walls are boxes on flat ground.
local fs, luau = require("@lune/fs"), require("@lune/luau")
local rbx = require("@lune/roblox")
local v3, n = rbx.Vector3.new, 0
local function ok(v, what)
	n += 1
	assert(v, what)
end
math.randomseed(7)

-- a clock that only runs when told to, and threads that wait on it
local now, waiting = 100, {}
local task = {}
function task.spawn(f, ...)
	local co = if type(f) == "thread" then f else coroutine.create(f)
	local fine, err = coroutine.resume(co, ...)
	assert(fine, err)
	return co
end
function task.wait(s)
	local from = now
	table.insert(waiting, { When = now + (s or 1 / 60), Thread = coroutine.running() })
	coroutine.yield()
	return now - from
end

local CFrame = setmetatable({
	identity = rbx.CFrame.new(),
	lookAlong = function(p, way) -- lune has none, and its lookAt looks the wrong way
		local z = -way.Unit
		local x = v3(0, 1, 0):Cross(z).Unit
		return rbx.CFrame.fromMatrix(p, x, z:Cross(x), z)
	end,
}, { __index = rbx.CFrame })

-- upright boxes: { middle x, z, half width x, z, height }
local walls, terrain = {}, {}
local function raycast(_, from, dir)
	local best, normal, what = math.huge, nil, nil
	if dir.Y < 0 and -from.Y / dir.Y >= 0 and -from.Y / dir.Y <= 1 then
		best, normal, what = -from.Y / dir.Y, v3(0, 1, 0), terrain
	end
	for _, w in walls do
		local enter, leave, side = -math.huge, math.huge, nil
		for _, axis in { { from.X, dir.X, w[1] - w[3], w[1] + w[3], v3(1, 0, 0) }, { from.Y, dir.Y, 0, w[5], v3(0, 1, 0) }, { from.Z, dir.Z, w[2] - w[4], w[2] + w[4], v3(0, 0, 1) } } do
			local p, d, low, high, out = table.unpack(axis)
			if math.abs(d) < 1e-9 then
				if p < low or p > high then enter = math.huge end
			else
				local a, b = (low - p) / d, (high - p) / d
				if math.min(a, b) > enter then enter, side = math.min(a, b), out * (if d > 0 then -1 else 1) end
				leave = math.min(leave, math.max(a, b))
			end
		end
		if enter >= 0 and enter <= leave and enter <= 1 and enter < best then
			best, normal, what = enter, side, w
		end
	end
	return if best <= 1 then { Position = from + dir * best, Normal = normal, Distance = dir.Magnitude * best, Instance = what, Material = rbx.Enum.Material.Grass } else nil
end
local world = { Terrain = terrain, Raycast = raycast, WaitForChild = function() end, GetPartBoundsInRadius = function() return {} end }

local function env(path, extra)
	local e = { Vector3 = rbx.Vector3, CFrame = CFrame, Enum = rbx.Enum, Color3 = rbx.Color3, NumberRange = rbx.NumberRange, NumberSequence = rbx.NumberSequence, ColorSequence = rbx.ColorSequence, UDim2 = rbx.UDim2, Vector2 = rbx.Vector2, typeof = typeof, task = task, workspace = world,
		math = setmetatable({}, { __index = math }), os = { clock = function() return now end }, Instance = { new = function() return { CFrame = rbx.CFrame.new() } end },
		OverlapParams = { new = function() return {} end }, PathWaypoint = { new = function(p, action) return { Position = p, Action = action } end } }
	for k, v in extra or {} do e[k] = v end
	return luau.load(fs.readFile(path), { debugName = path, environment = e })()
end
local Config, Rules, Pose = env("src/shared/Config.luau"), env("src/shared/Rules.luau"), env("src/shared/Pose.luau")

-- a grenade comes down where it was meant to, and only as far as an arm reaches
for _, far in { 40, 80, 120 } do
	for _, up in { -15, 0, 15 } do
		local from, to = v3(0, 5, 0), v3(far, 5 + up, 0)
		local v = Rules.lob(from, to, Config.Gravity, 75)
		ok(v, "within reach")
		local p = from
		while p.X < far do
			v -= v3(0, Config.Gravity / 600, 0)
			p += v / 600
		end
		ok(math.abs(p.Y - to.Y) < 0.5, `a throw of {far} studs misses by {p.Y - to.Y}`)
	end
end
ok(Rules.lob(v3(0, 0, 0), v3(200, 0, 0), Config.Gravity, 70) == nil, "nobody throws 56 m")
ok(Rules.lob(v3(0, 0, 0), v3(5, 20, 0), Config.Gravity, 70) == nil, "nor straight up a cliff")

local Combat = { Live = true, Cover = {}, Shots = {}, Frags = {}, Smokes = {}, Press = {} }
function Combat.land(from, down)
	return raycast(nil, from, v3(0, -down, 0))
end
function Combat.clear(from, to)
	local hit = raycast(nil, from, to - from)
	return hit == nil or (hit.Position - to).Magnitude < 1.5
end
function Combat.smoked() return false end
function Combat.pressed(unit) return Combat.Press[unit] or 0 end
function Combat.reload(unit)
	local slot = unit.Slots[unit.Slot]
	if now < unit.BusyUntil then return end
	unit.BusyUntil = now + Config.Weapons[slot.Id].Reload
	task.spawn(function()
		task.wait(Config.Weapons[slot.Id].Reload)
		slot.Mag = Config.Weapons[slot.Id].Mag
	end)
end
function Combat.botFire(unit, dir)
	local slot = unit.Slots[unit.Slot]
	if slot.Mag > 0 and now >= unit.BusyUntil then
		slot.Mag -= 1
		table.insert(Combat.Shots, { By = unit, At = now, Dir = dir, From = unit.Head.Position })
	end
end
function Combat.throwFrag(unit, from, v) unit.Frags -= 1; table.insert(Combat.Frags, { From = from, V = v, At = now }) end
function Combat.grenade(unit) return if Combat.Bang and (Combat.Bang - unit.Root.Position).Magnitude < Config.Frag.Radius then Combat.Bang else nil end
function Combat.throwSmoke(from, v) table.insert(Combat.Smokes, { From = from, V = v, At = now }) end

local Soldiers = { Units = {}, inside = function() return false end, lit = function() return false end }
function Soldiers.pose(unit, kind) unit.Pose = kind end
local order, errand = nil, nil
local Squads = { order = function() return order end, errand = function(unit) return if unit.Helps then errand else nil end, post = function() end }
local paths = { ComputeAsync = function(self, from, to)
	local steps = math.max(1, (to - from).Magnitude // 9)
	self.Status, self.To = rbx.Enum.PathStatus.Success, {}
	for i = 0, steps do table.insert(self.To, { Position = from:Lerp(to, i / steps) }) end
end, GetWaypoints = function(self) return self.To end }
local mods = { Config = Config, Pose = Pose, Rules = Rules, Combat = Combat, Soldiers = Soldiers, Squads = Squads, Sky = { Sight = 1 }, Posts = { job = function() return nil end, work = function() end }, Support = {}, Tanks = { nest = function() end, target = function() end } }
local Bots = env("src/server/Bots.luau", { require = function(m) return m end, script = { Parent = mods }, game = { GetService = function(_, name)
	return if name == "ReplicatedStorage" then { War = mods } else { CreatePath = function() return setmetatable({}, { __index = paths }) end }
end } })

-- where a man can fight from, with the enemy to the east
local EAST = v3(300, 0, 0)
local function wall(height, half) walls = { { 4, 0, 0.5, half or 5, height } } end
ok(Bots.cover(v3(0, 0, 0), EAST) == nil, "open ground is no cover")
wall(3.4) ok(Bots.cover(v3(0, 0, 0), EAST) == "Crouch", "a low wall: kneeling")
ok(Bots.cover(v3(8.5, 0, 0), EAST) == nil, "not on the enemy's side of it")
wall(5) ok(Bots.cover(v3(0, 0, 0), EAST) == "Stand", "a higher one: standing")
wall(9) ok(Bots.cover(v3(0, 0, 0), EAST) == nil, "nobody fights from behind a house wall")
ok(Bots.cover(v3(0, 0, 4.3), EAST) == "Right" and Bots.cover(v3(0, 0, -4.3), EAST) == "Left", "but round its corners he does")
ok(Bots.cover(v3(8.5, 0, 4.3), -EAST) == "Left", "and the other way round, coming from the east")
wall(3.4, 0.3) ok(Bots.cover(v3(0, 0, 0), EAST) == nil, "a post hides nobody")

-- cover close by, and never on the far side of a wall
walls = { { 8, 0, 0.5, 8, 3.4 }, { -6, 0, 0.5, 8, 9 } }
local found = 0
for _ = 1, 50 do
	local p, how = Bots.shelter(v3(0, 3.95, 0), EAST)
	if p then
		found += 1
		ok(how == "Crouch" and p.X > 1 and p.X < 7.5, `he runs to {p}`)
	end
end
ok(found > 40, `he finds the wall only {found} times in 50`)
walls = {}
ok(Bots.shelter(v3(0, 3.95, 0), EAST) == nil, "there is none in a field")

-- the spots he goes to: behind the walls of a village whenever it has some
Bots.goals, Bots.ahead = { { Sector = 3, At = v3(0, 0, 0), Owner = "Blue", Hot = false } }, { Red = EAST, Blue = -EAST }
local function soldier(team, at, fighter)
	local u = { Name = team, Team = team, Alive = true, Fighter = fighter or "Rifle", Pose = "Stand", Loud = 0, Heard = 1, Slot = 1, BusyUntil = 0, Frags = 2, Gadget = 2, Setup = { Gadget = Config.Fighters[fighter or "Rifle"].Gadgets[1] } }
	u.Slots = { { Id = fighter or "Rifle", Code = fighter or "Rifle", Mag = Config.Weapons[fighter or "Rifle"].Mag, Spare = 90 } }
	u.Root = { Position = at + v3(0, 3.95, 0), AssemblyLinearVelocity = v3(), CFrame = CFrame.lookAlong(v3(), v3(if team == "Red" then 1 else -1, 0, 0)), FindFirstChildOfClass = function() return nil end }
	local head, torso = {}, {}
	setmetatable(head, { __index = function(_, k) return if k == "Position" then u.Root.Position + v3(0, if u.Pose == "Prone" then -3.2 elseif u.Pose == "Crouch" then 0.15 else 1.5, 0) else nil end })
	setmetatable(torso, { __index = function(_, k) return if k == "Position" then u.Root.Position + v3(0, if u.Pose == "Prone" then -3.2 elseif u.Pose == "Crouch" then -1 else 0.4, 0) else nil end })
	u.Head, u.Way = head, v3()
	u.Model = { SetAttribute = function() end, FindFirstChild = function() return torso end }
	u.Humanoid = { Move = function(_, way) u.Way = way end, WalkSpeed = 11 }
	table.insert(Soldiers.Units, u)
	return u
end
local function run(seconds, each)
	for _ = 1, seconds * 60 do
		now += 1 / 60
		for _, u in Soldiers.Units do -- what the physics would do
			if u.Run then
				u.Root.AssemblyLinearVelocity = u.Way * u.Humanoid.WalkSpeed
				u.Root.Position += u.Root.AssemblyLinearVelocity / 60
				if u.Way.Magnitude > 0 and not u.Aims then u.Root.CFrame = CFrame.lookAlong(v3(), u.Way) end
			end
		end
		for i = #waiting, 1, -1 do
			if waiting[i].When <= now then
				task.spawn(table.remove(waiting, i).Thread)
			end
		end
		if each then each() end
	end
end
local red, blue, here
local function clean()
	for _, u in Soldiers.Units do u.Alive = false end
	run(8) -- their threads end
	table.clear(Soldiers.Units)
	table.clear(Combat.Shots) table.clear(Combat.Frags) table.clear(Combat.Smokes) table.clear(Combat.Press)
	order, errand = nil, nil
end
clean()

for x = -32, 32, 16 do for z = -32, 32, 16 do table.insert(walls, { x, z, 0.5, 5, if (x + z) % 32 == 0 then 3.4 else 5 }) end end
red = soldier("Red", v3(-60, 0, 0))
Bots.scout(Bots.goals[1])
run(10)
local covered, places = 0, {}
for _ = 1, 200 do
	local p, how = Bots.spot(red, EAST)
	ok(p and v3(p.X, 0, p.Z).Magnitude < Config.Match.CaptureRadius, "he takes the sector only when he stands in it")
	covered += if how then 1 else 0
	places[tostring(p)] = true
end
ok(covered == 200, `only {covered} of 200 spots have cover`)
local many = 0
for _ in places do many += 1 end
ok(many > 30, `only {many} different ones`)
-- a sniper stays back on his own side and looks over it
local sniper = soldier("Red", v3(-200, 0, 0), "Sniper")
for _ = 1, 50 do
	local p, how, hide = Bots.spot(sniper, EAST)
	ok(p and how and hide and hide.Far and p.X < -80 and p.Magnitude > 155 and p.Magnitude < 345, `a sniper goes to {p}`)
end
-- those who hold it wait in front of it
table.insert(walls, { 70, 0, 0.5, 12, 3.4 })
Bots.goals[1].Owner = "Red"
Bots.scout(Bots.goals[1])
run(8)
local out = 0
for _ = 1, 200 do
	local _, _, hide = Bots.spot(red, EAST)
	out += if hide and hide.Ahead then 1 else 0
end
ok(out > 80 and out < 160, `{out} of 200 wait in front of it`)
Bots.goals[1].Owner = "Blue"

clean()

-- he walks there, and stays behind his wall
red = soldier("Red", v3(-90, 0, 0))
red.Run = true
task.spawn(Bots.run, red)
run(14)
here = red.Root.Position - v3(0, 3.95, 0)
ok(here.Magnitude < Config.Match.CaptureRadius + 4, `he is still at {here}`)
clean()

-- an enemy on his way: he runs for cover and fights from there; when the enemy hides he keeps shooting at that place, and
-- then stops
walls = { { -50, 0, 0.5, 8, 3.4 } }
red, blue = soldier("Red", v3(-64, 0, 0)), soldier("Blue", v3(70, 0, 0))
red.Run = true
task.spawn(Bots.run, red)
run(4.5)
here = red.Root.Position
ok(here.X > -57.5 and here.X < -50.4 and math.abs(here.Z) < 9, `under fire he is at {here} and not behind the wall`)
ok(red.Pose == "Crouch", "he kneels behind it")
ok(#Combat.Shots > 5, `he fires only {#Combat.Shots} rounds`)
table.insert(walls, { 55, 0, 0.5, 90, 12 })
table.clear(Combat.Shots)
local gone = now
red.Frags = 0
run(12)
ok(#Combat.Shots > 0, "he lets an enemy in hiding have peace")
for _, s in Combat.Shots do
	ok(s.At - gone < 9, "he shoots at nobody for ever")
	ok((s.Dir - (v3(70, 4, 0) - s.From).Unit).Magnitude < 0.2, "he shoots at where he saw him")
end
clean()

-- grenades: only at somebody who stays where he is, and they come down near him
walls = { { -50, 0, 0.5, 8, 3.4 } }
local near, thrown = 0, 0
for _ = 1, 12 do
	red, blue = soldier("Red", v3(-52, 0, 0)), soldier("Blue", v3(40, 0, 0))
	red.Frags = 3
	task.spawn(Bots.run, red)
	run(25)
	for _, f in Combat.Frags do
		thrown += 1
		local p, v = f.From, f.V
		while p.Y > 0 do v -= v3(0, Config.Gravity / 600, 0) p += v / 600 end
		near += if (p - v3(40, 0, 0)).Magnitude < Config.Frag.Radius then 1 else 0
		ok(p.X > -10, "never at his own feet")
	end
	clean()
	walls = { { -50, 0, 0.5, 8, 3.4 } }
end
print(`{near} of {thrown} grenades fall within {Config.Frag.Radius} studs`)
ok(thrown > 3 and near > thrown * 0.8, "grenades reach him")

-- a grenade beside him: he runs from it, and round what is in his way
for _, block in { false, true } do
	walls = { { -50, 0, 0.5, 8, 3.4 } }
	red = soldier("Red", v3(-52, 0, 0))
	red.Run = true
	task.spawn(Bots.run, red)
	run(5)
	here = red.Root.Position
	if block then table.insert(walls, { here.X - 6, here.Z, 0.5, 5, 12 }) end
	Combat.Bang = here + v3(4, -3.5, 0)
	run(2)
	ok((red.Root.Position - Combat.Bang).Magnitude > 18, `he is {(red.Root.Position - Combat.Bang).Magnitude} studs from it`)
	Combat.Bang = nil
	run(10)
	clean()
end

-- an attack: from cover to cover, and into the sector although somebody is shooting at him
local arrived, exposed, rested = 0, 0, 0
for turn = 1, 8 do
	walls = {}
	for x = -190, 30, 20 do for z = -30, 30, 15 do table.insert(walls, { x + (z % 2) * 5, z, 0.5, 4, 3.4 }) end end
	red, blue = soldier("Red", v3(-210, 0, 0)), soldier("Blue", v3(75, 0, 0))
	red.Run = true
	task.spawn(Bots.run, red)
	local lastAt, quiet, got = red.Root.Position, 0, false
	run(90, function()
		if math.random() < 0.02 then Combat.Press[red] = if math.random() < 0.3 then 0.5 else 0 end
		quiet = if (red.Root.Position - lastAt).Magnitude < 0.01 then quiet + 1 else 0
		lastAt = red.Root.Position
		if quiet == 90 and not got then
			rested += 1
			exposed += if Bots.cover(lastAt - v3(0, 3.95, 0), blue.Root.Position) or red.Pose == "Prone" then 0 else 1
		end
		got = got or v3(lastAt.X, 0, lastAt.Z).Magnitude < Config.Match.CaptureRadius
	end)
	arrived += if got then 1 else 0
	Combat.Press[red] = nil
	clean()
end
print(`{arrived} of 8 attackers reach the sector within 90 seconds; {rested} stops on the way, {exposed} of them in the open`)
ok(arrived >= 7, "attackers get there")
ok(rested >= 8 and exposed <= rested * 0.15, "from cover to cover")

-- pinned down in the open: to the ground, and on again afterwards
walls = {}
red = soldier("Red", v3(-200, 0, 0))
red.Run = true
task.spawn(Bots.run, red)
run(1)
Combat.Press[red] = 0.9
run(1)
ok(red.Pose == "Prone", "nothing to hide behind: he lies down")
Combat.Press[red] = 0
here = red.Root.Position
run(6)
ok((red.Root.Position - here).Magnitude > 20, "afterwards he goes on")
clean()

-- a medic covers the man he comes for with smoke, once, between him and the enemy
local medic, hurt = soldier("Red", v3(-80, 0, 0), "Smg"), soldier("Red", v3(0, 0, 0))
hurt.Alive, medic.Helps, medic.Run = false, true, true
local helped = false
errand = { For = hurt, At = v3(0, 1, 0), Reach = 7, Time = 2, Do = function() helped, errand = true, nil end }
task.spawn(Bots.run, medic)
run(12)
ok(#Combat.Smokes == 1, `{#Combat.Smokes} smoke grenades`)
local p, v = Combat.Smokes[1].From, Combat.Smokes[1].V
while p.Y > 0 do v -= v3(0, Config.Gravity / 600, 0) p += v / 600 end
ok(p.X > 5 and p.X < 20 and math.abs(p.Z) < 5, `the smoke falls at {p}`)
ok(helped and medic.Gadget == 1, "and he gets him up")

print(`ok {n} checks`)
