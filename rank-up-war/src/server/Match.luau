--!strict
-- The war: which army every player is in, where soldiers deploy, and the front, which moves from sector to
-- sector for as long as the server runs. Campaign holds what is saved of it, Posts the command posts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)
local Models = require(ReplicatedStorage.War.Models)
local Rules = require(ReplicatedStorage.War.Rules)
local Base = require(script.Parent.Base)
local Bots = require(script.Parent.Bots)
local Calendar = require(script.Parent.Calendar)
local Campaign = require(script.Parent.Campaign)
local Combat = require(script.Parent.Combat)
local Command = require(script.Parent.Command)
local Net = require(script.Parent.Net)
local Posts = require(script.Parent.Posts)
local Profile = require(script.Parent.Profile)
local Progress = require(script.Parent.Progress)
local Sky = require(script.Parent.Sky)
local Soldiers = require(script.Parent.Soldiers)
local Squads = require(script.Parent.Squads)
local Support = require(script.Parent.Support)
local Survey = require(script.Parent.Survey)
local Tanks = require(script.Parent.Tanks)
local WorldBuilder = require(script.Parent.WorldBuilder)

type Unit = Soldiers.Unit

local Match = {}
local battle = Net.Battle
local COUNT = #Config.Sectors
local progress = 0 -- in the sector being fought over: -1 Red has it, 1 Blue has it
local hot: { boolean } = {} -- enemies of the owner are standing on it
local photo: buffer? = nil
local teams: { [Player]: string } = {} -- nobody is in an army before choosing one
local switchAt: { [Player]: number } = {}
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
	local active = Campaign.Active
	Bots.goals = { { Sector = active, At = sectorPos(active), Owner = Campaign.Owner[active], Hot = hot[active] == true } }
	for team, step in { Red = 1, Blue = -1 } :: { [string]: number } do -- its enemies come from the next sector, or from their headquarters
		Bots.ahead[team] = if Config.Sectors[active + step] then sectorPos(active + step) else Bots.goals[1].At + Vector3.new(160 * step, 0, 0)
	end
	Bots.scout(Bots.goals[1])
	Tanks.objective = Bots.goals[1].At
	focus.Position = Tanks.objective + Vector3.new(0, 45, 0)
	battle:SetAttribute("Active", active)
	for team, won in Campaign.Won do
		battle:SetAttribute("Won" .. team, won)
	end
	for i, team in Campaign.Owner do
		battle:SetAttribute("Live" .. i, i == active)
		battle:SetAttribute("Progress" .. i, if i == active then progress elseif team == "Red" then -1 else 1)
		battle:SetAttribute("Owner" .. i, team)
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

-- Why nobody can deploy to a sector now; nil when they can.
local function closed(team: string, i: number): string?
	return if Campaign.Owner[i] ~= team then "is not yours" elseif hot[i] then "is under attack" elseif not Posts.Up[i] then "has no working command post" else nil
end

local function atSector(team: string, i: number): CFrame?
	local s = Config.Sectors[i]
	for _ = 1, 30 do
		local r, a = 12 + math.random() * (Config.Match.CaptureRadius - 14), math.random() * math.pi * 2
		local hit = Combat.land(Vector3.new(s.X + math.cos(a) * r, 220, s.Z + math.sin(a) * r), 400)
		if hit and hit.Instance == workspace.Terrain and hit.Normal.Y > 0.8 and clear(hit.Position, team, Config.Match.Safe) then
			local at = hit.Position + Vector3.new(0, 4, 0)
			return CFrame.lookAt(at, at + Vector3.new(if team == "Red" then 1 else -1, 0, 0))
		end
	end
	return nil
end

-- Headquarters: the tents beside the depot. nil when the enemy is standing in them.
local function atBase(team: string): CFrame?
	local b, sign = Config.Base, if team == "Red" then 1 else -1
	for _ = 1, 30 do
		local r, a = math.sqrt(math.random()) * b.Radius, math.random() * math.pi * 2
		local hit = Combat.land(Vector3.new((b.X + math.cos(a) * r) * sign, 220, (b.Z + math.sin(a) * r) * sign), 400)
		if hit and hit.Instance == workspace.Terrain and clear(hit.Position, team, Config.Match.Safe) then
			local at = hit.Position + Vector3.new(0, 4, 0)
			return CFrame.lookAt(at, Vector3.new(b.Depot.X * sign, at.Y, b.Depot.Z * sign)) -- facing the vehicles
		end
	end
	return nil
