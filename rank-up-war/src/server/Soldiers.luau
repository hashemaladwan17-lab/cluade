--!strict
-- Every fighter, human or bot, is a Soldier. Owns spawning, health, battle ranks and deaths.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")

local Config = require(ReplicatedStorage.War.Config)
local GunModel = require(ReplicatedStorage.War.GunModel)
local Rules = require(ReplicatedStorage.War.Rules)
local Net = require(script.Parent.Net)
local Progress = require(script.Parent.Progress)

export type Soldier = {
	Player: Player?,
	Name: string,
	Team: string,
	Xp: number,
	Rank: number,
	Earned: number, -- total XP this battle (never drops): decides the MVP
	Kills: number,
	Deaths: number,
	Captures: number,
	Alive: boolean,
	Spawning: boolean,
	Model: Model?,
	Hum: Humanoid?,
	Root: BasePart?,
	Head: BasePart?,
	SpawnedAt: number,
	Safe: boolean,
	HurtAt: number,
	Damagers: { [Soldier]: number },
	Last: { By: Soldier?, Kind: string, Head: boolean },
	Primary: string,
	Skin: string,
	Ammo: { [string]: number },
	ReloadAt: { [string]: number },
	Tokens: { N: number, T: number },
	Ready: { [string]: number }, -- ability -> time it can be used again
	LastPos: Vector3?,
	Removed: boolean,
}

local Soldiers = {
	All = {} :: { Soldier },
	ByModel = {} :: { [Model]: Soldier },
	ByPlayer = {} :: { [Player]: Soldier },
	Live = false, -- damage and respawns only while a battle is running
	OnKill = nil :: ((killer: Soldier?, victim: Soldier) -> ())?,
}

local characters = Instance.new("Folder")
characters.Name = "Bots"
characters.Parent = workspace

for name, t in Config.Teams do
	local team = Instance.new("Team")
	team.Name = t.Name
	team.TeamColor = BrickColor.new(if name == "Red" then "Bright red" else "Bright blue")
	team.AutoAssignable = false
	team:SetAttribute("Key", name)
	team.Parent = Teams
end

function Soldiers.new(player: Player?, name: string, team: string): Soldier
	local s: Soldier = {
		Player = player,
		Name = name,
		Team = team,
		Xp = 0,
		Rank = 1,
		Earned = 0,
		Kills = 0,
		Deaths = 0,
		Captures = 0,
		Alive = false,
		Spawning = false,
		SpawnedAt = 0,
		Safe = false,
		HurtAt = 0,
		Damagers = {},
		Last = { Kind = "", Head = false },
		Primary = "Ranger",
		Skin = "Standard",
		Ammo = {},
		ReloadAt = {},
		Tokens = { N = 0, T = 0 },
		Ready = {},
		Removed = false,
	} :: any
	table.insert(Soldiers.All, s)
	if player then
		Soldiers.ByPlayer[player] = s
	end
	Soldiers.setTeam(s, team)
	return s
end

function Soldiers.setTeam(s: Soldier, team: string)
	s.Team = team
	if s.Player then
		s.Player.Neutral = false
		s.Player.Team = Teams:FindFirstChild(Config.Teams[team].Name) :: Team
		s.Player:SetAttribute("Side", team)
	end
end

function Soldiers.remove(s: Soldier)
	s.Removed, s.Alive = true, false
	local i = table.find(Soldiers.All, s)
	if i then
		table.remove(Soldiers.All, i)
	end
	if s.Player then
		Soldiers.ByPlayer[s.Player] = nil
	end
	if s.Model then
		Soldiers.ByModel[s.Model] = nil
		if not s.Player then
			s.Model:Destroy()
		end
	end
end

function Soldiers.resetForBattle(s: Soldier)
	s.Xp, s.Rank, s.Earned, s.Kills, s.Deaths, s.Captures = 0, 1, 0, 0, 0, 0
	table.clear(s.Ready)
	Soldiers.mirror(s)
end

