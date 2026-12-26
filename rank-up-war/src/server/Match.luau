--!strict
-- The battle loop: pick a map, fight over three flags, pay everyone, repeat. Nobody waits in a lobby:
-- joining puts you straight into the fight.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.War.Config)
local Rules = require(ReplicatedStorage.War.Rules)
local Bots = require(script.Parent.Bots)
local Combat = require(script.Parent.Combat)
local Net = require(script.Parent.Net)
local Progress = require(script.Parent.Progress)
local Soldiers = require(script.Parent.Soldiers)

type Soldier = Soldiers.Soldier
type Flag = { Id: string, Pos: Vector3, P: number, Owner: string?, Cloth: BasePart, Ring: BasePart }

local Match = {}
local battle = Net.Battle
local M = Config.Match
local score = { Red = 0, Blue = 0 }
local flags: { Flag } = {}
local GREY = Color3.fromRGB(235, 238, 245)

local function addScore(team: string, n: number)
	score[team] = math.min(M.ScoreToWin, score[team] + n)
	battle:SetAttribute(team, score[team])
end

Soldiers.OnKill = function(killer: Soldier?, _victim: Soldier)
	if killer then
		addScore(killer.Team, 1)
	end
end

local function prop(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): BasePart
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, material
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function loadMap(index: number)
	local old = workspace:FindFirstChild("Map")
	if old then
		old:Destroy()
	end
	local list = (ServerStorage:WaitForChild("Maps") :: Instance):GetChildren()
	table.sort(list, function(a: Instance, b: Instance)
		return a.Name < b.Name
	end)
	local map = list[(index - 1) % #list + 1]:Clone() :: Model
	map.Name = "Map"
	map.Parent = workspace
	Combat.setMap(map)
	battle:SetAttribute("MapTitle", map:GetAttribute("Title"))
	table.clear(flags)
	for _, f in (map:FindFirstChild("Flags") :: Instance):GetChildren() do
		if f:IsA("BasePart") then
			local pos = f.Position
			prop(map, Vector3.new(0.6, 22, 0.6), CFrame.new(pos + Vector3.new(0, 11, 0)), GREY, Enum.Material.Metal)
			local ring = prop(map, Vector3.new(0.2, M.CaptureRadius * 2, M.CaptureRadius * 2), CFrame.new(pos.X, 0.25, pos.Z) * CFrame.Angles(0, 0, math.pi / 2), GREY, Enum.Material.Neon) :: Part
			ring.Shape = Enum.PartType.Cylinder
			ring.Transparency = 0.8
			local cloth = prop(map, Vector3.new(9, 5.5, 0.3), CFrame.new(pos + Vector3.new(4.8, 18.5, 0)), GREY, Enum.Material.Fabric)
			table.insert(flags, { Id = f.Name, Pos = pos, P = 0.5, Owner = nil, Cloth = cloth, Ring = ring })
			battle:SetAttribute("Flag" .. f.Name, 0.5)
			battle:SetAttribute("Owner" .. f.Name, "")
			battle:SetAttribute("Pos" .. f.Name, pos)
		end
	end
end

local function near(s: Soldier, f: Flag): boolean
	local root = s.Root
	return s.Alive and root ~= nil and ((root.Position - f.Pos) * Vector3.new(1, 0, 1)).Magnitude <= M.CaptureRadius and math.abs(root.Position.Y - f.Pos.Y) < 16
end

local function setOwner(f: Flag, owner: string?)
	if f.Owner == owner then
		return
	end
	f.Owner = owner
	battle:SetAttribute("Owner" .. f.Id, owner or "")
	local color = if owner then Config.Teams[owner].Color else GREY
	f.Cloth.Color, f.Ring.Color = color, color
	if owner then
		Net.Fx:FireAllClients("Captured", { Flag = f.Id, Team = owner })
		for _, s in Soldiers.All do
			if s.Team == owner and near(s, f) then
				s.Captures += 1
				Soldiers.giveXp(s, Config.RankXp.Capture, "FLAG " .. f.Id .. " CAPTURED")
				if s.Player then
					Progress.pay(s.Player, Config.Coins.Capture)
					Progress.count(s.Player, "Captures")
				end
			end
		end
	end
end

local function tickFlags(dt: number)
	for _, f in flags do
		local red, blue = 0, 0
		for _, s in Soldiers.All do
			if near(s, f) then
				if s.Team == "Red" then
					red += 1
				else
					blue += 1
				end
			end
		end
		f.P = Rules.capture(f.P, red, blue, dt, M.CaptureTime)
		if battle:GetAttribute("Flag" .. f.Id) ~= f.P then
			battle:SetAttribute("Flag" .. f.Id, f.P)
		end
		if f.P <= 0 then
			setOwner(f, "Red")
		elseif f.P >= 1 then
			setOwner(f, "Blue")
		elseif (f.Owner == "Red" and f.P >= 0.5) or (f.Owner == "Blue" and f.P <= 0.5) then
			setOwner(f, nil)
		end
	end
end

local function balance()
	while true do
		local red, blue = Bots.count("Red", true), Bots.count("Blue", true)
		if math.abs(red - blue) <= 1 then
			break
		end
		local from, to = if red > blue then "Red" else "Blue", if red > blue then "Blue" else "Red"
		for i = #Soldiers.All, 1, -1 do -- the newest arrivals move
			local s = Soldiers.All[i]
			if s.Player and s.Team == from then
				Soldiers.setTeam(s, to)
				break
			end
		end
	end
	Bots.fill()
end

local function finish()
	Soldiers.Live = false
	local winner = if score.Red == score.Blue then "" elseif score.Red > score.Blue then "Red" else "Blue"
	local ranked = table.clone(Soldiers.All)
	table.sort(ranked, function(a: any, b: any)
		return a.Earned > b.Earned
	end)
	local top = {}
	for i = 1, math.min(3, #ranked) do
		local s = ranked[i]
		table.insert(top, { Name = s.Name, Team = s.Team, Rank = s.Rank, Kills = s.Kills, Captures = s.Captures })
	end
	battle:SetAttribute("Winner", winner)
	battle:SetAttribute("EndsAt", workspace:GetServerTimeNow() + M.Intermission)
	battle:SetAttribute("Phase", "Results")
	for _, s in Soldiers.All do
		local p = s.Player
		if p then
			local paid = 0
			if s.Earned > 0 then -- standing in spawn earns nothing
				paid = Progress.pay(p, (if s.Team == winner then Config.Coins.Win else Config.Coins.Loss) + (if ranked[1] == s then Config.Coins.Mvp else 0))
				Progress.funnel(p, 5, "FirstBattleFinished")
				Progress.count(p, "Battles")
				if s.Team == winner then
					Progress.count(p, "Wins")
				end
			end
			Net.Fx:FireClient(p, "Results", { Winner = winner, Top = top, Coins = paid, Kills = s.Kills, Captures = s.Captures, Rank = s.Rank })
		end
	end
	task.wait(M.Intermission)
end

function Match.join(player: Player)
	local team = Rules.pickTeam(Bots.count("Red", true), Bots.count("Blue", true), score.Red, score.Blue)
	local s = Soldiers.new(player, player.DisplayName, team)
	Bots.fill()
	Soldiers.mirror(s)
	if Soldiers.Live then
		Soldiers.spawn(s)
	end
end

function Match.leave(player: Player)
	local s = Soldiers.ByPlayer[player]
	if s then
		Soldiers.remove(s)
		Bots.fill()
	end
end

function Match.run()
	local round = math.random(2)
	while true do
		if #Players:GetPlayers() == 0 then
			Players.PlayerAdded:Wait()
		end
		round += 1
		loadMap(round)
		score.Red, score.Blue = 0, 0
		battle:SetAttribute("Red", 0)
		battle:SetAttribute("Blue", 0)
		battle:SetAttribute("Goal", M.ScoreToWin)
		battle:SetAttribute("Winner", "")
		balance()
		for _, s in Soldiers.All do
			Soldiers.resetForBattle(s)
		end
		battle:SetAttribute("EndsAt", workspace:GetServerTimeNow() + M.Length)
		battle:SetAttribute("Phase", "Battle")
		Soldiers.Live = true
		for _, s in table.clone(Soldiers.All) do
			task.spawn(Soldiers.spawn, s)
		end
		Net.Fx:FireAllClients("Start", {})

		local ends, sincePoint = os.clock() + M.Length, 0
		while os.clock() < ends and score.Red < M.ScoreToWin and score.Blue < M.ScoreToWin do
			local dt = task.wait(0.25)
			tickFlags(dt)
			sincePoint += dt
			if sincePoint >= M.FlagTick then
				sincePoint -= M.FlagTick
				for _, f in flags do
					if f.Owner then
						addScore(f.Owner, 1)
					end
				end
			end
		end
		finish()
	end
end

return Match
