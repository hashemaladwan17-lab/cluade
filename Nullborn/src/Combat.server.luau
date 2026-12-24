--!strict
-- The early look: sword combat, two waves of rogue mages and one demon. The server owns every hit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Config")) :: any
local Spells = require(ReplicatedStorage:WaitForChild("SpellboundConfig")) :: any -- the 15 fusions
local Elements = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Elements")) :: any
local Rig = require(script.Parent:WaitForChild("Rig")) :: any
local Town = require(script.Parent:WaitForChild("Town")) :: any

type Profile = {
	power: number, formUntil: number, held: { string }, renown: number, rank: number,
	step: number, lastSlash: number, ready: { [string]: number }, safeUntil: number, cutUntil: number,
	tokens: number, refilled: number, inForm: boolean, dirty: boolean,
}
type Foe = {
	model: Model, humanoid: Humanoid, root: BasePart, element: string, boss: boolean,
	hp: number, maxHp: number, alive: boolean, nextAct: number, busyUntil: number, strafe: number, turnCount: number, half: boolean,
}
type Bolt = { id: number, pos: Vector3, vel: Vector3, element: string, damage: number, dies: number, from: Foe?, to: Foe?, owner: Player? }

local profiles: { [Player]: Profile } = {}
local foes: { Foe } = {}
local bolts: { [number]: Bolt } = {}
local nextBolt = 0

Town.build()
local C: Vector3, RADIUS: number = Town.PLAZA, Town.RADIUS

local folder = Instance.new("Folder")
folder.Name = "Foes"
folder.Parent = workspace
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local function remote(name: string): RemoteEvent
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
	return r
