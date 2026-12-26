--!strict
-- The battle itself, in one of three modes: Frontline (one sector at a time, and the front moves),
-- Points (every sector at once, held to drain the enemy's tickets) and Random (one sector at a time, anywhere).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)
local Rules = require(ReplicatedStorage.War.Rules)
local Bots = require(script.Parent.Bots)
local Combat = require(script.Parent.Combat)
local Net = require(script.Parent.Net)
local Profile = require(script.Parent.Profile)
local Progress = require(script.Parent.Progress)
local Soldiers = require(script.Parent.Soldiers)
local Support = require(script.Parent.Support)
local Survey = require(script.Parent.Survey)
local Tanks = require(script.Parent.Tanks)
local WorldBuilder = require(script.Parent.WorldBuilder)

type Unit = Soldiers.Unit

local Match = {}
local battle = Net.Battle
local COUNT = #Config.Sectors
local mode = "Frontline"
local active = 3 -- the sector being fought over; in Points, the middle one
local live: { number } = { 3 }
local progress: { number } = { 0, 0, 0, 0, 0 }
local score: { [string]: number } = { Red = 0, Blue = 0 }
local owner: { string } = {}
local hot: { boolean } = {} -- enemies of the owner are standing on it
local photo: buffer? = nil
local teams: { [Player]: string } = {}
local readyAt: { [Player]: number } = {}
local botSeats: { [string]: { [number]: Unit | number } } = { Red = {}, Blue = {} } -- a body, or when to send the next
local lastLife: { [string]: { [number]: Unit } } = { Red = {}, Blue = {} } -- who had that seat last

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
	Bots.goals = {}
	for _, i in live do
		table.insert(Bots.goals, { At = sectorPos(i), Owner = owner[i], Hot = hot[i] == true })
	end
	Tanks.objective = sectorPos(active)
	focus.Position = Tanks.objective + Vector3.new(0, 45, 0)
	battle:SetAttribute("Active", active)
	battle:SetAttribute("ScoreRed", math.floor(score.Red))
	battle:SetAttribute("ScoreBlue", math.floor(score.Blue))
	for i = 1, COUNT do
		battle:SetAttribute("Live" .. i, table.find(live, i) ~= nil)
		battle:SetAttribute("Progress" .. i, progress[i])
		battle:SetAttribute("Owner" .. i, owner[i])
		battle:SetAttribute("Hot" .. i, hot[i] == true)
	end
end

local function clear(at: Vector3, team: string, reach: number): boolean
	for _, u in Soldiers.Units do
		if u.Alive and u.Team ~= team and (u.Root.Position - at).Magnitude < reach then
			return false
		end
	end
	return true
end

-- A sector you hold with no enemy on it can be deployed to.
local function canDeploy(team: string, i: number): boolean
	return owner[i] == team and not hot[i]
end

local function atSector(team: string, i: number): CFrame?
	local s = Config.Sectors[i]
	for _ = 1, 30 do
		local r, a = 12 + math.random() * (Config.Match.CaptureRadius - 14), math.random() * math.pi * 2
		local hit = workspace:Raycast(Vector3.new(s.X + math.cos(a) * r, 220, s.Z + math.sin(a) * r), Vector3.new(0, -400, 0), Combat.Cover)
		if hit and hit.Instance == workspace.Terrain and hit.Normal.Y > 0.8 and clear(hit.Position, team, Config.Match.Safe) then
			local at = hit.Position + Vector3.new(0, 4, 0)
			return CFrame.lookAt(at, at + Vector3.new(if team == "Red" then 1 else -1, 0, 0))
		end
	end
	return nil
end

-- Reinforcements arrive on foot from their own side, well behind the fighting and off the roofs.
local function spawnPoint(team: string): CFrame
	local at = if mode ~= "Points" then active elseif team == "Red" then 1 else COUNT
	local here = Config.Sectors[at]
	local back = at + (if team == "Red" then -1 else 1)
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
			if clear(best, team, 90) then
				break
			end
		end
	end
	return CFrame.lookAt(best, Vector3.new(here.X, best.Y, here.Z))
end

-- The road behind the lines, where there is room for a tank: across country it could start in a trench.
local solid = OverlapParams.new()
solid.FilterDescendantsInstances = { workspace.Terrain }
local function roadPoint(team: string): CFrame
	local near, goal = spawnPoint(team).Position, Tanks.objective
	local x, z = Rules.byRoad(Config.Road, near.X, near.Z, near.X, near.Z, 0)
	local toX, toZ = Rules.byRoad(Config.Road, x, z, goal.X, goal.Z, 20)
	local hit = workspace:Raycast(Vector3.new(x, 220, z), Vector3.new(0, -400, 0), Combat.Cover)
	local at = Vector3.new(x, if hit then hit.Position.Y else near.Y - 4, z)
	return CFrame.lookAt(at, Vector3.new(toX, at.Y, toZ))
end
Tanks.place = function(team: string): CFrame
	local at = roadPoint(team)
	for _ = 1, 30 do
		if #workspace:GetPartBoundsInBox(at + Vector3.new(0, 5.5, 0), Vector3.new(16, 8, 28), solid) == 0 then
			break
		end
		at = roadPoint(team)
	end
	return at
end

local function squadOf(player: Player): number
	return (player:GetAttribute("Squad") :: number?) or 1
end

-- Behind a living squadmate who has no enemy near him, whoever is closest to the fighting.
local function atSquad(player: Player, team: string): CFrame?
	local best: Vector3?, bestAt = nil, math.huge
	for _, u in Soldiers.Units do
		if u.Alive and u.Team == team and u.Squad == squadOf(player) and not u.Riding and clear(u.Root.Position, team, Config.Match.Safe) then
			local back = u.Root.Position - u.Root.CFrame.LookVector * Vector3.new(6, 0, 6)
			local hit = workspace:Raycast(back + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), Combat.Cover)
			local d = math.huge
			for _, g in Bots.goals do
				d = math.min(d, (g.At - u.Root.Position).Magnitude)
			end
			if hit and hit.Normal.Y > 0.7 and d < bestAt and Combat.clear(u.Root.Position, hit.Position + Vector3.new(0, 3, 0)) then
				best, bestAt = hit.Position + Vector3.new(0, 4, 0), d
			end
		end
	end
	local at = best
	return if at then CFrame.lookAt(at, at + Vector3.new(if team == "Red" then 1 else -1, 0, 0)) else nil
