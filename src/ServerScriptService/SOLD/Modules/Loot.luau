--!strict
-- Pure rolls: container kinds, the secret item inside each, and the unit's opening bid.
-- No Instances, so SelfTest can drive it with a seeded Random.

local Shared = game:GetService("ReplicatedStorage").SOLD.Shared
local Items = require(Shared.Items)
local Config = require(Shared.Config)

export type Roll = { ItemId: string, Name: string, Rarity: string, Value: number }

local Loot = {}

local function weighted(rng: Random, keys: { string }, weightOf: (string) -> number): string
	local total = 0
	for _, k in keys do
		total += weightOf(k)
	end
	local r = rng:NextNumber() * total
	for _, k in keys do
		r -= weightOf(k)
		if r <= 0 then
			return k
		end
	end
	return keys[#keys]
end

-- Safes are capped per unit (the size's MaxSafes) to keep them special; mult = the size's KindMult.
function Loot.pickKind(rng: Random, allowSafe: boolean, mult: { [string]: number }?): string
	return weighted(rng, Items.ContainerOrder, function(k)
		if k == "Safe" and not allowSafe then
			return 0
		end
		return Items.Containers[k].Weight * (if mult and mult[k] then mult[k] else 1)
	end)
end

local function rollRarityFrom(odds: { [string]: number }, rng: Random): string
	return weighted(rng, Items.RarityOrder, function(r)
		if #Items.ofRarity(r) == 0 then
			return 0
		end
		return odds[r] or 0
	end)
end

function Loot.rollRarity(kind: string, rng: Random): string
	return rollRarityFrom(Items.Containers[kind].Odds, rng)
end

-- One item rolled with explicit rarity odds (percent), e.g. Config.Vault.Odds.
function Loot.rollOdds(odds: { [string]: number }, rng: Random): Roll
	local rarity = rollRarityFrom(odds, rng)
	local pool = Items.ofRarity(rarity)
	local it = pool[rng:NextInteger(1, #pool)]
	-- round to $5 but stay inside the item's band
	local value = math.clamp(math.floor(rng:NextInteger(it.Min, it.Max) / 5 + 0.5) * 5, it.Min, it.Max)
	return { ItemId = it.Id, Name = it.Name, Rarity = rarity, Value = value }
end

function Loot.roll(kind: string, rng: Random): Roll
	return Loot.rollOdds(Items.Containers[kind].Odds, rng)
end

function Loot.expected(kinds: { string }): number
	local ev = 0
	for _, k in kinds do
		ev += Items.expectedValue(k)
	end
	return ev
end

-- 20-30% of expected value, rounded to $50, at least $100.
function Loot.openingBid(expected: number, rng: Random): number
	local frac = Config.OpeningFrac.Min + rng:NextNumber() * (Config.OpeningFrac.Max - Config.OpeningFrac.Min)
	return math.max(100, math.floor(expected * frac / 50 + 0.5) * 50)
end

return Loot
