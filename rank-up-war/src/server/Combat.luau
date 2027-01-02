--!strict
-- The server's side of every fight. A client says "I fired" and later "that round hit him there"; the
-- server knows the ammunition, the rate of fire and the round's flight, and works out the damage.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)
local Pose = require(ReplicatedStorage.War.Pose)
local Rules = require(ReplicatedStorage.War.Rules)
local Net = require(script.Parent.Net)
local Progress = require(script.Parent.Progress)
local Soldiers = require(script.Parent.Soldiers)
local Watch = require(script.Parent.Watch)

type Unit = Soldiers.Unit
type Round = { Weapon: string, Gun: any, At: number, Origin: Vector3, Dirs: { Vector3 }, Used: { [number]: boolean }, Hit: boolean? }

local Combat = {
	Live = false,
	onDeath = (function() end) :: (Unit, Unit?) -> (),
	downDrone = (function() return false end) :: (Instance, Unit) -> boolean, -- set by Support
	onBlast = (function() end) :: (Vector3, Unit, string) -> (), -- set by Tanks
	onBullet = (function() end) :: (Instance, Unit, number, string, Vector3) -> (), -- set by Tanks
	requests = {} :: { [string]: (Unit, Player, any, any, any) -> () }, -- what players may ask for
}

local rounds: { [Unit]: { [number]: Round } } = setmetatable({}, { __mode = "k" }) :: any
local rate: { [Unit]: { N: number, T: number } } = setmetatable({}, { __mode = "k" }) :: any

-- Only the ground and buildings stop a line of sight.
local cover = RaycastParams.new()
cover.FilterType = Enum.RaycastFilterType.Exclude
cover.FilterDescendantsInstances = { workspace:WaitForChild("Soldiers") }
cover.IgnoreWater = true -- the stream is no deeper than your knees
Combat.Cover = cover
local dry = RaycastParams.new()
dry.FilterDescendantsInstances = cover.FilterDescendantsInstances

-- What is straight below a spot, unless it is water: nobody is sent to stand in the stream.
function Combat.land(from: Vector3, down: number): RaycastResult?
	local hit = workspace:Raycast(from, Vector3.new(0, -down, 0), dry)
	return if hit and hit.Material ~= Enum.Material.Water then hit else nil
end

-- past: the vehicle he looks out of. The server doesn't turn its turret, so there it can stand in the way.
function Combat.clear(from: Vector3, to: Vector3, past: Instance?): boolean
	local params = cover
	if past then
		params = RaycastParams.new()
		params.FilterDescendantsInstances, params.IgnoreWater = { cover.FilterDescendantsInstances[1], past }, true
	end
	local hit = workspace:Raycast(from, to - from, params)
	return hit == nil or (hit.Position - to).Magnitude < 1.5
end

-- Smoke: it hides whoever is behind it or in it from bots as well.
local clouds: { Rules.Cloud } = {}
function Combat.smoke(at: Vector3, radius: number, lasts: number)
	local cloud = { At = at, Radius = radius }
	table.insert(clouds, cloud)
	Net.Fx:FireAllClients("Smoke", { At = at, Radius = radius, Lasts = lasts })
	task.delay(lasts, function()
		table.remove(clouds, table.find(clouds, cloud) :: number)
	end)
end
function Combat.smoked(from: Vector3, to: Vector3): boolean
	return Rules.hidden(clouds, from, to)
end