end

local function deploy(player: Player, where: unknown)
	local team = teams[player]
	local old = Soldiers.forPlayer(player)
	if not (team and Combat.Live) or (old and old.Alive) or os.clock() < (readyAt[player] or 0) then
		return
	end
	local at: CFrame? = nil
	if where == -1 then
		at = atSquad(player, team)
		if not at then
			Net.Fx:FireClient(player, "Toast", { Text = "Nobody in your squad is in a safe place. You came in from the rear" })
		end
	elseif type(where) == "number" and Config.Sectors[where] then
		at = if canDeploy(team, where) then atSector(team, where) else nil
		if not at then
			Net.Fx:FireClient(player, "Toast", { Text = Config.Sectors[where].Name .. " is under attack. You came in from the rear" })
		end
	end
	local spot = at or spawnPoint(team)
	pcall(function()
		player:RequestStreamAroundAsync(spot.Position, 4)
	end)
	old = Soldiers.forPlayer(player)
	if player.Parent and Combat.Live and not (old and old.Alive) then
		player.ReplicationFocus = nil
		if old then
			Support.tooLate(old)
		end
		local saved = Profile.get(player)
		Soldiers.spawn(player.Name, team, player, if saved then saved.Primary else "Rifle", spot, squadOf(player), if saved then Progress.setup(saved) else nil)
		Progress.funnel(player, 2, "Deployed")
	end
end

-- For the whole squad: a place to go, or an enemy that was seen.
local markedAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local function mark(player: Player, unit: Unit, dir: unknown)
	if not Rules.finite(dir) or math.abs((dir :: Vector3).Magnitude - 1) > 0.01 or os.clock() < (markedAt[player] or 0) then
		return
	end
	markedAt[player] = os.clock() + Config.Mark.Every
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { unit.Model }
	local hit = workspace:Raycast(unit.Head.Position, (dir :: Vector3) * Config.Mark.Range, params)
	if not hit then
		return
	end
	local seen = Soldiers.of(hit.Instance)
	local enemy = seen ~= nil and seen.Alive and seen.Team ~= unit.Team
	Bots.orders[unit.Team .. unit.Squad] = { At = hit.Position, Until = os.clock() + Config.Mark.Lasts }
	for p, team in teams do
		if team == unit.Team and squadOf(p) == unit.Squad then
			Net.Fx:FireClient(p, "Mark", { At = hit.Position, By = unit.Name, Enemy = enemy })
		end
	end
end

local function joinSquad(player: Player, squad: unknown)
	if type(squad) ~= "number" or not Config.Squads[squad] then
		return
	end
	local n = 0
	for p, team in teams do
		n += if p ~= player and team == teams[player] and squadOf(p) == squad then 1 else 0
	end
	if n >= Config.Match.TeamSize // #Config.Squads then
		Net.Fx:FireClient(player, "Toast", { Text = Config.Squads[squad] .. " is full" })
		return
	end
	player:SetAttribute("Squad", squad)
