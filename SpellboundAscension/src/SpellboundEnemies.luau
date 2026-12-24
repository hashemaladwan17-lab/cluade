--!strict
-- Server-side enemies: health, movement and attacks. Each enemy is one invisible anchored part with
-- attributes; clients draw the model on top of it (Visuals/Client/EnemyView), so moving 27 detailed
-- models costs the network 27 parts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("SpellboundConfig")) :: any

export type Enemy = {
	part: Part,
	region: number,
	boss: boolean,
	name: string,
	element: string,
	hp: number,
	maxHp: number,
	damage: number,
	mana: number,
	home: CFrame,
	center: Vector3, -- of the arena it must stay inside
	radius: number,
	position: Vector3,
	facing: Vector3,
	alive: boolean,
	hitBy: { [Player]: boolean },
	nextAttack: number,
	busyUntil: number, -- standing still for an attack
	rains: boolean, -- alternates the boss's two attacks
}

local Enemies = {}
Enemies.list = {} :: { Enemy }

local STEP = 0.1
local AGGRO = 34
local BOSS_AGGRO = 46
local RESPAWN, BOSS_RESPAWN = 6, 20

-- Set by the server script.
Enemies.onDeath = nil :: ((enemy: Enemy) -> ())?
Enemies.telegraph = nil :: ((position: Vector3, radius: number, seconds: number, element: string) -> ())?

local folder: Folder

local function publish(e: Enemy)
	e.part:SetAttribute("Hp", e.hp)
	e.part:SetAttribute("Alive", e.alive)
end

local function add(region: number, boss: boolean, home: CFrame, center: Vector3, radius: number, element: string, kind: string)
	local r = Config.Regions[region]
	local p = Instance.new("Part")
	p.Name = if boss then r.Boss else `{element} {kind}`
	p.Size = Vector3.one
	p.CFrame = home
	p.Anchored = true
	p.Transparency = 1
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	local e: Enemy = {
		part = p, region = region, boss = boss, name = p.Name, element = element,
		hp = 0, maxHp = 0, damage = if boss then r.BossDamage else r.Damage,
		mana = if boss then r.BossMana else r.Mana,
		home = home, center = center, radius = radius, position = home.Position, facing = home.LookVector,
		alive = true, hitBy = {}, nextAttack = 0, busyUntil = 0, rains = false,
	}
	-- Golems are slower, tougher and hit harder than Wisps.
	local toughness = if kind == "Golem" then 1.6 else 1
	e.maxHp = if boss then r.BossHP else math.floor(r.HP * toughness)
	e.damage = math.floor(e.damage * (if kind == "Golem" then 1.3 else 1))
	e.mana = math.floor(e.mana * toughness)
	e.hp = e.maxHp
	p:SetAttribute("Kind", kind)
	p:SetAttribute("Element", element)
	p:SetAttribute("Region", region)
	p:SetAttribute("MaxHp", e.maxHp)
	publish(e)
	p.Parent = folder
	table.insert(Enemies.list, e)
end

