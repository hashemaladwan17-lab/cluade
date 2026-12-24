--!strict
-- The game server: player profiles, training, fusing, casting, travel and ascension.
-- Clients only send requests. Every request is checked and rate limited here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("SpellboundConfig")) :: any
local Rules = require(script.Parent:WaitForChild("SpellboundRules")) :: any
local Enemies = require(script.Parent:WaitForChild("SpellboundEnemies")) :: any
local World = require(ServerStorage:WaitForChild("SpellboundVisuals"):WaitForChild("World")) :: any
local SceneDetails = require(script.Parent:WaitForChild("SceneDetails")) :: any

-- Saving lives in its own module. Without it the game still runs, but nothing is kept.
local saveModule = script.Parent:FindFirstChild("SpellboundSave")
local Save: any = if saveModule then require(saveModule) :: any else nil

type Profile = {
	mana: number,
	ascensions: number,
	mastery: { [string]: number },
	fusions: { [string]: boolean },
	equipped: { string | false },
	region: number, -- highest unlocked
	bossKills: number, -- since the last ascension
	canSave: boolean,
	-- session only
	lastTrain: number,
	readyAt: { [string]: number },
	target: any,
	dirty: boolean,
	tokens: number,
	refilled: number,
}

local AUTOSAVE = 60
local TRAIN_GAP = 0.18

----------------------------------------------------------------------------------------------------
-- World and remotes
----------------------------------------------------------------------------------------------------
local anchors = World.build(workspace)
SceneDetails.build()
Enemies.start(anchors.regions, World.ARENA_RADIUS, World.BOSS_RADIUS)

local folder = Instance.new("Folder")
folder.Name = "Spellbound"
local function remote(name: string): RemoteEvent
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = folder
	return r
end
local action = remote("Action") -- client to server: (kind, a, b)
local stateEvent = remote("State") -- to one client: the full state
local fxEvent = remote("Fx") -- to clients: (kind, data) for messages and effects
folder.Parent = ReplicatedStorage

local profiles: { [Player]: Profile } = {}

----------------------------------------------------------------------------------------------------
-- Profiles
----------------------------------------------------------------------------------------------------
local function fresh(): Profile
	local mastery = {}
	for _, id in Config.Order do
		mastery[id] = 0
	end
	return {
		mana = 0, ascensions = 0, mastery = mastery, fusions = {},
		equipped = { "Ember", "Tide", "Gale", "Stone" }, region = 1, bossKills = 0, canSave = false,
		lastTrain = 0, readyAt = {}, target = nil, dirty = true, tokens = 20, refilled = os.clock(),
	}
end

local function isUnlocked(p: Profile, id: string): boolean
	return Config.Elements[id] ~= nil or p.fusions[id] == true
end

local function amount(value: unknown, max: number): number
	if typeof(value) ~= "number" or value ~= value then
		return 0
	end
	return math.clamp(value, 0, max)
end