function Combat.hurt(target: Unit, amount: number, by: Unit?, weapon: string, head: boolean, distance: number, dir: Vector3)
	if not (target.Alive and Combat.Live) or Soldiers.inside(target) or os.clock() < target.SafeUntil then
		return
	end
	local h = target.Humanoid
	amount = math.min(amount, h.Health)
	local killed = h.Health - amount <= 0.5
	if not killed then -- Soldiers.fall does the rest
		h.Health -= amount
	end
	if by and by ~= target then
		target.Hurt[by] = (target.Hurt[by] or 0) + amount
	end
	if target.Player then
		Net.Fx:FireClient(target.Player, "Hurt", { From = if by then by.Root.Position else target.Root.Position, Amount = amount })
	end
	if by and by.Player and by ~= target then
		Net.Fx:FireClient(by.Player, "Struck", { Kill = killed })
	end
	if not killed then
		return
	end
	target.Stats.Deaths += 1
	if target.Player then
		Progress.note(target.Player, "Deaths", 1)
	end
	Soldiers.fall(target, dir * 9)
	if by and by ~= target then
		by.Stats.Kills += 1
		local p = by.Player
		if p then
			Progress.count(p, "Kills")
			if head then
				Progress.count(p, "Headshots")
			end
			if weapon == "Frag" then
				Progress.count(p, "Frags")
			end
			if distance * 0.28 > Config.LongShot then
				Progress.count(p, "LongShots")
			end
			Progress.note(p, "Kills." .. by.Fighter, 1)
			Progress.best(p, "Streak", by.Stats.Kills)
			if Config.Weapons[weapon] and Config.Weapons[weapon].Class ~= "Vehicle" then
				Progress.best(p, "Longest", math.floor(distance * 0.28))
			end
			local paid = Progress.pay(p, Config.Coins.Kill)
			Progress.addXp(p, Config.Xp.Kill + (if head then Config.Xp.Headshot else 0))
			Net.Fx:FireClient(p, "Pay", { Text = if head then "ENEMY DOWN, HEADSHOT" else "ENEMY DOWN", Coins = paid })
			Progress.funnel(p, 4, "FirstKill")
		end
	end
	local seen = target.Seen
	if by and seen and os.clock() < seen.Until and seen.By ~= by and seen.By.Team == by.Team and seen.By.Player and seen.By.Player.Parent and (target.Hurt[seen.By] or 0) < 25 then
		Progress.count(seen.By.Player, "Spotted")
		local paid = Progress.pay(seen.By.Player, Config.Coins.Assist)
		Progress.addXp(seen.By.Player, Config.Xp.Assist)
		Net.Fx:FireClient(seen.By.Player, "Pay", { Text = "ENEMY YOU SPOTTED DOWN", Coins = paid })
	end
	for helper, dealt in target.Hurt do
		if helper ~= by and helper.Player and helper.Player.Parent and dealt >= 25 then
			Progress.count(helper.Player, "Assists")
			local paid = Progress.pay(helper.Player, Config.Coins.Assist)
			Progress.addXp(helper.Player, Config.Xp.Assist)
			Net.Fx:FireClient(helper.Player, "Pay", { Text = "ASSIST", Coins = paid })
		end
	end
	Net.Fx:FireAllClients("Kill", {
		By = if by and by ~= target then by.Name else nil,
		ByTeam = if by then by.Team else nil,
		Who = target.Name,
		Team = target.Team,
		Weapon = weapon,
		Head = head,
		Metres = math.floor(distance * 0.28),
	})
	Combat.onDeath(target, by)
end

-- A body that fell out of the world: without this its owner would stay "alive" with nothing to move.
local function lost(unit: Unit)
	unit.Stats.Deaths += 1
	if unit.Player then
		Progress.note(unit.Player, "Deaths", 1)
	end
	Soldiers.fall(unit, Vector3.zero)
	Net.Fx:FireAllClients("Kill", { Who = unit.Name, Team = unit.Team, Weapon = "", Head = false, Metres = 0 })
	Combat.onDeath(unit, nil)
end

-- Hit multiplier, vest included.
local function soft(target: Unit, zone: string): number
	return Config.Body[zone] * (if zone == "Torso" then Config.Vests[target.Setup.Vest].Torso else 1)
end

-- How hard fire is pressing on a bot right now.
function Combat.pressed(unit: Unit): number
	return Rules.pressure(unit.Pressed, os.clock() - unit.PressedAt, Config.Press.Fade, 0)
end
local function press(unit: Unit, add: number)
	unit.Pressed, unit.PressedAt = Rules.pressure(unit.Pressed, os.clock() - unit.PressedAt, Config.Press.Fade, add), os.clock()
