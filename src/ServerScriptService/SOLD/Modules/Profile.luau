--!strict
-- Player profiles (V = 4, migrated in place): load/save (DataStore SOLD_v3, key p_<userId>), live state, and the public mirror
-- (player attributes, leaderstats, the owner's `Profile` snapshot remote).
--
-- Saving rules:
--  * Every write is UpdateAsync with a session lock {Job, Time}, so two servers never overwrite each
--    other (a stale lock older than LOCK_STALE seconds, or one we've waited out, is taken over).
--  * A profile whose load failed is session-only: it is never written, so a DataStore outage (or an
--    unpublished Studio place, where every call errors) can't wipe a real save.
--  * The first time a player loads v3 with no record, their v2 save (SOLD_v2) is migrated.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Collection = require(script.Parent.Collection)
local Config = require(game:GetService("ReplicatedStorage").SOLD.Shared.Config)

type Data = Collection.Data

local STORE = "SOLD_v3"
local OLD_STORE = "SOLD_v2"
local AUTOSAVE = 60
local LOCK_STALE = 150 -- autosave refreshes the lock every 60 s, so older means its server died
local LOCK_WAIT_TRIES = 6 -- ~5 s apart, then the lock is taken over anyway
local JOB = if game.JobId ~= "" then game.JobId else "studio-" .. tostring(math.random(1, 1e9))

local Profile = {}

local function getStore(name: string): DataStore?
	local ok, s = pcall(function()
		return DataStoreService:GetDataStore(name)
	end)
	return if ok then s else nil
end
local store = getStore(STORE)
local oldStore = getStore(OLD_STORE)

local data: { [Player]: Data } = {}
local canSave: { [Player]: boolean } = {}
local listeners: { (Player, Data) -> () } = {}
local snapshotQueued: { [Player]: boolean } = {}
local snapshotRemote: RemoteEvent? = nil

local function key(player: Player): string
	return "p_" .. player.UserId
end

----------------------------------------------------------------------------------------------------
-- Public mirror
----------------------------------------------------------------------------------------------------

local function setStat(player: Player, name: string, value: number)
	local ls = player:FindFirstChild("leaderstats")
	local v = ls and ls:FindFirstChild(name)
	if v and v:IsA("IntValue") then
		v.Value = value
	end
end

-- Cheap mirror for cash-only changes (income ticks): attributes + leaderstats, no snapshot.
local function mirrorCash(player: Player, d: Data)
	local worth = Collection.netWorth(d)
	d.NetWorthBest = math.max(d.NetWorthBest, worth)
	player:SetAttribute("Cash", d.Cash)
	player:SetAttribute("NetWorth", worth)
	setStat(player, "Cash", d.Cash)
	setStat(player, "Worth", worth)
end

local function mirror(player: Player, d: Data)
	mirrorCash(player, d)
	player:SetAttribute("UnitsWon", d.UnitsWon)
	player:SetAttribute("BestFind", d.BestFind)
	player:SetAttribute("IncomePerSec", Collection.incomePerSec(d))
end

-- Call after any change to a profile: refreshes the mirror, tells listeners (showroom), and sends the
-- owner a snapshot (debounced 0.2 s so a burst of edits is one message).
function Profile.changed(player: Player)
	local d = data[player]
	if not d then
		return
	end
	mirror(player, d)
	for _, fn in listeners do
		task.spawn(fn, player, d)
	end
	if snapshotQueued[player] then
		return
	end
	snapshotQueued[player] = true
	task.delay(0.2, function()
		snapshotQueued[player] = nil
		local cur = data[player]
		if cur and snapshotRemote and player.Parent then
			snapshotRemote:FireClient(player, Collection.snapshot(cur))
		end
	end)
end

function Profile.onChanged(fn: (Player, Data) -> ())
	table.insert(listeners, fn)
end

----------------------------------------------------------------------------------------------------
-- Access (everything returns nil / false until the profile is loaded)
----------------------------------------------------------------------------------------------------

function Profile.get(player: Player): Data?
	return data[player]
end

function Profile.isReady(player: Player): boolean
	return data[player] ~= nil
end

function Profile.canSave(player: Player): boolean
	return canSave[player] == true
end

function Profile.loaded(): { [Player]: Data }
	return data
end

function Profile.cash(player: Player): number
	local d = data[player]
	return if d then d.Cash else 0
end

function Profile.setCash(player: Player, amount: number)
	local d = data[player]
	if d then
		d.Cash = math.max(0, math.floor(amount))
		Profile.changed(player)
	end
end

function Profile.charge(player: Player, amount: number): boolean
	local d = data[player]
	if not d or amount < 0 or d.Cash < amount then
		return false
	end
	d.Cash -= amount
	Profile.changed(player)
	return true
end

-- Income ticks: cash only, no snapshot (the client reads the Cash attribute + the Income event).
function Profile.addCashQuiet(player: Player, amount: number)
	local d = data[player]
	if d then
		d.Cash += math.max(0, math.floor(amount))
		mirrorCash(player, d)
	end
end

function Profile.addUnit(player: Player)
	local d = data[player]
	if d then
		d.UnitsWon += 1
		Profile.changed(player)
	end
end

----------------------------------------------------------------------------------------------------
-- DataStore
----------------------------------------------------------------------------------------------------

-- Writes the profile under our lock. release clears the lock (leaving). Returns true on success.
local function save(player: Player, release: boolean): boolean
	local d = data[player]
	local s = store
	if not (d and s and canSave[player]) then
		return false
	end
	local stolen = false
	local ok, err = pcall(function()
		s:UpdateAsync(key(player), function(old: any)
			local lock = type(old) == "table" and old.Lock
			if type(lock) == "table" and lock.Job ~= JOB then
				stolen = true
				return nil -- another server took the profile over; don't clobber it
			end
			local out: any = table.clone(d)
			out.Session = nil -- per-server session state is never saved
			out.LastSeen = os.time() -- offline earnings are counted from here
			out.Lock = if release then nil else { Job = JOB, Time = os.time() }
			return out
		end)
	end)
	if stolen then
		warn("[SOLD] profile of", player.Name, "is locked by another server; saving stopped")
		canSave[player] = nil
		return false
	end
	if not ok then
		warn("[SOLD] save failed for", player.Name, err)
	end
	return ok
end
Profile.save = save

-- Claims the lock and reads the record. Returns (ok, raw record or nil).
local function claim(player: Player): (boolean, any)
	local s = store :: DataStore
	local errors = 0
	for attempt = 1, LOCK_WAIT_TRIES + 1 do
		local busy = false
		local raw: any = nil
		local ok, err = pcall(function()
			s:UpdateAsync(key(player), function(old: any)
				local lock = type(old) == "table" and old.Lock
				if type(lock) == "table" and lock.Job ~= JOB and os.time() - (tonumber(lock.Time) or 0) < LOCK_STALE and attempt <= LOCK_WAIT_TRIES then
					busy = true
					return nil -- abort the write; the other server is still saving it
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
				warn("[SOLD] profile load failed for", player.Name, "(session-only):", err)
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

local function migrateV2(player: Player): any
	local s = oldStore
	if not s then
		return nil
	end
	local ok, result = pcall(function()
		return s:GetAsync(key(player))
	end)
	return if ok then result else nil
end

local loadedHooks: { (Player) -> () } = {}
-- Runs once a player's profile is in (after the first Profile.changed).
function Profile.onLoaded(fn: (Player) -> ())
	table.insert(loadedHooks, fn)
end

local function load(player: Player)
	local raw: any = nil
	local ok = false
	if store then
		ok, raw = claim(player)
		if ok and raw == nil then
			raw = migrateV2(player) -- nil, or {Cash, UnitsWon, BestFind}
		end
	end
	if not player.Parent then
		if ok then
			-- they left while loading: give the lock back
			data[player], canSave[player] = Collection.normalize(raw), true
			save(player, true)
			data[player], canSave[player] = nil, nil
		end
		return
	end
	data[player] = Collection.normalize(raw)
	canSave[player] = ok or nil
	Profile.changed(player)
	for _, fn in loadedHooks do
		task.spawn(fn, player)
	end
end

local function setup(player: Player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	for _, name in { "Cash", "Worth" } do
		local v = Instance.new("IntValue")
		v.Name = name
		v.Parent = ls
	end
	ls.Parent = player
	-- placeholders until the profile arrives (bids and actions wait for isReady)
	player:SetAttribute("Cash", Config.StartingCash)
	player:SetAttribute("UnitsWon", 0)
	player:SetAttribute("NetWorth", Config.StartingCash)
	player:SetAttribute("IncomePerSec", 0)
	task.spawn(load, player)
end

function Profile.start(remote: RemoteEvent)
	snapshotRemote = remote
	for _, p in Players:GetPlayers() do
		setup(p)
	end
	Players.PlayerAdded:Connect(setup)
	Players.PlayerRemoving:Connect(function(p)
		save(p, true)
		data[p], canSave[p], snapshotQueued[p] = nil, nil, nil
	end)
	game:BindToClose(function()
		local pending = 0
		for p in data do
			pending += 1
			task.spawn(function()
				save(p, true)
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
			for p in data do
				task.spawn(save, p, false)
			end
		end
	end)
end

return Profile
