-- `lune run tests/command`: what headquarters sends, flown and dropped without Roblox over the real ground: bombs on the
-- mark, the surveillance aircraft in its circle, the crate where it should be, who may ask and when, and the radar.
local fs, luau = require("@lune/fs"), require("@lune/luau")
local rbx = require("@lune/roblox")
local v3, n = rbx.Vector3.new, 0
local function ok(v, what)
	n += 1
	assert(v, what)
end
local FLAT = v3(1, 0, 1)

-- a clock that only runs when told to, and threads that wait on it
local now, waiting = 100, {}
local function at(when, thread, ...)
	table.insert(waiting, { When = when, Thread = thread, Args = { ... } })
end
local task = {}
function task.spawn(f, ...)
	local co = if type(f) == "thread" then f else coroutine.create(f)
	local fine, err = coroutine.resume(co, ...)
	assert(fine, err)
	return co
end
function task.delay(s, f, ...) at(now + s, coroutine.create(f), ...) end
function task.wait(s)
	local from = now
	at(now + (s or 1 / 60), coroutine.running())
	coroutine.yield()
	return now - from
end
local flying = {} -- everything in the air, moved once a step
local function run(seconds)
	for _ = 1, seconds * 60 do
		now += 1 / 60
		for _, step in table.clone(flying) do step(1 / 60) end
		for i = #waiting, 1, -1 do
			if waiting[i].When <= now then
				local w = table.remove(waiting, i)
				task.spawn(w.Thread, table.unpack(w.Args))
			end
		end
	end
end

local CFrame = setmetatable({
	lookAlong = function(p, way) -- lune has none, and its lookAt looks the wrong way
		local z = -way.Unit
		local x = v3(0, 1, 0):Cross(z).Unit
		return rbx.CFrame.fromMatrix(p, x, z:Cross(x), z)
	end,
}, { __index = rbx.CFrame })
local env = { Color3 = rbx.Color3, NumberRange = rbx.NumberRange, NumberSequence = rbx.NumberSequence, ColorSequence = rbx.ColorSequence, UDim2 = rbx.UDim2, Vector2 = rbx.Vector2, Enum = rbx.Enum, Vector3 = rbx.Vector3, CFrame = CFrame, Instance = rbx.Instance, typeof = typeof, task = task, os = { clock = function() return now end, time = os.time } }
local function load(path, extra)
	local e = table.clone(env)
	for k, v in extra or {} do e[k] = v end
	return luau.load(fs.readFile(path), { debugName = path, environment = e })()
end
local function same(m) return m end
local Config = load("src/shared/Config.luau")
local Rules = load("src/shared/Rules.luau")
local Wing = load("src/shared/Wing.luau", { require = same, script = { Parent = { Config = Config, Fly = {} } } })
local Land = load("src/shared/Land.luau", { require = function() return Config end, script = { Parent = {} } })
local function floor(x, z) return if math.abs(x) < 840 and math.abs(z) < 600 then Land.natural(x, z) else Land.far(x, z) end

local battle, said, mapped, blasts, smoke, shots, looks, sorties = {}, {}, {}, {}, {}, {}, {}, {}
local Battle = {}
function Battle:SetAttribute(k, v) battle[k] = v end
function Battle:GetAttribute(k) return battle[k] end
local function person(name, side)
	return { Name = name, Parent = true, GetAttribute = function(_, k) return if k == "Side" then side else nil end }