end
-- A round on its way past enemy bots. Players feel it on their own machine (client World).
local function passes(by: Unit, w: any, origin: Vector3, dir: Vector3, reach: number)
	by.Loud, by.Heard = os.clock(), w.Loud or 1
	for _, u in Soldiers.Units do
		if not u.Player and u.Alive and u.Team ~= by.Team then
			local to = u.Head.Position - origin
			local along = to:Dot(dir)
			local miss = (to - dir * along).Magnitude
			if along > 0 and along < reach + Config.Press.Near and miss < Config.Press.Near then
				press(u, (Config.Press.Add + w.Damage / 400) * (1 - miss / Config.Press.Near))
			end
		end
	end
end

function Combat.reload(unit: Unit)
	local slot = unit.Slots[unit.Slot]
	local w = Rules.weapon(Config, slot.Code)
	if slot.Mag >= w.Mag or slot.Spare <= 0 or os.clock() < unit.BusyUntil then
		return
	end
	unit.BusyUntil = os.clock() + w.Reload * 0.94 -- a little early, so lag never eats the first shot
	unit.Model:SetAttribute("Reloading", slot.Mag) -- rounds left: clients show the bolt being worked after the last one
	local index = unit.Slot
	task.delay(w.Reload * 0.94, function()
		if unit.Alive and unit.Slot == index then
			local take = math.min(w.Mag - slot.Mag, slot.Spare)
			slot.Mag += take
			slot.Spare -= take
			unit.Model:SetAttribute("Reloading", nil)
		end
	end)
end

-- Everyone but the thrower's own side, unless something solid is in between.
function Combat.blast(at: Vector3, radius: number, damage: number, by: Unit, weapon: string, size: number)
	Net.Fx:FireAllClients("Blast", { At = at, Size = size })
	Combat.onBlast(at, by, weapon)
	for _, target in Soldiers.Units do
		local d = (target.Root.Position - at).Magnitude
		if not target.Player and target.Alive and d < radius * 2.5 then
			press(target, Config.Press.Blast * (1 - d / (radius * 2.5)))
		end
		local friendly = target.Team == by.Team and target ~= by
		if target.Alive and not friendly and d < radius and (Combat.clear(at, target.Head.Position) or Combat.clear(at, target.Root.Position)) then
			Combat.hurt(target, Rules.blast(damage, radius, d), by, weapon, false, d, (target.Root.Position - at).Unit)
		end
	end
end

-- Something thrown, of the size and weight of a grenade. After `fuse` seconds `done` hears where it lies.
-- `side`: whose live grenade it is, so that the others see it coming; "" for what hurts nobody.
local function throw(side: string, from: Vector3, velocity: Vector3, color: Color3, fuse: number, done: (Vector3) -> ()): BasePart
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local source = assets and assets:FindFirstChild("Frag", true)
	local body = Instance.new("Part")
	body.Name = "Frag"
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.one * 0.4
	body.Color, body.Material = color, Enum.Material.Metal
	body.CustomPhysicalProperties = PhysicalProperties.new(4, 0.8, 0.25)
	body.CollisionGroup = "Fallen"
	if source and source:IsA("Model") then
		local shell = source:Clone()
		shell:PivotTo(body.CFrame)
		for _, p in shell:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored, p.CanCollide, p.Massless = false, false, true
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1, w.Parent = body, p, p
			end
		end
		body.Transparency = 1
		shell.Parent = body
	end
	body.Position = from
	body.AssemblyLinearVelocity = velocity
	body.AssemblyAngularVelocity = Vector3.new(9, 4, 6)
	body:SetAttribute("Side", side)
	local middle, lift = Instance.new("Attachment"), Instance.new("VectorForce") -- it falls as slowly as rounds do, so it flies as far as a man can throw
	lift.Attachment0, lift.RelativeTo, lift.ApplyAtCenterOfMass = middle, Enum.ActuatorRelativeTo.World, true
	lift.Force = Vector3.new(0, body.Mass * (workspace.Gravity - Config.Gravity), 0)
	middle.Parent, lift.Parent = body, body
	body.Parent = workspace:FindFirstChild("Soldiers")
	body:SetNetworkOwner(nil)
	-- something this small can pass through the ground between two physics steps, so catch it
	local last = from
	local watch: RBXScriptConnection
	watch = game:GetService("RunService").Heartbeat:Connect(function()
		if not body.Parent then
			watch:Disconnect()
			return
		end
		local move = body.Position - last
		if move.Magnitude < 0.05 then
			return -- keep `last` where it is, or a slow grenade creeps through unseen
		end
		local hit = workspace:Raycast(last, move, cover)
		if hit then
			local v = body.AssemblyLinearVelocity
			body.Position = hit.Position + hit.Normal * 0.3
			body.AssemblyLinearVelocity = (v - hit.Normal * math.min(0, v:Dot(hit.Normal)) * 1.25) * 0.6
		end
		if workspace:Raycast(body.Position, Vector3.new(0, -0.6, 0), cover) then -- an oval body digs in, it doesn't roll like a ball
			body.AssemblyLinearVelocity *= 0.94
			body.AssemblyAngularVelocity *= 0.8
		end
		last = body.Position
	end)
	task.delay(fuse, function()
		local at = body.Position + Vector3.new(0, 0.6, 0)
		body:Destroy()
		done(at)
	end)
	return body
