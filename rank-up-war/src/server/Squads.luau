--!strict
-- Squads: who leads each one, its two fireteams, what its leader has ordered, the objective it is after, and what
-- soldiers call out to each other. The player who has been in a squad longest leads it. A squad without players has no
-- leader: its bots go where the fighting is.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Config = require(ReplicatedStorage.War.Config)
local Rules = require(ReplicatedStorage.War.Rules)
local Campaign = require(script.Parent.Campaign)
local Net = require(script.Parent.Net)
local Posts = require(script.Parent.Posts)
local Progress = require(script.Parent.Progress)
local Soldiers = require(script.Parent.Soldiers)
local Support = require(script.Parent.Support)
local Tanks = require(script.Parent.Tanks)
local Tools = require(script.Parent.Tools)

type Unit = Soldiers.Unit
export type Order = { At: Vector3, Until: number, Who: Unit?, Hold: boolean } -- Who: to follow, At moves with him
-- What a bot does for somebody: go to At, and when it is within Reach of it and has worked for Time seconds, Do.
export type Errand = { For: any, At: Vector3, Reach: number, Time: number, Do: () -> () }
type Goal = { Kind: string, Sector: number, Since: number, By: string } -- see Rules.objective; By: the leader who set it, "" for headquarters
type Need = { Unit: Unit, Kind: string, Until: number, Helper: Unit } -- Kind: into Config.Calls

