--!strict
-- Saved data. One key per player, session-locked, written only with UpdateAsync.
-- If a load fails the player still plays, but that session is never written: an outage (or an
-- unpublished Studio place, where every call errors) can't wipe a real save.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

export type Order = { Id: string, N: number, Claimed: boolean }
export type Data = {
	V: number,
	Coins: number,
	Xp: number,
	Army: string, -- "Red", "Blue", or "" before the choice
	Primary: string, -- the fighter
	Setups: { [string]: any }, -- by fighter, see Rules.setup
	Looks: { [string]: any }, -- by army, see Rules.look
	Skin: string,
	Owned: { [string]: boolean },
	Stats: { [string]: number },
	Daily: { Day: number, Streak: number },
	Gifts: { Day: number, Seconds: number, Claimed: number },
	Quests: { Day: number, List: { Order } },
	Weekly: { Week: number, List: { Order } },
	Special: { Week: number, List: { Order } }, -- while a special operation runs
	Medals: { [string]: number }, -- the grade that was paid for
	Served: { Week: number, Red: number, Blue: number }, -- this week's experience, by army
	Due: { Week: number, Red: number, Blue: number }, -- that of an earlier week, until its contest is settled
	Season: { N: number?, Xp: number, Free: number, Gold: number },
	Once: { [string]: boolean },
	Settings: { [string]: number }, -- see Config.Settings
	Papers: { [string]: boolean }, -- those he has found, see Config.Papers
	Receipts: { string },
}

local STORE = "BlackRidge_v1"
local AUTOSAVE = 60
local LOCK_STALE = 150 -- the lock is refreshed every AUTOSAVE, so older means that server died
local LOCK_TRIES = 6
local JOB = if game.JobId ~= "" then game.JobId else "studio-" .. tostring(math.random(1, 1e9))

local Profile = {}
local data: { [Player]: Data } = {}
local canSave: { [Player]: boolean } = {}
local store: DataStore? = nil
pcall(function()
	store = DataStoreService:GetDataStore(STORE)
end)

local function fresh(): Data
	return {
		V = 1,
		Coins = 0,
		Xp = 0,
		Army = "",
		Primary = "Rifle",
		Setups = {},
		Looks = {},
		Skin = "Standard",
		Owned = { Standard = true },
		Stats = {},
		Daily = { Day = 0, Streak = 0 },
		Gifts = { Day = 0, Seconds = 0, Claimed = 0 },
		Quests = { Day = 0, List = {} },
		Weekly = { Week = 0, List = {} },
		Special = { Week = 0, List = {} },
		Medals = {},
		Served = { Week = 0, Red = 0, Blue = 0 },
		Due = { Week = 0, Red = 0, Blue = 0 },
		Season = { Xp = 0, Free = 0, Gold = 0 },
		Once = {},
		Settings = {},
		Papers = {},
		Receipts = {},
	}
end

local function normalize(raw: any): Data
	local d: any = fresh()
	if type(raw) == "table" then
		for k, default in d do
			if type(raw[k]) == type(default) then
				d[k] = raw[k]
			end
		end
	end
	return d
end

function Profile.get(player: Player): Data?
	return data[player]
end

local function key(player: Player): string
	return "p_" .. player.UserId
end

-- release = the player is leaving, so give the lock back.
function Profile.save(player: Player, release: boolean): boolean
	local d, s = data[player], store
	if not (d and s and canSave[player]) then
		return false
	end
	local stolen = false
	local ok, err = false, nil :: any
	for attempt = 1, 3 do
		ok, err = pcall(function()
			s:UpdateAsync(key(player), function(old: any)
				local lock = type(old) == "table" and old.Lock
				if type(lock) == "table" and lock.Job ~= JOB then
					stolen = true
					return nil
				end
				local out: any = table.clone(d)
				out.Lock = if release then nil else { Job = JOB, Time = os.time() }
				return out
			end)
		end)
		if ok then
			break
		end
		task.wait(attempt)
	end
	if stolen then
		canSave[player] = nil
		warn("[War] another server owns the save of", player.Name)
		return false
	end
	if not ok then
		warn("[War] save failed for", player.Name, err)
	end
	return ok
end

local function claim(player: Player): (boolean, any)
	local s = store
	if not s then
		return false, nil
	end
	local errors = 0
	for attempt = 1, LOCK_TRIES + 1 do
		local busy, raw = false, nil :: any
		local ok, err = pcall(function()
			s:UpdateAsync(key(player), function(old: any)
				busy = false
				local lock = type(old) == "table" and old.Lock
				if type(lock) == "table" and lock.Job ~= JOB and os.time() - (tonumber(lock.Time) or 0) < LOCK_STALE and attempt <= LOCK_TRIES then
					busy = true
					return nil
				end
				raw = old
				local out: any = if type(old) == "table" then table.clone(old) else {}
				out.Lock = { Job = JOB, Time = os.time() }
				return out
			end)
		end)
		if ok and not busy then
			return true, raw
		end
		if not ok then
			errors += 1
			if errors >= 3 or RunService:IsStudio() then
				warn("[War] save not loaded for", player.Name, "(this session won't be saved):", err)
				return false, nil
			end
		end
		task.wait(5)
		if not player.Parent then
			return false, nil
		end
	end
	return false, nil
end

-- Yields. Returns whether this session will be saved.
function Profile.load(player: Player): boolean
	local ok, raw = claim(player)
	data[player] = normalize(raw)
	canSave[player] = ok or nil
	if not player.Parent then
		Profile.unload(player)
	end
	return ok
end

function Profile.unload(player: Player)
	if data[player] then
		Profile.save(player, true)
	end
	data[player], canSave[player] = nil, nil
end

function Profile.start()
	game:BindToClose(function()
		local pending = 0
		for p in table.clone(data) do
			pending += 1
			task.spawn(function()
				Profile.save(p, true)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE)
			for _, p in Players:GetPlayers() do
				task.spawn(Profile.save, p, false)
				task.wait(0.2)
			end
		end
	end)
end

return Profile