end

Net.Combat.OnServerEvent:Connect(function(player: Player, name: unknown, where: unknown)
	local unit = Soldiers.forPlayer(player)
	if name == "Squad" then
		joinSquad(player, where)
	elseif name == "Mark" and unit and unit.Alive and Combat.Live then
		mark(player, unit, where)
	end
	if name == "Deploy" then
		deploy(player, where)
	elseif unit and not unit.Alive and name == "Medic" then
		Support.call(unit)
	elseif unit and not unit.Alive and name == "GiveUp" then
		Support.tooLate(unit)
		player.ReplicationFocus = focus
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
	if mode == "Points" then
		score[unit.Team] -= 1
	end
	local p = unit.Player
	if p then
		stat(p, "Deaths")
		task.delay(Config.Revive.Window, function()
			if p.Parent and (Soldiers.forPlayer(p) or unit) == unit then
				p.ReplicationFocus = focus
			end
		end)
		readyAt[p] = os.clock() + Config.Match.RespawnTime
		Net.Fx:FireClient(p, "Down", { By = if by then by.Name else nil, Team = if by then by.Team else nil, Wait = Config.Match.RespawnTime, Window = Config.Revive.Window, Killer = if by and by ~= unit then by.Model else nil })
	end
end

-- Revived: the same soldier in the same place in the team.
local function back(unit: Unit, at: CFrame): Unit?
	local p = unit.Player
	if p then
		if not p.Parent or teams[p] ~= unit.Team or Soldiers.forPlayer(p) ~= unit then
			return nil
		end
		p.ReplicationFocus = nil
		readyAt[p] = 0
		return Soldiers.spawn(p.Name, unit.Team, p, unit.Fighter, at, unit.Squad, unit.Setup)
	end
	local seats = botSeats[unit.Team]
	for i, seat in seats do
		if seat == unit or type(seat) == "number" then
			local fresh = Soldiers.spawn(unit.Name, unit.Team, nil, unit.Fighter, at, unit.Squad, unit.Setup, unit)
			seats[i], lastLife[unit.Team][i] = fresh, fresh
			task.spawn(Bots.run, fresh)
			return fresh
		end
	end
	return nil
end

Support.back = function(unit: Unit, at: CFrame): Unit?
	local fresh = back(unit, at)
	if fresh and mode == "Points" then
		score[unit.Team] += 1 -- a life saved is a ticket saved
	end
	return fresh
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

-- With every point open, bots deploy forward too, or they would spend the battle walking.
local function botPoint(team: string): CFrame
	local i = math.random(0, COUNT)
	return if mode == "Points" and i > 0 and canDeploy(team, i) then atSector(team, i) or spawnPoint(team) else spawnPoint(team)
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
				local last = lastLife[team][i] -- the same fighter every life, so that the body can be used again
				local unit = Soldiers.spawn(Bots.name(i * 2 - (if team == "Red" then 1 else 0)), team, nil, if last then last.Fighter else Bots.weapon(), botPoint(team), (i - 1) % #Config.Squads + 1, nil, last)
				seats[i], lastLife[team][i] = unit, unit
				task.spawn(Bots.run, unit)
				return
			end
		end
	end
end

local function onSector(i: number): (number, number, { Unit })
	local s = Config.Sectors[i]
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

-- Random mode: any of the three middle sectors but the one just taken.
local function anywhere(): number
	local list = { 2, 3, 4 }
	local last = table.find(list, active)
	if last then
		table.remove(list, last)
	end
	return list[math.random(#list)]
end

-- Sector i has just been taken. Returns the winner if that ends the battle.
local function taken(i: number, by: string, there: { Unit }): string?
	owner[i] = by
	reward(there, by)
	local nxt = nil
	if mode == "Frontline" then
		local winner
		nxt, winner = Rules.advance(i, by, COUNT)
		if not nxt then
			return winner
		end
	elseif mode == "Random" then
		score[by] += 1
		if score[by] >= Config.Modes.Random.Goal then
			return by
		end
		nxt = anywhere()
	end
	if nxt then
		active, live = nxt, { nxt }
		progress[nxt] = 0 -- even: a head start for the defenders made the front flip straight back
	end
	local red, blue = 0, 0
	for _, team in owner do
		red += if team == "Red" then 1 else 0
		blue += if team == "Blue" then 1 else 0
	end
	Net.Fx:FireAllClients("Sector", { Index = i, Team = by, Red = red, Blue = blue, Next = if nxt then Config.Sectors[nxt].Name else nil })
	return nil
end

local function fight(): string?
	local rules = Config.Modes[mode]
	local tickets = rules.Tickets or 0
	active, score, hot = 3, { Red = tickets, Blue = tickets }, {}
	live = if mode == "Points" then { 1, 2, 3, 4, 5 } else { active }
	progress = if mode == "Points" then { -1, 0, 0, 0, 1 } else { 0, 0, 0, 0, 0 }
	owner = if mode == "Frontline" then { "Red", "Red", "", "Blue", "Blue" } else { "Red", "", "", "", "Blue" }
	battle:SetAttribute("Mode", mode)
	battle:SetAttribute("EndsAt", workspace:GetServerTimeNow() + Config.Match.Length)
	battle:SetAttribute("Opens", workspace:GetServerTimeNow() + rules.Regroup)
	battle:SetAttribute("Phase", "Live")
	publish()
	Combat.Live = true
	task.spawn(Tanks.run)
	local ends = os.clock() + Config.Match.Length
	local opens = os.clock() + rules.Regroup
	while os.clock() < ends do
		local dt = task.wait(0.25)
		fillBots()
		for i, team in owner do
			local red, blue = onSector(i)
			local now = (team == "Red" and blue > 0) or (team == "Blue" and red > 0)
			battle:SetAttribute("Push" .. i, math.clamp(blue - red, -3, 3))
			if now ~= (hot[i] == true) then
				hot[i] = now
				publish()
			end
		end
		if os.clock() < opens then
			continue
		end
		for _, i in table.clone(live) do
			local red, blue, there = onSector(i)
			local before = progress[i]
			progress[i] = Rules.capture(before, red, blue, dt, rules.CaptureTime)
			if progress[i] ~= before then
				battle:SetAttribute("Progress" .. i, progress[i])
			end
			if mode == "Points" and (owner[i] == "Red" and progress[i] > 0 or owner[i] == "Blue" and progress[i] < 0) then
				owner[i] = "" -- halfway: it belongs to nobody
				publish()
			end
			local by = if progress[i] <= -1 then "Red" elseif progress[i] >= 1 then "Blue" else nil
			if by and owner[i] ~= by or by and mode ~= "Points" then
				local winner = taken(i, by, there)
				publish()
				if winner then
					return winner
				end
				opens = os.clock() + rules.Regroup
				battle:SetAttribute("Opens", workspace:GetServerTimeNow() + rules.Regroup)
			end
		end
		if mode == "Points" then
			local red, blue = Rules.drain(owner, dt)
			score.Red, score.Blue = math.max(0, score.Red - red), math.max(0, score.Blue - blue)
			for _, team in { "Red", "Blue" } do
				battle:SetAttribute("Score" .. team, math.floor(score[team]))
			end
			if math.min(score.Red, score.Blue) <= 0 then
				break
			end
		end
	end
	local red, blue = score.Red, score.Blue
	if mode == "Frontline" then
		for _, t in owner do
			red += if t == "Red" then 1 else 0
			blue += if t == "Blue" then 1 else 0
		end
	end
	return if red > blue then "Red" elseif blue > red then "Blue" else nil
end

function Match.join(player: Player)
	local red, blue = humans("Red"), humans("Blue")
	local lead = if mode == "Frontline" then active - 3 else score.Red - score.Blue -- positive: Red is winning
	teams[player] = Rules.pickTeam(red, blue, lead, -lead)
	player:SetAttribute("Side", teams[player])
	readyAt[player] = 0
	player.ReplicationFocus = focus
	if photo then
		Net.Fx:FireClient(player, "Photo", photo)
	end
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
	for i = 1, COUNT do
		battle:SetAttribute("Y" .. i, sectorPos(i).Y)
	end
	task.spawn(function()
		local taken = Survey()
		photo = taken
		Net.Fx:FireAllClients("Photo", taken)
	end)
	task.spawn(function() -- your own army on your maps; never the enemy
		while task.wait(0.4) do
			for _, team in { "Red", "Blue" } do
				local at: { number } = {}
				for _, u in Soldiers.Units do
					if u.Alive and u.Team == team then
						table.insert(at, u.Root.Position.X)
						table.insert(at, u.Root.Position.Z)
						table.insert(at, u.Squad)
					end
				end
				local packed = buffer.create(#at * 2)
				for i, n in at do
					buffer.writei16(packed, (i - 1) * 2, math.clamp(n // 1, -32000, 32000))
				end
				for player, t in teams do
					if t == team then
						Net.Mates:FireClient(player, packed)
					end
				end
			end
		end
	end)
	local round = 0
	while true do
		mode = Config.ModeOrder[round % #Config.ModeOrder + 1]
		round += 1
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
		botSeats, lastLife = { Red = {}, Blue = {} }, { Red = {}, Blue = {} }
		table.clear(Bots.orders)
		table.clear(readyAt)
	end
end

return Match