local function living(player: Player): (Vector3?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root.Position, humanoid
	end
	return nil, nil
end
Enemies.living = living

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Damages every player standing in a circle.
local function strike(position: Vector3, radius: number, damage: number)
	for _, player in Players:GetPlayers() do
		local at, humanoid = living(player)
		if at and humanoid and flat(at - position).Magnitude <= radius and math.abs(at.Y - position.Y) < 14 then
			humanoid:TakeDamage(damage)
		end
	end
end

-- Warn first, hit later. The hit is cancelled if the enemy dies in between.
local function warnedStrike(e: Enemy, position: Vector3, radius: number, delaySeconds: number, damage: number)
	if Enemies.telegraph then
		Enemies.telegraph(position, radius, delaySeconds, e.element)
	end
	task.delay(delaySeconds, function()
		if e.alive then
			strike(position, radius, damage)
		end
	end)
end

local function attack(e: Enemy, target: Vector3, now: number)
	if not e.boss then
		e.nextAttack = now + 2
		e.busyUntil = now + 0.7
		warnedStrike(e, e.position + e.facing * 4, 7, 0.6, e.damage)
		return
	end
	local enraged = e.hp < e.maxHp * 0.4
	e.nextAttack = now + (if enraged then 2.2 else 3.4)
	e.rains = not e.rains
	if e.rains then -- falling pages, aimed at where players stand now
		for _, player in Players:GetPlayers() do
			local at = living(player)
			if at and flat(at - e.center).Magnitude < e.radius + 8 then
				for i = 1, if enraged then 4 else 2 do
					local spread = if i == 1 then Vector3.zero else Vector3.new(math.random(-14, 14), 0, math.random(-14, 14))
					warnedStrike(e, Vector3.new(at.X, e.center.Y, at.Z) + spread, 7, 1.1, e.damage)
				end
			end
		end
	else -- slam around itself
		e.busyUntil = now + 1.2
		warnedStrike(e, e.position, if enraged then 24 else 19, 1.1, math.floor(e.damage * 1.4))
	end
end

local function think(e: Enemy, now: number)
	-- Nearest living player inside this enemy's arena.
	local target: Vector3?, best = nil, if e.boss then BOSS_AGGRO else AGGRO
	for _, player in Players:GetPlayers() do
		local at = living(player)
		if at and flat(at - e.center).Magnitude < e.radius + 4 then
			local d = flat(at - e.position).Magnitude
			if d < best then
				target, best = at, d
			end
		end
	end

	local goal = target or e.home.Position
	local offset = flat(goal - e.position)
	local stopAt = if not target then 1 elseif e.boss then 15 else 6
	if now >= e.busyUntil then
		if offset.Magnitude > 0.5 then
			e.facing = offset.Unit
		end
		if offset.Magnitude > stopAt then
			local speed = if e.boss then 8 elseif e.part:GetAttribute("Kind") == "Golem" then 8 else 12
			local moved = e.position + e.facing * math.min(speed * STEP, offset.Magnitude - stopAt)
			local out = flat(moved - e.center)
			if out.Magnitude > e.radius then
				moved = e.center + out.Unit * e.radius
			end
			-- Keep a little space between enemies so a pack does not merge into one.
			for _, other in Enemies.list do
				local gap = flat(moved - other.position)
				if other ~= e and other.alive and gap.Magnitude > 0.01 and gap.Magnitude < 6 then
					moved += gap.Unit * (6 - gap.Magnitude) * 0.5
				end
			end
			e.position = Vector3.new(moved.X, e.home.Position.Y, moved.Z)
		end
	end
	if target and now >= e.nextAttack and best <= (if e.boss then BOSS_AGGRO else 9) then
		attack(e, target, now)
	elseif not target and e.hp < e.maxHp and offset.Magnitude <= 1.5 then
		-- Nobody is fighting it any more, so it recovers and forgets its attackers.
		e.hp = math.min(e.maxHp, e.hp + math.ceil(e.maxHp * STEP / 6))
		if e.hp == e.maxHp then
			table.clear(e.hitBy)
		end
		publish(e)
	end
	e.part.CFrame = CFrame.lookAt(e.position, e.position + e.facing)
end

function Enemies.hurt(e: Enemy, player: Player, damage: number)
	if not e.alive or damage <= 0 then
		return
	end
	e.hitBy[player] = true
	e.hp = math.max(0, e.hp - damage)
	if e.hp > 0 then
		publish(e)
		return
	end
	e.alive = false
	publish(e)
	if Enemies.onDeath then
		Enemies.onDeath(e)
	end
	task.delay(if e.boss then BOSS_RESPAWN else RESPAWN, function()
		table.clear(e.hitBy)
		e.hp = e.maxHp
		e.position = e.home.Position
		e.facing = e.home.LookVector
		e.part.CFrame = e.home
		e.nextAttack = os.clock() + 1.5
		e.alive = true
		publish(e)
	end)
end

-- The nearest living enemy a player may fight.
function Enemies.nearest(from: Vector3, range: number, maxRegion: number): Enemy?
	local found: Enemy?, best = nil, range
	for _, e in Enemies.list do
		if e.alive and e.region <= maxRegion then
			local d = (e.position - from).Magnitude
			if d < best then
				found, best = e, d
			end
		end
	end
	return found
end

function Enemies.start(regions: { any }, arenaRadius: number, bossRadius: number)
	folder = Instance.new("Folder")
	folder.Name = "SpellboundEnemies"
	folder.Parent = workspace
	for i, region in Config.Regions do
		local anchors = regions[i]
		for n, cf in anchors.enemySpawns do
			local element = region.Elements[(n - 1) % #region.Elements + 1]
			add(i, false, cf, anchors.center, arenaRadius, element, if n % 3 == 0 then "Golem" else "Wisp")
		end
		add(i, true, anchors.bossSpawn, anchors.bossCenter, bossRadius, region.BossElement, "Boss")
	end
	task.spawn(function()
		while true do
			task.wait(STEP)
			local now = os.clock()
			for _, e in Enemies.list do
				if e.alive then
					think(e, now)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		for _, e in Enemies.list do
			e.hitBy[player] = nil
		end
	end)
end

return Enemies
