-- `lune run tests/career`: what a player earns and keeps: orders, medals, ranks, campaigns, the contest of the week and
-- special operations, with the real server code and a calendar that can be turned forward.
local fs, luau, shapes = require("@lune/fs"), require("@lune/luau"), table.clone(require("@lune/roblox") :: any)
local DAY = 86400
local now = 20816 * DAY -- a Tuesday, in the first week of the first campaign

local n = 0
local function eq(got, want, what)
	n += 1
	assert(got == want, `{what}: got {got}, want {want}`)
end
local function signal()
	local s = {}
	function s:Connect(fn) s.Fire = fn end
	return s
end
local function load(path: string, env: { [string]: any })
	for k, v in shapes do env[k] = env[k] or v end
	env.os = { time = function() return now end, clock = function() return now end }
	env.task = env.task or { spawn = function(fn, ...) coroutine.wrap(fn)(...) end, delay = function(_, fn) fn() end, wait = function() coroutine.yield() end }
	env.require = function(m) return m end
	return luau.load(fs.readFile(path), { debugName = path, environment = env })()
end
local Config = load("src/shared/Config.luau", {})
local Rules = load("src/shared/Rules.luau", {})
local Models = { hasGun = function() return true end, hasWear = function() return true end }

local told: { any } = {} -- everything the player was told
local battle = { At = {} }
function battle:SetAttribute(k, v) battle.At[k] = v end
function battle:GetAttribute(k) return battle.At[k] end
local action = signal()
local Net = {
	Battle = battle,
	Action = { OnServerEvent = action },
	State = { FireClient = function() end },
	Fx = { FireClient = function(_, _, name, info) table.insert(told, { Name = name, Info = info }) end },
}
local players = { GetPlayers = function() return {} end }
local services = {
	ReplicatedStorage = { War = { Config = Config, Rules = Rules, Models = Models } },
	Players = players,
	MarketplaceService = { PromptGamePassPurchaseFinished = signal() },
	AnalyticsService = {},
}
local game = { GetService = function(_, name) return services[name] end }
local ground = {}
local workspace = { Terrain = {
	GetMaterialColor = function(_, m) return ground[tostring(m)] or shapes.Color3.fromRGB(1, 2, 3) end,
	SetMaterialColor = function(_, m, c) ground[tostring(m)] = c end,
} }

local saved: { [any]: any } = {}
local fresh: () -> any
do -- the empty save as the real module makes it
	local Profile = load("src/server/Profile.luau", { game = { JobId = "x", GetService = function(_, name)
		return if name == "DataStoreService" then { GetDataStore = function() error("none") end } else { IsStudio = function() return true end }
	end } })
	fresh = function()
		local p = { Name = "p", Parent = true }
		Profile.load(p)
		return Profile.get(p)
	end
end
local Profile = {
	get = function(p) return saved[p] end,
	load = function(p) saved[p] = saved[p] or fresh() return true end,
	save = function() return true end,
	unload = function() end,
}
local Campaign = { Week = { Red = 10, Blue = 20 }, final = function(week) return if Rules.week(now) > week then { Red = 10, Blue = 20 } else nil end }
local Calendar = load("src/server/Calendar.luau", { game = game, workspace = workspace, script = { Parent = { Campaign = Campaign, Net = Net } } })
local minute: () -> () -- what happens every ten seconds
local Progress = load("src/server/Progress.luau", {
	game = game,
	script = { Parent = { Calendar = Calendar, Campaign = Campaign, Net = Net, Profile = Profile } },
	task = {
		spawn = function(fn, ...)
			local co = coroutine.create(fn)
			assert(coroutine.resume(co, ...))
			if coroutine.status(co) == "suspended" then minute = function() assert(coroutine.resume(co)) end end
		end,
		delay = function(_, fn) fn() end,
		wait = function() coroutine.yield() end,
	},
})
local function turn(days: number) -- the calendar forward
	now += days * DAY // 1
	Calendar.step()
	minute()
end