end
local amy, ben, cem = person("Amy", "Red"), person("Ben", "Red"), person("Cem", "Blue")
local toasts = {}
local Net = { Battle = Battle, Fx = { FireAllClients = function(_, name, info) if name == "Shell" then table.insert(shots, info) end end, FireClient = function(_, p, name, info)
	if name == "Toast" then toasts[p] = info.Text elseif name == "Call" then mapped[p] = info end
end } }
rbx.implementMethod("BasePart", "SetNetworkOwner", function() end)
local gone = {}
rbx.implementProperty("Model", "Destroying", function() return { Once = function(_, f) table.insert(gone, f) end } end)
local function put(p, cf) p.CFrame, p.Position = cf, cf.Position end -- lune doesn't know that they are one thing
local folder = rbx.Instance.new("Folder")
local Soldiers = { Units = {}, sign = function() end, forPlayer = function() return nil end, canopy = function()
	local m, p = rbx.Instance.new("Model"), rbx.Instance.new("Part")
	p.Parent, m.PrimaryPart = m, p
	return m
end }
for _, name in { "ScaleTo", "PivotTo" } do rbx.implementMethod("Model", name, function() end) end
local crates, aimed = {}, nil
local Support = { Crates = {}, aimed = function() return aimed end, look = function(by, from, reach, seconds) table.insert(looks, { from, now }) end, resupply = function() return true end, thanks = function() end }
function Support.spared(p, team) return ((p - v3(Config.Base.X * (if team == "Red" then -1 else 1), p.Y, Config.Base.Z * (if team == "Red" then -1 else 1))) * FLAT).Magnitude < Config.Strike.Spared end
function Support.crate(p)
	local m, body = rbx.Instance.new("Model"), rbx.Instance.new("Part")
	body.Size, body.Parent, m.PrimaryPart = v3(5.2, 1.9, 2.4), m, body
	put(body, rbx.CFrame.new(p))
	rbx.Instance.new("ProximityPrompt").Parent = body
	rbx.Instance.new("BillboardGui").Parent = body
	table.insert(crates, m)
	return m
end
function Support.shoot(by, weapon, from, dir, spec)
	local p, vel, went = from, dir * spec.Velocity, 0
	local step
	step = function(dt)
		vel -= v3(0, spec.Drop * dt, 0)
		p += vel * dt
		went += vel.Magnitude * dt
		if p.Y < floor(p.X, p.Z) then
			table.insert(blasts, p)
			table.remove(flying, table.find(flying, step))
		end
		ok(went < spec.Range, "a bomb falls out of its range")
	end
	table.insert(flying, step)
end
-- Tanks.send, with the flight that the game flies and nothing around it
local Tanks = { All = {}, Radar = { Red = true, Blue = true }, objective = v3(0, 0, 0), landing = function(p) return v3(p.X + 5, floor(p.X + 5, p.Z), p.Z) end }
function Tanks.send(team, kind, key, cf, speed, sent)
	ok(not Tanks.All[key], key .. " is already there")
	local t = Config.Vehicles[kind]
	local state = Wing.new()
	state.Speed, state.Gas, state.Yaw = speed, 0.7, math.atan2(-cf.LookVector.X, -cf.LookVector.Z)
	local sortie = { Kind = kind, Team = team, From = now, Low = math.huge, Out = -math.huge, Path = {} }
	local tank = { Team = team, Kind = kind, Spec = t, Health = t.Health, Crew = { Team = team }, Model = key, Body = { Position = cf.Position, CFrame = cf, AssemblyLinearVelocity = cf.LookVector * speed, Size = t.Body } }
	Tanks.All[key] = tank
	table.insert(sorties, sortie)
	local step
	step = function(dt)
		local p = tank.Body.Position
		local ask = sent(tank)
		if not ask then
			sortie.Gone = now
			Tanks.All[key] = nil
			table.remove(flying, table.find(flying, step))
			return
		end
		local v = Wing.fly(t, state, ask, p, 200, 1, dt)
		p += v * dt
		tank.Body = { Position = p, AssemblyLinearVelocity = v, CFrame = CFrame.lookAlong(p, v), Size = t.Body }
		sortie.Low = math.min(sortie.Low, p.Y - floor(p.X, p.Z))
		sortie.Out = math.max(sortie.Out, math.abs(p.X) - Config.Airspace.HalfX, math.abs(p.Z) - Config.Airspace.HalfZ)
		sortie.Slow = math.min(sortie.Slow or math.huge, v.Magnitude)
		table.insert(sortie.Path, { p, now })
	end
	table.insert(flying, step)
end
local stock = { Red = 500, Blue = 500 }
local Posts = { tell = function(team, text) table.insert(said, team .. ": " .. text) end, reward = function(p, text) toasts[p] = text end }
local Combat = { Live = true, Cover = {}, onBlast = function() end, smoke = function(p, radius, seconds) table.insert(smoke, { p, now }) end, blast = function(p, _, _, by, weapon) env.blast(p, by, weapon) end }
local mods = { Config = Config, Rules = Rules, Wing = Wing, Models = { hasVehicle = function() return true end },
	Calendar = { cost = function(kind) return Config.War.Cost[kind] end, back = function(_, every) return every end },
	Campaign = { Stock = stock }, Combat = Combat, Net = Net, Posts = Posts, Soldiers = Soldiers, Squads = { leads = function(p) return p == amy or p == cem end }, Support = Support, Tanks = Tanks }
