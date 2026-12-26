--!strict
-- Frontline: the two armies fight over one sector at a time. Take it and the front moves toward the
-- enemy headquarters; lose it and it moves back toward yours.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)
local Rules = require(ReplicatedStorage.War.Rules)
local Bots = require(script.Parent.Bots)
local Combat = require(script.Parent.Combat)
local Net = require(script.Parent.Net)
local Progress = require(script.Parent.Progress)
local Soldiers = require(script.Parent.Soldiers)
local Support = require(script.Parent.Support)
local Tanks = require(script.Parent.Tanks)
local WorldBuilder = require(script.Parent.WorldBuilder)

type Unit = Soldiers.Unit

local Match = {}
local battle = Net.Battle
local COUNT = #Config.Sectors
local active, progress = 3, 0
local owner: { string } = {}
local teams: { [Player]: string } = {}
local readyAt: { [Player]: number } = {}
local botSeats: { [string]: { [number]: Unit | number } } = { Red = {}, Blue = {} } -- a body, or when to send the next

local function sectorPos(i: number): Vector3
	local s = Config.Sectors[i]
	local hit = workspace:Raycast(Vector3.new(s.X, 220, s.Z), Vector3.new(0, -400, 0), Combat.Cover)
	return Vector3.new(s.X, if hit then hit.Position.Y else 15, s.Z)
end

-- What players without a body (in the menu) look at, so that ground is streamed to them.
local focus = Instance.new("Part")
focus.Name, focus.Anchored, focus.Transparency = "Focus", true, 1
focus.CanCollide, focus.CanQuery, focus.CanTouch = false, false, false
focus.Parent = workspace

local function publish()
	Tanks.objective = Bots.objective
	focus.Position = Bots.objective + Vector3.new(0, 45, 0)
	battle:SetAttribute("Active", active)
	battle:SetAttribute("Progress", progress)
	for i = 1, COUNT do
		battle:SetAttribute("Owner" .. i, owner[i])
	end
end

-- Reinforcements arrive on foot from their own side, well behind the fighting and off the roofs.
local function spawnPoint(team: string): CFrame
	local here = Config.Sectors[active]
	local back = active + (if team == "Red" then -1 else 1)
	local home = Config.Sectors[back] or { X = here.X + (if team == "Red" then -160 else 160), Z = here.Z }
	local from = Vector3.new(here.X, 0, here.Z)
	local dir = (Vector3.new(home.X, 0, home.Z) - from).Unit
	local side = Vector3.new(-dir.Z, 0, dir.X)
	local best: Vector3 = from + dir * 160 + Vector3.new(0, 30, 0)
	for _ = 1, 24 do
		local p = from + dir * (140 + math.random() * 45) + side * (math.random() - 0.5) * 110
		p = Vector3.new(math.clamp(p.X, -Config.World.HalfX + 15, Config.World.HalfX - 15), 220, math.clamp(p.Z, -Config.World.HalfZ + 15, Config.World.HalfZ - 15))
		local hit = workspace:Raycast(p, Vector3.new(0, -400, 0), Combat.Cover)
		if hit and hit.Instance == workspace.Terrain and hit.Normal.Y > 0.8 then
			best = hit.Position + Vector3.new(0, 4, 0)
			local safe = true
			for _, u in Soldiers.Units do
				if u.Alive and u.Team ~= team and (u.Root.Position - best).Magnitude < 90 then
					safe = false
				end
			end
			if safe then
				break
			end
		end
	end
	return CFrame.lookAt(best, Vector3.new(here.X, best.Y, here.Z))
end

-- Level ground behind the lines with room for a tank.
local solid = OverlapParams.new()
solid.FilterDescendantsInstances = { workspace.Terrain }
Tanks.place = function(team: string): CFrame
	local at = spawnPoint(team)
	for _ = 1, 30 do
		if #workspace:GetPartBoundsInBox(at + Vector3.new(0, 1.5, 0), Vector3.new(16, 8, 28), solid) == 0 then
			break
		end
		at = spawnPoint(team)
	end
	return at - Vector3.new(0, 4, 0)
end