end
local action, stateEvent, fx = remote("Action"), remote("State"), remote("Fx")
remotes.Parent = ReplicatedStorage

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end
local function living(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root, humanoid
	end
	return nil, nil
end
local function say(who: string, text: string, seconds: number?)
	fx:FireAllClients("Say", { who = who, text = text, seconds = seconds or 4 })
end

----------------------------------------------------------------------------------------------------
-- Players
----------------------------------------------------------------------------------------------------
local function setForm(player: Player, p: Profile, on: boolean)
	if p.inForm == on then
		return
	end
	p.inForm = on
	p.dirty = true
	local character = player.Character
	local root, humanoid = living(player)
	if character and root and humanoid then
		humanoid.WalkSpeed = Config.WalkSpeed * (if on then 1.35 else 1)
		character:SetAttribute("Form", on)
		Rig.form(character, on)
		fx:FireAllClients("Form", { model = character, on = on, position = root.Position })
	end
end

local function gain(p: Profile, amount: number)
	if not p.inForm then
		p.power = math.min(100, p.power + amount)
		p.dirty = true
	end
end

local function hurtPlayer(player: Player, damage: number, from: Vector3)
	local p = profiles[player]
	local root, humanoid = living(player)
	if not p or not root or not humanoid or os.clock() < p.safeUntil then
		return
	end
	humanoid:TakeDamage(damage * (if p.inForm then 0.5 else 1))
	fx:FireAllClients("Struck", { model = player.Character, position = root.Position, from = from, damage = damage })
end

local function onCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	-- Loading the avatar swaps body parts, which would drop anything welded on earlier.
	local deadline = os.clock() + 8
	while not player:HasAppearanceLoaded() and os.clock() < deadline do
		task.wait(0.1)
	end
	humanoid.WalkSpeed = Config.WalkSpeed
	character:SetAttribute("Knight", true)
	Rig.knight(character)
	humanoid.Died:Connect(function()
		local p = profiles[player]
		if p then
			p.inForm, p.formUntil, p.held, p.power = false, 0, {}, p.power * 0.5
			p.dirty = true
		end
	end)
end

local function join(player: Player)
	profiles[player] = {
		power = 0, formUntil = 0, held = {}, renown = 0, rank = 1, step = 0, lastSlash = 0, ready = {},
		safeUntil = 0, cutUntil = 0, tokens = 20, refilled = os.clock(), inForm = false, dirty = true,
	}
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end
Players.PlayerAdded:Connect(join)
for _, player in Players:GetPlayers() do
	task.spawn(join, player)
end
Players.PlayerRemoving:Connect(function(player)
	profiles[player] = nil
end)

----------------------------------------------------------------------------------------------------
-- Foes
----------------------------------------------------------------------------------------------------
local function publish(e: Foe)
	e.model:SetAttribute("Hp", e.hp)
	e.model:SetAttribute("Alive", e.alive)
end

local function spawnFoe(model: Model, name: string, element: string, boss: boolean, health: number, speed: number, position: Vector3): Foe
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	model.Name = name
	model:SetAttribute("Element", element)
	model:SetAttribute("Boss", boss)
	model:SetAttribute("MaxHp", health)
	humanoid.WalkSpeed = speed
	humanoid.MaxHealth, humanoid.Health = 1e6, 1e6 -- hits are tracked here, not by the Humanoid
	model:PivotTo(CFrame.lookAt(position, Vector3.new(0, position.Y, C.Z + 60)))
	local e: Foe = {
		model = model, humanoid = humanoid, root = root, element = element, boss = boss, hp = health, maxHp = health, alive = true,
		nextAct = os.clock() + 1.5 + math.random() * 1.5, busyUntil = 0, strafe = if math.random() < 0.5 then -1 else 1, turnCount = 0, half = false,
	}
	publish(e)
	model.Parent = folder
	root:SetNetworkOwner(nil)
	table.insert(foes, e)
	return e
end

local function hurtFoe(e: Foe, player: Player, damage: number, push: Vector3, big: boolean, element: string?)
	local p = profiles[player]
	if not e.alive or not p then
		return
	end
	if p.inForm then
		damage *= Config.Form.Damage
		local _, humanoid = living(player)
		if humanoid then
			humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + damage * Config.Form.Drain)
		end
	end
	damage = math.floor(damage)
	e.hp = math.max(0, e.hp - damage)
	e.alive = e.hp > 0
	if not e.boss then
		e.root.AssemblyLinearVelocity = push
		e.busyUntil = math.max(e.busyUntil, os.clock() + (if big then 0.9 else 0.35)) -- a clean hit interrupts a cast
	end
	publish(e)
	gain(p, Config.Power.Hit)
	fx:FireAllClients("Hit", { model = e.model, position = e.root.Position, damage = damage, by = player, big = big, form = p.inForm, element = element })
	if e.boss and not e.half and e.hp < e.maxHp / 2 and e.alive then
		e.half = true
		e.nextAct = os.clock() + 2.4
		for _, other in profiles do
			other.power = 100
			other.dirty = true
		end
		say("The voice inside you", "Swordless. Spell-less. Worthless. Let me out, and I will show them.", 6)
	end
	if not e.alive then
		table.remove(foes, table.find(foes, e) :: number)
		for _, other in profiles do
			other.renown += if e.boss then 250 else 20
			other.dirty = true
		end
		e.humanoid.PlatformStand = true
		if not e.boss then
			e.root.AssemblyLinearVelocity = push * 1.4 + Vector3.new(0, 26, 0)
		end
		fx:FireAllClients("Slain", { model = e.model, position = e.root.Position, element = e.element, boss = e.boss })
		task.delay(if e.boss then 2.2 else 1, e.model.Destroy, e.model)
	end
end

local function fire(from: Vector3, to: Vector3, speed: number, element: string, damage: number, source: Foe?, homing: Foe?, owner: Player?)
	local direction = to - from
	if direction.Magnitude < 0.1 then
		return
	end
	nextBolt += 1
	local velocity = direction.Unit * speed
	bolts[nextBolt] = { id = nextBolt, pos = from, vel = velocity, element = element, damage = damage, dies = os.clock() + 2.6, from = source, to = homing, owner = owner }
	fx:FireAllClients("Bolt", { id = nextBolt, from = from, velocity = velocity, element = element, returned = owner ~= nil, target = homing and homing.root })
end

