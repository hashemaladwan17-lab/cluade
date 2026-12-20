--!strict
-- v2 tuning. Server and client both read this; only the server acts on it
-- (clients use it for display: timers, ranges, thresholds).

return table.freeze({
	StartingCash = 2500,

	-- seconds per phase (Studio may scale these with the TimeScale attribute on the GameServer script)
	Phases = table.freeze({
		Intermission = 20, -- next unit announced
		Peek = 25, -- door up, Barrier on, look in from the door
		Bidding = 20, -- minimum; late bids extend it (AntiSnipe)
		Opening = 50, -- max; ends early when every container is open
		Closing = 5, -- door rolls down, containers cleared
	}),

	AntiSnipe = 8, -- a bid in the last AntiSnipe seconds resets the clock to AntiSnipe
	GoingOnce = 6, -- "going once" when this many seconds remain
	GoingTwice = 3,
	BidCooldown = 0.35, -- per bidder, seconds between accepted bids
	BidRange = 45, -- studs from the unit's Front part (HumanoidRootPart position)

	Containers = table.freeze({ Min = 5, Max = 9, PromptDistance = 10 }),
	OpeningFrac = table.freeze({ Min = 0.2, Max = 0.3 }), -- opening bid as a fraction of expected value
	RecentUnits = 4, -- don't repeat any of the last N units (when there are enough units)

	-- NPC rivals. Ids are negative (HighBidderId < 0 means NPC).
	-- Frac: hidden max as a fraction of their noisy estimate of the unit's worth (< 1 so they profit on average).
	-- Interest: chance they join a given auction. Snipe: chance they try one last-second bid per auction.
	Rivals = table.freeze({
		table.freeze({ Id = -1, Name = "Big Earl", FracMin = 0.55, FracMax = 0.85, Interest = 0.9, Snipe = 0.15, ThinkMin = 0.7, ThinkMax = 2.2 }),
		table.freeze({ Id = -2, Name = "Dotty", FracMin = 0.5, FracMax = 0.78, Interest = 0.8, Snipe = 0.45, ThinkMin = 1.2, ThinkMax = 3.4 }),
		table.freeze({ Id = -3, Name = "The Collector", FracMin = 0.62, FracMax = 0.9, Interest = 0.6, Snipe = 0.3, ThinkMin = 1.5, ThinkMax = 4.0 }),
	}),
})