local function deploy(player: Player)
	local team = teams[player]
	local old = Soldiers.forPlayer(player)
	if not (team and Combat.Live) or (old and old.Alive) or os.clock() < (readyAt[player] or 0) then
		return
	end
	local at = spawnPoint(team)
	pcall(function()
		player:RequestStreamAroundAsync(at.Position, 4)
	end)
	old = Soldiers.forPlayer(player)
	if player.Parent and Combat.Live and not (old and old.Alive) then
		player.ReplicationFocus = nil
		if old then
			Support.tooLate(old)
		end
		Soldiers.spawn(player.Name, team, player, (player:GetAttribute("Primary") :: string?) or "Rifle", at)
		Progress.funnel(player, 2, "Deployed")
	end
end

Net.Combat.OnServerEvent:Connect(function(player: Player, name: unknown)
	if name == "Deploy" then
		deploy(player)
	end
end)

local function stat(player: Player, name: string)
	local stats = player:FindFirstChild("leaderstats")
	local v = stats and stats:FindFirstChild(name)
	if v and v:IsA("IntValue") then
		v.Value += 1
	end
end

Combat.onDeath = function(unit: Unit, by: Unit?)
	if by and by.Player and by ~= unit then
		stat(by.Player, "Kills")
	end
	Support.fell(unit)
	local p = unit.Player
	if p then
		stat(p, "Deaths")
		task.delay(4, function()
			if p.Parent and not (Soldiers.forPlayer(p) or unit).Alive then
				p.ReplicationFocus = focus
			end
		end)
		readyAt[p] = os.clock() + Config.Match.RespawnTime
		Net.Fx:FireClient(p, "Down", { By = if by then by.Name else nil, Team = if by then by.Team else nil, Wait = Config.Match.RespawnTime, Killer = if by and by ~= unit then by.Model else nil })
	end
end

-- Revived: the same soldier in the same place in the team.
Support.back = function(unit: Unit, at: CFrame): Unit?
	local p = unit.Player
	if p then
		if not p.Parent or teams[p] ~= unit.Team or Soldiers.forPlayer(p) ~= unit then
			return nil
		end
		p.ReplicationFocus = nil
		readyAt[p] = 0
		return Soldiers.spawn(p.Name, unit.Team, p, unit.Slots[1].Id, at)
	end
	local seats = botSeats[unit.Team]
	for i, seat in seats do
		if seat == unit or type(seat) == "number" then
			local fresh = Soldiers.spawn(unit.Name, unit.Team, nil, unit.Slots[1].Id, at)
			seats[i] = fresh
			task.spawn(Bots.run, fresh)
			return fresh
		end
	end
	return nil
end

local function humans(team: string): number
	local n = 0
	for _, t in teams do
		if t == team then
			n += 1
		end
	end
	return n
end

-- Humans who are on the field or about to return. Someone sitting in the menu leaves a place for a bot.
local function fighting(team: string): number
	local n = 0
	for player, t in teams do
		local unit = Soldiers.forPlayer(player)
		if t == team and ((unit and unit.Alive) or os.clock() < (readyAt[player] or 0) + 12) then
			n += 1
		end
	end
	return n
end

local turn = math.random(0, 1)
local function fillBots()
	local now = os.clock()
	turn = 1 - turn -- one body per tick, the armies taking turns: no hitch, and no head start
	for _, team in { if turn == 0 then "Red" else "Blue" } do
		local seats = botSeats[team]
		local want = math.max(0, Config.Match.TeamSize - fighting(team))
		for i = 1, Config.Match.TeamSize do
			local seat = seats[i]
			if type(seat) == "table" and not seat.Alive then
				seat = now + Config.Match.RespawnTime + math.random() * 5
				seats[i] = seat
			end
			if i > want then
				if type(seat) == "table" then
					Soldiers.remove(seat) -- a human took the place
				end
				seats[i] = nil
			elseif seat == nil or (type(seat) == "number" and now >= seat) then
				local unit = Soldiers.spawn(Bots.name(i * 2 - (if team == "Red" then 1 else 0)), team, nil, Bots.weapon(), spawnPoint(team))
				seats[i] = unit
				task.spawn(Bots.run, unit)
				return
			end
		end
	end
end

