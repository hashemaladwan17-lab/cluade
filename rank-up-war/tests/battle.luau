--!strict
-- Watches the bots fight one long battle and says who wins it with what. Not part of the game: put it in a TEST COPY of
-- the place as a Script in ServerScriptService, press Play, and leave the menu open. One window. It prints a BATTLE line
-- every minute and the whole report after MINUTES; the report is also in ServerStorage.BattleReport.
local MINUTES = 12

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Stats = game:GetService("Stats")

local Config = require(ReplicatedStorage:WaitForChild("War"):WaitForChild("Config")) :: any
local war = ServerScriptService:WaitForChild("War")
local Bots = require(war.Bots) :: any
local Combat = require(war.Combat) :: any
local Soldiers = require(war.Soldiers) :: any
local battle = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Battle")
while battle:GetAttribute("Phase") ~= "Live" do
	task.wait(0.5)
end

local began = os.clock()
local out: { string } = {}
local function say(text: string)
	print("BATTLE " .. text)
	table.insert(out, text)
end
local function clock(): string
	local s = math.floor(os.clock() - began)
	return ("%d:%02d"):format(s // 60, s % 60)
end
local function middle(list: { number }): number
	table.sort(list)
	return if #list > 0 then list[math.ceil(#list / 2)] else 0
end

-- who downs whom, with what, from how far
type Tally = { Kills: number, Deaths: number, Life: { number } }
local guns: { [string]: { N: number, Head: number, Far: { number } } } = {}
local classes: { [string]: Tally } = {}
local sides: { [string]: Tally } = {}
local since: { [any]: number } = {}
local rounds = 0
local function tally(of: { [string]: Tally }, key: string): Tally
	of[key] = of[key] or { Kills = 0, Deaths = 0, Life = {} }
	return of[key]
end
local hurt, botRound = Combat.hurt, Combat.botRound
function Combat.hurt(target: any, amount: number, by: any, weapon: string, head: boolean, distance: number, dir: Vector3)
	local was = target.Alive
	hurt(target, amount, by, weapon, head, distance, dir)
	if was and not target.Alive then
		local g = guns[weapon] or { N = 0, Head = 0, Far = {} }
		guns[weapon] = g
		g.N += 1
		g.Head += if head then 1 else 0
		table.insert(g.Far, distance * 0.28)
		for of, key in { [classes :: any] = target.Fighter, [sides :: any] = target.Team } do
			local t = tally(of, key)
			t.Deaths += 1
			table.insert(t.Life, os.clock() - (since[target] or began))
		end
		if by and by ~= target then
			tally(classes, by.Fighter).Kills += 1
			tally(sides, by.Team).Kills += 1
		end
	end
end
function Combat.botRound(...: any)
	rounds += 1
	botRound(...)
end

-- the front, and what stands in the sectors
battle.AttributeChanged:Connect(function(name: string)
	if name == "Active" or name:find("^Owner") or name:find("^Won") or name:find("^Post%d") or name == "Weather" then
		say(`{clock()} {name} = {battle:GetAttribute(name)}`)
	end
end)

-- vehicles: how long they last
local vehicles = workspace:WaitForChild("Vehicles")
local lasts: { [string]: { Came: number, Lost: number, Life: { number } } } = {}
local function follow(m: Instance)
	local kind = m:GetAttribute("Kind") or m.Name
	local v = lasts[kind :: string] or { Came = 0, Lost = 0, Life = {} }
	lasts[kind :: string] = v
	v.Came += 1
	local from, over = os.clock(), false
	m:GetAttributeChangedSignal("Health"):Connect(function()
		if not over and ((m:GetAttribute("Health") :: number?) or 0) <= 0 then
			over = true
			v.Lost += 1
			table.insert(v.Life, os.clock() - from)
		end
	end)
end
vehicles.ChildAdded:Connect(function(m)
	task.defer(follow, m)
end)
for _, m in vehicles:GetChildren() do
	follow(m)
end

-- how hard the server works
local worst, slow, steps, sum = 0, 0, 0, 0
RunService.Heartbeat:Connect(function(dt)
	worst, steps, sum = math.max(worst, dt), steps + 1, sum + dt
	slow += if dt > 0.025 then 1 else 0
end)

-- where the bots are and how they stand, and how each fight for a sector ends: to compare with tests/front.luau
local RINGS = { 46, 90, 140, 200, math.huge }
local where: { [string]: { number } } = { Defenders = { 0, 0, 0, 0, 0 }, Attackers = { 0, 0, 0, 0, 0 } }
local looks, soldiers, still, covered, won, lost = 0, 0, 0, 0, 0, 0
local long: { number } = {}
local active, owner, from = battle:GetAttribute("Active") :: number, "", os.clock()
local function look()
	local now = battle:GetAttribute("Active") :: number
	if now ~= active then
		local took = battle:GetAttribute("Owner" .. active) ~= owner
		won, lost = won + (if took then 1 else 0), lost + (if took then 0 else 1)
		table.insert(long, os.clock() - from)
		active, from = now, os.clock()
	end
	owner = battle:GetAttribute("Owner" .. active) :: string
	local s = Config.Sectors[active]
	looks += 1
	for _, u in Soldiers.Units do
		if u.Alive and not (u.Player or u.Post or Soldiers.inside(u)) then
			local p = u.Root.Position
			local far = math.sqrt((p.X - s.X) ^ 2 + (p.Z - s.Z) ^ 2)
			for i, ring in RINGS do
				if far < ring then
					where[if u.Team == owner then "Defenders" else "Attackers"][i] += 1
					break
				end
			end
			soldiers += 1
			if u.Root.AssemblyLinearVelocity.Magnitude < 1 then
				still += 1
				covered += if Bots.cover(p - Vector3.new(0, 3.95, 0), Bots.ahead[u.Team], 0.05) then 1 else 0
			end
		end
	end
end

local minute = 0
while minute < MINUTES do
	for _ = 1, 120 do
		for _, u in Soldiers.Units do
			if not u.Alive then
				(since :: any)[u] = nil
			elseif not since[u] then
				since[u] = os.clock()
			end
		end
		look()
		task.wait(0.5)
	end
	minute += 1
	say(("%s front %s, supplies %d : %d, fallen %d : %d, bot rounds %d, server step %.1f ms, worst %.0f ms, %d over 25 ms, memory %d MB, sends %.0f KB/s"):format(
		clock(), tostring(battle:GetAttribute("Active")), battle:GetAttribute("StockRed") :: number, battle:GetAttribute("StockBlue") :: number, tally(sides, "Red").Deaths, tally(sides, "Blue").Deaths, rounds, sum / math.max(1, steps) * 1000, worst * 1000, slow, Stats:GetTotalMemoryUsageMb(), Stats.DataSendKbps
	))
	worst, slow, steps, sum, rounds = 0, 0, 0, 0, 0
end

say(("Fights: %d attacks won, %d driven off, half of them over within %.0f s"):format(won, lost, middle(long)))
say(("Bots stand still %.0f %% of the time, %.0f %% of that behind cover"):format(still / math.max(1, soldiers) * 100, covered / math.max(1, still) * 100))
for side, rings in where do
	local list = {}
	for i, n in rings do
		list[i] = ("%.1f"):format(n / looks)
	end
	say(("%s on average within 46, 90, 140 and 200 studs of the sector and beyond: %s"):format(side, table.concat(list, "  ")))
end
for what, of in { Class = classes, Army = sides } :: { [string]: { [string]: Tally } } do
	for key, t in of do
		say(("%s %s: %d down, fell %d times, half of them within %.0f s"):format(what, key, t.Kills, t.Deaths, middle(t.Life)))
	end
end
for id, g in guns do
	say(("With %s: %d, %d of them in the head, half from beyond %.0f m, farthest %.0f m"):format(if id == "" then "nothing" else id, g.N, g.Head, middle(g.Far), g.Far[#g.Far] or 0))
end
for kind, v in lasts do
	say(("Vehicle %s: came %d, lost %d, half of those within %.0f s"):format(kind, v.Came, v.Lost, middle(v.Life)))
end
local report = Instance.new("StringValue")
report.Name, report.Value, report.Parent = "BattleReport", table.concat(out, "\n"), ServerStorage
print("BATTLE finished")
