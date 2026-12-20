--!strict
-- NPC rival bidders. Each has a hidden max = (noisy estimate of the unit's worth) x (a fraction < 1),
-- so on average they only win units they profit on and a player can always outbid them.
-- Timing is human-ish: random think delays, a reaction delay after being outbid,
-- more likely to bid as the clock runs down, and an occasional last-second snipe.

local Config = require(game:GetService("ReplicatedStorage").SOLD.Shared.Config)
local Bidding = require(script.Parent.Bidding)

export type Rival = {
	Id: number,
	Name: string,
	Max: number,
	NextThink: number,
	SeenLeader: number?,
	SnipeTried: boolean,
	Snipe: number,
	ThinkMin: number,
	ThinkMax: number,
}

local Rivals = {}

-- expected: catalog expected value of the unit's containers; actual: true rolled total.
function Rivals.prepare(rng: Random, expected: number, actual: number, now: number, scale: number): { Rival }
	-- they "read" the unit: part catalog sense, part what they can see, capped so a jackpot doesn't make them crazy
	local base = 0.4 * expected + 0.6 * math.min(actual, 2.5 * expected)
	local out: { Rival } = {}
	for _, def in Config.Rivals do
		if rng:NextNumber() < def.Interest then
			local estimate = base * (0.8 + 0.4 * rng:NextNumber())
			local frac = def.FracMin + rng:NextNumber() * (def.FracMax - def.FracMin)
			table.insert(out, {
				Id = def.Id,
				Name = def.Name,
				Max = math.floor(estimate * frac),
				NextThink = now + (1.5 + rng:NextNumber() * 3) * scale, -- nobody bids the instant it opens
				SeenLeader = nil,
				SnipeTried = false,
				Snipe = def.Snipe,
				ThinkMin = def.ThinkMin,
				ThinkMax = def.ThinkMax,
			})
		end
	end
	if #out == 0 then
		-- always at least one rival so a solo player gets a real auction
		local def = Config.Rivals[rng:NextInteger(1, #Config.Rivals)]
		table.insert(out, {
			Id = def.Id,
			Name = def.Name,
			Max = math.floor(base * (0.8 + 0.4 * rng:NextNumber()) * def.FracMin),
			NextThink = now + 2 * scale,
			SeenLeader = nil,
			SnipeTried = false,
			Snipe = def.Snipe,
			ThinkMin = def.ThinkMin,
			ThinkMax = def.ThinkMax,
		})
	end
	return out
end

-- Returns the one rival who decides to bid this tick (or nil). The caller places the bid.
-- phaseLen: the (scaled) nominal Bidding length; scale: TimeScale.
function Rivals.step(list: { Rival }, s: Bidding.State, now: number, phaseLen: number, rng: Random, scale: number): Rival?
	local nextBid = Bidding.nextAmount(s)
	local remaining = s.EndsAt - now
	for _, r in list do
		if s.LeaderId == r.Id then
			r.SeenLeader = r.Id
			continue
		end
		if nextBid > r.Max then
			continue
		end
		if s.LeaderId ~= r.SeenLeader then
			-- someone else just took the lead: a human needs a moment to react
			r.SeenLeader = s.LeaderId
			r.NextThink = math.max(r.NextThink, now + (0.6 + rng:NextNumber() * 1.2) * scale)
		end
		-- one shot at a last-second snipe per auction (going twice territory)
		if not r.SnipeTried and remaining <= 1.6 * scale and remaining > 0.25 * scale then
			r.SnipeTried = true
			if rng:NextNumber() < r.Snipe then
				return r
			end
		end
		if now >= r.NextThink then
			r.NextThink = now + (r.ThinkMin + rng:NextNumber() * (r.ThinkMax - r.ThinkMin)) * scale
			local lateness = 1 - math.clamp(remaining / phaseLen, 0, 1)
			local nearMax = nextBid / math.max(1, r.Max)
			local p = if #s.History == 0 then 0.35 else (0.2 + 0.6 * lateness) * (1 - 0.55 * nearMax * nearMax)
			if rng:NextNumber() < p then
				return r
			end
		end
	end
	return nil
end

return Rivals
