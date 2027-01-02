-- `lune run tests/front [minutes] [seed]`: a battle of 24 bots on the real map, without Roblox and without players. It runs
-- the real Bots.luau and Match's rules for the front, with a simple picture of bodies, bullets and paths, and prints how long
-- soldiers live, where they are and how the front moves. To compare two versions of the bots or of the rules with each
-- other, not to know the exact numbers. 25 minutes of battle take about 3 minutes.
local fs, luau = require("@lune/fs"), require("@lune/luau")
local rbx = require("@lune/roblox")
local v3 = rbx.Vector3.new
local args = require("@lune/process").args
local MINUTES, SEED = tonumber(args[1]) or 25, tonumber(args[2]) or 1
math.randomseed(SEED)
local now, waiting = 1000, {}
local env = {}
for _, k in { "Color3", "NumberRange", "NumberSequence", "NumberSequenceKeypoint", "ColorSequence", "UDim2", "UDim", "Vector2", "Enum", "Vector3", "CFrame", "Instance", "BrickColor", "Region3", "PhysicalProperties", "Rect", "Font" } do env[k] = (rbx :: any)[k] end
env.Region3 = env.Region3 or { new = function(a, b) return { ExpandToGrid = function(s) return s end, Size = b - a, CFrame = rbx.CFrame.new((a + b) / 2) } end }
env.typeof, env.task, env.buffer = typeof, { wait = function() end }, buffer
local function load(path, extra)
	local e = table.clone(env)
	for k, v in extra or {} do e[k] = v end
	return luau.load(fs.readFile(path), { debugName = path, environment = e })()
end
local Config = load("src/shared/Config.luau")
local Rules, Pose = load("src/shared/Rules.luau"), load("src/shared/Pose.luau")
local Land = load("src/shared/Land.luau", { require = function() return Config end, script = { Parent = {} } })
local World = load("src/server/WorldBuilder.luau", { game = { GetService = function() return { War = { Config = Config, Land = Land } } end }, require = function(x) return x end })
local ground = { Clear = function() end, SetMaterialColor = function() end, WriteVoxels = function() end, WriteVoxelChannels = function() end, FillBlock = function() end }
local map = World.build(rbx.Instance.new("Folder"), ground, nil)
local grid, CELL = {}, 12
for _, q in map:GetDescendants() do
	if q:IsA("BasePart") and q.CanCollide and q.Name ~= "Border" then
		local cf, s = q.CFrame, q.Size
		local hx = (math.abs(cf.RightVector.X) * s.X + math.abs(cf.UpVector.X) * s.Y + math.abs(cf.LookVector.X) * s.Z) / 2
		local hz = (math.abs(cf.RightVector.Z) * s.X + math.abs(cf.UpVector.Z) * s.Y + math.abs(cf.LookVector.Z) * s.Z) / 2
		local works = nil
		do local up = q.Parent while up and up ~= map do if up.Name:find("^Works") then works = up.Name end up = up.Parent end end
		local item = { Works = works, Inv = cf:Inverse(), CF = cf, H = s / 2, Name = q.Name }
		for i = math.floor((cf.Position.X - hx) / CELL), math.floor((cf.Position.X + hx) / CELL) do
			for j = math.floor((cf.Position.Z - hz) / CELL), math.floor((cf.Position.Z + hz) / CELL) do
				local k = i * 10000 + j
				grid[k] = grid[k] or {}
				table.insert(grid[k], item)
			end
		end
	end
end
local function box(item, from, dir)
	local a = item.Inv * from
	local d = item.Inv:VectorToWorldSpace(dir)
	local enter, leave, side = -math.huge, math.huge, nil
	for _, ax in { { a.X, d.X, item.H.X, v3(1, 0, 0) }, { a.Y, d.Y, item.H.Y, v3(0, 1, 0) }, { a.Z, d.Z, item.H.Z, v3(0, 0, 1) } } do
		if math.abs(ax[2]) < 1e-9 then
			if math.abs(ax[1]) > ax[3] then return nil end
		else
			local p, q = (-ax[3] - ax[1]) / ax[2], (ax[3] - ax[1]) / ax[2]
			if math.min(p, q) > enter then enter, side = math.min(p, q), ax[4] * (if ax[2] > 0 then -1 else 1) end
			leave = math.min(leave, math.max(p, q))
		end
	end
	if enter < 0 or enter > leave or enter > 1 then return nil end
	return enter, item.CF:VectorToWorldSpace(side)
