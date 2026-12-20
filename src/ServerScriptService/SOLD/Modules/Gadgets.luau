--!strict
-- Gadget effects during an auction. Everything they reveal goes to one player via PeekInfo and comes
-- from the server's secret rolls; the client only names a gadget and (for the Magnifier) a container.
-- Crowbar has no server effect: the client sets HoldDuration 0 locally for owners (prompts are
-- shared instances, and a client-side HoldDuration only changes that client's hold).

local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").SOLD.Shared
local Items = require(Shared.Items)
local Config = require(Shared.Config)

local Loot = require(script.Parent.Loot)
local Profile = require(script.Parent.Profile)

local P = Config.Progression

export type Auction = { Phase: string, Containers: { Model }, Rolls: { [Model]: Loot.Roll } }

local Gadgets = {}

local peekInfo: RemoteEvent? = nil

function Gadgets.start(remote: RemoteEvent)
	peekInfo = remote
end

local function send(player: Player, payload: { [string]: any })
	if peekInfo then
		peekInfo:FireClient(player, payload)
	end
end

local function rareOrBetter(rarity: string): boolean
	local r = Items.Rarity[rarity]
	return r ~= nil and r.Order >= Items.Rarity.Rare.Order
end

-- Peek start: every Flashlight owner gets a private glint on each Rare+ container, 60% each
-- (rolled per player, so two owners comparing notes still can't be sure).
function Gadgets.flashlight(a: Auction, rng: Random)
	for _, player in Players:GetPlayers() do
		local d = Profile.get(player)
		if d and d.Gadgets.Flashlight then
			for _, m in a.Containers do
				local roll = a.Rolls[m]
				if roll and rareOrBetter(roll.Rarity) and rng:NextNumber() < P.FlashlightChance then
					send(player, { Kind = "Flashlight", Container = m })
				end
			end
		end
	end
end

-- Pure range for the Magnifier: +-spread around the true value, rounded outward to $5.
function Gadgets.magnifierRange(value: number): (number, number)
	return math.max(0, math.floor(value * (1 - P.MagnifierSpread) / 5) * 5), math.ceil(value * (1 + P.MagnifierSpread) / 5) * 5
end

-- `Use` action. container is whatever the client sent; it must be one of this auction's containers.
function Gadgets.use(player: Player, id: string, container: any, a: Auction): (boolean, string?)
	local d = Profile.get(player)
	if not d then
		return false, "Still loading."
	end
	if a.Phase ~= "Peek" and a.Phase ~= "Bidding" then
		return false, "Gadgets work while peeking or bidding."
	end
	if id == "Magnifier" then
		if d.Magnifier <= 0 then
			return false, "You have no Magnifiers."
		end
		local inst = if typeof(container) == "Instance" then container :: Instance else nil
		local m = if inst and inst:IsA("Model") then inst else nil
		local roll = m and a.Rolls[m]
		if not (m and roll) then
			return false, "Pick a container in this unit."
		end
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not (hrp and hrp:IsA("BasePart")) or (hrp.Position - m:GetPivot().Position).Magnitude > P.MagnifierRange then
			return false, "Get closer to that container."
		end
		d.Magnifier -= 1
		local low, high = Gadgets.magnifierRange(roll.Value)
		send(player, { Kind = "Magnifier", Container = m, Low = low, High = high })
	elseif id == "XRay" then
		if d.XRay <= 0 then
			return false, "You have no X-Rays."
		end
		if #a.Containers == 0 then
			return false, "No unit to scan."
		end
		d.XRay -= 1
		for _, m in a.Containers do
			local roll = a.Rolls[m]
			if roll then
				send(player, { Kind = "XRay", Container = m, Rarity = roll.Rarity })
			end
		end
	else
		return false, "That gadget can't be used."
	end
	Profile.changed(player)
	return true, nil
end

-- Lucky Charm owners roll mutations with better odds.
function Gadgets.lucky(player: Player): boolean
	local d = Profile.get(player)
	return d ~= nil and d.Gadgets.LuckyCharm == true
end

return Gadgets