local services = { Players = { GetPlayers = function() return { amy, ben, cem } end }, ReplicatedStorage = { War = mods }, RunService = { Heartbeat = { Wait = function()
	task.wait()
	for _, m in crates do -- what the physics would do
		local move = m.Parent and m.PrimaryPart:FindFirstChildOfClass("LinearVelocity")
		if move then put(m.PrimaryPart, m.PrimaryPart.CFrame + move.VectorVelocity / 60) end
	end
	return 1 / 60
end } } }
local Command = load("src/server/Command.luau", { require = same, script = { Parent = mods }, game = { GetService = function(_, name) return services[name] end }, workspace = {
	Raycast = function(_, from, dir) return { Position = v3(from.X, floor(from.X, from.Z), from.Z) } end,
	GetServerTimeNow = function() return now end, FindFirstChild = function() return folder end } })

local function unit(name, team, p, player)
	return { Name = name, Team = team, Player = player, Alive = true, Squad = 1, Root = { Position = p }, Riding = nil }
end
local function ask(player, kind, mark, from)
	local u = unit(player.Name, player:GetAttribute("Side"), from or mark - v3(200, 0, 0), player)
	aimed = { Position = v3(mark.X, floor(mark.X, mark.Z), mark.Z) }
	toasts[player] = nil
	now += 1
	Command.request(player, u, kind, v3(0, 0, -1))
	return toasts[player]
end

