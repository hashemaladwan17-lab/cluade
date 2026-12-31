--!strict
-- The war outlives the server: where the front stood, what the armies had left, and who has won how often.
-- One key for the whole game. A new server takes the front up where the last save left it; victories are added up
-- over all servers. If the first read fails, nothing is ever written, so an outage can't wipe the war.
-- shortcut: one key for all servers, written every two minutes by each; a few hundred servers, then it needs a queue.
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)
local Rules = require(ReplicatedStorage.War.Rules)

local Campaign = {
	Owner = {} :: { string },
	Active = 3,
	Stock = { Red = Config.War.Start, Blue = Config.War.Start } :: { [string]: number },
	Won = { Red = 0, Blue = 0 } :: { [string]: number }, -- operations, on all servers
}
Campaign.Owner, Campaign.Active = Rules.front(nil, nil, #Config.Sectors)
local fresh: { [string]: number } = { Red = 0, Blue = 0 } -- won here and not saved yet
local canSave = false
local store: DataStore? = nil
pcall(function()
	store = DataStoreService:GetDataStore("BlackRidge_War_v1")
end)

local function count(n: any): number
	return if type(n) == "number" and n >= 0 and n < 1e9 then math.floor(n) else 0
end

function Campaign.win(team: string)
	Campaign.Won[team] += 1
	fresh[team] += 1
end

function Campaign.save(): boolean
	local s = store
	if not (s and canSave) then
		return false
	end
	local added = fresh -- taken out, so that two saves at the same time can't both count them
	fresh = { Red = 0, Blue = 0 }
	local won: { [string]: number } = {}
	local ok, err = pcall(function()
		s:UpdateAsync("war", function(old: any)
			local before = if type(old) == "table" and type(old.Won) == "table" then old.Won else {}
			for team, n in added do
				won[team] = count(before[team]) + n
			end
			return { Active = Campaign.Active, Holder = Campaign.Owner[Campaign.Active], Stock = { Red = math.floor(Campaign.Stock.Red), Blue = math.floor(Campaign.Stock.Blue) }, Won = won, Time = os.time() }
		end)
	end)
	if not ok then
		warn("[War] the front was not saved:", err)
		for team, n in added do
			fresh[team] += n
		end
		return false
	end
	for team, n in won do
		Campaign.Won[team] = n + fresh[team]
	end
	return true
end

-- Yields. Call once, before the fighting starts.
function Campaign.load()
	local s = store
	if not s then
		return
	end
	local ok, raw = false, nil :: any
	for attempt = 1, 3 do
		ok, raw = pcall(function()
			return s:GetAsync("war")
		end)
		if ok then
			break
		end
		task.wait(attempt)
	end
	canSave = ok
	if not ok then
		warn("[War] the front was not loaded (this server won't save it):", raw)
	elseif type(raw) == "table" then
		Campaign.Owner, Campaign.Active = Rules.front(raw.Active, raw.Holder, #Config.Sectors)
		for team in Campaign.Won do
			Campaign.Won[team] = count(type(raw.Won) == "table" and raw.Won[team])
			Campaign.Stock[team] = math.clamp(count(type(raw.Stock) == "table" and raw.Stock[team]), Config.War.Low, Config.War.Most)
		end
	end
	game:BindToClose(Campaign.save)
	task.spawn(function()
		while true do
			task.wait(Config.War.SaveEvery * (0.8 + math.random() * 0.4))
			Campaign.save()
		end
	end)
end

return Campaign