end

local live: { [BasePart]: string } = {} -- grenades that have not gone off yet, and whose they are
function Combat.throwFrag(unit: Unit, from: Vector3, velocity: Vector3)
	if unit.Frags > 0 then
		unit.Frags -= 1
		local body: BasePart
		body = throw(unit.Team, from, velocity, Color3.fromRGB(58, 62, 44), Config.Frag.Fuse, function(at)
			live[body] = nil
			Combat.blast(at, Config.Frag.Radius, Config.Frag.Damage, unit, "Frag", 1)
		end)
		live[body] = unit.Team
	end
end
-- An enemy's grenade near this soldier.
function Combat.grenade(unit: Unit): Vector3?
	for body, team in live do
		if team ~= unit.Team and (body.Position - unit.Root.Position).Magnitude < Config.Frag.Radius then
			return body.Position
		end
	end
	return nil
end
function Combat.throwSmoke(from: Vector3, velocity: Vector3)
	local s = Config.SmokeFrag
	throw("", from, velocity, Color3.fromRGB(120, 122, 116), s.Fuse, function(at)
		local floor = Combat.land(at, 80) -- a high throw is still in the air
		at = if floor then floor.Position else at
		Combat.smoke(at + Vector3.new(0, s.Radius * 0.35, 0), s.Radius, s.Lasts)
	end)
end

-- Bots have no client to fly their rounds, so theirs land here after the same flight time.
function Combat.botFire(unit: Unit, dir: Vector3)
	local slot = unit.Slots[unit.Slot]
	if slot.Mag <= 0 or os.clock() < unit.BusyUntil then
		return
	end
	slot.Mag -= 1
	Combat.botRound(unit, slot.Id, unit.Head.Position, dir)
end
function Combat.botRound(unit: Unit, id: string, origin: Vector3, dir: Vector3)
	local w = Config.Weapons[id]
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { unit.Model }
	local dirs, reach = {}, w.MaxRange
	for i = 1, w.Pellets do
		local d = if w.Pellets == 1 then dir else (CFrame.lookAlong(Vector3.zero, dir) * CFrame.Angles(math.rad((math.random() - 0.5) * w.AimSpread * 2), math.rad((math.random() - 0.5) * w.AimSpread * 2), 0)).LookVector
		dirs[i] = d
		local hit = workspace:Raycast(origin, d * w.MaxRange, params)
		local target = hit and Soldiers.of(hit.Instance)
		if i == 1 and hit and not target then
			reach = hit.Distance
		end
		if hit and target and target.Team ~= unit.Team then
			local zone = Rules.zone(hit.Instance.Name)
			task.delay(hit.Distance / w.Velocity, function()
				Combat.hurt(target, Rules.damage(w, hit.Distance, soft(target, zone)), unit, id, zone == "Head", hit.Distance, d)
			end)
		elseif hit and not target then
			Combat.onBullet(hit.Instance, unit, Rules.damage(w, hit.Distance, 1), id, hit.Position)
		end
	end
	passes(unit, w, origin, dirs[1], reach)
	Net.Shot:FireAllClients(unit.Model, id, origin, dirs)