local function telegraph(position: Vector3, radius: number, seconds: number, damage: number, e: Foe)
	local spot = Vector3.new(position.X, 0.6, position.Z)
	fx:FireAllClients("Telegraph", { position = spot, radius = radius, seconds = seconds, element = e.element })
	task.delay(seconds, function()
		if e.alive then
			for player in profiles do
				local root = living(player)
				if root and flat(root.Position - spot).Magnitude <= radius and root.Position.Y < 14 then
					hurtPlayer(player, damage, spot)
				end
			end
		end
	end)
end

local function face(e: Foe, target: Vector3)
	local at = e.root.Position
	if flat(target - at).Magnitude > 1 then
		e.root.CFrame = CFrame.lookAt(at, Vector3.new(target.X, at.Y, target.Z))
	end
end

local function volley(e: Foe, target: BasePart, count: number, spread: number, element: string)
	local from = e.root.Position + Vector3.new(0, if e.boss then 3 else 1, 0) + e.root.CFrame.LookVector * (if e.boss then 5 else 2.5)
	local stats = if e.boss then Config.Demon else Config.Mage
	for i = 1, count do
		local angle = math.rad((i - (count + 1) / 2) * spread)
		local to = CFrame.new(from) * CFrame.Angles(0, angle, 0) * (target.Position - from)
		fire(from, to, stats.BoltSpeed, element, stats.Damage * (if e.boss then 0.7 else 1), e, nil, nil)
	end
end

local function act(e: Foe, target: BasePart, distance: number, now: number)
	if not e.boss then
		e.nextAct = now + 2.3 + math.random() * 1.3
		e.busyUntil = now + 0.75
		fx:FireAllClients("Pose", { model = e.model, name = "Cast", element = e.element })
		task.delay(0.55, function()
			if e.alive and os.clock() <= e.busyUntil + 0.01 and e.busyUntil <= now + 0.76 then
				volley(e, target, 1, 0, e.element)
			end
		end)
		return
	end
	e.turnCount += 1
	local quick = if e.half then 0.75 else 1
	e.nextAct = now + 2.9 * quick
	local kind = e.turnCount % 3
	if kind == 1 then -- leaping slam
		e.busyUntil = now + 1.3
		local spot = target.Position
		fx:FireAllClients("Pose", { model = e.model, name = "Leap" })
		telegraph(spot, 13, 0.95 * quick, Config.Demon.Damage, e)
		local away = flat(spot - e.root.Position)
		local land = spot - (if away.Magnitude > 1 then away.Unit * 5 else Vector3.zero)
		e.root.AssemblyLinearVelocity = flat(land - e.root.Position) / (0.95 * quick) + Vector3.new(0, workspace.Gravity * 0.95 * quick / 2, 0)
	elseif kind == 2 then -- a fan of cuttable bolts, in two elements so they can be fused
		e.busyUntil = now + 1.2
		fx:FireAllClients("Pose", { model = e.model, name = "Cast", element = "Void" })
		for i = 0, if e.half then 2 else 1 do
			task.delay(0.5 + i * 0.4, function()
				if e.alive then
					volley(e, target, 5, 13, if i % 2 == 0 then "Void" else "Ember")
				end
			end)
		end
	else -- ring around itself, wider once wounded
		e.busyUntil = now + 1.4
		fx:FireAllClients("Pose", { model = e.model, name = "Roar" })
		telegraph(e.root.Position, if e.half then 26 else 20, 1.1 * quick, math.floor(Config.Demon.Damage * 1.2), e)
	end
end

local function think(e: Foe, now: number)
	local target: BasePart?, best = nil, 120
	for player in profiles do
		local root = living(player)
		if root and flat(root.Position - C).Magnitude < RADIUS + 26 then
			local d = flat(root.Position - e.root.Position).Magnitude
			if d < best then
				target, best = root, d
			end
		end
	end
	if not target or now < e.busyUntil then
		if not target then
			e.humanoid:MoveTo(e.root.Position)
		end
		return
	end
	local here, there = e.root.Position, target.Position
	local toward = flat(there - here)
	local unit = if toward.Magnitude > 0.1 then toward.Unit else Vector3.zAxis
	local goal: Vector3
	if e.boss then
		goal = if best > 10 then there - unit * 8 else here
	else
		local side = Vector3.new(-unit.Z, 0, unit.X) * e.strafe * 9
		goal = if best < Config.Mage.Near then here - unit * 12 + side elseif best > Config.Mage.Far then here + unit * 12 else here + side
		if math.random() < 0.02 then
			e.strafe = -e.strafe
		end
	end
	local out = flat(goal - C)
	if out.Magnitude > RADIUS - 6 then
		goal = C + out.Unit * (RADIUS - 6)
		e.strafe = -e.strafe
	end
	e.humanoid:MoveTo(Vector3.new(goal.X, here.Y, goal.Z))
	if now >= e.nextAct then
		e.humanoid:MoveTo(here)
		face(e, there)
		act(e, target, best, now)
	end
