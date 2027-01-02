-- `lune run tests/saves`: the saves, with two servers, a store that fails and a clock that runs as fast as it can.
local fs, luau, shapes = require("@lune/fs"), require("@lune/luau"), table.clone(require("@lune/roblox") :: any)

local now = 1000 -- seconds
local waiting: { { At: number, Thread: thread } } = {}
local function resume(t: thread, ...)
	local fine, err = coroutine.resume(t, ...)
	if not fine then error(debug.traceback(t, err), 0) end
end
local task = {
	wait = function(s: number?)
		table.insert(waiting, { At = now + (s or 0), Thread = coroutine.running() })
		return coroutine.yield()
	end,
	spawn = function(fn, ...)
		resume(coroutine.create(fn), ...)
	end,
}
local function run(seconds: number)
	local stop = now + seconds
	while true do
		table.sort(waiting, function(a, b) return a.At < b.At end)
		local first = waiting[1]
		if not first or first.At > stop then break end
		table.remove(waiting, 1)
		now = math.max(now, first.At)
		resume(first.Thread)
	end
	now = stop
end

-- The store both servers write to. `broken`: how many of the next calls fail.
local kept: { [string]: any }, broken = {}, 0
local function copy(v: any): any
	if type(v) ~= "table" then return v end
	local out = {}
	for k, x in v do out[k] = copy(x) end
	return out
end
local store = {}
function store:UpdateAsync(key, fn)
	if broken > 0 then
		broken -= 1
		error("the store is down")
	end
	local out = fn(copy(kept[key]))
	if out ~= nil then kept[key] = copy(out) end
end

function store:GetAsync(key)
	if broken > 0 then
		broken -= 1
		error("the store is down")
	end
	return copy(kept[key])
end

local function server(job: string)
	local s = { Players = {}, Closing = nil }
	local services = {
		DataStoreService = { GetDataStore = function() return store end },
		Players = { GetPlayers = function() return s.Players end },
		RunService = { IsStudio = function() return false end },
	}
	local game = { JobId = job, GetService = function(_, name) return services[name] end, BindToClose = function(_, fn) s.Closing = fn end }
	s.Profile = luau.load(fs.readFile("src/server/Profile.luau"), {
		debugName = "Profile",
		environment = { game = game, task = task, warn = function() end, os = { time = function() return math.floor(now) end, clock = function() return now end } },
	})()
	s.Profile.start()
	function s.join(id: number)
		local p = { UserId = id, Name = "p" .. id, Parent = s }
		table.insert(s.Players, p)
		task.spawn(function() p.Saves = s.Profile.load(p) end)
		return p
	end
	function s.leave(p)
		p.Parent = nil
		table.remove(s.Players, table.find(s.Players, p))
		task.spawn(s.Profile.unload, p)
	end
	return s
end
local n = 0
local function eq(got, want, what)
	n += 1
	assert(got == want, `{what}: got {got}, want {want}`)
end

local a, b = server("A"), server("B")

local p = a.join(1)
eq(a.Profile.get(p).Coins, 0, "a new player starts with nothing")
eq(p.Saves, true, "and is saved")
a.Profile.get(p).Coins = 500
eq(kept.p_1.Lock.Job, "A", "server A holds the save")

-- straight into another server while the first still holds the save
local q = b.join(1)
run(8)
eq(b.Profile.get(q), nil, "server B waits")
a.leave(p)
run(10)
eq(b.Profile.get(q).Coins, 500, "then gets what A saved last")
eq(kept.p_1.Lock.Job, "B", "and holds the save itself")

-- the autosave keeps it up to date without anyone leaving
b.Profile.get(q).Coins = 650
run(70)
eq(kept.p_1.Coins, 650, "autosave")

-- a server that dies without a word: its lock goes stale
table.clear(b.Players)
run(200)
local r = a.join(1)
eq(a.Profile.get(r) and a.Profile.get(r).Coins, 650, "a dead server's lock is ignored")
-- and if it was not dead after all, it may not write any more
b.Profile.get(q).Coins = 9
eq(b.Profile.save(q, false), false, "the old server has lost the save")
eq(kept.p_1.Coins, 650, "and wrote nothing")

-- two of three tries fail: still saved
a.Profile.get(r).Coins, broken = 700, 2
local saved
task.spawn(function() saved = a.Profile.save(r, false) end)
run(10)
eq(saved, true, "saved at the third try")
eq(kept.p_1.Coins, 700, "with the right number")

-- the store is down while someone joins: they play, and nothing of that is written over the real save
a.leave(r)
run(1)
broken = 1000
local s = a.join(1)
run(60)
eq(s.Saves, false, "not saved this time")
eq(a.Profile.get(s).Coins, 0, "but can play")
a.Profile.get(s).Coins = 5
broken = 0
run(120)
a.leave(s)
run(10)
eq(kept.p_1.Coins, 700, "the real save is untouched")

