--!strict
-- Client view of the gameplay contract: remotes, AuctionState attributes and unit lookup.
-- The server creates these while the client may already be running, so everything waits.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SOLD = ReplicatedStorage:WaitForChild("SOLD")

local Net = {}

local remotes: Folder? = nil
local state: Instance? = nil

function Net.remotes(): Folder
	if not remotes then
		remotes = SOLD:WaitForChild("Remotes") :: Folder
	end
	return remotes :: Folder
end

function Net.remote(name: string): RemoteEvent
	return Net.remotes():WaitForChild(name) :: RemoteEvent
end

-- The AuctionState folder (yields until the server makes it).
function Net.state(): Instance
	if not state then
		state = SOLD:WaitForChild("AuctionState")
	end
	return state :: Instance
end

function Net.get(attr: string): any
	return Net.state():GetAttribute(attr)
end

function Net.phase(): string
	return Net.get("Phase") or "Intermission"
end

function Net.timeLeft(): number
	local ends = Net.get("EndsAt")
	if type(ends) ~= "number" then
		return 0
	end
	return math.max(0, ends - workspace:GetServerTimeNow())
end

-- Fires `fn()` whenever any listed attribute changes. Returns the connections.
function Net.watch(attrs: { string }, fn: () -> ()): { RBXScriptConnection }
	local s = Net.state()
	local out = {}
	for _, a in attrs do
		table.insert(out, s:GetAttributeChangedSignal(a):Connect(fn))
	end
	return out
end

-- Unit model for "B-03" (units are ModelStreamingMode Persistent, so they are present).
function Net.unit(unitId: string?): Model?
	if not unitId then
		return nil
	end
	for _, u in CollectionService:GetTagged("SOLD_Unit") do
		if u:IsA("Model") and u:GetAttribute("UnitId") == unitId then
			return u
		end
	end
	return nil
end

function Net.unitPart(unitId: string?, child: string): BasePart?
	local u = Net.unit(unitId)
	local p = u and u:FindFirstChild(child)
	return if p and p:IsA("BasePart") then p else nil
end

-- "Small" / "Medium" / "Large" for the current auction (v4), or nil when the server doesn't say.
function Net.unitSize(): string?
	local s = Net.get("UnitSize")
	if type(s) ~= "string" then
		local u = Net.unit(Net.get("UnitId"))
		s = u and u:GetAttribute("Size")
	end
	return if type(s) == "string" and s ~= "" then s else nil
end

function Net.me(): Player
	return Players.LocalPlayer
end

function Net.rootPart(): BasePart?
	local ch = Players.LocalPlayer.Character
	local r = ch and ch:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

function Net.cash(): number
	local p = Players.LocalPlayer
	local v = p:GetAttribute("Cash")
	if type(v) == "number" then
		return v
	end
	local ls = p:FindFirstChild("leaderstats")
	local c = ls and ls:FindFirstChild("Cash")
	return if c and c:IsA("ValueBase") then (c :: any).Value else 0
end

---------------------------------------------------------------- v3 progression
-- Latest `Profile` snapshot from the server (nil until the first one arrives).
Net.profile = nil :: any
local profileChanged = Instance.new("BindableEvent")
Net.ProfileChanged = profileChanged.Event
local listening = false

-- Calls fn(profile) now (if known) and on every new snapshot.
function Net.onProfile(fn: (any) -> ()): RBXScriptConnection
	if not listening then
		listening = true
		task.spawn(function()
			Net.remote("Profile").OnClientEvent:Connect(function(p: any)
				if type(p) == "table" then
					Net.profile = p
					profileChanged:Fire(p)
				end
			end)
		end)
	end
	if Net.profile then
		task.spawn(fn, Net.profile)
	end
	return profileChanged.Event:Connect(fn)
end

local action: RemoteFunction? = nil
-- Action remote: never throws; a missing/failed server answer becomes { ok = false }.
function Net.action(name: string, args: { [string]: any }?): { ok: boolean, err: string? }
	if not action then
		action = Net.remotes():WaitForChild("Action") :: RemoteFunction
	end
	local ok, res = pcall(function()
		return (action :: RemoteFunction):InvokeServer(name, args or {})
	end)
	if not ok then
		return { ok = false, err = "Server didn't answer, try again" }
	elseif type(res) ~= "table" then
		return { ok = false, err = nil }
	end
	return { ok = res.ok == true, err = if type(res.err) == "string" then res.err else nil }
end

Net.BidRange = 45 -- studs from the active unit's Front (mirrors the server)

return Net
