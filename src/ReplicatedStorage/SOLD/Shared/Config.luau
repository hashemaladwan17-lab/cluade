--!strict
-- Tuning for the playable auction (Stage 2). Server and client both read this,
-- but only the server acts on it: clients use it for display timing.

return table.freeze({
	StartingCash = 5000,
	AppraisalsPerLot = 3, -- limited inspection tool uses per player per lot

	-- seconds per phase (Bidding is the minimum; late bids extend it)
	Phases = table.freeze({
		Preview = 90,
		Call = 20,
		Bidding = 20,
		Results = 9,
		Passed = 6,
		Intermission = 10,
	}),

	AntiSnipe = 8, -- a bid always leaves at least this many seconds on the clock
	GoingOnce = 6,
	GoingTwice = 3,
	BidCooldown = 0.35, -- per player, seconds between accepted bid requests

	-- A house "phone bidder" keeps small servers competitive. It bids up to a hidden
	-- limit based on the lot's ordinary contents (it never knows about exceptional finds).
	Absentee = table.freeze({
		Enabled = true,
		Name = "Phone bidder",
		MinFrac = 0.4,
		MaxFrac = 0.85,
		ThinkMin = 1.2,
		ThinkMax = 3.5,
		KnowsUpTo = 4000, -- per-item value cap on what it "sees"
	}),

	BidZone = "Floor", -- players must stand in this zone (Shared.Zones) to bid
})
