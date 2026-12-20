--!strict
-- Global "World's Richest" board: every 60 s each saving player's net worth goes into the
-- OrderedDataStore SOLD_NetWorth_v3 and the top 10 are read back into ReplicatedStorage.SOLD.GlobalTop
-- (StringValue, JSON [{Name, Worth, UserId}]). When the store is unavailable (unpublished Studio place)
-- the list is this server's players instead, refreshed more often so it stays live.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Collection = require(script.Parent.Collection)
local Profile = require(script.Parent.Profile)

local STORE = "SOLD_NetWorth_v3"
local PERIOD = 60
local FALLBACK_PERIOD = 5
local TOP = 10

export type Entry = { Name: string, Worth: number, UserId: number }

local Leaderboard = {}

local value = ReplicatedStorage.SOLD:FindFirstChild("GlobalTop") :: StringValue?
if not (value and value:IsA("StringValue")) then
	local v = Instance.new("StringValue")
	v.Name = "GlobalTop"
	v.Value = "[]"
	v.Parent = ReplicatedStorage.SOLD
	value = v
end
local out = value :: StringValue

local store: OrderedDataStore? = nil
do
	local ok, s = pcall(function()
		return DataStoreService:GetOrderedDataStore(STORE)
	end)
	if ok then
		store = s
	end
end

local names: { [number]: string } = {}
local function nameOf(userId: number): string
	local p = Players:GetPlayerByUserId(userId)
	if p then
		return p.DisplayName
	end
	if not names[userId] then
		local ok, n = pcall(function()
			return Players:GetNameFromUserIdAsync(userId)
		end)
		names[userId] = if ok then n else "Player " .. userId
	end
	return names[userId]
end

-- This server's players, richest first.
function Leaderboard.localTop(): { Entry }
	local list: { Entry } = {}
	for p, d in Profile.loaded() do
		table.insert(list, { Name = p.DisplayName, Worth = Collection.netWorth(d), UserId = p.UserId })
	end
	table.sort(list, function(a: Entry, b: Entry)
		return a.Worth > b.Worth
	end)
	while #list > TOP do
		table.remove(list)
	end
	return list
end

-- Publishes our players and reads the global top 10. Returns nil when the store is unavailable.
local function global(): { Entry }?
	local s = store
	if not s then
		return nil
	end
	for p, d in Profile.loaded() do
		if Profile.canSave(p) then -- session-only players' numbers aren't real progress
			local worth = Collection.netWorth(d)
			pcall(function()
				s:SetAsync(tostring(p.UserId), worth)
			end)
		end
	end
	local ok, page = pcall(function()
		return s:GetSortedAsync(false, TOP):GetCurrentPage()
	end)
	if not ok then
		return nil
	end
	local list: { Entry } = {}
	for _, e in page :: any do
		local id = tonumber(e.key)
		if id then
			table.insert(list, { Name = nameOf(id), Worth = tonumber(e.value) or 0, UserId = id })
		end
	end
	return list
end

function Leaderboard.start()
	task.spawn(function()
		local nextGlobal = 0
		local usingStore = false
		while true do
			if os.clock() >= nextGlobal then
				nextGlobal = os.clock() + PERIOD
				local list = global()
				usingStore = list ~= nil
				if list then
					out.Value = HttpService:JSONEncode(list)
				end
			end
			if not usingStore then
				out.Value = HttpService:JSONEncode(Leaderboard.localTop())
			end
			task.wait(if usingStore then PERIOD else FALLBACK_PERIOD)
		end
	end)
end

return Leaderboard