-- who may ask, and for what
ok(ask(ben, "Strike", v3(0, 0, 0)):find("leader"), "only a leader gets it")
ok(ask(amy, "Strike", v3(0, 0, 0), v3(50, 0, 0)):find("Too close"), "not on his own head")
ok(ask(amy, "Strike", v3(-Config.Base.X + 20, 0, 0)):find("tents"), "nor on men who arrive")
ok(ask(amy, "Strike", v3(715, 0, 0)):find("outside"), "nor outside the valley")
for _, junk in { 5, "Nuke", "", {} } do ok(ask(amy, junk, v3(0, 0, 0)) == nil, "nothing else") end
battle.Weather = "Fog"
ok(ask(amy, "Uav", v3(0, 0, 0)):find("weather"), "nothing flies in fog")
battle.Weather = nil
stock.Red = 5
ok(ask(amy, "Screen", v3(0, 0, 0)):find("supplies"), "and nothing is free")
stock.Red = 500
ok(#sorties == 0 and stock.Red == 500, "and none of that cost anything")

-- air strikes all over the valley: four bombs in a line across the mark
local worst = 0
for _, p in { { 0, 0 }, { 300, 200 }, { -300, -250 }, { 480, -380 }, { -500, 400 }, { 150, 430 }, { 640, 300 } } do
	for _, player in { amy, cem } do
		local team, mark = player:GetAttribute("Side"), v3(p[1], floor(p[1], p[2]), p[2])
		if Support.spared(mark, team) then continue end
		now += 300
		stock.Red, stock.Blue = 500, 500
		table.clear(blasts) table.clear(sorties)
		local asked = now + 1
		ok(ask(player, "Strike", mark) == nil, "a strike")
		ok(stock[team] == 500 - Config.War.Cost.Strike, "is paid for")
		ok(ask(player, "Strike", mark):find("ready again"), "one at a time")
		ok(team == "Blue" or mapped[ben].Kind == "Strike" and mapped[ben].At == mark, "and the whole army sees the mark")
		local first
		while not first and now < asked + 30 do run(0.1) first = if #blasts > 0 then now - asked else nil end
		ok(first and math.abs(first - Config.Requests.Strike.Delay) < 1.6, `the first bomb lands after {first}`)
		run(20)
		ok(#blasts == Config.Strike.Bombs, `{#blasts} bombs`)
		local way = Command.slant(team, mark)
		for i, b in blasts do
			local off = b - mark
			local along, beside = off:Dot(way), (off - way * off:Dot(way)) * FLAT
			local want = (i - (Config.Strike.Bombs + 1) / 2) * Config.Strike.Apart
			local err = math.max(math.abs(along - want), beside.Magnitude)
			worst = math.max(worst, err)
			ok(err < 22, `bomb {i} at {p[1]}, {p[2]} for {team}: {along // 1} along instead of {want}, {beside.Magnitude // 1} beside`)
		end
		local s = sorties[1]
		ok(s.Gone and s.Low > 60 and s.Out < 0, `the fighter: gone {s.Gone}, lowest {s.Low}, out of the sky by {s.Out}`)
	end
end
print("bombs: farthest from where they belong", worst)

-- the surveillance aircraft: over the mark in time, round it in its circle for as long as it should, and home
for _, p in { { 0, 0 }, { 560, -380 }, { -560, 380 } } do
	now += 300
	table.clear(looks) table.clear(sorties)
	local mark = v3(p[1], floor(p[1], p[2]), p[2])
	local asked = now + 1
	ok(ask(amy, "Uav", mark) == nil, "a surveillance aircraft")
	run(160)
	local s, w = sorties[1], Config.Watch
	ok(#looks >= w.Lasts / w.Every - 2, `it looked {#looks} times`)
	ok(looks[1][2] - asked < Config.Requests.Uav.Delay + 2, `is there after {looks[1][2] - asked} s`)
	ok(math.abs(looks[#looks][2] - looks[1][2] - w.Lasts) < w.Every + 1, "and stays as long as it should")
	local near, far = math.huge, 0
	for i, l in looks do
		local d = ((l[1] - mark) * FLAT).Magnitude
		if l[2] > looks[1][2] + 12 then near, far = math.min(near, d), math.max(far, d) end
		ok((l[1] - mark).Magnitude < w.Sees, "it can see the mark from there")
	end
	ok(near > w.Radius * 0.6 and far < w.Radius * 1.5, `circles between {near} and {far} studs away`)
	ok(s.Gone and s.Low > 60 and s.Out < 0 and s.Slow > Config.Uav.Wing.Stall, `gone {s.Gone}, lowest {s.Low}, out {s.Out}, slowest {s.Slow}`)
	print("surveillance: circles between", near // 1, "and", far // 1, "studs, gone after", (s.Gone - asked) // 1, "s")
end

-- supplies: down where they should be, standing, and on the list that vehicles load up from
for _, p in { { 0, 0 }, { 400, 300 }, { -400, -300 } } do
	now += 300
	table.clear(sorties) table.clear(crates)
	local asked = now + 1
	ok(ask(amy, "Drop", v3(p[1], 0, p[2])) == nil, "a drop")
	local when
	while not when and now < asked + 60 do run(0.1) when = if next(Support.Crates) then now - asked else nil end
	ok(when and when < 32, `supplies are down after {when}`)
	local m, where = next(Support.Crates)
	local body = m.PrimaryPart
	table.clear(crates)
	ok(((body.CFrame.Position - where) * FLAT).Magnitude < 1 and body.Anchored and body.CanCollide, "on the spot, and solid")
	ok(math.abs(where.X - p[1] - 5) < 0.1 and math.abs(body.CFrame.Position.Y - 0.95 - floor(where.X, where.Z)) < 0.1, "on the ground")
	ok(#body:GetChildren() == 2 and body:FindFirstChildOfClass("ProximityPrompt").Enabled, "without its parachute, and open")
	run(20)
	ok(sorties[1].Gone and sorties[1].Low > 60, "and the plane is home")
	gone[#gone]()
	ok(not next(Support.Crates), "off the list again")
	print("supplies are down after", when, "s")
end

-- a wall of smoke, across the line from him to the mark
now += 300
ok(ask(amy, "Screen", v3(100, 0, 50), v3(-50, 0, 50)) == nil, "smoke")
run(10)
ok(#smoke == Config.Wall.Shells and #shots == #smoke, "every shell")
for _, s in smoke do ok(math.abs(s[1].X - 100) < 1 and math.abs(s[1].Z - 50) <= (Config.Wall.Shells - 1) / 2 * Config.Wall.Apart + 1, "stands in line") end
ok(Config.Wall.Radius * 2 > Config.Wall.Apart, "without gaps")

-- headquarters by itself: nothing while a player is there, then a strike where many stand, else a look at the front
table.clear(sorties)
now += 400
battle.PlayersBlue, battle.PlayersRed = 1, 1
for i = 1, 4 do
	local u = unit("Bot" .. i, "Red", v3(60 + i * 5, 0, 20), nil)
	u.Seen = { Until = now + 1e6, By = { Team = "Blue" } }
	Soldiers.Units[i] = u
end
task.spawn(Command.run)
run(30)
ok(#sorties == 0, "players decide for themselves")
battle.PlayersBlue = 0
run(24)
ok(#sorties == 1 and sorties[1].Kind == "Fighter" and sorties[1].Team == "Blue", "a strike on men in the open")
now += 200
Soldiers.Units[5] = unit("Own", "Blue", v3(80, 0, 40), nil)
table.clear(sorties)
run(24)
ok(#sorties == 1 and sorties[1].Kind == "Uav", "never on its own")
stock.Blue = 60
now += 400
table.clear(sorties)
run(24)
ok(#sorties == 0, "and it leaves enough for vehicles")
table.clear(Soldiers.Units)

-- the radar
local function station(x)
	local m, hub, panel, fire = rbx.Instance.new("Model"), rbx.Instance.new("Part"), rbx.Instance.new("Part"), rbx.Instance.new("ParticleEmitter")
	m.Name, panel.Name = "Radar", "Panel"
	put(hub, rbx.CFrame.new(x, 20, 0))
	put(panel, rbx.CFrame.new(x + 8, 4, 0))
	hub.Parent, panel.Parent, fire.Parent, m.PrimaryPart = m, m, panel, hub
	return m, panel, fire
end
local map = rbx.Instance.new("Folder")
local red, panel, fire = station(-636)
red.Parent = map
station(636).Parent = map
local prompts = {}
Support.prompt = function(_, name)
	local p = {}
	p.Triggered = { Connect = function(_, f) prompts[name .. #prompts] = f table.insert(prompts, f) end }
	return p
end
Command.start(map)
env.blast = function(p, by, weapon) Combat.onBlast(p, by, weapon) end
ok(battle.RadarRed and battle.RadarBlue and Tanks.Radar.Red and not fire.Enabled, "both work")
local attributes = {}
local jet = { Team = "Blue", Health = 100, Spec = Config.Fighter, Body = { Position = v3(200, 250, 0), AssemblyLinearVelocity = v3(-200, 0, 0) }, Model = { SetAttribute = function(_, k, v) attributes[k] = v end, GetAttribute = function(_, k) return attributes[k] end } }
Tanks.All.Jet = jet
table.clear(said)
run(4)
ok((attributes.Seen or 0) > now and #said == 1 and said[1]:find("Red: Radar"), "an aircraft is on the maps, and announced once")
jet.Body.Position = v3(200, floor(200, 0) + 30, 0)
attributes.Seen = nil
run(4)
ok(not attributes.Seen, "one that flies low is not")
local saboteur = unit("Dan", "Blue", v3(-628, 4, 0), cem)
Soldiers.forPlayer = function() return saboteur end
for _, f in prompts do task.spawn(f, cem) end
run(Config.Radar.Fuse + 1)
ok(battle.RadarRed == false and not Tanks.Radar.Red and fire.Enabled and battle.RadarBlue, "a charge destroys it")
ok(panel.Color.R < 0.4, "and it looks like it")
jet.Body.Position, attributes.Seen = v3(200, 250, 0), nil
run(4)
ok(not attributes.Seen, "and it sees nothing")
local engineer = unit("Eve", "Red", v3(-628, 4, 0), amy)
Soldiers.forPlayer = function() return engineer end
for _, f in prompts do task.spawn(f, amy) end
ok(battle.RadarRed and not fire.Enabled, "until somebody repairs it")
Combat.onBlast(v3(-630, 3, 2), saboteur, "Rocket")
Combat.onBlast(v3(-630, 3, 2), engineer, "Bomb")
ok(battle.RadarRed, "one rocket is not enough, and its own army does nothing to it")
Combat.onBlast(v3(-630, 3, 2), saboteur, "HE")
Combat.onBlast(v3(-630, 3, 2), saboteur, "AP")
ok(not battle.RadarRed, "three hits are")
run(Config.Radar.Mend + 3)
ok(battle.RadarRed, "engineers see to it in the end")
print("ok " .. n .. " checks on headquarters")