local function onSector(): (number, number, { Unit })
	local s = Config.Sectors[active]
	local red, blue, there = 0, 0, {}
	for _, u in Soldiers.Units do
		if u.Alive then
			local p = u.Root.Position
			if (p.X - s.X) ^ 2 + (p.Z - s.Z) ^ 2 < Config.Match.CaptureRadius ^ 2 then
				table.insert(there, u)
				if u.Team == "Red" then
					red += 1
				else
					blue += 1
				end
			end
		end
	end
	return red, blue, there
end

local function reward(units: { Unit }, team: string)
	for _, u in units do
		local p = u.Player
		if u.Team == team and p and p.Parent then
			Progress.count(p, "Captures")
			local paid = Progress.pay(p, Config.Coins.Capture)
			Progress.addXp(p, Config.Xp.Capture)
			Net.Fx:FireClient(p, "Pay", { Text = "SECTOR SECURED", Coins = paid })
		end
	end
end

local function fight(): string?
	active, progress = 3, 0
	owner = { "Red", "Red", "", "Blue", "Blue" }
	Bots.objective = sectorPos(active)
	battle:SetAttribute("EndsAt", workspace:GetServerTimeNow() + Config.Match.Length)
	battle:SetAttribute("Phase", "Live")
	publish()
	Combat.Live = true
	task.spawn(Tanks.run)
	local ends = os.clock() + Config.Match.Length
	local opens = os.clock() + Config.Match.Regroup
	while os.clock() < ends do
		local dt = task.wait(0.25)
		fillBots()
		local red, blue, there = onSector()
		local before = progress
		if os.clock() >= opens then
			progress = Rules.capture(progress, red, blue, dt, Config.Match.CaptureTime)
		end
		if progress ~= before then
			battle:SetAttribute("Progress", progress)
		end
		if math.abs(progress) >= 1 then
			local by = if progress < 0 then "Red" else "Blue"
			owner[active] = by
			reward(there, by)
			local fell = Config.Sectors[active].Name
			local nxt, winner = Rules.advance(active, by, COUNT)
			if not nxt then
				publish()
				return winner
			end
			active = nxt :: number
			opens = os.clock() + Config.Match.Regroup
			progress = 0 -- even: a head start for the defenders made the front flip straight back
			Bots.objective = sectorPos(active)
			publish()
			Net.Fx:FireAllClients("Sector", { Name = fell, Team = by, Next = Config.Sectors[active].Name })
		end
	end
	local red, blue = 0, 0
	for _, t in owner do
		red += if t == "Red" then 1 else 0
		blue += if t == "Blue" then 1 else 0
	end
	return if red > blue then "Red" elseif blue > red then "Blue" else nil
end

function Match.join(player: Player)
	local red, blue = humans("Red"), humans("Blue")
	local lead = active - 3 -- positive: Red has pushed forward
	teams[player] = Rules.pickTeam(red, blue, lead, -lead)
	player:SetAttribute("Side", teams[player])
	readyAt[player] = 0
	player.ReplicationFocus = focus
end

function Match.leave(player: Player)
	local unit = Soldiers.forPlayer(player)
	if unit then
		Soldiers.remove(unit)
	end
	teams[player], readyAt[player] = nil, nil
end

function Match.run()
	if not workspace:FindFirstChild("Map") then
		WorldBuilder.build(workspace, workspace.Terrain, ReplicatedStorage:FindFirstChild("Assets"))
	end
	Support.supplies()
	while true do
		local winner = fight()
		Combat.Live = false
		battle:SetAttribute("Winner", winner or "")
		battle:SetAttribute("EndsAt", workspace:GetServerTimeNow() + Config.Match.Intermission)
		battle:SetAttribute("Phase", "End")
		for player, team in teams do
			local won = team == winner
			Progress.count(player, "Battles")
			if won then
				Progress.count(player, "Wins")
			end
			local paid = Progress.pay(player, if won then Config.Coins.Win else Config.Coins.Loss)
			Progress.addXp(player, if won then Config.Xp.Win else Config.Xp.Loss)
			Net.Fx:FireClient(player, "Result", { Won = won, Draw = winner == nil, Coins = paid })
		end
		task.wait(Config.Match.Intermission)
		Tanks.clear()
		for _, unit in table.clone(Soldiers.Units) :: any do
			Soldiers.remove(unit)
		end
		botSeats = { Red = {}, Blue = {} }
		table.clear(readyAt)
	end
end

return Match
