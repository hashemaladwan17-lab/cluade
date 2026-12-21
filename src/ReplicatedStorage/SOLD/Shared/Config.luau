--!strict
-- v2/v3 tuning. Server and client both read this; only the server acts on it
-- (clients use it for display: timers, ranges, thresholds).

export type Gadget = { Price: number, Kind: string, Name: string, Desc: string }
export type Product = { Id: number, Robux: number, Name: string, XRay: number, Cash: number, VaultKey: number }
-- Reward bundles (daily, gifts, codes, sets): any of these keys.
export type Reward = { Cash: number?, Magnifier: number?, XRay: number?, VaultKey: number? }
export type Size = { Label: string, Containers: { Min: number, Max: number }, KindMult: { [string]: number }, MaxSafes: number, Weight: number }
export type Pass = { Id: number, Robux: number, Name: string, Desc: string }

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
	-- v4 unit sizes (SOLD_Unit attribute Size; missing = Medium). KindMult scales Items.Containers weights.
	Sizes = table.freeze({
		Small = table.freeze({ Label = "SMALL", Containers = table.freeze({ Min = 3, Max = 5 }), KindMult = table.freeze({ Safe = 0, Trunk = 0.5, Sheet = 0.7 }), MaxSafes = 0, Weight = 40 }),
		Medium = table.freeze({ Label = "MEDIUM", Containers = table.freeze({ Min = 5, Max = 9 }), KindMult = table.freeze({}), MaxSafes = 1, Weight = 40 }),
		Large = table.freeze({ Label = "LARGE", Containers = table.freeze({ Min = 9, Max = 14 }), KindMult = table.freeze({ Box = 0.6, Sheet = 1.5, Trunk = 2, Safe = 3 }), MaxSafes = 2, Weight = 20 }),
	}) :: { [string]: Size },
	SizeOrder = table.freeze({ "Small", "Medium", "Large" }),
	RecentUnits = 4, -- don't repeat any of the last N units (when there are enough units)

	-- NPC rivals. Ids are negative (HighBidderId < 0 means NPC).
	-- Frac: hidden max as a fraction of their noisy estimate of the unit's worth (< 1 so they profit on average).
	-- Interest: chance they join a given auction. Snipe: chance they try one last-second bid per auction.
	Rivals = table.freeze({
		table.freeze({ Id = -1, Name = "Big Earl", FracMin = 0.55, FracMax = 0.85, Interest = 0.9, Snipe = 0.15, ThinkMin = 0.7, ThinkMax = 2.2 }),
		table.freeze({ Id = -2, Name = "Dotty", FracMin = 0.5, FracMax = 0.78, Interest = 0.8, Snipe = 0.45, ThinkMin = 1.2, ThinkMax = 3.4 }),
		table.freeze({ Id = -3, Name = "The Collector", FracMin = 0.62, FracMax = 0.9, Interest = 0.6, Snipe = 0.3, ThinkMin = 1.5, ThinkMax = 4.0 }),
	}),

	-- v3 progression (docs/V3_PROGRESSION.md). The server applies these; clients show them.
	Progression = table.freeze({
		IncomeRate = 0.01, -- $/s per displayed collectible = max(1, floor(Value * IncomeRate)) * multiplier
		IndexBonus = 0.01, -- +1% income per distinct item ever found (Collection Book)
		SetBonus = 0.05, -- +5% income per completed book set
		DoubleCashMult = 2, -- DoubleCash game pass
		-- Checked rarest first; Chance is per find. Value = base roll * Mult.
		Mutations = table.freeze({
			table.freeze({ Id = "Rainbow", Mult = 5, Chance = 0.005 }),
			table.freeze({ Id = "Diamond", Mult = 3, Chance = 0.02 }),
			table.freeze({ Id = "Gold", Mult = 2, Chance = 0.07 }),
		}),
		LuckyMult = 1.5, -- LuckyCharm scales every mutation chance
		BaseSlots = 8, -- pedestals to start
		MaxSlots = 16, -- cap from ExtraPedestal upgrades
		VipSlots = 4, -- VIP pass adds these on top of the cap (20 pedestals per plot)
		PedestalBase = 1500, -- ExtraPedestal price = floor(PedestalBase * PedestalGrowth ^ ownedExtra)
		PedestalGrowth = 1.45,
		InventoryCap = 60, -- displayed ones count; new finds past this auto-sell
		FlashlightChance = 0.6, -- per Rare+ container at Peek start
		MagnifierSpread = 0.25, -- value range +-25%
		MagnifierRange = 30, -- studs from the player to the container
		DisplayHeight = 2.5, -- showroom model height in studs
	}),

	-- Cash shop. Kind: "Permanent" (owned once), "Consumable" (count), "Upgrade" (ExtraPedestal, scaling price).
	Gadgets = table.freeze({
		Flashlight = table.freeze({ Price = 1500, Kind = "Permanent", Name = "Flashlight", Desc = "Rare+ containers glint when the doors go up (60% each)." }),
		Magnifier = table.freeze({ Price = 300, Kind = "Consumable", Name = "Magnifier", Desc = "Use on a container: see its value range (+-25%)." }),
		XRay = table.freeze({ Price = 4000, Kind = "Consumable", Name = "X-Ray", Desc = "See the rarity of every container in the unit." }),
		LuckyCharm = table.freeze({ Price = 12000, Kind = "Permanent", Name = "Lucky Charm", Desc = "Mutation chances x1.5." }),
		Crowbar = table.freeze({ Price = 2500, Kind = "Permanent", Name = "Crowbar", Desc = "Open containers instantly." }),
		ExtraPedestal = table.freeze({ Price = 1500, Kind = "Upgrade", Name = "Extra Pedestal", Desc = "+1 pedestal in your showroom." }),
	}) :: { [string]: Gadget },
	GadgetOrder = table.freeze({ "Flashlight", "Magnifier", "XRay", "LuckyCharm", "Crowbar", "ExtraPedestal" }),

	-- Robux. Id 0 = not created yet: in Studio a purchase request is granted directly for testing.
	-- Robux is the display price; the real price is whatever is set on Roblox.
	Products = table.freeze({
		VaultKey1 = table.freeze({ Id = 3749123285, Robux = 99, Name = "1 Vault Key", XRay = 0, Cash = 0, VaultKey = 1 }),
		VaultKey3 = table.freeze({ Id = 3749123290, Robux = 249, Name = "3 Vault Keys", XRay = 0, Cash = 0, VaultKey = 3 }),
		XRay1 = table.freeze({ Id = 3749117161, Robux = 25, Name = "1 X-Ray", XRay = 1, Cash = 0, VaultKey = 0 }),
		XRay5 = table.freeze({ Id = 3749117321, Robux = 99, Name = "5 X-Rays", XRay = 5, Cash = 0, VaultKey = 0 }),
		Cash25k = table.freeze({ Id = 3749117329, Robux = 49, Name = "$25,000", XRay = 0, Cash = 25000, VaultKey = 0 }),
		Cash150k = table.freeze({ Id = 3749117344, Robux = 199, Name = "$150,000", XRay = 0, Cash = 150000, VaultKey = 0 }),
	}) :: { [string]: Product },
	Passes = table.freeze({
		DoubleCash = table.freeze({ Id = 2130449804, Robux = 249, Name = "2x Cash", Desc = "Double showroom income." }),
		VIP = table.freeze({ Id = 2132591110, Robux = 199, Name = "VIP", Desc = "+4 pedestals and a gold name tag." }),
	}) :: { [string]: Pass },

	-- v5 money sinks (docs/V5_RANKS.md). Rank n (1-based) costs Cost * (1 + Rebirths) cash and needs Need
	-- distinct items in the Collection Book. Income = base * (1 + ... + RankBonus*(Rank-1) + Showroom bonus)
	-- * (1 + RebirthBonus*Rebirths) * DoubleCash.
	Ranks = table.freeze({
		table.freeze({ Name = "Rookie", Cost = 0, Need = 0 }),
		table.freeze({ Name = "Picker", Cost = 25000, Need = 5 }),
		table.freeze({ Name = "Hustler", Cost = 80000, Need = 10 }),
		table.freeze({ Name = "Dealer", Cost = 250000, Need = 16 }),
		table.freeze({ Name = "Broker", Cost = 700000, Need = 22 }),
		table.freeze({ Name = "Appraiser", Cost = 2000000, Need = 30 }),
		table.freeze({ Name = "Tycoon", Cost = 6000000, Need = 38 }),
		table.freeze({ Name = "Mogul", Cost = 18000000, Need = 48 }),
		table.freeze({ Name = "Baron", Cost = 50000000, Need = 58 }),
		table.freeze({ Name = "Kingpin", Cost = 150000000, Need = 70 }),
	}),
	RankBonus = 0.1, -- +10% income per rank above Rookie
	-- Rebirth: at max rank, pay Base * Growth^Rebirths. Cash and rank reset; items, book, gadgets, keys stay.
	Rebirth = table.freeze({ Base = 250000000, Growth = 3, Bonus = 0.5, Keys = 3, StartCash = 25000 }),
	-- Showroom upgrade levels: +Bonus income each, price Base * Growth^level. Kept on rebirth.
	ShowroomUp = table.freeze({ Max = 10, Base = 100000, Growth = 2.4, Bonus = 0.2 }),
	-- High-stakes auctions. Picked at intermission when someone in the server has Rank >= Rank.
	-- Every item is worth Mult x, and with chance Lucky it is rolled twice keeping the better one.
	-- Only players with that rank can bid (rivals always can).
	Stakes = table.freeze({
		Gold = table.freeze({ Label = "GOLD", Rank = 4, Chance = 0.35, Mult = 3, Lucky = 0.35 }),
		Diamond = table.freeze({ Label = "DIAMOND", Rank = 7, Chance = 0.25, Mult = 10, Lucky = 0.6 }),
	}),
	StakesOrder = table.freeze({ "Diamond", "Gold" }), -- checked first to last

	-- v4 Mega Vault: 1 Vault Key = Rolls items rolled with Odds (percent, sums to 100). Shown to players before buying.
	Vault = table.freeze({
		Rolls = 6,
		Cooldown = 6, -- seconds between opens per player
		Odds = table.freeze({ Uncommon = 10, Rare = 45, Epic = 32.5, Legendary = 10.3, Mythic = 2, Secret = 0.2 }),
	}),

	-- v4 retention (docs/V4_PLAN.md section 4)
	Retention = table.freeze({
		OfflineMax = 3 * 3600, -- seconds of offline earnings at most
		OfflineMin = 60,
		OfflineRate = 0.5, -- fraction of IncomePerSec earned while away
		-- 7-day streak (UTC days); missing a day restarts at day 1, day 7 wraps to 1
		Daily = table.freeze({
			table.freeze({ Cash = 1000 }),
			table.freeze({ Magnifier = 2 }),
			table.freeze({ Cash = 5000 }),
			table.freeze({ XRay = 1 }),
			table.freeze({ Cash = 15000 }),
			table.freeze({ Magnifier = 3, XRay = 1 }),
			table.freeze({ VaultKey = 1 }),
		}) :: { Reward },
		-- per-session playtime gifts (minutes since join)
		Gifts = table.freeze({
			table.freeze({ Minutes = 5, Reward = table.freeze({ Cash = 750 }) }),
			table.freeze({ Minutes = 15, Reward = table.freeze({ Magnifier = 1 }) }),
			table.freeze({ Minutes = 30, Reward = table.freeze({ XRay = 1 }) }),
			table.freeze({ Minutes = 60, Reward = table.freeze({ VaultKey = 1 }) }),
		}) :: { { Minutes: number, Reward: Reward } },
		FriendBoost = 0.1, -- income per friend in the server
		FriendBoostMax = 0.4,
		-- set completion, once per set: Cash * items in the set, plus VaultKey keys
		SetReward = table.freeze({ Cash = 2500, VaultKey = 1 }), -- Cash is per item in the set
	}),

	-- Codes: case-insensitive, once per profile. Keys must be UPPER CASE.
	Codes = table.freeze({
		SOLD = table.freeze({ Cash = 5000 }),
		VAULT = table.freeze({ VaultKey = 1 }),
		XRAY = table.freeze({ XRay = 2 }),
	}) :: { [string]: Reward },
})