end

----------------------------------------------------------------------------------------------------
-- Player actions
----------------------------------------------------------------------------------------------------
local function inFront(root: BasePart, position: Vector3, reach: number, arc: number): boolean
	local offset = flat(position - root.Position)
	return offset.Magnitude <= reach and (offset.Magnitude < 4 or offset.Unit:Dot(flat(root.CFrame.LookVector).Unit) >= arc)
end

local function off(p: Profile, name: string, now: number, cooldown: number): boolean
	if now < (p.ready[name] or 0) then
		return false
	end
	p.ready[name] = now + cooldown
	return true
end

local handlers: { [string]: (player: Player, p: Profile, root: BasePart, now: number) -> () } = {
	Slash = function(player, p, root, now)
		local S = Config.Slash
		local step = if now - p.lastSlash < S.Reset then p.step % 4 + 1 else 1
		if not off(p, "Slash", now, S.Cooldown[step] * 0.9) then
			return
		end
		p.step, p.lastSlash, p.cutUntil = step, now, now + Config.Cut.Window
		fx:FireAllClients("Swing", { player = player, step = step })
		local reach = S.Reach * (if p.inForm then Config.Form.Reach else 1)
		task.delay(0.1, function()
			for _, e in table.clone(foes) do
				if inFront(root, e.root.Position, reach + (if e.boss then 5 else 0), S.Arc) then
					local push = flat(e.root.Position - root.Position)
					push = if push.Magnitude > 0.1 then push.Unit else root.CFrame.LookVector
					hurtFoe(e, player, S.Damage[step], push * (if step == 4 then 75 else 16) + Vector3.new(0, if step == 4 then 24 else 4, 0), step == 4)
				end
			end
		end)
	end,
	Slam = function(player, p, root, now)
		local S = Config.Slam
		if not off(p, "Slam", now, S.Cooldown) then
			return
		end
		p.cutUntil = now + S.Delay + 0.1
		p.dirty = true
		fx:FireAllClients("Swing", { player = player, step = 5 })
		task.delay(S.Delay, function()
			local spot = root.Position + flat(root.CFrame.LookVector).Unit * S.Ahead
			local radius = S.Radius * (if p.inForm then Config.Form.Reach else 1)
			fx:FireAllClients("Quake", { position = Vector3.new(spot.X, 0.6, spot.Z), radius = radius, form = p.inForm })
			for _, e in table.clone(foes) do
				if flat(e.root.Position - spot).Magnitude <= radius + (if e.boss then 5 else 0) then
					local push = flat(e.root.Position - root.Position)
					hurtFoe(e, player, S.Damage, (if push.Magnitude > 0.1 then push.Unit else Vector3.zero) * 30 + Vector3.new(0, 52, 0), true)
				end
			end
		end)
	end,
	Dash = function(player, p, _, now)
		if off(p, "Dash", now, Config.Dash.Cooldown * 0.9) then
			p.safeUntil = now + Config.Dash.Safe
			p.dirty = true
			fx:FireAllClients("Dash", { player = player })
		end
	end,
	-- Lets go of both stolen elements as one of the fifteen fusions.
	Release = function(player, p, root, now)
		if #p.held < 2 then
			return
		end
		local target: Foe?, best = nil, Config.Fusion.Range
		for _, e in foes do
			local d = (e.root.Position - root.Position).Magnitude
			if d < best then
				target, best = e, d
			end
		end
		if not target then
			return
		end
		local a, b = p.held[1], p.held[2]
		local id = Spells.PairId(a, b)
		p.held = {}
		p.dirty = true
		local spot = target.root.Position
		fx:FireAllClients("Release", { player = player, a = a, b = b, name = Spells.Fusions[id].Name, from = root.Position + Vector3.new(0, 2, 0), to = spot })
		task.delay(math.clamp(best / 130, 0.15, 0.7), function()
			for _, e in table.clone(foes) do
				local away = flat(e.root.Position - spot)
				if away.Magnitude <= Config.Fusion.Radius then
					hurtFoe(e, player, Config.Fusion.Damage, (if away.Magnitude > 0.1 then away.Unit * 40 else Vector3.zero) + Vector3.new(0, 40, 0), true, b)
				end
			end
		end)
	end,
	Form = function(player, p, _, now)
		if p.power >= 100 and not p.inForm then
			p.formUntil = now + Config.Form.Seconds
			p.safeUntil = now + 1
			setForm(player, p, true)
		end
	end,
}