-- Reads a saved record defensively: anything missing or odd falls back to the default.
local function fromRecord(record: any): Profile
	local p = fresh()
	p.mana = amount(record.Mana, 1e300)
	p.ascensions = math.floor(amount(record.Ascensions, 1e6))
	p.bossKills = math.floor(amount(record.BossKills, 1e9))
	p.region = math.clamp(math.floor(amount(record.Region, #Config.Regions)), 1, #Config.Regions)
	local mastery = if typeof(record.Mastery) == "table" then record.Mastery else {}
	for _, id in Config.Order do
		p.mastery[id] = amount(mastery[id], 1e15)
	end
	local fusions = if typeof(record.Fusions) == "table" then record.Fusions else {}
	for _, id in Config.FusionOrder do
		p.fusions[id] = if fusions[id] == true then true else nil :: any
	end
	local equipped = if typeof(record.Equipped) == "table" then record.Equipped else {}
	for slot = 1, 4 do
		local id = equipped[slot]
		if typeof(id) == "string" and isUnlocked(p, id) then
			p.equipped[slot] = id
		end
	end
	return p
end

local function toRecord(p: Profile): any
	return {
		Mana = p.mana, Ascensions = p.ascensions, Mastery = table.clone(p.mastery), Fusions = table.clone(p.fusions),
		Equipped = table.clone(p.equipped), Region = p.region, BossKills = p.bossKills,
	}
end

local function save(player: Player, p: Profile, release: boolean)
	if Save and p.canSave then
		Save.save(player, toRecord(p), release)
	end
end

local function notify(player: Player, text: string)
	fxEvent:FireClient(player, "Notify", { text = text })
end

local function knownFusions(p: Profile): number
	local n = 0
	for _ in p.fusions do
		n += 1
	end
	return n
end

-- One short line telling the player what to do next.
local function goalFor(p: Profile): string
	local cost = Rules.FusionCost(knownFusions(p))
	if next(p.fusions) == nil then
		if p.mana < cost or p.mastery.Ember < 5 then
			return `Train mana: {math.floor(p.mana)} / {cost}`
		end
		return "Open the Spellbook and fuse two elements"
	end
	local usesFusion = false
	for _, id in p.equipped do
		if id and Config.Fusions[id] then
			usesFusion = true
		end
	end
	if not usesFusion then
		return "Put your new fusion in a spell slot"
	elseif p.bossKills == 0 then
		return `Defeat {Config.Regions[p.region].Boss}`
	elseif p.mana >= Rules.AscendCost(p.ascensions) then
		return "Ascend for a permanent bonus"
	end
	return "Gather mana to ascend"
end

local function send(player: Player, p: Profile)
	p.dirty = false
	local spells = {}
	local function push(id: string, name: string, a: string, b: string?, effect: string?, cooldown: number)
		local xp = Rules.SpellXp(p.mastery, id)
		local unlocked = isUnlocked(p, id)
		table.insert(spells, {
			id = id, name = if unlocked then name else "", element = a, element2 = b, unlocked = unlocked,
			mastery = Rules.Level(xp), masteryProgress = Rules.LevelProgress(xp),
			cooldown = cooldown, readyAt = p.readyAt[id],
			note = if effect and unlocked then Config.EffectText[effect] else nil,
		})
	end
	for _, id in Config.Order do
		push(id, id .. " Bolt", id, nil, nil, Config.Elements[id].Cooldown)
	end
	for _, id in Config.FusionOrder do
		local f = Config.Fusions[id]
		push(id, f.Name, f.A, f.B, f.Effect, f.Cooldown)
	end
	-- The target bar goes away once the player dies or leaves the fight.
	local at = Enemies.living(player)
	local target = if at and p.target and (p.target.position - at).Magnitude <= Config.CastRange then p.target else nil
	local regions = {}
	for i, region in Config.Regions do
		regions[i] = { name = region.Name, unlocked = i <= p.region }
	end
	stateEvent:FireClient(player, {
		mana = p.mana,
		manaPerSecond = Rules.ManaPerSecond(p.ascensions),
		manaPerTrain = Rules.ManaPerTrain(p.ascensions),
		ascensions = p.ascensions,
		ascendCost = Rules.AscendCost(p.ascensions),
		canAscend = p.bossKills > 0 and p.mana >= Rules.AscendCost(p.ascensions),
		multiplier = Rules.Multiplier(p.ascensions),
		nextMultiplier = Rules.Multiplier(p.ascensions + 1),
		spells = spells,
		equipped = p.equipped,
		fusionCost = Rules.FusionCost(knownFusions(p)),
		target = if target and target.alive then { name = target.name, hp = target.hp, maxHp = target.maxHp, element = target.element } else nil,
		goal = goalFor(p),
		region = p.region,
		regions = regions,
	})
end

----------------------------------------------------------------------------------------------------
-- Joining and leaving
----------------------------------------------------------------------------------------------------
local loading: { [Player]: boolean } = {}

local function setStat(player: Player, p: Profile)
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild("Ascensions")
	if value and value:IsA("IntValue") then
		value.Value = p.ascensions
	end
end

local function join(player: Player)
	if loading[player] or profiles[player] then
		return -- PlayerAdded and the loop below can both see the same player
	end
	loading[player] = true
	local p = fresh()
	if Save then
		local record, ok = Save.load(player)
		if ok and typeof(record) == "table" then
			p = fromRecord(record)
		end
		p.canSave = ok
	end
	loading[player] = nil
	if not player.Parent then
		if p.canSave then
			save(player, p, true) -- left while loading: hand the save back
		end
		return
	end
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local value = Instance.new("IntValue")
	value.Name = "Ascensions"
	value.Parent = stats
	stats.Parent = player
	profiles[player] = p
	setStat(player, p)
	send(player, p)
	if Save and not p.canSave then
		notify(player, "Your progress couldn't load, so this visit won't be saved")
	end
end

Players.PlayerAdded:Connect(join)
for _, player in Players:GetPlayers() do
	task.spawn(join, player)
end

Players.PlayerRemoving:Connect(function(player)
	local p = profiles[player]
	profiles[player] = nil
	if p then
		save(player, p, true)
	end
end)

game:BindToClose(function()
	local waiting = 0
	for player, p in profiles do
		profiles[player] = nil
		waiting += 1
		task.spawn(function()
			save(player, p, true)
			waiting -= 1
		end)
	end
	local deadline = os.clock() + 25
	while waiting > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end)

----------------------------------------------------------------------------------------------------
-- Combat
----------------------------------------------------------------------------------------------------
Enemies.telegraph = function(position: Vector3, radius: number, seconds: number, element: string)
	fxEvent:FireAllClients("Telegraph", { position = position, radius = radius, seconds = seconds, element = element })
end

Enemies.onDeath = function(e: any)
	fxEvent:FireAllClients("Death", { position = e.position, element = e.element, boss = e.boss })
	for player in e.hitBy do
		local p = profiles[player]
		if p then
			local gained = math.floor(e.mana * Rules.Multiplier(p.ascensions))
			p.mana += gained
			for _, id in Config.Order do
				p.mastery[id] += if e.boss then 40 * e.region else 3 * e.region
			end
			p.dirty = true
			fxEvent:FireClient(player, "Reward", { mana = gained, position = e.position })
			if e.boss then
				p.bossKills += 1
				local newRegion = e.region == p.region and p.region < #Config.Regions
				if newRegion then
					p.region += 1
				end
				fxEvent:FireClient(player, "Banner", {
					title = `{e.name} defeated`,
					subtitle = if newRegion then `{Config.Regions[p.region].Name} is open` else "You can ascend once you have the mana",
					victory = true,
				})
			end
		end
	end
end

local function hit(player: Player, p: Profile, e: any, id: string)
	if not e.alive or e.region > p.region then
		return
	end
	local damage = Rules.Damage(p.mastery, p.ascensions, id, e.element)
	fxEvent:FireAllClients("Hit", {
		position = e.position + Vector3.new(0, if e.boss then 15 else 5, 0),
		damage = damage,
		element = if Config.Fusions[id] then Config.Fusions[id].A else id,
		weak = Rules.IsWeak(id, e.element),
		enemy = e.part,
		by = player,
	})
	p.target = e
	p.dirty = true
	Enemies.hurt(e, player, damage)
end

local function cast(player: Player, p: Profile, slot: unknown)
	if typeof(slot) ~= "number" or not (slot == 1 or slot == 2 or slot == 3 or slot == 4) then
		return
	end
	local id = p.equipped[slot]
	if not id or not isUnlocked(p, id) then
		return
	end
	local from, humanoid = Enemies.living(player)
	local now = workspace:GetServerTimeNow()
	if not from or not humanoid or now < (p.readyAt[id] or 0) then
		return
	end
	local target = Enemies.nearest(from, Config.CastRange, p.region)
	if not target then
		notify(player, "No enemies in range")
		return
	end
	local fusion = Config.Fusions[id]
	p.readyAt[id] = now + (fusion or Config.Elements[id]).Cooldown
	p.dirty = true

	local aim = target.position + Vector3.new(0, if target.boss then 14 else 4, 0)
	fxEvent:FireAllClients("Cast", {
		player = player, element = if fusion then fusion.A else id, element2 = if fusion then fusion.B else nil,
		effect = if fusion then fusion.Effect else nil, from = from, to = aim,
	})
	if fusion and fusion.Effect == "Siphon" then
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + Config.SiphonHeal)
		p.mana += Rules.ManaPerTrain(p.ascensions) * Config.SiphonMana
	end
	-- Damage lands when the projectile does.
	task.delay(math.clamp((aim - from).Magnitude / 130, 0.15, 0.7), function()
		if profiles[player] ~= p then
			return
		end
		if fusion and fusion.Effect == "Burst" then
			local center = target.position
			for _, e in Enemies.list do
				if (e.position - center).Magnitude <= Config.BurstRadius then
					hit(player, p, e, id)
				end
			end
		elseif fusion and fusion.Effect == "Pierce" then
			local along = (target.position - from) * Vector3.new(1, 0, 1)
			local direction = if along.Magnitude > 0.1 then along.Unit else Vector3.zAxis
			for _, e in Enemies.list do
				local offset = (e.position - from) * Vector3.new(1, 0, 1)
				local forward = offset:Dot(direction)
				if e == target or (forward > 0 and forward <= Config.CastRange and (offset - direction * forward).Magnitude <= Config.PierceWidth) then
					hit(player, p, e, id)
				end
			end
		else
			hit(player, p, target, id)
		end
	end)
end

----------------------------------------------------------------------------------------------------
-- Requests
----------------------------------------------------------------------------------------------------
local handlers: { [string]: (player: Player, p: Profile, a: unknown, b: unknown) -> () } = {
	Sync = function(_, p)
		p.dirty = true
	end,

	Train = function(player, p)
		local now = os.clock()
		local at = Enemies.living(player)
		if not at or now - p.lastTrain < TRAIN_GAP then
			return
		end
		p.lastTrain = now
		local near: string? = nil
		for _, crystal in anchors.crystals do
			if (crystal.Position - at).Magnitude <= Config.CrystalRadius then
				near = crystal:GetAttribute("Element")
			end
		end
		p.mana += Rules.ManaPerTrain(p.ascensions) * (if near then 1.5 else 1)
		for _, id in Config.Order do
			p.mastery[id] += if id == near then 4 else 1
		end
		p.dirty = true
		fxEvent:FireAllClients("Train", { player = player, element = near })
	end,

	Combine = function(player, p, a, b)
		local id = Config.PairId(a, b)
		local fusion = id and Config.Fusions[id]
		if not id or not fusion or p.fusions[id] then
			return
		end
		local cost = Rules.FusionCost(knownFusions(p))
		local need = Config.FirstFusionLevel
		if Rules.Level(p.mastery[fusion.A]) < need or Rules.Level(p.mastery[fusion.B]) < need then
			notify(player, `Train both elements to mastery {need} first`)
		elseif p.mana < cost then
			notify(player, "Not enough mana")
		else
			p.mana -= cost
			p.fusions[id] = true
			-- Goes straight into the last slot that still holds a basic spell, so it is ready to cast.
			for slot = 4, 1, -1 do
				local held = p.equipped[slot]
				if not held or Config.Elements[held] then
					p.equipped[slot] = id
					break
				end
			end
			p.dirty = true
			fxEvent:FireClient(player, "Fusion", { name = fusion.Name, a = fusion.A, b = fusion.B, note = Config.EffectText[fusion.Effect] })
		end
	end,

	Equip = function(_, p, slot, id)
		if typeof(slot) ~= "number" or not (slot == 1 or slot == 2 or slot == 3 or slot == 4) then
			return
		elseif typeof(id) ~= "string" or not isUnlocked(p, id) then
			return
		end
		-- Moving a spell swaps it, so one spell never fills two slots.
		local previous = table.find(p.equipped, id)
		if previous then
			p.equipped[previous] = p.equipped[slot]
		end
		p.equipped[slot] = id
		p.dirty = true
	end,

	Cast = cast,

	Travel = function(player, p, region)
		if typeof(region) ~= "number" or region % 1 ~= 0 or region < 0 or region > p.region then
			return
		end
		local character = player.Character
		if character and Enemies.living(player) then
			local to: CFrame = if region == 0 then anchors.spawn else anchors.regions[region].arrival
			character:PivotTo(to + Vector3.new(0, 4, 0))
			p.target = nil
			fxEvent:FireClient(player, "Arrive", { cframe = to })
		end
	end,

	Ascend = function(player, p)
		if p.bossKills < 1 then
			notify(player, "Defeat a boss first")
			return
		elseif p.mana < Rules.AscendCost(p.ascensions) then
			notify(player, "Not enough mana")
			return
		end
		-- Fusions, slots and regions are kept.
		p.ascensions += 1
		p.mana = 0
		p.bossKills = 0
		for _, id in Config.Order do
			p.mastery[id] = 0
		end
		p.dirty = true
		setStat(player, p)
		fxEvent:FireAllClients("Ascend", { player = player })
		fxEvent:FireClient(player, "Banner", { title = `Ascension {p.ascensions}`, subtitle = `All mana and damage x{math.floor(Rules.Multiplier(p.ascensions) * 100 + 0.5) / 100}`, victory = true })
	end,
}

action.OnServerEvent:Connect(function(player: Player, kind: unknown, a: unknown, b: unknown)
	local p = profiles[player]
	local handler = if typeof(kind) == "string" then handlers[kind] else nil
	if not p or not handler then
		return
	end
	-- Token bucket shared by every request: 15 a second, bursts of 20.
	local now = os.clock()
	p.tokens = math.min(20, p.tokens + (now - p.refilled) * 15)
	p.refilled = now
	if p.tokens < 1 then
		return
	end
	p.tokens -= 1
	handler(player, p, a, b)
end)

-- States go out at most five times a second, however many requests arrive.
task.spawn(function()
	while true do
		task.wait(0.2)
		for player, p in profiles do
			if p.dirty then
				send(player, p)
			end
		end
	end
end)

task.spawn(function()
	local seconds = 0
	while true do
		task.wait(1)
		seconds += 1
		for player, p in profiles do
			p.mana += Rules.ManaPerSecond(p.ascensions)
			p.dirty = true
			if (seconds + player.UserId) % AUTOSAVE == 0 then
				task.spawn(save, player, p, false)
			end
		end
	end
end)
