--!strict
-- Player money and stats. Public numbers live in player attributes (Cash, UnitsWon, BestFind)
-- plus leaderstats (Cash, Units) for the player list.
-- Saving: DataStore with pcall. When DataStores are unavailable (unpublished place / Studio without
-- API access) a failed load marks the player session-only, and we never save over their real data.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local Config = require(game:GetService("ReplicatedStorage").SOLD.Shared.Config)

local STORE_NAME = "SOLD_v2"
local AUTOSAVE = 120

type Profile = { Cash: number, UnitsWon: number, BestFind: number }

local Economy = {}

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	end
end

local ready: { [Player]: boolean } = {} -- data loaded (or given up); bids wait for this
local canSave: { [Player]: boolean } = {} -- only true when the load actually succeeded

local function key(player: Player): string
	return "p_" .. player.UserId
end

local function num(player: Player, name: string): number
	return (player:GetAttribute(name) :: number?) or 0
end

local function sync(player: Player)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		return
	end
	local cash = ls:FindFirstChild("Cash") :: IntValue?
	local units = ls:FindFirstChild("Units") :: IntValue?
	if cash then
		cash.Value = num(player, "Cash")
	end
	if units then
		units.Value = num(player, "UnitsWon")
	end
end

local function apply(player: Player, p: Profile)
	player:SetAttribute("Cash", p.Cash)
	player:SetAttribute("UnitsWon", p.UnitsWon)
	player:SetAttribute("BestFind", p.BestFind)
	sync(player)
end

local function save(player: Player)
	if not (store and canSave[player]) then
		return
	end
	local data: Profile = { Cash = num(player, "Cash"), UnitsWon = num(player, "UnitsWon"), BestFind = num(player, "BestFind") }
	local s = store :: DataStore
	local ok, err = pcall(function()
		s:SetAsync(key(player), data, { player.UserId })
	end)
	if not ok then
		warn("[SOLD] save failed for", player.Name, err)
	end
end

local function load(player: Player)
	if store then
		local s = store :: DataStore
		local ok, result = pcall(function()
			return s:GetAsync(key(player))
		end)
		if ok then
			canSave[player] = true
			if type(result) == "table" and player.Parent then
				local r = result :: any
				apply(player, {
					Cash = math.max(0, tonumber(r.Cash) or Config.StartingCash),
					UnitsWon = math.max(0, tonumber(r.UnitsWon) or 0),
					BestFind = math.max(0, tonumber(r.BestFind) or 0),
				})
			end
		end
		-- not ok: DataStores unavailable; silently session-only
	end
	ready[player] = true
end

function Economy.setup(player: Player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	for _, name in { "Cash", "Units" } do
		local v = Instance.new("IntValue")
		v.Name = name
		v.Parent = ls
	end
	ls.Parent = player
	apply(player, { Cash = Config.StartingCash, UnitsWon = 0, BestFind = 0 })
	task.spawn(load, player)
end

function Economy.isReady(player: Player): boolean
	return ready[player] == true
end

function Economy.cash(player: Player): number
	return num(player, "Cash")
end

function Economy.setCash(player: Player, amount: number)
	player:SetAttribute("Cash", math.max(0, math.floor(amount)))
	sync(player)
end

function Economy.charge(player: Player, amount: number): boolean
	local c = Economy.cash(player)
	if amount < 0 or c < amount then
		return false
	end
	Economy.setCash(player, c - amount)
	return true
end

-- Credit a found item's value; tracks BestFind.
function Economy.credit(player: Player, value: number)
	Economy.setCash(player, Economy.cash(player) + value)
	if value > num(player, "BestFind") then
		player:SetAttribute("BestFind", value)
	end
end

function Economy.addUnit(player: Player)
	player:SetAttribute("UnitsWon", num(player, "UnitsWon") + 1)
	sync(player)
end

function Economy.start()
	for _, p in Players:GetPlayers() do
		Economy.setup(p)
	end
	Players.PlayerAdded:Connect(Economy.setup)
	Players.PlayerRemoving:Connect(function(p)
		save(p)
		ready[p] = nil
		canSave[p] = nil
	end)
	game:BindToClose(function()
		local pending = 0
		for _, p in Players:GetPlayers() do
			pending += 1
			task.spawn(function()
				save(p)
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
				task.spawn(save, p)
			end
		end
	end)
end

return Economy
