--!strict
-- Bidding rules for one lot. Pure logic (no Instances), so it can be tested with fake bidders.
-- The server is the only caller; clients just ask "bid", the amount is always computed here.

local Config = require(game:GetService("ReplicatedStorage").SOLD.Shared.Config)

export type Bidder = { Id: number, Name: string, Cash: number }
export type Entry = { Id: number, Name: string, Amount: number, At: number }
export type State = {
	Opening: number,
	Amount: number, -- current high bid (or opening bid when History is empty)
	LeaderId: number?,
	LeaderName: string?,
	EndsAt: number,
	History: { Entry },
	LastBidAt: { [number]: number },
}

local Bidding = {}

function Bidding.increment(amount: number): number
	if amount < 2000 then
		return 100
	elseif amount < 10000 then
		return 250
	elseif amount < 50000 then
		return 1000
	end
	return 2500
end

function Bidding.new(opening: number, now: number, seconds: number): State
	return { Opening = opening, Amount = opening, LeaderId = nil, LeaderName = nil, EndsAt = now + seconds, History = {}, LastBidAt = {} }
end

-- The price this bidder would pay if they bid now.
function Bidding.nextAmount(s: State): number
	if #s.History == 0 then
		return s.Opening
	end
	return s.Amount + Bidding.increment(s.Amount)
end

-- Returns ok, reason ("closed" | "leading" | "cash" | "cooldown"), amount
function Bidding.tryBid(s: State, b: Bidder, now: number): (boolean, string?, number?)
	if now >= s.EndsAt then
		return false, "closed", nil
	end
	if s.LeaderId == b.Id then
		return false, "leading", nil
	end
	local last = s.LastBidAt[b.Id]
	if last and now - last < Config.BidCooldown then
		return false, "cooldown", nil
	end
	local amount = Bidding.nextAmount(s)
	if b.Cash < amount then
		return false, "cash", amount
	end
	s.LastBidAt[b.Id] = now
	s.Amount = amount
	s.LeaderId = b.Id
	s.LeaderName = b.Name
	table.insert(s.History, { Id = b.Id, Name = b.Name, Amount = amount, At = now })
	-- anti-snipe: a late bid always leaves time to answer it
	s.EndsAt = math.max(s.EndsAt, now + Config.AntiSnipe)
	return true, nil, amount
end

-- Who actually buys at the hammer: the highest bid whose bidder is still here and can pay.
-- canPay(id, amount) is supplied by the caller.
function Bidding.winner(s: State, canPay: (number, number) -> boolean): Entry?
	for i = #s.History, 1, -1 do
		local e = s.History[i]
		if canPay(e.Id, e.Amount) then
			return e
		end
	end
	return nil
end

return Bidding