end
local terrain, standing = {}, {}
local function raycast(_, from, dir)
	local best, normal, what = 2, nil, nil
	local long = dir.Magnitude
	local flat = math.max(1, math.ceil(v3(dir.X, 0, dir.Z).Magnitude / 2))
	if flat == 1 then
		local h = World.height(from.X, from.Z)
		if from.Y > h and from.Y + dir.Y < h then
			best, what = (from.Y - h) / -dir.Y, terrain
			normal = v3(World.height(from.X - 1, from.Z) - World.height(from.X + 1, from.Z), 2, World.height(from.X, from.Z - 1) - World.height(from.X, from.Z + 1)).Unit
		end
	else
		for i = 1, flat do
			local p = from + dir * (i / flat)
			if p.Y < World.height(p.X, p.Z) then best, normal, what = i / flat, v3(0, 1, 0), terrain break end
		end
	end
	local seen = {}
	for i = 0, flat do
		local p = from + dir * (i / flat)
		for _, item in grid[math.floor(p.X / CELL) * 10000 + math.floor(p.Z / CELL)] or {} do
			if not seen[item] and (not item.Works or standing[item.Works]) then
				seen[item] = true
				local at, out = box(item, from, dir)
				if at and at < best then best, normal, what = at, out, item end
			end
		end
	end
	return if best <= 1 then { Position = from + dir * best, Normal = normal, Distance = long * best, Instance = what } else nil
end
local function around(_, at, r)
	for _, item in grid[math.floor(at.X / CELL) * 10000 + math.floor(at.Z / CELL)] or {} do
		local p = item.Inv * at
		if v3(math.max(0, math.abs(p.X) - item.H.X), math.max(0, math.abs(p.Y) - item.H.Y), math.max(0, math.abs(p.Z) - item.H.Z)).Magnitude < r and (not item.Works or standing[item.Works]) then return { item } end
	end
	return {}
end
local Cover

local task = {}
function task.spawn(f, ...)
	local co = if type(f) == "thread" then f else coroutine.create(f)
	local fine, err = coroutine.resume(co, ...)
	if not fine then print("ERROR", err, debug.traceback(co)) error("stop") end
	return co
end
function task.wait(s)
	local from = now
	table.insert(waiting, { When = now + (s or 1 / 30), Thread = coroutine.running() })
	coroutine.yield()
	return now - from
end
function task.delay(s, f) return task.spawn(function() task.wait(s) f() end) end

local CF = setmetatable({ identity = rbx.CFrame.new(), lookAlong = function(p, way)
	local z = -way.Unit
	local x = v3(0, 1, 0):Cross(z).Unit
	return rbx.CFrame.fromMatrix(p, x, z:Cross(x), z)
end }, { __index = rbx.CFrame })

----------------------------------------------------------------- soldiers
local Soldiers = { Units = {}, inside = function() return false end, lit = function() return false end }
function Soldiers.pose(u, kind, lean) u.Pose, u.Lean = kind, if kind == "Prone" then 0 else (lean or 0) end
local DROP = { Stand = { 1.5, 0.4, -2.4, 1.6 }, Crouch = { 0.15, -0.95, -2.9, 1 }, Prone = { -3.1, -3.3, -3.5, 0.4 } }
local function spot(u, part) -- 1 head, 2 torso, 3 legs
	local right = v3(-u.Look.Z, 0, u.Look.X)
	return u.Root.Position + v3(0, DROP[u.Pose][part], 0) + right * u.Lean * (if part == 1 then 1.15 elseif part == 2 then 0.5 else 0)
end
local stats = { Shots = 0, Frags = 0, Deaths = {}, Life = {}, Range = {}, Path = 0, NoPath = 0, Pose = {}, Time = 0, Cover = 0, Still = 0, Front = {}, Samples = 0, Won = { [true] = 0, [false] = 0 }, Long = {}, Where = { D = { 0, 0, 0, 0, 0 }, A = { 0, 0, 0, 0, 0 } }, In = { Red = 0, Blue = 0 } }