end

-- The airfield behind the hills.
local function atField(team: string): CFrame
	local f, sign = Config.Field, if team == "Red" then 1 else -1
	local at = Vector3.new(f.X + f.Deploy[1] + math.random() * 30, f.Y + 4, f.Z + f.Deploy[2] + math.random() * 16) * Vector3.new(sign, 1, sign)
	return CFrame.lookAlong(at, Vector3.new(0, 0, -sign))
end

-- Reinforcements arrive on foot from their own side, well behind the fighting and off the roofs.
local function spawnPoint(team: string): CFrame
	local at = Campaign.Active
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
		local hit = Combat.land(p, 400)
		if hit and hit.Instance == workspace.Terrain and hit.Normal.Y > 0.8 then
			best = hit.Position + Vector3.new(0, 4, 0)
			if clear(best, team, 90) then
				break
			end
		end
	end
	return CFrame.lookAt(best, Vector3.new(here.X, best.Y, here.Z))
end

Tanks.rear = function(team: string): Vector3
	return spawnPoint(team).Position
end
-- Vehicles stand in front of the depot, facing the gate, and cost supplies.
Tanks.place = function(team: string, kind: string): CFrame
	local d, sign = Config.Base.Depot, if team == "Red" then 1 else -1
	local f = Config.Field
	if f.Spots[kind] then -- at the beginning of its runway
		return CFrame.lookAlong(Vector3.new((f.X + f.Spots[kind][1]) * sign, f.Y, (f.Z + f.Spots[kind][2]) * sign), Vector3.new(sign, 0, 0))
	end
	local spot = (d :: any)[kind]
	local x, z = (d.X + spot[1]) * sign, spot[2] * sign
	local hit = workspace:Raycast(Vector3.new(x, 220, z), Vector3.new(0, -400, 0), Combat.Cover)
	return CFrame.lookAlong(Vector3.new(x, if hit then hit.Position.Y else 20, z), Vector3.new(0, 0, -sign))
end
Tanks.buy = function(team: string, kind: string): boolean
	local cost = Calendar.cost(kind)
	if Campaign.Stock[team] < cost then
		return false
	end
	Campaign.Stock[team] -= cost
	return true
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

-- He belongs to a fireteam of his squad as well.
local function enrol(unit: Unit, fire: number): Unit
	unit.Fire = fire
	return unit
end

-- Standing at his armoury with nobody shooting at him, he can change what he is and where he goes.
local function atArmoury(unit: Unit): boolean
	return unit.Alive and not unit.Riding and not unit.Chute and Combat.pressed(unit) < 0.05 and Base.at(unit, "Armoury", Config.Armoury.Reach)
end

-- His body as he wants it now, from what is saved.
local function body(player: Player, team: string, at: CFrame): Unit
	local saved = Profile.get(player)
	local fighter = if saved then saved.Primary else "Rifle"
	return enrol(Soldiers.spawn(player.Name, team, player, fighter, at, squadOf(player), if saved then Progress.setup(saved) else nil, if saved then Progress.look(saved, team, fighter) else nil), (player:GetAttribute("Fire") or 1) :: number)
end

-- From the counter of the armoury: a new kit without leaving the field, or only a full load when nothing was changed.
local refitAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local function refit(player: Player)
	local team, old, saved = teams[player], Soldiers.forPlayer(player), Profile.get(player)
	if not (team and old and saved and Combat.Live and atArmoury(old)) then
		return
	end
	if old.Fighter == saved.Primary and Rules.same(old.Setup, Progress.setup(saved)) and Rules.same(old.Look, Progress.look(saved, team, saved.Primary)) and old.Model:GetAttribute("Finish") == player:GetAttribute("Skin") then
		if Support.resupply(player, false) then
			Net.Fx:FireClient(player, "Toast", { Text = "Filled up", Good = true })
		end
		return
	end
	local wait = (refitAt[player] or 0) - os.clock()
	if wait > 0 then
		Net.Fx:FireClient(player, "Toast", { Text = ("The armourer needs another %d s"):format(math.ceil(wait)) })
		return
	end
	refitAt[player] = os.clock() + Config.Armoury.Every
	local fresh = body(player, team, old.Root.CFrame)
	fresh.Stats, fresh.SafeUntil = old.Stats, 0
	fresh.Model:SetAttribute("SafeUntil", 0)
	fresh.Humanoid.Health = old.Humanoid.Health -- no bandages here
	Soldiers.remove(old)