local Squads = {}
local SIZE = math.max(1, Config.Match.TeamSize // #Config.Squads)
local since: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any -- in this squad
local orders: { [string]: Order } = {} -- by army, squad and fireteam
local goals: { [string]: Goal } = {} -- by army and squad
local needs: { Need } = {}

local function side(p: Player): string
	return (p:GetAttribute("Side") or "") :: string
end
local function toast(p: Player, text: string, good: boolean?)
	Net.Fx:FireClient(p, "Toast", { Text = text, Good = good })
end

----------------------------------------------------------------------------------------------------
-- Who is in which
----------------------------------------------------------------------------------------------------
-- The players in a squad, its leader first.
function Squads.members(team: string, squad: number): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if since[p] and side(p) == team and p:GetAttribute("Squad") == squad then
			table.insert(list, p)
		end
	end
	table.sort(list, function(a: Player, b: Player)
		return since[a] < since[b]
	end)
	return list
end

-- A chat channel for each army and each squad, which the others can't read.
local channels: { [string]: TextChannel } = {}
for team, t in Config.Teams do
	for squad = 0, #Config.Squads do
		local channel = Instance.new("TextChannel")
		channel.Name = t.Name .. (if squad > 0 then " " .. Config.Squads[squad] else "")
		channel.Parent = TextChatService
		channels[team .. squad] = channel
	end
end
local function tune(p: Player)
	local function belongs(key: string): boolean
		return p.Parent ~= nil and (key == side(p) .. 0 or key == side(p) .. tostring(p:GetAttribute("Squad")))
	end
	for key, channel in channels do
		local source: Instance? = nil
		for _, s in channel:GetChildren() do
			if s:IsA("TextSource") and s.UserId == p.UserId then
				source = s
			end
		end
		if source and not belongs(key) then
			source:Destroy()
		elseif not source and belongs(key) then
			task.spawn(function()
				local ok, added: any = pcall(channel.AddUserAsync, channel, p.UserId)
				if ok and added and not belongs(key) then -- changed his mind meanwhile
					added:Destroy()
				end
			end)
		end
	end
end

-- After somebody came or went: leaders and fireteams.
local function settle()
	for team in Config.Teams do
		for squad, name in Config.Squads do
			local list, key = Squads.members(team, squad), "Lead" .. team .. squad
			local leader = list[1]
			local was, is = Net.Battle:GetAttribute(key), if leader then leader.Name else ""
			if was ~= is then
				Net.Battle:SetAttribute(key, is)
				if leader then
					toast(leader, ("You lead %s. Its bots do what you order: hold V. Set the objective on the map: M"):format(name), true)
				end
			end
			for i, p in list do
				local fire = (i - 1) // 2 + 1
				p:SetAttribute("Fire", fire)
				local unit = Soldiers.forPlayer(p)
				if unit then
					unit.Fire = fire
				end
			end
		end
	end
end

function Squads.leads(p: Player): boolean
	return Squads.members(side(p), (p:GetAttribute("Squad") or 0) :: number)[1] == p
end

function Squads.join(p: Player, squad: unknown)
	local unit = Soldiers.forPlayer(p)
	if type(squad) ~= "number" or not Config.Squads[squad] or squad == p:GetAttribute("Squad") or side(p) == "" or (unit and unit.Alive) then
		return
	elseif #Squads.members(side(p), squad) >= SIZE then
		toast(p, Config.Squads[squad] .. " is full")
		return
	end
	p:SetAttribute("Squad", squad)
	since[p] = os.clock()
	settle()
	tune(p)
end

-- Somebody new in an army, or gone from the server (team is nil).
function Squads.enlist(p: Player, team: string?)
	since[p] = nil :: any
	if team then
		local players = {}
		for squad in Config.Squads do
			players[squad] = #Squads.members(team, squad)
		end
		p:SetAttribute("Squad", Rules.squadFor(players, SIZE))
		since[p] = os.clock()
	end
	settle()
	tune(p)
end

----------------------------------------------------------------------------------------------------
-- Orders and calls
----------------------------------------------------------------------------------------------------
function Squads.order(unit: Unit): Order?
	local o = orders[unit.Team .. unit.Squad .. unit.Fire]
	if not o or os.clock() > o.Until or o.Who and not o.Who.Alive then
		return nil
	end
	if o.Who then
		o.At = o.Who.Root.Position
	end
	return o
end

-- The command post a leader has sent this soldier's squad to.
function Squads.post(unit: Unit): number?
	local g = goals[unit.Team .. unit.Squad]
	return if g and g.By ~= "" and (g.Kind == "Blow" or g.Kind == "Mend") then g.Sector else nil
end

local function helper(unit: Unit, fighter: string): Unit?
	local best, bestAt = nil, Config.Help.Near
	for _, u in Soldiers.Units do
		local d = (u.Root.Position - unit.Root.Position).Magnitude
		if u.Alive and not u.Player and u.Team == unit.Team and u.Fighter == fighter and d < bestAt then
			best, bestAt = u, d
		end
	end
	return best
end

-- "Mark" is the short tap: the enemy he looks at, or else the place.
local calledAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
function Squads.call(player: Player, unit: Unit, what: unknown, dir: unknown)
	if type(what) ~= "string" or (what ~= "Mark" and not Config.Calls[what]) or os.clock() < (calledAt[player] or 0) then
		return
	end
	local kind, at, enemy = what, unit.Root.Position, false
	if kind == "Mark" or Config.Calls[kind].Aims then
		if not Rules.finite(dir) or math.abs((dir :: Vector3).Magnitude - 1) > 0.01 then
			return
		end
		local params = RaycastParams.new()
		local drone = Support.drone(unit)
		params.FilterDescendantsInstances = { unit.Model :: Instance, unit.Riding or drone or unit.Model } -- no gaps: a list ends at the first nil
		local from = if drone then drone:GetPivot().Position else unit.Head.Position + Vector3.new(0, if Soldiers.inside(unit) then 4 else 0, 0) -- through the sights on the roof
		local hit = workspace:Raycast(from, (dir :: Vector3) * Config.Mark.Range, params)
		if not hit then
			return
		end
		at = hit.Position
		local lasts = Config.Fighters[unit.Fighter].Spots or Config.Spots
		local seen, vehicle = Soldiers.of(hit.Instance), hit.Instance:FindFirstAncestorOfClass("Model")
		while vehicle and vehicle:GetAttribute("Side") == nil do
			vehicle = vehicle:FindFirstAncestorOfClass("Model")
		end
		if seen and seen.Alive and seen.Team ~= unit.Team then
			enemy = true
			Soldiers.spot(seen, unit, lasts)
		elseif vehicle and vehicle:GetAttribute("Side") ~= unit.Team and (vehicle:GetAttribute("Health") or 0) :: number > 0 then
			enemy = true
			vehicle:SetAttribute("Seen", workspace:GetServerTimeNow() + lasts)
		end
		kind = if kind ~= "Mark" then kind elseif enemy then "Enemy" else "Go"
		Tanks.order(unit, at)
	end
	local call, leads = Config.Calls[kind], Squads.leads(player)
	if call.Fire and not leads then
		return
	end
	calledAt[player] = os.clock() + Config.Mark.Every
	if call.Sign then
		Soldiers.sign(unit, call.Sign)
	end
	if call.Order and leads then
		for fire = 1, 2 do
			if (call.Fire or fire) == fire then
				orders[unit.Team .. unit.Squad .. fire] = { At = at, Until = os.clock() + call.Lasts, Who = if call.Aims then nil else unit, Hold = kind == "Hold" }
			end
		end
	end
	if call.Needs then
		for i = #needs, 1, -1 do
			if needs[i].Unit == unit or not needs[i].Unit.Alive then
				table.remove(needs, i)
			end
		end
		local help = helper(unit, call.Needs)
		if help then
			table.insert(needs, { Unit = unit, Kind = kind, Until = os.clock() + call.Lasts, Helper = help })
			toast(player, ("%s is coming"):format(help.Name), true)
		end
	end
	for _, p in Players:GetPlayers() do
		local other = Soldiers.forPlayer(p)
		local near = call.Needs ~= nil and other ~= nil and (other.Root.Position - unit.Root.Position).Magnitude < Config.Help.Hears
		if side(p) == unit.Team and (near or p:GetAttribute("Squad") == unit.Squad) then
			Net.Fx:FireClient(p, "Call", { Kind = kind, By = unit.Name, At = at, Squad = unit.Squad })
		end
	end
end

-- What this bot has to do for somebody now, if anything: pick up the fallen, answer a call, and an engineer sees to
-- broken vehicles near him.
local taken: { [any]: Unit } = setmetatable({}, { __mode = "k" }) :: any -- one engineer to a vehicle
function Squads.errand(bot: Unit): Errand?
	local fallen = Support.fallen(bot)
	if fallen then
		local torso = (fallen.Model:FindFirstChild("UpperTorso") or fallen.Root) :: BasePart
		return { For = fallen, At = torso.Position, Reach = Config.Revive.Reach - 2, Time = Rules.work(Config, bot.Fighter, "Revive", Config.Revive.Time), Do = function()
			Support.revive(fallen, bot)
		end }
	end
	local around: Vector3?, asked: Need? = nil, nil
	for i = #needs, 1, -1 do
		local n = needs[i]
		if not n.Unit.Alive or os.clock() > n.Until then
			table.remove(needs, i)
		elseif n.Helper == bot then
			asked, around = n, n.Unit.Root.Position
		end
	end
	local function met()
		local i = asked and table.find(needs, asked)
		if i then
			table.remove(needs, i)
		end
	end
	if asked and asked.Kind == "Medic" then
		local who = asked.Unit
		return { For = who, At = who.Root.Position, Reach = Config.Treat.Reach - 3, Time = Config.Treat.Time, Do = function()
			met()
			if who.Alive and who.Player then
				who.Humanoid.Health = math.min(Config.Health.Max, who.Humanoid.Health + Config.Treat.Heal)
				toast(who.Player, bot.Name .. " treated you", true)
			end
		end }
	elseif asked and asked.Kind == "Ammo" then
		local who = asked.Unit
		return { For = who, At = who.Root.Position, Reach = 12, Time = 1, Do = function()
			met()
			if Tools.supply(bot, bot.Root.CFrame.LookVector) and who.Player then
				toast(who.Player, bot.Name .. " put down ammunition beside you", true)
			end
		end }
	elseif bot.Fighter == "Shotgun" then
		local tank = Tanks.broken(bot, around or bot.Root.Position, Config.Help.Damaged)
		if tank and (taken[tank] == nil or taken[tank] == bot or not taken[tank].Alive) then
			taken[tank] = bot
			return { For = tank, At = tank.Repair.Parent and (tank.Repair.Parent :: Attachment).WorldPosition or tank.Body.Position, Reach = 9, Time = Rules.work(Config, bot.Fighter, "Repair", Config.Repair.Outside), Do = function()
				Tanks.mend(tank, bot)
				if not tank.Repair.Enabled then
					met()
				end
			end }
		end
	end
	return nil
end

----------------------------------------------------------------------------------------------------
-- Objectives
----------------------------------------------------------------------------------------------------
local function set(key: string, kind: string, sector: number, by: string)
	goals[key] = { Kind = kind, Sector = sector, Since = os.clock(), By = by }
	Net.Battle:SetAttribute("Goal" .. key, ("%s %d %s"):format(kind, sector, by))
end

-- A leader picked a sector on the map.
function Squads.aim(p: Player, sector: unknown)
	if type(sector) ~= "number" or not Config.Sectors[sector] or not Squads.leads(p) then
		return
	end
	local key = side(p) .. p:GetAttribute("Squad") :: number
	local kind = Rules.objective(Campaign.Owner, Campaign.Active, Posts.Up, side(p), sector)
	local now = goals[key]
	if not kind then
		toast(p, "Nothing for your squad to do at " .. Config.Sectors[sector].Name .. " now")
	elseif not (now and now.Kind == kind and now.Sector == sector and now.By == p.Name) then
		set(key, kind, sector, p.Name)
	end
end

-- Once a second.
function Squads.step()
	for team in Config.Teams do
		for squad in Config.Squads do
			local key = team .. squad
			local g = goals[key]
			local over = if g then Rules.done(Campaign.Owner, Campaign.Active, Posts.Up, team, g.Kind, g.Sector) else false
			if g and over and os.clock() - g.Since > Config.Objective.Since then
				local s = Config.Sectors[g.Sector]
				for _, p in Squads.members(team, squad) do
					local unit = Soldiers.forPlayer(p)
					if unit and unit.Alive and ((unit.Root.Position - Vector3.new(s.X, unit.Root.Position.Y, s.Z)).Magnitude < Config.Objective.Near) then
						Progress.count(p, "Objectives")
						Progress.addXp(p, Config.Xp.Objective)
						Net.Fx:FireClient(p, "Pay", { Text = Config.Squads[squad] .. ": OBJECTIVE DONE", Coins = Progress.pay(p, Config.Coins.Objective) })
					end
				end
			end
			if not g or over ~= nil or g.By == "" then
				local kind, sector = Rules.mission(Campaign.Owner, Campaign.Active, Posts.Up, team, squad)
				if not g or over ~= nil or g.Kind ~= kind or g.Sector ~= sector then
					set(key, kind, sector, "")
				end
			end
		end
	end
end

-- What a squad's players see of it: everybody in it, where he belongs and how he is. Twice a second.
function Squads.report()
	for team in Config.Teams do
		for squad in Config.Squads do
			local list = Squads.members(team, squad)
			if #list == 0 then
				continue
			end
			local rows = {}
			for _, u in Soldiers.Units do
				local down = not u.Alive and os.clock() < u.DownUntil
				if u.Team == team and u.Squad == squad and (u.Alive or down) then
					table.insert(rows, { u.Name, u.Fire, u.Fighter, if down then -1 else math.ceil(u.Humanoid.Health), if u.Player == list[1] then 1 else 0 })
				end
			end
			table.sort(rows, function(a: any, b: any)
				return if a[2] ~= b[2] then a[2] < b[2] elseif a[5] ~= b[5] then a[5] > b[5] else a[1] < b[1]
			end)
			for _, p in list do
				Net.Squad:FireClient(p, rows)
			end
		end
	end
end

return Squads
