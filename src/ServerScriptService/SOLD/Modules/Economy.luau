--!strict
-- Player money and stats. Session only for Stage 2: everyone starts with Config.StartingCash.
-- shortcut: no DataStore yet (the place is unpublished, so DataStores are unavailable); add saving before launch.
-- Public numbers live in attributes (Cash, Profit, LotsWon) plus leaderstats for the player list.

local Players = game:GetService("Players")
local Config = require(game:GetService("ReplicatedStorage").SOLD.Shared.Config)

local Economy = {}
local collections: { [number]: { { Id: string, Value: number, Lot: string } } } = {}

local function stat(folder: Folder, name: string, value: number)
	local v = Instance.new("IntValue")
	v.Name = name
	v.Value = value
	v.Parent = folder
end

local function sync(player: Player)
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		(ls :: any).Cash.Value = player:GetAttribute("Cash")
		;(ls :: any).Profit.Value = player:GetAttribute("Profit")
	end
end

function Economy.setup(player: Player)
	player:SetAttribute("Cash", Config.StartingCash)
	player:SetAttribute("Profit", 0)
	player:SetAttribute("LotsWon", 0)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	stat(ls, "Cash", Config.StartingCash)
	stat(ls, "Profit", 0)
	ls.Parent = player
	collections[player.UserId] = {}
end

function Economy.cash(player: Player): number
	return (player:GetAttribute("Cash") :: number?) or 0
end

function Economy.charge(player: Player, amount: number): boolean
	local c = Economy.cash(player)
	if amount < 0 or c < amount then
		return false
	end
	player:SetAttribute("Cash", c - amount)
	sync(player)
	return true
end

-- Settle a won lot: the Claims desk buys the contents at appraisal; items are logged to the collection.
function Economy.settle(player: Player, paid: number, items: { { Id: string, Value: number } }, lotId: string)
	local total = 0
	local log = collections[player.UserId]
	for _, it in items do
		total += it.Value
		if log then
			table.insert(log, { Id = it.Id, Value = it.Value, Lot = lotId })
		end
	end
	player:SetAttribute("Cash", Economy.cash(player) + total)
	player:SetAttribute("Profit", ((player:GetAttribute("Profit") :: number?) or 0) + (total - paid))
	player:SetAttribute("LotsWon", ((player:GetAttribute("LotsWon") :: number?) or 0) + 1)
	sync(player)
end

function Economy.collection(player: Player)
	return collections[player.UserId] or {}
end

function Economy.start()
	for _, p in Players:GetPlayers() do
		Economy.setup(p)
	end
	Players.PlayerAdded:Connect(Economy.setup)
	Players.PlayerRemoving:Connect(function(p)
		collections[p.UserId] = nil
	end)
end

return Economy