end

local function deploy(player: Player, where: unknown)
	local team = teams[player]
	local old = Soldiers.forPlayer(player)
	if not (team and Combat.Live) or (old and old.Alive and not atArmoury(old)) or os.clock() < (readyAt[player] or 0) then
		return
	end
	local from = if old and old.Alive then old else nil
	local at: CFrame? = nil
	local why, board = nil, nil :: ((Unit) -> ())?
	if where == -2 then
		at, why = atBase(team), "The enemy is at headquarters"
	elseif where == -3 then
		at = if Models.hasVehicle(team, "Plane") or Models.hasVehicle(team, "Fighter") then atField(team) else nil
	elseif where == -1 then
		at, why = atSquad(player, team), "Nobody in your squad is in a safe place"
		if not at then -- or they are on their way in a vehicle that has room
			local by
			by, board = Tanks.seat(team, squadOf(player))
			at = if by then CFrame.new(by + Vector3.new(0, 12, 0)) else nil
		end
	elseif type(where) == "number" and Config.Sectors[where] then
		local no = closed(team, where)
		at, why = if no then nil else atSector(team, where), Config.Sectors[where].Name .. " " .. (no or "is under attack")
	end
	if why and not at then
		Net.Fx:FireClient(player, "Toast", { Text = why .. ". You came in from the rear" })
	end
	local spot = at or spawnPoint(team)
	pcall(function()
		player:RequestStreamAroundAsync(spot.Position, 4)
	end)
	old = Soldiers.forPlayer(player)
	if player.Parent and Combat.Live and not (old and old.Alive and (old ~= from or not atArmoury(old))) then
		player.ReplicationFocus = nil
		if old and not from then
			Support.tooLate(old)
		end
		local unit = body(player, team, spot)
		if from then
			Soldiers.remove(from)
			readyAt[player] = os.clock() + Config.Armoury.Every -- or he could jump from place to place
		end
		Progress.funnel(player, 3, "Deployed")
		Net.Fx:FireClient(player, "Deployed")
		if board and at then
			unit.Root.Anchored = true -- in the air over the vehicle, until his own machine is ready for him to sit down
			task.wait(1)
			unit.Root.Anchored = false
			board(unit)
		end
	end
end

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
	local window = Support.fell(unit)
	local p, wait = unit.Player, Rules.respawn(Config.Match.RespawnTime, Config.War.Stretch, Rules.held(Campaign.Owner, unit.Team))
	if p then
		stat(p, "Deaths")
		task.delay(window, function()
			if p.Parent and (Soldiers.forPlayer(p) or unit) == unit then
				p.ReplicationFocus = focus
			end
		end)
		readyAt[p] = os.clock() + wait
		Net.Fx:FireClient(p, "Down", { By = if by then by.Name else nil, Team = if by then by.Team else nil, Wait = wait, Window = window, Killer = if by and by ~= unit then by.Model else nil })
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
		return enrol(Soldiers.spawn(p.Name, unit.Team, p, unit.Fighter, at, unit.Squad, unit.Setup, unit.Look), unit.Fire)
	end
	local seats = botSeats[unit.Team]
	for i, seat in seats do
		if seat == unit or type(seat) == "number" then
			local fresh = enrol(Soldiers.spawn(unit.Name, unit.Team, nil, unit.Fighter, at, unit.Squad, unit.Setup, unit.Look, unit), unit.Fire)
			seats[i], lastLife[unit.Team][i] = fresh, fresh
			task.spawn(Bots.run, fresh)
			return fresh
		end
	end
	return nil
end