-- damaged values fall back one by one, the rest stays
kept.p_2 = { Coins = "lots", Xp = 1234, Owned = 3 }
local t = b.join(2)
eq(b.Profile.get(t).Coins, 0, "a broken number starts again")
eq(b.Profile.get(t).Xp, 1234, "a good one stays")
eq(b.Profile.get(t).Owned.Standard, true, "a broken list starts again")

-- the server shuts down with players on it
local u = b.join(3)
b.Profile.get(t).Coins, b.Profile.get(u).Coins = 21, 31
task.spawn(b.Closing)
run(30)
eq(kept.p_2.Coins .. " " .. kept.p_3.Coins, "21 31", "everyone is saved at shutdown")
eq(kept.p_2.Lock, nil, "and free to join elsewhere")

-- the war itself: one front, saved by every server
local Config = luau.load(fs.readFile("src/shared/Config.luau"), { debugName = "Config", environment = shapes })()
local Rules = luau.load(fs.readFile("src/shared/Rules.luau"), { debugName = "Rules", environment = shapes })()
local function front()
	local closing: () -> ()
	local shared = { War = { Config = Config, Rules = Rules } }
	local game = {
		GetService = function(_, name) return if name == "ReplicatedStorage" then shared else { GetDataStore = function() return store end } end,
		BindToClose = function(_, fn) closing = fn end,
	}
	local war = luau.load(fs.readFile("src/server/Campaign.luau"), {
		debugName = "Campaign",
		environment = { game = game, task = task, warn = function() end, require = function(m) return m end, os = { time = function() return math.floor(now) end } },
	})()
	task.spawn(war.load)
	return war, function() task.spawn(closing) end
end
local one, close = front()
eq(table.concat(one.Owner, " ") .. one.Active, "Red Red  Blue Blue3", "a new war starts in the middle")
one.Owner[3], one.Active, one.Stock.Red = "Red", 4, 77.6
one.win("Red")
close()
local two = front()
eq(table.concat(two.Owner, " ") .. two.Active, "Red Red Red Blue Blue4", "the next server takes the front up where it stood")
eq(two.Stock.Red, 77, "with the supplies that were left")
eq(two.Won.Red, 1, "and the victories")
one.win("Red")
two.win("Red")
two.win("Blue")
task.spawn(one.save)
task.spawn(two.save)
eq(kept.war.Won.Red .. " " .. kept.war.Won.Blue, "3 1", "victories on two servers add up")
task.spawn(two.save)
eq(kept.war.Won.Red, 3, "and count once")
broken = 1
two.win("Blue")
task.spawn(two.save)
eq(kept.war.Won.Blue, 1, "a save that fails")
task.spawn(two.save)
eq(kept.war.Won.Blue, 2, "loses no victory")
broken = 3
local three = front()
run(10)
broken = 0
three.win("Blue")
eq(three.save(), false, "a server that could not read the war")
eq(kept.war.Won.Blue, 2, "never writes over it")
kept.war = { Active = 99, Holder = "Green", Stock = "much", Won = { Red = 0 / 0, Blue = -4 } }
local four = front()
eq(table.concat(four.Owner, " ") .. four.Active, "Red Red  Blue Blue3", "a broken front starts again in the middle")
eq(four.Won.Red + four.Won.Blue + four.Stock.Red, Config.War.Low, "broken numbers start low")
-- the contest of the week: points of all servers, settled once it is over
kept.war = nil
now = Config.Season.First * 7 * 86400 -- some day of a week
local week = Rules.week(now)
local five, six = front(), front()
five.score("Red", 3)
six.score("Red", 2)
six.score("Blue", 4)
eq(five.Week.Red, 3, "points made here count at once")
task.spawn(five.save)
task.spawn(six.save)
eq(six.Week.Red .. " " .. six.Week.Blue, "5 4", "the points of two servers add up")
task.spawn(six.save)
eq(kept["week" .. week].Red, 5, "and count once")
local seven = front()
eq(seven.Week.Red, 5, "a new server knows how it stands")
five.score("Blue", 2) -- not saved when the week ends
eq(five.final(week), nil, "nobody has won yet")
now = ((week + 1) * 7 - 3) * 86400 + 60
five.score("Red", 1)
eq(five.Week.Red .. " " .. five.Week.Blue, "1 0", "the next week starts at nothing")
eq(five.final(week), nil, "and the old one is not settled before every server has saved")
task.spawn(five.save)
eq(kept["week" .. week].Blue .. " " .. kept["week" .. week + 1].Red, "6 1", "each week gets its own points")
now += 700
broken = 1
eq(six.final(week), nil, "a store that is down")
now += 40
eq(six.final(week) and six.final(week).Red .. " " .. six.final(week).Blue, "5 6", "says later who won")
broken = 1
six.score("Red", 7)
task.spawn(six.save)
task.spawn(six.save)
eq(kept["week" .. week + 1].Red, 8, "a save that fails loses no points")
print("ok", n, "checks on the saves")