end

----------------------------------------------------------------------------------------------------
-- Requests from players
----------------------------------------------------------------------------------------------------
local requests = Combat.requests

function requests.Fire(unit, player, shotId, origin, dirs)
	local slot = unit.Slots[unit.Slot]
	local w = Rules.weapon(Config, slot.Code)
	if type(shotId) ~= "number" or shotId ~= shotId or not Rules.finite(origin) or type(dirs) ~= "table" then
		Watch.note(player, "Broken")
		return
	elseif #dirs ~= w.Pellets then -- he has changed guns in between
		return
	end
	if slot.Mag <= 0 or os.clock() < unit.BusyUntil or (origin - unit.Head.Position).Magnitude > 9 then
		return
	elseif (origin - unit.Head.Position).Magnitude > 4 and not Combat.clear(unit.Head.Position, origin) then
		return -- lag doesn't carry anybody through a wall
	end
	local clean: { Vector3 } = {}
	for i = 1, w.Pellets do
		local d = dirs[i]
		if not Rules.finite(d) or math.abs(d.Magnitude - 1) > 0.01 then
			Watch.note(player, "Broken")
			return
		end
		clean[i] = d
	end
	local now = os.clock()
	local r = rate[unit] or { N = 4, T = now }
	rate[unit] = r
	local ok
	ok, r.N = Rules.spend(r.N, now - r.T, w.Rpm / 60 * 1.08, 4, 1)
	r.T = now
	if not ok then
		return
	end
	slot.Mag -= 1
	if clean[1]:Dot(unit.Root.CFrame.LookVector) < -0.3 then -- now and then it is a quick turn
		Watch.note(player, "Behind")
	end
	unit.SafeUntil = 0 -- shooting ends spawn protection
	Combat.track(unit, player, slot.Id, w, shotId, origin, clean, unit.Model)
end

-- Remember a player's round so the hit his machine reports can be checked, and show it to the others.
function Combat.track(unit: Unit, player: Player, id: string, w: any, shotId: number, origin: Vector3, dirs: { Vector3 }, from: Model)
	local now = os.clock()
	local mine = rounds[unit] or {}
	rounds[unit] = mine
	for n, old in mine do
		if now - old.At > 3 then
			(mine :: any)[n] = nil
		end
	end
	Progress.note(player, "Shots", 1)
	Watch.aim(player, "Shots")
	mine[shotId] = { Weapon = id, Gun = w, At = now, Origin = origin, Dirs = dirs, Used = {} }
	local first = workspace:Raycast(origin, dirs[1] * w.MaxRange, cover)
	passes(unit, w, origin, dirs[1], if first then first.Distance else w.MaxRange)
	Net.others(player, Net.Shot, from, id, origin, dirs)
end