Support.back = back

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
local function fighting(team: string, squad: number): number
	local n = 0
	for player, t in teams do
		local unit = Soldiers.forPlayer(player)
		if t == team and squadOf(player) == squad and ((unit and unit.Alive) or os.clock() < (readyAt[player] or 0) + 12) then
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
		local seats, count = botSeats[team], {}
		for squad in Config.Squads do
			count[squad] = fighting(team, squad)
		end
		for i = 1, Config.Match.TeamSize do
			local squad, place = (i - 1) % #Config.Squads + 1, (i - 1) // #Config.Squads + 1 -- players have the first places
			local seat = seats[i]
			if type(seat) == "table" and not seat.Alive then
				seat = now + Rules.respawn(Config.Match.RespawnTime, Config.War.Stretch, Rules.held(Campaign.Owner, team)) + math.random() * 5
				seats[i] = seat
			end
			if place <= count[squad] then
				if type(seat) == "table" then
					Soldiers.remove(seat) -- a human took the place
				end
				seats[i] = nil
			elseif seat == nil or (type(seat) == "number" and now >= seat) then
				local last = lastLife[team][i] -- the same fighter every life, so that the body can be used again
				local list = Config.Places[squad]
				local unit = enrol(Soldiers.spawn(Bots.name(i * 2 - (if team == "Red" then 1 else 0)), team, nil, list[(place - 1) % #list + 1], spawnPoint(team), squad, nil, nil, last), (place - 1) // 2 + 1)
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
		if u.Alive and not u.Post then -- guards keep the gate, not the sector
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

local function reward(units: { Unit }, team: string, text: string)
	for _, u in units do
		local p = u.Player
		if u.Team == team and p and p.Parent then
			Progress.count(p, "Captures")
			Campaign.score(team, 1)
			local paid = Progress.pay(p, Config.Coins.Capture)
			Progress.addXp(p, Config.Xp.Capture)
			Net.Fx:FireClient(p, "Pay", { Text = text, Coins = paid })
		end
	end
end

-- An operation is won when an army has every sector. It counts once: the front has to come back to the middle
-- before the next one. The beaten army still has its base, gets reinforcements and comes at it again.
local begun = true
local function operation(by: string)
	Campaign.win(by)
	begun = false
	local other = if by == "Red" then "Blue" else "Red"
	Campaign.Stock[other] = math.max(Campaign.Stock[other], Config.War.Start)
	for player, team in teams do
		local won = team == by
		Progress.count(player, "Operations")
		if won then
			Progress.count(player, "Wins")
			Campaign.score(team, Config.Contest.Operation)
		end
		local paid = Progress.pay(player, if won then Config.Coins.Win else Config.Coins.Loss)
		Progress.addXp(player, if won then Config.Xp.Win else Config.Xp.Loss)
		Net.Fx:FireClient(player, "Operation", { By = by, Won = won, Coins = paid })
	end
	task.spawn(Campaign.save)
end

-- The sector being fought over has fallen, and the front moves on.
local function taken(by: string, there: { Unit })
	local i = Campaign.Active
	local held = Campaign.Owner[i] == by -- driven off, and the front goes back the other way
	reward(there, by, if held then "SECTOR HELD" else "SECTOR SECURED")
	if not held then
		Campaign.Owner[i] = by
		Posts.taken(i)
	end
	local nxt, winner = Rules.advance(i, by, COUNT)
	if nxt then
		Campaign.Active, progress = nxt, 0 -- even: a head start for the defenders made the front flip straight back
		begun = begun or nxt == (COUNT + 1) // 2
	else
		progress = if by == "Red" then -1 else 1
	end
	Net.Fx:FireAllClients("Sector", { Index = i, Team = by, Held = held, Red = Rules.held(Campaign.Owner, "Red"), Blue = Rules.held(Campaign.Owner, "Blue"), Next = nxt })
	if winner and begun then
		operation(winner)
	end
end

local alarm: { [number]: number } = {} -- when a sector's owner may be warned again
local function watch() -- who stands where, in every sector
	for i, team in Campaign.Owner do
		local red, blue = onSector(i)
		local now = (team == "Red" and blue > 0) or (team == "Blue" and red > 0)
		battle:SetAttribute("Push" .. i, math.clamp(blue - red, -3, 3))
		if now ~= (hot[i] == true) then
			hot[i] = now
			publish()
			if now and os.clock() > (alarm[i] or 0) then
				Posts.tell(team, "The enemy is at " .. Config.Sectors[i].Name, false, ("Enemy at %s. Hold that position."):format(Config.Sectors[i].Say), 3)
			end
			alarm[i] = os.clock() + 60 -- one warning for each attack
		end
	end
end

local short: { [string]: boolean } = {}
local function supply(dt: number)
	for team, had in Campaign.Stock do
		local now = math.min(Config.War.Most, had + Rules.supplies(Campaign.Owner, Posts.Up, Config.Sectors, team, Config.War.Reserve, dt))
		Campaign.Stock[team] = now
		battle:SetAttribute("Stock" .. team, now // 1)
		if (now < Config.War.Low) ~= (short[team] == true) and (now < Config.War.Low or now > Config.War.Low * 1.5) then
			short[team] = now < Config.War.Low
			if short[team] then
				Posts.tell(team, "Supplies are low. Hold more sectors and keep their command posts working, or there will be no vehicles", false, "Supplies are running low. Keep the command posts working.", 2)
			end
		end
	end
end

-- Pay for time at the front, for everyone who did something there since the last time.
local seen: { [Player]: { Xp: number, Next: number } } = setmetatable({}, { __mode = "k" }) :: any
local function service()
	for player, team in teams do
		local saved = Profile.get(player)
		if saved then
			local s = seen[player] or { Xp = saved.Xp, Next = os.clock() + Config.War.PayEvery }
			seen[player] = s
			if os.clock() >= s.Next then
				if saved.Xp > s.Xp then
					local held = Rules.held(Campaign.Owner, team)
					local unit, minutes = Soldiers.forPlayer(player), Config.War.PayEvery // 60
					Progress.count(player, "Minutes", minutes)
					Progress.note(player, "Minutes." .. (if unit then unit.Fighter else saved.Primary), minutes)
					Net.Fx:FireClient(player, "Pay", { Text = ("SERVICE PAY, %d SECTORS HELD"):format(held), Coins = Progress.pay(player, Config.War.Pay + Config.War.PaySector * held) })
					Progress.addXp(player, Config.Xp.Service)
				end
				s.Xp, s.Next = saved.Xp, os.clock() + Config.War.PayEvery
			end
		end
	end
end

local function war()
	local w = Config.War
	battle:SetAttribute("Opens", workspace:GetServerTimeNow() + w.Regroup)
	begun = math.max(Rules.held(Campaign.Owner, "Red"), Rules.held(Campaign.Owner, "Blue")) < COUNT -- not when the last server saved a finished operation
	publish()
	Combat.Live = true
	battle:SetAttribute("Phase", "Live")
	task.spawn(Tanks.run)
	task.spawn(Base.run)
	task.spawn(Command.run)
	local opens, second = os.clock() + w.Regroup, 0
	while true do
		local dt = task.wait(0.25)
		fillBots()
		watch()
		second += dt
		if second >= 1 then
			supply(second)
			Posts.step()
			Squads.step()
			service()
			second = 0
		end
		if os.clock() < opens then
			continue
		end
		local i = Campaign.Active
		local red, blue, there = onSector(i)
		local pace = Rules.rally(w.Rally, Rules.held(Campaign.Owner, if red > blue then "Red" else "Blue"))
		local before = progress
		progress = Rules.capture(before, red, blue, dt, w.CaptureTime / pace)
		if progress ~= before then
			battle:SetAttribute("Progress" .. i, progress)
		end
		local by = if progress <= -1 then "Red" elseif progress >= 1 then "Blue" else nil
		if by and (Campaign.Owner[i] ~= by or Rules.advance(i, by, COUNT)) then -- not again and again where the map ends
			taken(by, there)
			publish()
			opens = os.clock() + w.Regroup
			battle:SetAttribute("Opens", workspace:GetServerTimeNow() + w.Regroup)
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Armies
----------------------------------------------------------------------------------------------------
local function counted()
	for _, team in { "Red", "Blue" } do
		battle:SetAttribute("Players" .. team, humans(team))
	end
end

local function enlist(player: Player, team: string)
	teams[player] = team
	switchAt[player] = os.clock() + Config.War.Switch
	readyAt[player] = 0
	player:SetAttribute("Side", team)
	Squads.enlist(player, team)
	counted()
end

-- From the choice of an army in the menu.
local function choose(player: Player, team: unknown)
	local unit, saved = Soldiers.forPlayer(player), Profile.get(player)
	if type(team) ~= "string" or not Config.Teams[team] or teams[player] == team or (unit and unit.Alive) or not saved then
		return
	end
	local wait = if teams[player] then (switchAt[player] or 0) - os.clock() else 0
	if wait > 0 then
		Net.Fx:FireClient(player, "Toast", { Text = ("You can change armies in %d minutes"):format(math.ceil(wait / 60)) })
		return
	end
	local other = if team == "Red" then "Blue" else "Red"
	if not Rules.mayJoin(humans(team), humans(other) - (if teams[player] then 1 else 0), Config.Match.TeamSize) then
		Net.Fx:FireClient(player, "Toast", { Text = "The " .. Config.Teams[team].Name .. " has enough soldiers here. The " .. Config.Teams[other].Name .. " needs you" })
		return
	end
	if unit then
		Support.tooLate(unit)
	end
	saved.Army = team
	enlist(player, team)
	Progress.push(player)
	Progress.funnel(player, 2, "Enlisted")
end

Net.Combat.OnServerEvent:Connect(function(player: Player, name: unknown, where: unknown, dir: unknown)
	local unit = Soldiers.forPlayer(player)
	if name == "Squad" then
		Squads.join(player, where)
	elseif name == "Goal" then
		Squads.aim(player, where)
	elseif name == "Enlist" then
		choose(player, where)
	elseif name == "Call" and unit and unit.Alive and Combat.Live then
		Squads.call(player, unit, where, dir)
	elseif name == "Request" and unit and unit.Alive and Combat.Live then
		Command.request(player, unit, where, dir)
	end
	if name == "Deploy" then
		deploy(player, where)
	elseif name == "Refit" then
		refit(player)
	elseif unit and not unit.Alive and name == "Medic" then
		Support.call(unit)
	elseif unit and not unit.Alive and name == "GiveUp" then
		Support.tooLate(unit)
		player.ReplicationFocus = focus
	end
end)

-- Back in the army he chose before, or the other one for now if that one has too many here.
function Match.join(player: Player)
	local saved = Profile.get(player)
	local mine = if saved then saved.Army else ""
	if Config.Teams[mine] then
		local other = if mine == "Red" then "Blue" else "Red"
		if Rules.mayJoin(humans(mine), humans(other), Config.Match.TeamSize) then
			enlist(player, mine)
		else
			enlist(player, other)
			switchAt[player] = 0
			Net.Fx:FireClient(player, "Toast", { Text = "The " .. Config.Teams[mine].Name .. " has enough soldiers here. On this front you fight for the " .. Config.Teams[other].Name })
		end
	else
		player:SetAttribute("Side", "") -- the menu asks
	end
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
	teams[player], readyAt[player], switchAt[player] = nil, nil, nil
	Squads.enlist(player, nil)
	counted()
end

function Match.run()
	if not workspace:FindFirstChild("Map") then
		WorldBuilder.build(workspace, workspace.Terrain, ReplicatedStorage:FindFirstChild("Assets"))
	end
	Support.supplies()
	Campaign.load()
	Calendar.run() -- before anybody takes a picture of the ground
	Posts.start(workspace:WaitForChild("Map"))
	Base.start(workspace:WaitForChild("Map"))
	Command.start(workspace:WaitForChild("Map"))
	task.spawn(Sky.run)
	for i = 1, COUNT do
		battle:SetAttribute("Y" .. i, sectorPos(i).Y)
	end
	task.spawn(function()
		local taken = Survey()
		photo = taken
		Net.Fx:FireAllClients("Photo", taken)
	end)
	task.spawn(function() -- your own army on your maps, and of the enemy only those somebody has in sight
		while task.wait(0.4) do
			Squads.report()
			for _, team in { "Red", "Blue" } do
				local at: { number } = {}
				for _, u in Soldiers.Units do
					if u.Alive and u.Team == team then
						table.insert(at, u.Root.Position.X)
						table.insert(at, u.Root.Position.Z)
						table.insert(at, u.Squad)
					elseif u.Alive and u.Seen and u.Seen.Until > os.clock() and u.Seen.By.Team == team then
						table.insert(at, u.Root.Position.X)
						table.insert(at, u.Root.Position.Z)
						table.insert(at, 0)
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
	war()
end

return Match