action.OnServerEvent:Connect(function(player: Player, kind: unknown)
	local p = profiles[player]
	local handler = if typeof(kind) == "string" then handlers[kind] else nil
	if not p or not handler then
		return
	end
	local now = os.clock()
	p.tokens = math.min(20, p.tokens + (now - p.refilled) * 15)
	p.refilled = now
	if p.tokens < 1 then
		return
	end
	p.tokens -= 1
	local root = living(player)
	if root then
		handler(player, p, root, now)
	end
end)

----------------------------------------------------------------------------------------------------
-- Every frame: bolts, thinking, the form meter
----------------------------------------------------------------------------------------------------
local function cut(player: Player, p: Profile, root: BasePart, bolt: Bolt)
	if not table.find(p.held, bolt.element) then
		table.insert(p.held, bolt.element)
		if #p.held > 2 then
			table.remove(p.held, 1)
		end
	end
	gain(p, Config.Power.Cut)
	p.renown += 2
	p.dirty = true
	local source = bolt.from
	fx:FireAllClients("Cut", { id = bolt.id, position = bolt.pos, element = bolt.element, by = player })
	if source and source.alive then
		fire(bolt.pos, source.root.Position, 110, bolt.element, Config.Cut.ReturnDamage, nil, source, player)
	end
end

local function stepBolts(dt: number, now: number)
	for id, bolt in bolts do
		local target = bolt.to
		if target then
			if target.alive then
				bolt.vel = (target.root.Position - bolt.pos).Unit * bolt.vel.Magnitude
			end
			bolt.pos += bolt.vel * dt
			if not target.alive or now > bolt.dies then
				bolts[id] = nil
				fx:FireAllClients("BoltEnd", { id = id })
			elseif (target.root.Position - bolt.pos).Magnitude < (if target.boss then 7 else 4) and bolt.owner then
				bolts[id] = nil
				fx:FireAllClients("BoltEnd", { id = id, position = bolt.pos, element = bolt.element })
				hurtFoe(target, bolt.owner, bolt.damage, bolt.vel.Unit * 35 + Vector3.new(0, 14, 0), true, bolt.element)
			end
			continue
		end
		bolt.pos += bolt.vel * dt
		local done = now > bolt.dies
		for player, p in profiles do
			local root = living(player)
			if not root then
				continue
			end
			if now < p.cutUntil and inFront(root, bolt.pos, Config.Cut.Reach, -0.1) then
				bolts[id] = nil
				cut(player, p, root, bolt)
				done = false
				break
			elseif (root.Position - bolt.pos).Magnitude < 3.2 and now >= p.safeUntil then
				hurtPlayer(player, bolt.damage, bolt.pos)
				done = true
				break
			end
		end
		if done then
			bolts[id] = nil
			fx:FireAllClients("BoltEnd", { id = id, position = bolt.pos, element = bolt.element })
		end
	end
end