function Soldiers.mirror(s: Soldier)
	if s.Model then
		s.Model:SetAttribute("Rank", s.Rank)
	end
	local p = s.Player
	if p then
		p:SetAttribute("BattleXp", s.Xp)
		p:SetAttribute("Rank", s.Rank)
		local stats = p:FindFirstChild("leaderstats")
		if stats then
			for name, value in { Kills = s.Kills, Deaths = s.Deaths } :: { [string]: number } do
				local v = stats:FindFirstChild(name)
				if v and v:IsA("IntValue") then
					v.Value = value
				end
			end
			local r = stats:FindFirstChild("Rank")
			if r and r:IsA("StringValue") then
				r.Value = Config.Ranks[s.Rank].Name
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Look
----------------------------------------------------------------------------------------------------
local function gear(model: Model, to: BasePart, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = "Gear"
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
	p.CFrame = to.CFrame * offset
	local w = Instance.new("Weld")
	w.Part0, w.Part1, w.C0 = to, p, offset
	w.Parent = p
	p.Parent = model
	return p
end

local function dress(s: Soldier)
	local model = s.Model :: Model
	local old = model:FindFirstChild("Uniform")
	if old then
		old:Destroy()
	end
	local uniform = Instance.new("Model")
	uniform.Name = "Uniform"
	local color = Config.Teams[s.Team].Color
	local dark = color:Lerp(Color3.new(), 0.45)
	local gold = Config.Ranks[7].Color
	local top = s.Rank == #Config.Ranks
	local torso = model:FindFirstChild("UpperTorso") :: BasePart?
	local head = s.Head
	if torso then
		local z = torso.Size
		gear(uniform, torso, Vector3.new(z.X * 1.08, z.Y * 0.78, z.Z * 1.25), CFrame.new(0, 0, 0), color)
		gear(uniform, torso, Vector3.new(z.X * 0.7, z.Y * 0.3, z.Z * 1.5), CFrame.new(0, -z.Y * 0.18, 0), dark)
		if s.Rank >= Config.RankIndex.Armor then
			for _, side in { -1, 1 } do
				gear(uniform, torso, Vector3.new(0.7, 0.3, z.Z * 1.3), CFrame.new(side * z.X * 0.62, z.Y * 0.5, 0), if top then gold else Color3.fromRGB(210, 214, 222), Enum.Material.Metal)
			end
		end
	end
	if head then
		local z = head.Size
		local shell = if top then gold else color
		local material = if top then Enum.Material.Metal else nil
		gear(uniform, head, Vector3.new(z.X * 1.18, z.Y * 0.5, z.Z * 1.2), CFrame.new(0, z.Y * 0.42, 0), shell, material)
		gear(uniform, head, Vector3.new(z.X * 1.18, z.Y * 0.12, z.Z * 0.4), CFrame.new(0, z.Y * 0.2, -z.Z * 0.72), dark)
		if top then
			gear(uniform, head, Vector3.new(z.X * 0.4, z.Y * 0.4, 0.1), CFrame.new(0, z.Y * 0.45, -z.Z * 0.62) * CFrame.Angles(0, 0, math.pi / 4), Color3.new(1, 1, 1), Enum.Material.Neon)
		end
	end
	uniform.Parent = model
end

function Soldiers.equip(s: Soldier, weaponId: string)
	local model, hum = s.Model, s.Hum
	if not (model and hum) then
		return
	end
	for _, child in model:GetChildren() do
		if child:IsA("Tool") then
			child:Destroy()
		end
	end
	local tool = Instance.new("Tool")
	tool.Name = weaponId
	tool.CanBeDropped = false
	tool.ManualActivationOnly = true
	GunModel.fill(tool, weaponId, s.Skin)
	tool.Parent = model
	model:SetAttribute("Weapon", weaponId)
end

----------------------------------------------------------------------------------------------------
-- Spawning
----------------------------------------------------------------------------------------------------
local botLook = Instance.new("HumanoidDescription")
local tan = Color3.fromRGB(244, 204, 150)
botLook.HeadColor, botLook.LeftArmColor, botLook.RightArmColor = tan, tan, tan
botLook.TorsoColor = Color3.fromRGB(92, 98, 80)
botLook.LeftLegColor, botLook.RightLegColor = Color3.fromRGB(70, 74, 62), Color3.fromRGB(70, 74, 62)
local botTemplate: Model? = nil

local function botModel(): Model
	if not botTemplate then
		botTemplate = Players:CreateHumanoidModelFromDescriptionAsync(botLook, Enum.HumanoidRigType.R15)
	end
	return (botTemplate :: Model):Clone()
end

-- The free spawn pad with the most room around it.
local function spawnPoint(team: string): CFrame
	local map = workspace:FindFirstChild("Map")
	local spawns = map and map:FindFirstChild("Spawns")
	local best, bestRoom = CFrame.new(0, 40, 0), -1
	for _, pad in if spawns then spawns:GetChildren() else {} do
		if pad:IsA("BasePart") and pad:GetAttribute("Team") == team then
			local room = 30 + math.random() * 6
			for _, other in Soldiers.All do
				if other.Alive and other.Root then
					room = math.min(room, (other.Root.Position - pad.Position).Magnitude)
				end
			end
			if room > bestRoom then
				best, bestRoom = pad.CFrame + Vector3.new(0, 3.4, 0), room
			end
		end
	end
	return best
end

local onDeath: (Soldier, Model) -> ()

function Soldiers.spawn(s: Soldier)
	if s.Spawning or s.Removed then
		return
	end
	s.Spawning = true
	s.Alive = false
	local player = s.Player
	local old = s.Model
	if old then
		Soldiers.ByModel[old] = nil
		if not player then
			old:Destroy()
		end
	end
	if player then
		s.Primary = (player:GetAttribute("Primary") or "Ranger") :: string
		s.Skin = (player:GetAttribute("Skin") or "Standard") :: string
		player:SetAttribute("SpawnPrimary", s.Primary)
	end
	local ok, model = pcall(function(): Model?
		if player then
			player:LoadCharacterAsync()
			return player.Character
		end
		return botModel()
	end)
	s.Spawning = false
	if not ok or not model or s.Removed then
		if ok and model and not player then
			model:Destroy()
		end
		if not ok then
			warn("[War] spawn failed for", s.Name, model)
		end
		return
	end
	if not player then
		model.Name = s.Name
		model.Parent = characters
	end
	local hum = model:WaitForChild("Humanoid", 5) :: Humanoid?
	local root = model:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	local head = model:WaitForChild("Head", 5) :: BasePart?
	if not (hum and root and head) or s.Removed then
		model:Destroy()
		return
	end
	-- same hitbox for every avatar
	for name, value in { BodyHeightScale = 1, BodyWidthScale = 1, BodyDepthScale = 1, HeadScale = 1, BodyTypeScale = 0, BodyProportionScale = 0 } :: { [string]: number } do
		local n = hum:FindFirstChild(name)
		if n and n:IsA("NumberValue") then
			n.Value = value
		end
	end
	-- hats and hair never block a headshot
	local function clearHat(child: Instance)
		local h = child:IsA("Accessory") and child:FindFirstChild("Handle")
		if h and h:IsA("BasePart") then
			h.CanCollide, h.CanQuery = false, false
		end
	end
	for _, child in model:GetChildren() do
		clearHat(child)
	end
	model.ChildAdded:Connect(clearHat)
	s.Model, s.Hum, s.Root, s.Head = model, hum, root, head
	Soldiers.ByModel[model] = s
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- the client draws team-aware tags
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.MaxHealth = if s.Rank >= Config.RankIndex.Armor then Config.Health.Armor else Config.Health.Base
	hum.Health = hum.MaxHealth
	for id, w in Config.Weapons do
		s.Ammo[id] = w.Mag
	end
	table.clear(s.ReloadAt)
	table.clear(s.Damagers)
	s.Last = { By = nil, Kind = "", Head = false }
	s.SpawnedAt, s.HurtAt, s.Safe, s.LastPos = os.clock(), 0, true, nil
	model:SetAttribute("Team", s.Team)
	model:SetAttribute("SoldierName", s.Name)
	model:SetAttribute("Bot", player == nil)
	model:SetAttribute("Vip", player ~= nil and player:GetAttribute("Vip") == true)
	model:SetAttribute("Rank", s.Rank)
	model:PivotTo(spawnPoint(s.Team))
	dress(s)
	Soldiers.equip(s, s.Primary)
	if not player then
		root:SetNetworkOwner(nil)
	end
	CollectionService:AddTag(model, "Soldier")
	hum.Died:Once(function()
		onDeath(s, model)
	end)
	s.Alive = true
end

----------------------------------------------------------------------------------------------------
-- Ranks
----------------------------------------------------------------------------------------------------
local function setRank(s: Soldier, rank: number)
	s.Rank = rank
	local hum = s.Hum
	if s.Alive and hum then
		local max = if rank >= Config.RankIndex.Armor then Config.Health.Armor else Config.Health.Base
		if hum.MaxHealth ~= max then
			hum.MaxHealth = max
			hum.Health = max
		end
		dress(s)
	end
end

function Soldiers.giveXp(s: Soldier, amount: number, why: string)
	if s.Removed or not Soldiers.Live then
		return
	end
	s.Xp += amount
	s.Earned += amount
	local rank = Rules.rankFor(Config.Ranks, s.Xp)
	local promoted = rank > s.Rank
	if promoted then
		setRank(s, rank)
	end
	Soldiers.mirror(s)
	local p = s.Player
	if p then
		Net.Fx:FireClient(p, "Xp", { Amount = amount, Why = why })
		Progress.addXp(p, amount)
		if promoted then
			Net.Fx:FireClient(p, "Promoted", { Rank = rank })
			Progress.funnel(p, 4, "FirstPromotion")
			if rank == Config.RankIndex.Armor then
				Progress.count(p, "Captain")
			end
		end
	end
	if promoted and rank == #Config.Ranks then
		Net.Fx:FireAllClients("General", { Name = s.Name, Team = s.Team })
	end
end

----------------------------------------------------------------------------------------------------
-- Damage and death
----------------------------------------------------------------------------------------------------
function Soldiers.isSafe(s: Soldier): boolean
	return s.Safe and os.clock() - s.SpawnedAt < Config.Match.SpawnProtection
end

-- Returns damage dealt (0 if it didn't count).
function Soldiers.hurt(victim: Soldier, by: Soldier, amount: number, kind: string, head: boolean): number
	local hum = victim.Hum
	if not Soldiers.Live or not victim.Alive or not hum or hum.Health <= 0 or victim.Team == by.Team or Soldiers.isSafe(victim) then
		return 0
	end
	local dealt = math.min(hum.Health, amount)
	victim.HurtAt = os.clock()
	victim.Damagers[by] = (victim.Damagers[by] or 0) + dealt
	victim.Last = { By = by, Kind = kind, Head = head }
	hum.Health -= dealt
	if victim.Player and by.Root then
		Net.Fx:FireClient(victim.Player, "Hurt", { From = by.Root.Position })
	end
	if by.Player and victim.Root then
		Net.Fx:FireClient(by.Player, "Hit", { Amount = math.ceil(dealt), Head = head, At = victim.Root.Position, Kill = hum.Health <= 0 })
	end
	return dealt
end

function onDeath(s: Soldier, model: Model)
	if s.Model ~= model or not s.Alive then
		return
	end
	s.Alive = false
	Soldiers.ByModel[model] = nil
	CollectionService:RemoveTag(model, "Soldier")
	if not s.Player then
		Debris:AddItem(model, 3)
	end
	if not Soldiers.Live then
		return
	end
	s.Deaths += 1
	local wasGeneral = s.Rank == #Config.Ranks
	s.Xp = Rules.xpAfterDeath(Config.Ranks, s.Xp)
	setRank(s, Rules.rankFor(Config.Ranks, s.Xp))
	Soldiers.mirror(s)

	local killer = s.Last.By
	if killer and killer.Removed then
		killer = nil
	end
	for helper, dealt in s.Damagers do
		if helper ~= killer and dealt >= 25 and not helper.Removed then
			Soldiers.giveXp(helper, Config.RankXp.Assist, "ASSIST")
			if helper.Player then
				Progress.pay(helper.Player, Config.Coins.Assist)
			end
		end
	end
	if killer then
		killer.Kills += 1
		local xp = Config.RankXp.Kill + (if s.Last.Head then Config.RankXp.Headshot else 0) + (if wasGeneral then Config.GeneralBounty else 0)
		Soldiers.giveXp(killer, xp, if wasGeneral then "GENERAL DOWN!" elseif s.Last.Head then "HEADSHOT" else "ENEMY DOWN")
		local p = killer.Player
		if p then
			Progress.pay(p, Config.Coins.Kill)
			Progress.count(p, "Kills")
			Progress.funnel(p, 3, "FirstKill")
			if s.Last.Head then
				Progress.count(p, "Headshots")
			end
			if s.Last.Kind == "Grenade" or s.Last.Kind == "Rocket" or s.Last.Kind == "Airstrike" then
				Progress.count(p, "Explosives")
			end
		end
	end
	Net.Fx:FireAllClients("Kill", {
		Killer = if killer then killer.Name else nil,
		KillerTeam = if killer then killer.Team else nil,
		Victim = s.Name,
		VictimTeam = s.Team,
		Kind = s.Last.Kind,
		Head = s.Last.Head,
	})
	if s.Player then
		Net.Fx:FireClient(s.Player, "Died", {
			By = if killer then killer.Name else nil,
			Rank = if killer then killer.Rank else nil,
			Health = if killer and killer.Alive and killer.Hum then math.ceil(killer.Hum.Health) else nil,
			Demoted = wasGeneral,
			Seconds = Config.Match.RespawnTime,
		})
	end
	if Soldiers.OnKill then
		Soldiers.OnKill(killer, s)
	end
	task.delay(Config.Match.RespawnTime, function()
		if Soldiers.Live and not s.Alive then
			Soldiers.spawn(s)
		end
	end)
end

-- Healing, plus a leash on teleport and speed cheats: too far in one second goes back.
task.spawn(function()
	local sinceLeash = 0
	while true do
		local dt = task.wait(0.25)
		sinceLeash += dt
		local leash = sinceLeash >= 1
		for _, s in Soldiers.All do
			local hum, root = s.Hum, s.Root
			if s.Alive and hum and root then
				if hum.Health > 0 and hum.Health < hum.MaxHealth and os.clock() - s.HurtAt > Config.Health.RegenDelay then
					hum.Health = math.min(hum.MaxHealth, hum.Health + Config.Health.RegenPerSecond * dt)
				end
				if leash and s.Player then
					local pos, last = root.Position, s.LastPos
					if last and ((pos - last) * Vector3.new(1, 0, 1)).Magnitude > 75 * sinceLeash then
						root.CFrame = CFrame.new(last)
					else
						s.LastPos = pos
					end
				end
			end
		end
		if leash then
			sinceLeash = 0
		end
	end
end)

return Soldiers