local board = { Rank = { Value = "" } }
function board:FindFirstChild(name) return board[name] end
local p = { Name = "p", UserId = 1, Parent = true, At = {} }
function p:SetAttribute(k, v) p.At[k] = v end
function p:FindFirstChild(name) return if name == "leaderstats" then board else nil end
Calendar.step()
Progress.join(p)
local d = saved[p]
d.Army = "Red"
eq(#d.Quests.List, 3, "three orders for the day")
eq(#d.Weekly.List, 3, "three for the week")
eq(#d.Special.List, 0, "nothing special on a Tuesday")
eq(board.Rank.Value, "RCT", "a recruit")
eq(battle.At.Event, nil, "no special operation yet")
eq(battle.At.WeekBlue, 20, "the contest is on show")

-- orders: counted, paid once, and only when they are done
local function ask(kind, i) now += 5 action.Fire(p, "Order", { kind, i }) end
local q = d.Weekly.List[1]
local o = Rules.order(Config, "Weekly", q.Id)
local stat = o.Stat or o.Id
ask("Weekly", 1)
eq(q.Claimed, false, "no pay before the work")
Progress.count(p, stat, o.Goal - 1)
eq(q.N, o.Goal - 1, "counted")
Progress.count(p, stat, 5)
eq(q.N, o.Goal, "and not beyond the goal")
local coins, xp = d.Coins, d.Xp
ask("Weekly", 1)
ask("Weekly", 1)
eq(d.Xp - xp, o.Xp, "experience once")
eq(q.Claimed, true, "paid")
eq(d.Coins - coins >= o.Coins, true, "and the pay")
for _, junk in { "Weekly", 1, { "Weekly" }, { "Medals", 1 }, { "Weekly", "1" }, { "Weekly", 0 / 0 }, { "Weekly", 9 }, { {}, {} } } :: { any } do
	now += 5
	action.Fire(p, "Order", junk) -- must not break anything
end

-- medals by grade, each paid once
saved[p] = fresh()
d = saved[p]
d.Army = "Red"
minute()
told = {}
Progress.count(p, "Treated", 20)
eq(d.Medals.Treated, 1, "third class")
Progress.count(p, "Treated", 500)
eq(d.Medals.Treated, 2, "second class")
eq(d.Coins >= Config.MedalPay[1].Coins + Config.MedalPay[2].Coins, true, "with its pay")
Progress.best(p, "Longest", 210)
eq(d.Medals.Longest, 2, "two grades at once")
Progress.best(p, "Longest", 100)
eq(d.Stats.Longest, 210, "the best stays the best")
Progress.note(p, "Shots", 3)
eq(d.Stats.Shots, 3, "the record")
local medal = false
for _, t in told do medal = medal or t.Name == "Reward" and t.Info.Source == "FIELD MEDIC'S MEDAL, SECOND CLASS" end
eq(medal, true, "and he hears of it")

-- a rank
told = {}
local need = 0
while Rules.level(need) < Config.Ranks[5].Level do need += 100 end
Progress.addXp(p, need - d.Xp)
eq(board.Rank.Value, "SGT", "a sergeant")
local up
for _, t in told do up = if t.Name == "LevelUp" then t.Info else up end
eq(up and up.Rank, 5, "told once, with the rank")

-- a campaign: tiers, and the next one starts empty
Progress.addXp(p, Config.Season.XpPerTier * 20)
eq(d.Season.Free, 20, "every tier")
eq(d.Stats.Campaigns, 1, "a campaign finished")
eq(d.Medals.Campaigns, 1, "and its medal")
local owned = d.Owned.Olive
eq(owned, true, "with the finish on the way")
turn(Config.Season.Weeks * 7)
eq(d.Season.N, 2, "the second campaign")
eq(d.Season.Xp + d.Season.Free + d.Season.Gold, 0, "from the start")
eq(d.Owned.Olive, true, "and what was earned is kept")
d.Season = { Xp = 77, Free = 1, Gold = 0 } -- a save from before campaigns had numbers
minute()
eq(d.Season.Xp, 77, "keeps what it has")

-- the contest: paid when the week is over, by the army he served
told = {}
eq(d.Due.Week, 0, "the earlier weeks are settled")
Progress.addXp(p, Config.Contest.Need)
coins = d.Coins
eq(d.Served.Red >= Config.Contest.Need, true, "this week's service")
turn(7)
eq(d.Coins - coins, Config.Contest.Lost, "the Federation lost, and its soldiers get the lower pay")
turn(7)
eq(d.Coins - coins, Config.Contest.Lost, "once")
d.Army = "Blue"
Progress.addXp(p, Config.Contest.Need - 1)
coins = d.Coins
turn(7)
eq(d.Coins, coins, "too little service, no pay")

-- a special operation
while Calendar.Event == "" do turn(0.5) end
local event = Rules.eventOf(Config, Calendar.Event)
eq(battle.At.Event, event.Id, "everybody sees which one runs")
eq(d.Special.List[1].Id, event.Id, "it has orders of its own")
xp = d.Xp
Progress.addXp(p, 100)
eq(d.Xp - xp, 125, "and more experience")
local before = d.Stats.Special or 0
Progress.count(p, event.Task.Stat, 1)
Progress.count(p, event.Task.Stat, 1)
eq(d.Stats.Special, before + 1, "served in one more, not two")
local list = d.Special
turn(1)
turn(1)
eq(d.Special, list, "the same orders all weekend")
Progress.count(p, event.Task.Stat, 50)
while Calendar.Event ~= "" do turn(0.5) end
ask("Special", 1)
eq(d.Special.List[1].Claimed, true, "can still be paid when it is over")
eq(battle.At.Event, "", "over")

-- snow comes and goes
local grass = tostring(shapes.Enum.Material.Grass)
ground[grass] = shapes.Color3.fromRGB(134, 128, 70)
Calendar.Force = "Winter"
Calendar.step()
eq(ground[grass] ~= shapes.Color3.fromRGB(134, 128, 70), true, "snow lies")
Calendar.Force = "Night"
Calendar.step()
eq(ground[grass], shapes.Color3.fromRGB(134, 128, 70), "and is gone")
eq(battle.At.Hour, 22, "it stays dark")
Calendar.Force = nil
Calendar.step()
eq(battle.At.Hour, nil, "the day goes on")
print("ok", n, "checks on careers")