local sinceState = 0
RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	stepBolts(dt, now)
	for _, e in table.clone(foes) do
		if e.alive then
			think(e, now)
		end
	end
	for player, p in profiles do
		if p.inForm then
			p.power = math.max(0, (p.formUntil - now) / Config.Form.Seconds * 100)
			p.dirty = true
			if now >= p.formUntil then
				p.power = 0
				setForm(player, p, false)
			end
		end
	end
	sinceState += dt
	if sinceState > 0.1 then
		sinceState = 0
		for player, p in profiles do
			if p.dirty then
				p.dirty = false
				stateEvent:FireClient(player, {
					power = p.power, form = p.inForm, held = p.held, renown = p.renown, rank = Config.Ranks[p.rank],
					slam = math.max(0, (p.ready.Slam or 0) - now),
				})
			end
		end
	end
end)

----------------------------------------------------------------------------------------------------
-- The encounter
----------------------------------------------------------------------------------------------------
local function anyoneInPlaza(): boolean
	for player in profiles do
		local root = living(player)
		if root and flat(root.Position - C).Magnitude < RADIUS + 4 then
			return true
		end
	end
	return false
end
local function objective(text: string)
	workspace:SetAttribute("Objective", text)
end

-- The rival fights on the edge of the plaza and is not shy about it.
local function rival()
	local model = Rig.rival()
	model.Name = "Cassian Vale"
	model:PivotTo(CFrame.lookAt(C + Vector3.new(-24, 3.4, 48), C + Vector3.new(0, 3.4, 0)))
	model.Parent = workspace
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	task.wait(1)
	root.Anchored = true
	while true do
		task.wait(5)
		local target = foes[math.random(math.max(1, #foes))]
		if target and target.alive and anyoneInPlaza() then
			root.CFrame = CFrame.lookAt(root.Position, Vector3.new(target.root.Position.X, root.Position.Y, target.root.Position.Z))
			fx:FireAllClients("Pose", { model = model, name = "Cast", element = "Radiance" })
			fx:FireAllClients("Cast", { element = "Radiance", from = root.Position + Vector3.new(0, 2, 0), to = target.root.Position })
		end
	end
end
task.spawn(rival)

local function waitForWave()
	repeat
		task.wait(0.25)
	until #foes == 0
end

while true do
	objective("Reach the Banner Plaza")
	repeat
		task.wait(0.3)
	until anyoneInPlaza()
	objective("Cut down the rogue mages")
	say("Cassian Vale, Sunspire Guard", "The Ninth Banner sent the one with no magic? Stay behind me.")
	for w, wave in Config.Waves do
		if w == 2 then
			say("Cassian Vale, Sunspire Guard", "You cut a spell in half. That isn't possible.")
		end
		for i, element in wave do
			local a = (i - (#wave + 1) / 2) * 0.62 + math.pi
			local model = Rig.mage(Elements.get(element))
			spawnFoe(model, `{element} Heretic`, element, false, Config.Mage.Health, Config.Mage.Speed, C + Vector3.new(math.sin(a) * 34, 3.4, math.cos(a) * 34))
		end
		waitForWave()
		task.wait(1.6)
	end
	say("Dying mage", "It was never ours to control. It only wanted a door.", 4)
	objective("Something is coming through")
	fx:FireAllClients("Summon", { position = C + Vector3.new(0, 0.8, 0), seconds = 3.6 })
	task.wait(3.6)
	local demon = Rig.demon(2.1)
	spawnFoe(demon, Config.Demon.Name, "Void", true, Config.Demon.Health * math.max(1, #Players:GetPlayers() * 0.8), Config.Demon.Speed, C + Vector3.new(0, 8, -8))
	fx:FireAllClients("Banner", { title = "MALGRATH", subtitle = "The Unburied" })
	objective(`Kill {Config.Demon.Name}`)
	waitForWave()
	task.wait(2)
	for _, p in profiles do
		p.rank = math.min(#Config.Ranks, p.rank + 1)
		p.dirty = true
	end
	fx:FireAllClients("Banner", { title = "DEMON SLAIN", subtitle = `You are now {string.upper(Config.Ranks[2])} of {Config.Squad}`, victory = true })
	task.wait(4)
	say("Cassian Vale, Sunspire Guard", "What are you?")
	objective("Leave the plaza to fight again")
	repeat
		task.wait(0.5)
	until not anyoneInPlaza()
end
