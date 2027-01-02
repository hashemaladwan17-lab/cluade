--!strict
-- Headquarters, where there is more to do than fight: the armoury, the command radio, guards and their gate, the inspection
-- of vehicles, and supplies that transport trucks take to the front. WorldBuilder leaves a mark on the map for each (Map.Spots).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)
local Pose = require(ReplicatedStorage.War.Pose)
local Rules = require(ReplicatedStorage.War.Rules)
local Bots = require(script.Parent.Bots)
local Campaign = require(script.Parent.Campaign)
local Combat = require(script.Parent.Combat)
local Net = require(script.Parent.Net)
local Posts = require(script.Parent.Posts)
local Progress = require(script.Parent.Progress)
local Soldiers = require(script.Parent.Soldiers)
local Support = require(script.Parent.Support)
local Tanks = require(script.Parent.Tanks)

type Unit = Soldiers.Unit
type Tank = Tanks.Tank

local V = Vector3.new
local Base = {}
local spots: { [string]: { BasePart } } = {}
local TICK = 0.5

local function army(at: Vector3): string -- whose half of the valley that is
	return if at.X < 0 then "Red" else "Blue"
end
local function home(team: string): number -- the sector its headquarters are in
	return if team == "Red" then 1 else #Config.Sectors
end

-- Is he at one of his own army's marks of that name?
function Base.at(unit: Unit, name: string, reach: number): boolean
	for _, s in spots[name] or {} do
		if army(s.Position) == unit.Team and (s.Position - unit.Root.Position).Magnitude < reach then
			return true
		end
	end
	return false
end

local function say(player: Player, text: string, good: boolean?)
	Net.Fx:FireClient(player, "Toast", { Text = text, Good = good })
end

----------------------------------------------------------------------------------------------------
-- Command answers on the radio: how the war stands
----------------------------------------------------------------------------------------------------
local askAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