function requests.Hit(unit, player, shotId, pellet, claim)
	local round = rounds[unit] and type(shotId) == "number" and rounds[unit][shotId]
	if not round or type(pellet) ~= "number" or type(claim) ~= "table" or round.Used[pellet] or not round.Dirs[pellet] then
		return
	end
	local part, at = claim.Part, claim.At
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") or not Rules.finite(at) then
		return
	end
	local target = Soldiers.of(part)
	local drone = if target then nil else part:FindFirstAncestor("Drone")
	local vehicle = if target then nil else part:FindFirstAncestor("Vehicles")
	if not drone and not vehicle and (not target or not target.Alive or target.Team == unit.Team) then
		return
	end
	round.Used[pellet] = true
	local w = round.Gun
	local distance = (at - round.Origin).Magnitude
	local flew = os.clock() - round.At
	local path = round.Origin + round.Dirs[pellet] * distance - Vector3.new(0, Rules.drop(distance, w.Velocity, Config.Gravity), 0)
	if distance > w.MaxRange or flew < distance / w.Velocity * 0.7 - 0.12 or flew > distance / w.Velocity + 0.6 then
		return
	end
	if (path - at).Magnitude > 1.5 + distance * 0.008 or (part.Position - at).Magnitude > math.max(13, part.Size.Magnitude / 2 + 3) or not Combat.clear(round.Origin, at, if target then target.Riding else nil) then
		return
	end
	if not round.Hit then -- one for a shot, however many of its pellets arrive
		round.Hit = true
		Progress.note(player, "Hits", 1)
	end
	if drone or not target then
		if drone then
			Combat.downDrone(drone, unit)
		else
			Combat.onBullet(part, unit, Rules.damage(w, distance, 1), round.Weapon, at)
		end
		return
	end
	local zone = Rules.zone(part.Name)
	if pellet == 1 then
		Watch.aim(player, "Hits")
		if zone == "Head" then
			Watch.aim(player, "Heads")
		end
	end
	Combat.hurt(target, Rules.damage(w, distance, soft(target, zone)), unit, round.Weapon, zone == "Head", distance, round.Dirs[pellet])
end

requests.TankHit = requests.Hit -- from the gun on a truck

function requests.Reload(unit)
	Combat.reload(unit)
end

function requests.Swap(unit, _, index)
	if (index == 1 or index == 2) and index ~= unit.Slot then
		unit.Slot = index
		unit.BusyUntil = os.clock() + 0.35
		unit.Model:SetAttribute("Reloading", nil)
		Soldiers.holdGun(unit)
	end
end

function requests.Rail(unit, _, what, on) -- the laser or the light on the gun
	if (what == "Laser" or what == "Light") and type(on) == "boolean" then
		unit.Model:SetAttribute(what, on)
		Soldiers.shine(unit)
	end
end

function requests.Frag(unit, _, dir)
	if Rules.finite(dir) and math.abs(dir.Magnitude - 1) < 0.01 and os.clock() >= unit.BusyUntil then
		unit.BusyUntil = os.clock() + 0.7
		unit.SafeUntil = 0
		Combat.throwFrag(unit, unit.Head.Position + dir * 1.5, dir * Config.Frag.Throw + Vector3.new(0, 14, 0) + unit.Root.AssemblyLinearVelocity * 0.6)
	end
end

function requests.Bandage(unit, player, mate)
	if mate ~= nil then -- a medic treating a teammate
		local patient = typeof(mate) == "Instance" and Soldiers.Units[mate :: any]
		if not patient or patient == unit or patient.Team ~= unit.Team or not Config.Fighters[unit.Fighter].Heals or unit.Bandages <= 0 or os.clock() < unit.BusyUntil then
			return
		end
		unit.BusyUntil = os.clock() + Config.Treat.Time * 0.94
		task.delay(Config.Treat.Time * 0.94, function()
			local h = patient.Humanoid
			if unit.Alive and patient.Alive and unit.Bandages > 0 and h.Health < Config.Health.Max and (patient.Root.Position - unit.Root.Position).Magnitude < Config.Treat.Reach + 5 then
				unit.Bandages -= 1
				h.Health = math.min(Config.Health.Max, h.Health + Config.Treat.Heal)
				Progress.count(player, "Treated")
				local paid = Progress.pay(player, Config.Coins.Assist)
				Progress.addXp(player, Config.Xp.Assist)
				Net.Fx:FireClient(player, "Pay", { Text = "TREATED " .. string.upper(patient.Name), Coins = paid })
			end
		end)
		return
	end
	if unit.Bandages > 0 and unit.Humanoid.Health < Config.Health.Max and os.clock() >= unit.BusyUntil then
		unit.BusyUntil = os.clock() + Config.Health.BandageTime * 0.94
		task.delay(Config.Health.BandageTime * 0.94, function()
			if unit.Alive and unit.Bandages > 0 then
				unit.Bandages -= 1
				unit.Humanoid.Health = math.min(Config.Health.Max, unit.Humanoid.Health + Config.Health.BandageHeal)
			end
		end)
	end