local Campaign = { Active = 3, Owner = { "Red", "Red", "Red", "Blue", "Blue" } }
Campaign.Owner, Campaign.Active = Rules.front(nil, nil, #Config.Sectors)
local heldSince = {}
local function restand()
	table.clear(standing)
	for i, t in Campaign.Owner do
		if t ~= "" and now - (heldSince[i] or 0) > Config.War.DugIn then standing["Works" .. i .. t] = true end
	end
end

local function unitDie(u, by, weapon, d)
	u.Alive, u.Humanoid.Health = false, 0
	stats.Deaths[weapon] = (stats.Deaths[weapon] or 0) + 1
	table.insert(stats.Life, now - u.Born)
	if weapon ~= "Frag" then table.insert(stats.Range, d * 0.28 // 1) end
	stats.Pose[u.Pose] = (stats.Pose[u.Pose] or 0) + 1
end
local Combat = { Live = true, Cover = {} }
function Combat.land(from, down) return raycast(nil, from, v3(0, -down, 0)) end
function Combat.clear(from, to) local hit = raycast(nil, from, to - from) return hit == nil or (hit.Position - to).Magnitude < 1.5 end
function Combat.smoked() return false end
function Combat.pressed(u) return Rules.pressure(u.Pressed, now - u.PressedAt, Config.Press.Fade, 0) end
local function press(u, add) u.Pressed, u.PressedAt = Rules.pressure(u.Pressed, now - u.PressedAt, Config.Press.Fade, add), now end
function Combat.reload(u)
	local slot = u.Slots[u.Slot]
	local w = Config.Weapons[slot.Id]
	if slot.Mag >= w.Mag or now < u.BusyUntil then return end
	u.BusyUntil = now + w.Reload * 0.94
	task.delay(w.Reload * 0.94, function() slot.Mag = w.Mag end)
end
local live = {}
function Combat.grenade(u)
	for g in live do
		if g.Team ~= u.Team and now > g.Lands and (g.At - u.Root.Position).Magnitude < Config.Frag.Radius then return g.At end
	end
	return nil
end
local function hurt(t, amount, by, weapon, d)
	if not t.Alive or now < t.Safe then return end
	t.Humanoid.Health -= amount
	if t.Humanoid.Health <= 0.5 then unitDie(t, by, weapon, d) end
end
function Combat.botFire(u, dir)
	local slot = u.Slots[u.Slot]
	if slot.Mag <= 0 or now < u.BusyUntil then return end
	slot.Mag -= 1
	stats.Shots += 1
	u.Loud, u.Heard, u.Safe = now, 1, 0
	local w, from = Config.Weapons[slot.Id], u.Head.Position
	local right = v3(-dir.Z, 0, dir.X).Unit
	for p = 1, w.Pellets do
		local d = dir
		if w.Pellets > 1 then d = (dir + right * (math.random() - 0.5) * math.rad(w.AimSpread * 2) + v3(0, (math.random() - 0.5) * math.rad(w.AimSpread * 2), 0)).Unit end
		local best, bestU, bestZone = math.huge, nil, nil
		for _, o in Soldiers.Units do
			if o.Alive and o.Team ~= u.Team then
				local to = o.Root.Position - from
				local along = to:Dot(d)
				if along > 0 and along < w.MaxRange and (to - d * along).Magnitude < 9 then
					if p == 1 then
						local miss = (spot(o, 1) - from - d * along).Magnitude
						if miss < Config.Press.Near then press(o, (Config.Press.Add + w.Damage / 400) * (1 - miss / Config.Press.Near)) end
					end
					for part = 1, 3 do
						local off = spot(o, part) - from - d * along
						local lat = math.abs(off:Dot(right))
						if lat < (if part == 1 then 0.6 elseif part == 2 then 1 else 0.9) and math.abs(off.Y) < (if part == 1 then 0.6 elseif part == 2 then (if o.Pose == "Stand" then 1.1 else 0.9) else DROP[o.Pose][4]) and along < best then
							best, bestU, bestZone = along, o, if part == 1 then "Head" elseif part == 2 then "Torso" else "Limb"
							break
						end
					end
				end
			end
		end
		if bestU and raycast(nil, from, d * best) == nil then
			hurt(bestU, Rules.damage(w, best, Config.Body[bestZone] * (if bestZone == "Torso" then Config.Vests.Standard.Torso else 1)), u, slot.Id, best)
		end
	end
end
function Combat.throwFrag(u, from, v)
	if u.Frags <= 0 then return end
	u.Frags -= 1
	stats.Frags += 1
	local p, t = from, 0
	local g = Config.Gravity
	while p.Y > World.height(p.X, p.Z) and t < 4 do v -= v3(0, g / 60, 0) p += v / 60 t += 1 / 60 end
	local lying = { Team = u.Team, At = p, Lands = now + t }
	live[lying] = true
	task.delay(4, function()
		live[lying] = nil
		for _, o in Soldiers.Units do
			if o.Alive then
				local d = (o.Root.Position - p).Magnitude
				if d < Config.Frag.Radius * 2.5 then press(o, Config.Press.Blast * (1 - d / (Config.Frag.Radius * 2.5))) end
				if (o.Team ~= u.Team or o == u) and d < Config.Frag.Radius and Combat.clear(p + v3(0, 1, 0), o.Head.Position) then
					hurt(o, Rules.blast(Config.Frag.Damage, Config.Frag.Radius, d), u, "Frag", d)
				end
			end
		end
	end)
end
function Combat.throwSmoke() end

----------------------------------------------------------------- walking
local STEP = 3
local function shutR(p, way, side, h, reach) return raycast(nil, p + v3(-way.Z, 0, way.X).Unit * side + v3(0, h, 0), way * reach) ~= nil end
Cover = function(p, enemy)
	local way = (enemy - p).Unit
	return shutR(p, way, -0.7, 2, 6.5) and shutR(p, way, 0.7, 2, 6.5) or shutR(p, way, -0.7, 2, 6.5) and shutR(p, way, 0.1, 4, 6.5) or shutR(p, way, 0.7, 2, 6.5) and shutR(p, way, -0.1, 4, 6.5)
end
local nodes = {}
local function node(i, j)
	local k = i * 100000 + j
	local n = nodes[k]
	if n == nil then
		local x, z = i * STEP, j * STEP
		local y = World.height(x, z)
		local blocked = math.abs(x) > 700 or math.abs(z) > 460 or #around(nil, v3(x, y + 3, z), 1.6) > 0
		n = if blocked then false else y
		nodes[k] = n
	end
	return n
end
local function route(from, to)
	local si, sj, gi, gj = math.round(from.X / STEP), math.round(from.Z / STEP), math.round(to.X / STEP), math.round(to.Z / STEP)
	if not node(gi, gj) then
		local found = false
		for a = -1, 1 do for b = -1, 1 do if not found and node(gi + a, gj + b) then gi, gj, found = gi + a, gj + b, true end end end
		if not found then return nil end
	end
	local key = function(i, j) return i * 100000 + j end
	local open, cost, came, heap = {}, { [key(si, sj)] = 0 }, {}, {}
	local function push(f, i, j)
		table.insert(heap, { f, i, j })
		local c = #heap
		while c > 1 do local p = c // 2 if heap[p][1] <= heap[c][1] then break end heap[p], heap[c] = heap[c], heap[p] c = p end
	end
	local function pop()
		local top = heap[1]
		local last = table.remove(heap)
		if #heap > 0 then
			heap[1] = last
			local p = 1
			while true do
				local c = p * 2
				if c > #heap then break end
				if c < #heap and heap[c + 1][1] < heap[c][1] then c += 1 end
				if heap[p][1] <= heap[c][1] then break end
				heap[p], heap[c] = heap[c], heap[p]
				p = c
			end
		end
		return top
	end
	push(0, si, sj)
	local n = 0
	while #heap > 0 and n < 9000 do
		local t = pop()
		local i, j = t[2], t[3]
		local k = key(i, j)
		if not open[k] then
			open[k] = true
			n += 1
			if i == gi and j == gj then
				local list = {}
				while k do
					table.insert(list, 1, k)
					k = came[k]
				end
				local out = {}
				for a, q in list do
					if a == 1 or a == #list or a % 3 == 0 then
						local pi = math.round(q / 100000)
						local pj = q - pi * 100000
						table.insert(out, { Position = v3(pi * STEP, 0, pj * STEP), Action = 0 })
					end
				end
				out[#out].Position = to
				return out
			end
			local y = node(i, j) or World.height(i * STEP, j * STEP)
			for a = -1, 1 do for b = -1, 1 do
				if a ~= 0 or b ~= 0 then
					local y2 = node(i + a, j + b)
					if y2 and math.abs(y2 - y) < 4 and (a == 0 or b == 0 or (node(i + a, j) and node(i, j + b))) then
						local k2 = key(i + a, j + b)
						local c = cost[k] + math.sqrt(a * a + b * b)
						if c < (cost[k2] or math.huge) then
							cost[k2], came[k2] = c, k
							push(c + math.sqrt((gi - i - a) ^ 2 + (gj - j - b) ^ 2) * 1.05, i + a, j + b)
						end
					end
				end
			end end
		end
	end
	return nil
end
local paths = {
	ComputeAsync = function(self, from, to)
		local p = route(from, to)
		stats.Path += 1
		if not p then stats.NoPath += 1 end
		self.Status, self.To = if p then rbx.Enum.PathStatus.Success else rbx.Enum.PathStatus.NoPath, p
	end,
	GetWaypoints = function(self) return self.To end,
}
local mods = { Config = Config, Pose = Pose, Rules = Rules, Combat = Combat, Soldiers = Soldiers, Squads = { order = function() end, errand = function() end, post = function() end }, Sky = { Sight = 1 }, Posts = { job = function() return nil, rbx.CFrame.new() end, work = function() end }, Support = {}, Tanks = { nest = function() end, target = function() end } }
env.CFrame = CF
local anchorCf = rbx.CFrame.new()
local Bots = load("src/server/Bots.luau", { require = function(m) return m end, script = { Parent = mods }, task = task, os = { clock = function() return now end }, OverlapParams = { new = function() return {} end }, PathWaypoint = { new = function(p, a) return { Position = p, Action = a } end },
	Instance = { new = function() return { CFrame = anchorCf } end },
	workspace = { Terrain = terrain, Raycast = raycast, WaitForChild = function() end, GetPartBoundsInRadius = around },
	game = { GetService = function(_, name) return if name == "ReplicatedStorage" then { War = mods } else { CreatePath = function() return setmetatable({}, { __index = paths }) end } end } })

----------------------------------------------------------------- the war, see Match
local function sectorAt(i) local s = Config.Sectors[i] return v3(s.X, World.height(s.X, s.Z), s.Z) end
local hot, progress = {}, 0
local function publish()
	local a = Campaign.Active
	Bots.goals = { { Sector = a, At = sectorAt(a), Owner = Campaign.Owner[a], Hot = hot[a] == true } }
	do
		for team, step in { Red = 1, Blue = -1 } do Bots.ahead[team] = if Config.Sectors[a + step] then sectorAt(a + step) else Bots.goals[1].At + v3(160 * step, 0, 0) end
		Bots.scout(Bots.goals[1])
	end
end
local function spawnPoint(team)
	local here = Config.Sectors[Campaign.Active]
	local home = Config.Sectors[Campaign.Active + (if team == "Red" then -1 else 1)] or { X = here.X + (if team == "Red" then -160 else 160), Z = here.Z }
	local from = v3(here.X, 0, here.Z)
	local dir = (v3(home.X, 0, home.Z) - from).Unit
	local side = v3(-dir.Z, 0, dir.X)
	for _ = 1, 24 do
		local p = from + dir * (140 + math.random() * 45) + side * (math.random() - 0.5) * 110
		local free = true
		for _, u in Soldiers.Units do if u.Alive and u.Team ~= team and (u.Root.Position - p).Magnitude < 90 then free = false end end
		if free and node(math.round(p.X / STEP), math.round(p.Z / STEP)) then return p end
	end
	return from + dir * 160
end
local seats = { Red = {}, Blue = {} }
local function spawn(team, i)
	local squad, place = (i - 1) % 3 + 1, (i - 1) // 3 + 1
	local fighter = Config.Places[squad][(place - 1) % #Config.Places[squad] + 1]
	local p = spawnPoint(team)
	local u = { Name = team .. i, Team = team, Alive = true, Fighter = fighter, Pose = "Stand", Lean = 0, Loud = 0, Heard = 1, Slot = 1, BusyUntil = 0, Gadget = 2, Setup = { Gadget = "None" }, Pressed = 0, PressedAt = 0, Born = now, Safe = now + 7, Frags = Config.Fighters[fighter].Frags, Look = v3(if team == "Red" then 1 else -1, 0, 0), Way = v3() }
	u.Slots = { { Id = fighter, Code = fighter, Mag = Config.Weapons[fighter].Mag, Spare = 90 } }
	u.Root = setmetatable({ Position = v3(p.X, World.height(p.X, p.Z) + 3.95, p.Z), AssemblyLinearVelocity = v3() }, { __index = function(_, k)
		if k == "CFrame" then return CF.lookAlong(v3(), u.Look) end
		if k == "FindFirstChildOfClass" then return function(_, c) if c == "AlignOrientation" then
			u.Turn = u.Turn or setmetatable({}, { __newindex = function(t, a, b) if a == "CFrame" then local l = b.LookVector u.Look = v3(l.X, 0, l.Z).Unit else rawset(t, a, b) end end })
			return u.Turn
		end return nil end end
		return nil
	end })
	u.Head = setmetatable({}, { __index = function(_, k) return if k == "Position" then spot(u, 1) else nil end })
	local torso = setmetatable({}, { __index = function(_, k) return if k == "Position" then spot(u, 2) else nil end })
	u.Model = { SetAttribute = function() end, FindFirstChild = function() return torso end }
	u.Humanoid = { Health = 100, WalkSpeed = 11, Move = function(_, way) u.Way = way end }
	table.insert(Soldiers.Units, u)
	task.spawn(Bots.run, u)
	return u
end
publish()
for i = 1, 5 do heldSince[i] = if i == 3 then math.huge else 0 end
restand()
local DT, turn, began, opens, tick2 = 1 / 30, 0, now, now + 20, 0
local function onSector(i)
	local s, red, blue = Config.Sectors[i], 0, 0
	for _, u in Soldiers.Units do if u.Alive then local p = u.Root.Position if (p.X - s.X) ^ 2 + (p.Z - s.Z) ^ 2 < 46 ^ 2 then if u.Team == "Red" then red += 1 else blue += 1 end end end end
	return red, blue
end
while now - began < MINUTES * 60 do
	now += DT
	for i = #waiting, 1, -1 do
		local w = waiting[i]
		if w.When <= now then
			waiting[i] = waiting[#waiting]
			waiting[#waiting] = nil
			task.spawn(w.Thread)
		end
	end
	for i = #Soldiers.Units, 1, -1 do
		local u = Soldiers.Units[i]
		if not u.Alive then table.remove(Soldiers.Units, i) continue end
		local speed = if u.Pose == "Prone" then 2.6 elseif u.Pose == "Crouch" then 6 else u.Humanoid.WalkSpeed
		local v = u.Way * speed
		u.Root.AssemblyLinearVelocity = v
		if u.Way.Magnitude > 0 then
			local p = u.Root.Position + v * DT
			u.Root.Position = v3(p.X, World.height(p.X, p.Z) + 3.95, p.Z)
		end
	end
	tick2 += DT
	if tick2 >= 0.25 then
		tick2 = 0
		turn = 1 - turn
		local team = if turn == 0 then "Red" else "Blue"
		for i = 1, 12 do
			local seat = seats[team][i]
			if type(seat) == "table" and not seat.Alive then
				seat = now + Rules.respawn(Config.Match.RespawnTime, Config.War.Stretch, Rules.held(Campaign.Owner, team)) + math.random() * 5
				seats[team][i] = seat
			end
			if seat == nil or type(seat) == "number" and now >= seat then seats[team][i] = spawn(team, i) break end
		end
		for i, owner in Campaign.Owner do
			if i == Campaign.Active then
				local red, blue = onSector(i)
				local h = owner == "Red" and blue > 0 or owner == "Blue" and red > 0
				if h ~= (hot[i] == true) then hot[i] = h publish() end
				stats.In.Red += red
				stats.In.Blue += blue
				stats.Samples += 1
			end
		end
		local mid0, own = sectorAt(Campaign.Active), Campaign.Owner[Campaign.Active]
		for _, u in Soldiers.Units do
			if u.Alive then
				local p = u.Root.Position
				local far = math.sqrt((p.X - mid0.X) ^ 2 + (p.Z - mid0.Z) ^ 2)
				local w = stats.Where[if u.Team == own then "D" else "A"]
				w[if far < 46 then 1 elseif far < 90 then 2 elseif far < 140 then 3 elseif far < 200 then 4 else 5] += 1
			end
			stats.Time += 1
			if u.Way.Magnitude == 0 then
				stats.Still += 1
				local to = Bots.ahead[u.Team]
				if Cover(u.Root.Position - v3(0, 3.95, 0), to) then stats.Cover += 1 end
			end
		end
		restand()
		if now > opens then
			local i = Campaign.Active
			local red, blue = onSector(i)
			progress = Rules.capture(progress, red, blue, 0.25, Rules.captureTime(Config.War, Campaign.Owner, i, if red > blue then "Red" else "Blue"))
			local by = if progress <= -1 then "Red" elseif progress >= 1 then "Blue" else nil
			if by and (Campaign.Owner[i] ~= by or Rules.advance(i, by, 5)) then
				local kept = Campaign.Owner[i] == by
				table.insert(stats.Front, `{math.floor((now - began) / 6) / 10} {by:sub(1, 1)}{if kept then "held" else "TOOK"}{i}`)
				stats.Won[kept] += 1
				table.insert(stats.Long, now - opens + 20)
				if Campaign.Owner[i] ~= by then heldSince[i] = now end
				Campaign.Owner[i] = by
				local nxt = Rules.advance(i, by, 5)
				if nxt then Campaign.Active, progress = nxt, 0 else progress = if by == "Red" then -1 else 1 end
				publish()
				opens = now + Config.War.Regroup
			end
		end
	end
end
local function share(t, over) local c = 0 for _, d in t do c += if d > over then 1 else 0 end return math.floor(c * 1000 / math.max(1, #t)) / 10 end
local function mid(t) table.sort(t) return if #t > 0 then math.floor(t[math.ceil(#t / 2)]) else 0 end
local dead = 0
local list = {}
for w, n in stats.Deaths do dead += n table.insert(list, `{w} {n}`) end
local poses = {}
for w, n in stats.Pose do table.insert(poses, `{w} {n}`) end
print(`{MINUTES} min, seed {SEED}: {dead} deaths ({math.floor(dead / MINUTES * 10) / 10} a minute), life {mid(stats.Life)} s, range {mid(stats.Range)} m, a tenth beyond {stats.Range[math.max(1, #stats.Range * 9 // 10)]} m, {share(stats.Range, 60)} % over 60 m and {share(stats.Range, 100)} % over 100 m, rounds per kill {stats.Shots // math.max(1, dead)}, frags {stats.Frags}`)
print("  by", table.concat(list, ", "), " poses", table.concat(poses, ", "))
print(`  standing still {stats.Still * 100 // stats.Time} % of the time, {stats.Cover * 100 // math.max(1, stats.Still)} % of that behind cover; paths {stats.Path}, none {stats.NoPath}; on the sector: red {math.floor(stats.In.Red / stats.Samples * 10) / 10}, blue {math.floor(stats.In.Blue / stats.Samples * 10) / 10}`)
local function avg(t) local o = {} for i, n in t do o[i] = math.floor(n / stats.Samples * 10) / 10 end return table.concat(o, " ") end
print(`  attacks won {stats.Won[false]}, driven off {stats.Won[true]}, a fight lasts {mid(stats.Long)} s; studs from the sector <46 <90 <140 <200 more: defenders {avg(stats.Where.D)}, attackers {avg(stats.Where.A)}`)
print("  front:", table.concat(stats.Front, "; "))