-- Two sentences for the eye, the same with spoken names for the ear.
function Base.report(team: string): (string, string)
	local at, seen = Campaign.Active, 0
	local here = Config.Sectors[at]
	for _, u in Soldiers.Units do
		local known = u.Seen
		if u.Alive and u.Team ~= team and known and known.Until > os.clock() and known.By.Team == team and ((u.Root.Position - V(here.X, u.Root.Position.Y, here.Z)) * V(1, 0, 1)).Magnitude < 200 then
			seen += 1
		end
	end
	local held, ready = Rules.held(Campaign.Owner, team), {}
	for kind, spec in Config.Vehicles do
		local tank = Tanks.All[team .. kind]
		if tank and not spec.Fixed and not next(tank.Riders) and not tank.Crew and tank.Health > 0 and (tank.Body.Position - tank.Home.Position).Magnitude < 60 then
			table.insert(ready, string.lower(spec.Name))
		end
	end
	table.sort(ready)
	local enemies = if seen == 0 then "no enemy in sight there" else ("%d in sight there"):format(seen)
	local stock = ("%d supplies"):format(Campaign.Stock[team] // 1)
	local waits = if #ready > 0 then "Ready at headquarters: " .. table.concat(ready, ", ") else "No vehicle is ready at headquarters"
	local text = ("We hold %d of %d sectors. The fighting is at %%s, %s. We have %s. %s."):format(held, #Config.Sectors, enemies, stock, waits)
	return text:format(here.Name), text:format(here.Say)
end

local function ask(player: Player)
	local unit = Soldiers.forPlayer(player)
	if not (unit and unit.Alive and Base.at(unit, "Command", 16)) then
		return
	end
	local wait = (askAt[player] or 0) - os.clock()
	if wait > 0 then
		say(player, ("Command is busy. Ask again in %d s"):format(math.ceil(wait)))
		return
	end
	askAt[player] = os.clock() + Config.Report
	local text, aloud = Base.report(unit.Team)
	Net.Fx:FireClient(player, "Toast", { Text = text, Good = true, Say = aloud, Rank = 3, Long = true })
end

----------------------------------------------------------------------------------------------------
-- The guards, and the gate they keep
----------------------------------------------------------------------------------------------------
type Place = { Team: string, At: CFrame, Man: Unit | number } -- the guard, or when the next one comes
local places: { Place } = {}
local gates: { [Model]: { Team: string, At: Vector3 } } = {}
local calledAt: { [string]: number } = {}
local greeted: { [Unit]: number } = setmetatable({}, { __mode = "k" }) :: any

local function nearest(at: Vector3, team: string?): (number, Unit?) -- player on the field
	local best, who = math.huge, nil
	for _, u in Soldiers.Units do
		if u.Player and u.Alive and (team == nil or u.Team == team) then
			local d = (u.Root.Position - at).Magnitude
			if d < best then
				best, who = d, u
			end
		end
	end
	return best, who
end

local function officer(unit: Unit): boolean
	return unit.Player ~= nil and ((unit.Player:GetAttribute("Level") or 1) :: number) >= Config.Guard.Officer
end

local function duty(p: Place, man: Unit)
	local g = Config.Guard
	local eye, foe = man.Head.Position, nil
	for _, u in Soldiers.Units do
		if u.Alive and u.Team ~= p.Team and not Soldiers.inside(u) and (u.Head.Position - eye).Magnitude < g.Sees and Combat.clear(eye, u.Head.Position) and not Combat.smoked(eye, u.Head.Position) then
			Soldiers.spot(u, man, 6)
			foe = u
		end
	end
	if foe then
		if os.clock() > (calledAt[p.Team] or 0) then
			calledAt[p.Team] = os.clock() + g.Calls
			Posts.tell(p.Team, "The guards at headquarters see the enemy on the road", false, "Gate guard to command. Enemy on the road to headquarters.", 2)
		end
		man.Post = p.At
		return
	end
	local d, who = nearest(man.Root.Position, p.Team)
	local back = man.Post
	if who and d < 13 and not who.Riding and officer(who) and os.clock() > (greeted[who] or 0) and back then
		greeted[who] = os.clock() + g.Salute
		man.Post = CFrame.lookAt(p.At.Position, who.Root.Position * V(1, 0, 1) + V(0, p.At.Y, 0)) -- he turns to him first
		task.delay(0.5, Soldiers.sign, man, "Salute")
		task.delay(3.2, function()
			man.Post = p.At
		end)
	end
end

local function guards()
	local g = Config.Guard
	for i, p in places do
		local man = p.Man
		local near = nearest(p.At.Position)
		local wanted = Campaign.Owner[home(p.Team)] == p.Team
		if type(man) == "table" then
			if not man.Alive then
				p.Man = os.clock() + g.Back
			elseif not wanted or near > g.Far then
				Soldiers.remove(man)
				p.Man = 0
			else
				duty(p, man)
			end
		elseif wanted and near < g.Near and near > g.Unseen and os.clock() > man then
			local fresh = Soldiers.spawn(Bots.name(i * 5 + 1), p.Team, nil, "Rifle", p.At + V(0, 3.4, 0), g.Squad)
			fresh.Post = p.At
			p.Man = fresh
			task.spawn(Bots.run, fresh)
			return -- one at a time
		end
	end
end

-- Up for their own, down when the enemy is there: then a vehicle has to go through it, like everything else.
local function gate()
	for model, g in gates do
		local friend, foe = false, false
		for _, u in Soldiers.Units do
			if u.Alive then
				local d = (u.Root.Position - g.At).Magnitude
				if u.Team ~= g.Team then
					foe = foe or d < 90
				elseif d < (if u.Riding then Config.Guard.Gate else 14) then
					friend = true
				end
			end
		end
		for _, tank in Tanks.All do
			friend = friend or tank.Crew ~= nil and tank.Team == g.Team and (tank.Body.Position - g.At).Magnitude < Config.Guard.Gate
		end
		local open = friend and not foe
		if (model:GetAttribute("Open") == true) ~= open then
			model:SetAttribute("Open", open)
		end
	end
end

-- Anybody can salute, point or raise a fist. Those who stand near him with nothing to do return a salute.
function Combat.requests.Sign(unit, _, kind)
	if type(kind) ~= "string" or not Pose.Signs[kind] or not Soldiers.sign(unit, kind) or kind ~= "Salute" then
		return
	end
	for _, u in Soldiers.Units do
		if not u.Player and u.Alive and u.Team == unit.Team and not u.Riding and os.clock() > u.Loud + 6 and (u.Root.Position - unit.Root.Position).Magnitude < 16 then
			task.delay(0.35 + math.random() * 0.5, Soldiers.sign, u, "Salute")
		end
	end
end

----------------------------------------------------------------------------------------------------
-- What a vehicle is given while it stands still in the right place: an inspection, a load of supplies, or that load to
-- a command post
----------------------------------------------------------------------------------------------------
type Job = { What: string, Ends: number, Sector: number }
local jobs: { [Tank]: Job } = setmetatable({}, { __mode = "k" }) :: any
local told: { [Tank]: number } = setmetatable({}, { __mode = "k" }) :: any
local takes: { [string]: number } = {} -- by army and sector: when its post has room again

-- The command post of his army that he stands at.
local function postAt(tank: Tank): number?
	for i, owner in Campaign.Owner do
		local at = Net.Battle:GetAttribute("PostAt" .. i)
		if owner == tank.Team and i ~= home(tank.Team) and Posts.Up[i] and typeof(at) == "Vector3" and (at - tank.Body.Position).Magnitude < Config.Haul.Drop then
			return i
		end
	end
	return nil
end

local function work(tank: Tank): (string?, number, number) -- what, how long it takes, and for which sector
	local at = tank.Body.Position
	if tank.Model:GetAttribute("Cargo") then
		local i = postAt(tank)
		if i and os.clock() > (takes[tank.Team .. i] or 0) then
			return "UNLOADING", Config.Haul.Time, i
		elseif i and told[tank] ~= i then
			told[tank] = i
			Tanks.toast(tank, Config.Sectors[i].Name .. " has just had supplies. Take these to another command post", false)
		end
	elseif tank.Kind == "Lorry" then
		for _, s in spots.Load do
			if army(s.Position) == tank.Team and (s.Position - at).Magnitude < Config.Haul.Near then
				return "LOADING", Config.Haul.Time, 0
			end
		end
	end
	for _, s in spots.Bay do
		local p = s.CFrame:PointToObjectSpace(at)
		if army(s.Position) == tank.Team and not tank.Spec.Air and math.abs(p.X) < Config.Inspect.Wide / 2 and math.abs(p.Z) < Config.Inspect.Long / 2 and os.clock() > tank.Checked + Config.Inspect.Every then
			return "INSPECTION", Config.Inspect.Time, 0
		end
	end
	return nil, 0, 0
end

-- Crates down the middle of the truck, between the knees of whoever rides along.
local function load(tank: Tank)
	local floor = tank.Model:GetAttribute("Hold") :: Vector3
	local cargo = Instance.new("Model")
	cargo.Name = "Cargo"
	for i = 0, 3 do
		local p = Instance.new("Part")
		p.Size, p.Material = V(1.9, 1.5, 2.5), Enum.Material.WoodPlanks
		p.Color = Color3.fromRGB(84, 88, 62):Lerp(Color3.new(), (i * 7 % 5) * 0.05)
		p.CFrame = tank.Body.CFrame * CFrame.new(floor + V(0, 0.78, (i - 1.5) * 3.1)) * CFrame.Angles(0, (i % 3 - 1) * 0.05, 0)
		p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, true
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1, w.Parent = tank.Body, p, p
		p.Parent = cargo
	end
	cargo.Parent = tank.Model
	tank.Model:SetAttribute("Cargo", true)
	Tanks.toast(tank, "Loaded. Stop beside a command post of your army, the further the better", true)
end

local function unload(tank: Tank, i: number)
	local cargo, h = tank.Model:FindFirstChild("Cargo"), Config.Haul
	if cargo then
		cargo:Destroy()
	end
	tank.Model:SetAttribute("Cargo", nil)
	takes[tank.Team .. i] = os.clock() + h.Every
	local far = math.abs(i - home(tank.Team))
	Campaign.Stock[tank.Team] = math.min(Config.War.Most, Campaign.Stock[tank.Team] + h.Base.Stock + h.Stock * far)
	for _, unit in tank.Riders do
		local p = unit.Player
		if p then
			Progress.count(p, "Hauls")
			local paid = Progress.pay(p, h.Base.Coins + h.Coins * far)
			Progress.addXp(p, h.Base.Xp + h.Xp * far)
			Net.Fx:FireClient(p, "Pay", { Text = "SUPPLIES DELIVERED", Coins = paid })
		end
	end
	Posts.tell(tank.Team, "Supplies have reached " .. Config.Sectors[i].Name, true, ("Supplies have reached %s."):format(Config.Sectors[i].Say), 1)
end

local function vehicles()
	for _, tank in Tanks.All do
		if tank.Spec.Fixed then
			continue
		end
		local rider = false
		for _, unit in tank.Riders do
			rider = rider or unit.Player ~= nil
		end
		local still = rider and tank.Health > 0 and tank.Body.AssemblyLinearVelocity.Magnitude < 2
		local job = jobs[tank]
		local what, long, sector = nil, 0, 0
		if still then
			what, long, sector = work(tank)
		else
			told[tank] = nil
		end
		if not what then
			if job then
				jobs[tank] = nil
				tank.Model:SetAttribute("Work", nil)
			end
		elseif not job or job.What ~= what or job.Sector ~= sector then
			jobs[tank] = { What = what, Ends = os.clock() + long, Sector = sector }
			tank.Model:SetAttribute("WorkAt", workspace:GetServerTimeNow() + long)
			tank.Model:SetAttribute("Work", what)
		elseif os.clock() >= job.Ends then
			jobs[tank] = nil
			tank.Model:SetAttribute("Work", nil)
			if what == "LOADING" then
				load(tank)
			elseif what == "UNLOADING" then
				unload(tank, sector)
			else
				Tanks.overhaul(tank)
				Tanks.toast(tank, ("Inspection passed. Filled up and sound, and its parts stand more for %d minutes"):format(Config.Inspect.Lasts // 60), true)
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
function Base.start(map: Instance)
	for _, name in { "Armoury", "Command", "Bay", "Load", "Guard", "Gate", "Paper" } do
		spots[name] = {}
	end
	for _, d in map:GetDescendants() do
		local list = spots[d.Name]
		if list and d:IsA("BasePart") and d.Transparency == 1 then
			table.insert(list, d)
		end
	end
	for _, s in spots.Armoury do
		Support.prompt(s, "Change kit", "Armoury", 0, Config.Armoury.Reach - 3).Triggered:Connect(function(player: Player)
			local unit = Soldiers.forPlayer(player)
			if unit and unit.Alive and army(s.Position) == unit.Team then
				Net.Fx:FireClient(player, "Armoury")
			end
		end)
	end
	for _, s in spots.Command do
		Support.prompt(s, "Ask for a report", "Command radio", 0, 10).Triggered:Connect(ask)
	end
	for _, s in spots.Paper do -- anywhere in the valley, and everybody may read them
		local id = s:GetAttribute("Id") :: string
		Support.prompt(s, "Read", "Paper", 0, Config.Paper.Reach).Triggered:Connect(function(player: Player)
			Net.Fx:FireClient(player, "Paper", { Id = id, New = Progress.paper(player, id) })
		end)
	end
	for _, s in spots.Guard do
		table.insert(places, { Team = army(s.Position), At = s.CFrame, Man = 0 })
	end
	for _, s in spots.Gate do
		gates[s.Parent :: Model] = { Team = army(s.Position), At = s.Position }
	end
end

-- Runs for as long as the server does.
function Base.run()
	local n = 0
	while Combat.Live do
		task.wait(TICK)
		n += 1
		gate()
		vehicles()
		if n % 2 == 0 and #Players:GetPlayers() > 0 then
			guards()
		end
	end
end

return Base