end

function requests.Pose(unit, _, kind, lean)
	if type(kind) == "string" and Pose.Kinds[kind] and (lean == 0 or lean == 1 or lean == -1) then
		Soldiers.pose(unit, kind, lean)
	end
end

function requests.Lost(unit) -- his own machine takes a body that falls out of the world away before this one sees it there
	lost(unit)
end

function requests.Look(unit, _, pitch) -- for other players' view of where this gun points
	if type(pitch) == "number" and pitch == pitch then
		unit.Model:SetAttribute("Pitch", math.clamp(pitch, -1.4, 1.4))
	end
end

local budget: { [Player]: { N: number, T: number } } = setmetatable({}, { __mode = "k" }) :: any
Net.Combat.OnServerEvent:Connect(function(player: Player, name: unknown, a: any, b: any, c: any)
	local fn = type(name) == "string" and requests[name]
	local unit = Soldiers.forPlayer(player)
	if not (fn and unit and unit.Alive and Combat.Live) or (unit.Riding and not (name :: string):find("^Tank")) then
		return
	end
	local now = os.clock()
	local t = budget[player] or { N = 60, T = now }
	budget[player] = t
	local ok
	ok, t.N = Rules.spend(t.N, now - t.T, 45, 60, 1)
	t.T = now
	if ok then
		fn(unit, player, a, b, c)
	else
		Watch.note(player, "Spam")
	end
end)

-- Movement is simulated by each player's own machine, so watch for the impossible: too fast, or in the air for longer
-- than any fall here takes. One odd sample means nothing (falls, lag); three in a row puts them back, and holds them there for
-- a moment: a machine that cheats would otherwise undo it in the next frame.
local near = OverlapParams.new()
near.FilterDescendantsInstances = cover.FilterDescendantsInstances
local function climbs(p: Vector3): boolean -- on a ladder
	for _, part in workspace:GetPartBoundsInRadius(p, 4, near) do
		if part:IsA("TrussPart") then
			return true
		end
	end
	return false
end
task.spawn(function()
	local seen: { [Unit]: { P: Vector3, Bad: number } } = setmetatable({}, { __mode = "k" }) :: any
	while true do
		task.wait(1)
		for _, unit in Soldiers.Units do
			if unit.Alive and (not unit.Root:IsDescendantOf(workspace) or unit.Root.Position.Y < workspace.FallenPartsDestroyHeight + 20) then
				lost(unit)
			elseif unit.Riding or unit.Chute then
				(seen :: any)[unit] = nil
			elseif unit.Player and unit.Alive then
				local p, s = unit.Root.Position, seen[unit]
				local stand = unit.Humanoid.HipHeight + unit.Root.Size.Y / 2
				local flies = not workspace:Spherecast(p, 0.9, Vector3.new(0, -stand - 6, 0), cover) and not climbs(p)
				-- measured from where it was last in order, so with the time that has passed since
				if s and (flies or ((p - s.P) * Vector3.new(1, 0, 1)).Magnitude > Config.Move.Run * 1.6 * (s.Bad + 1)) then
					s.Bad += 1
					if s.Bad >= 3 then
						s.Bad = 0
						Watch.note(unit.Player, "Moved")
						unit.Root.Anchored = true
						unit.Model:PivotTo(CFrame.new(s.P) * unit.Root.CFrame.Rotation)
						task.delay(2, function()
							unit.Root.Anchored = false
							if unit.Alive and not unit.Riding and unit.Player and unit.Player.Parent and unit.Root:IsDescendantOf(workspace) then
								unit.Root:SetNetworkOwner(unit.Player)
							end
						end)
					end
				else
					seen[unit] = { P = p, Bad = 0 }
				end
			end
		end
	end
end)

return Combat
