--!strict
-- Pure-logic self-check. require() it (or a clone of the Modules folder) from the command bar /
-- execute_luau in Edit mode: returns "ok" or throws with the first failed assertion.

local Shared = game:GetService("ReplicatedStorage").SOLD.Shared
local Items = require(Shared.Items)
local Config = require(Shared.Config)
local Bidding = require(script.Parent.Bidding)
local Loot = require(script.Parent.Loot)
local Containers = require(script.Parent.Containers)
local Collection = require(script.Parent.Collection)

local function check(cond: any, msg: string)
	if not cond then
		error("SelfTest: " .. msg, 2)
	end
end

-- Bidding rules ----------------------------------------------------------------------------------
do
	local s = Bidding.new(500, 0, 20, 8)
	local A = { Id = 1, Name = "A", Cash = 1000 }
	local B = { Id = 2, Name = "B", Cash = 550 }
	check(Bidding.nextAmount(s) == 500, "first bid is the opening bid")
	local ok, _, amt = Bidding.tryBid(s, A, 1)
	check(ok and amt == 500 and s.LeaderId == 1, "A opens at 500")
	local _, reason = Bidding.tryBid(s, A, 2)
	check(reason == "leading", "leader can't outbid themselves")
	_, reason = Bidding.tryBid(s, B, 2)
	check(reason == "cash", "B can't afford 600")
	B.Cash = 5000
	ok, _, amt = Bidding.tryBid(s, B, 2)
	check(ok and amt == 600, "B bids 600")
	_, reason = Bidding.tryBid(s, B, 2.1)
	check(reason == "leading", "B leading")
	ok = Bidding.tryBid(s, A, 2.1)
	check(ok, "A answers (A's cooldown expired)")
	_, reason = Bidding.tryBid(s, B, 2.2)
	check(reason == "cooldown", "B cooldown 0.35s")
	check(s.EndsAt == 20, "no extension early")
	ok = Bidding.tryBid(s, B, 15)
	check(ok and s.EndsAt == 23, "anti-snipe resets clock to 8s")
	_, reason = Bidding.tryBid(s, A, 30)
	check(reason == "closed", "closed after EndsAt")
	local j = Bidding.new(500, 0, 20, 8)
	_, reason = Bidding.tryBid(j, A, 1, 400)
	check(reason == "low", "jump below next rejected")
	ok, _, amt = Bidding.tryBid(j, A, 1, 900)
	check(ok and amt == 900 and Bidding.nextAmount(j) == 1000, "jump bid")
	-- winner falls back when the leader can't pay
	local w = Bidding.winner(s, function(id)
		return id ~= 2
	end)
	check(w ~= nil and (w :: any).Id == 1 and (w :: any).Amount == 700, "winner falls back to A at 700")
	check(Bidding.winner(s, function()
		return false
	end) == nil, "no payer -> nil")
	Bidding.dropBidder(s, 2)
	check(s.LeaderId == 1 and s.Amount == 700, "drop B -> A leads at 700")
	Bidding.dropBidder(s, 1)
	check(s.LeaderId == nil and s.Amount == 500 and Bidding.nextAmount(s) == 500, "drop all -> back to opening")
end

-- Rarity odds and item catalog --------------------------------------------------------------------
do
	for _, kind in Items.ContainerOrder do
		local k = Items.Containers[kind]
		check(k ~= nil and Containers.Sizes[kind] ~= nil, "kind defined: " .. kind)
		local sum = 0
		for rarity, pct in k.Odds do
			check(Items.Rarity[rarity] ~= nil, "known rarity " .. rarity)
			sum += pct
		end
		check(math.abs(sum - 100) < 1e-6, "odds sum to 100 for " .. kind)
	end
	local seen: { [string]: boolean } = {}
	for _, it in Items.List do
		check(not seen[it.Id], "unique id " .. it.Id)
		seen[it.Id] = true
		local r = Items.Rarity[it.Rarity]
		check(r ~= nil, "rarity of " .. it.Id)
		check(it.Min <= it.Max and it.Min >= r.Min and it.Max <= r.Max, "value band of " .. it.Id)
		check(type(it.Art) == "string" and #it.Hints > 0, "art/hints of " .. it.Id)
	end
	local v1 = { "CrackedMirror", "Wardrobe", "DecoMirror", "GrandfatherClock", "TatteredChair", "ClubChair", "Throne",
		"ValveRadio", "CathedralRadio", "FieldRadio", "PaintLandscape", "PaintHarbour", "PaintPortrait", "PaintGarden",
		"Letters", "Cutlery", "PocketWatch", "Brooch", "EmptyBox", "CoinRoll", "Bonds", "Diamond" }
	local v2 = { "OldTV", "Toolbox", "Bicycle", "Guitar", "GameConsole", "RecordPlayer", "Sneakers", "ComicBox", "Trophy",
		"GardenGnome", "Lamp", "ArcadeCabinet", "Jukebox", "GoldWatch", "CashStack", "GoldBars", "SignedBaseball",
		"RetroComputer", "Skateboard", "TeddyBear", "Vase", "Typewriter" }
	for _, id in v1 do
		check(Items.get(id) ~= nil, "v1 item kept: " .. id)
	end
	for _, id in v2 do
		local it = Items.get(id)
		check(it ~= nil and (it :: any).Art == id, "v2 item with art: " .. id)
	end
	for _, rarity in Items.RarityOrder do
		check(#Items.ofRarity(rarity) > 0, "items exist for " .. rarity)
	end
end

-- Rolls -----------------------------------------------------------------------------------------------
do
	local rng = Random.new(7)
	for _, kind in Items.ContainerOrder do
		for _ = 1, 400 do
			local r = Loot.roll(kind, rng)
			local it = Items.get(r.ItemId)
			check(it ~= nil and r.Value >= (it :: any).Min and r.Value <= (it :: any).Max, "roll in range")
			check((Items.Containers[kind].Odds[r.Rarity] or 0) > 0, "rolled rarity has odds")
		end
	end
	for _ = 1, 100 do
		local b = Loot.openingBid(rng:NextNumber() * 6000, rng)
		check(b >= 100 and b % 50 == 0, "opening bid rounded to $50")
	end
end

-- Container placement in a dummy 16 x 12 x 20 interior ----------------------------------------------
local function corners(sl: Containers.Slot): { { number } }
	local c, s = math.cos(sl.Yaw), math.sin(sl.Yaw)
	local out = {}
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local x, z = sx * sl.Size.X / 2, sz * sl.Size.Z / 2
			-- CFrame.Angles(0, yaw, 0): local (x, z) -> (x cos + z sin, -x sin + z cos)
			table.insert(out, { sl.X + x * c + z * s, sl.Z - x * s + z * c })
		end
	end
	return out
end

local function overlap(a: Containers.Slot, b: Containers.Slot): boolean
	local ca, cb = corners(a), corners(b)
	for _, yaw in { a.Yaw, b.Yaw } do
		for _, axis in { { math.cos(yaw), -math.sin(yaw) }, { math.sin(yaw), math.cos(yaw) } } do
			local amin, amax, bmin, bmax = math.huge, -math.huge, math.huge, -math.huge
			for _, p in ca do
				local d = p[1] * axis[1] + p[2] * axis[2]
				amin, amax = math.min(amin, d), math.max(amax, d)
			end
			for _, p in cb do
				local d = p[1] * axis[1] + p[2] * axis[2]
				bmin, bmax = math.min(bmin, d), math.max(bmax, d)
			end
			if amax <= bmin or bmax <= amin then
				return false -- separating axis found
			end
		end
	end
	return true
end

do
	local interior = Vector3.new(16, 12, 20)
	local evSum, units = 0, 0
	for seed = 1, 300 do
		local slots = Containers.plan(interior, Random.new(seed))
		check(#slots >= Config.Containers.Min and #slots <= Config.Containers.Max, "5-9 containers (seed " .. seed .. ")")
		local kinds = {}
		local topsOn: { [number]: boolean } = {}
		for i, a in slots do
			table.insert(kinds, a.Kind)
			if a.Base then
				local b = slots[a.Base]
				check(b.Base == nil and not topsOn[a.Base], "stacked on a floor container, one top each")
				topsOn[a.Base] = true
				check(a.X == b.X and a.Z == b.Z and a.Yaw == b.Yaw and a.Y == b.Size.Y, "top sits on its base")
				check(a.Size.X <= b.Size.X and a.Size.Z <= b.Size.Z, "top footprint inside base")
				check(a.Y + a.Size.Y < interior.Y, "stack fits under the ceiling")
			else
				check(a.Y == 0, "floor container on the floor")
				for _, p in corners(a) do
					check(math.abs(p[1]) < interior.X / 2 and math.abs(p[2]) < interior.Z / 2, "inside the walls")
				end
				for j = i + 1, #slots do
					local b = slots[j]
					if b.Base == nil then
						check(not overlap(a, b), string.format("no overlap (seed %d: %d vs %d)", seed, i, j))
					end
				end
			end
		end
		evSum += Loot.expected(kinds)
		units += 1
	end
	local avg = evSum / units
	check(avg > 1500 and avg < 4000, "typical unit expected value " .. math.floor(avg))
end

-- v3 progression ----------------------------------------------------------------------------------
do
	local P = Config.Progression
	check(#Items.List == 44, "44 catalog items (Collection Book)")
	for _, m in P.Mutations do
		check(Items.Mutations[m.Id] ~= nil, "mutation look for " .. m.Id)
	end

	-- mutation odds: 7% / 2% / 0.5%, x1.5 with the Lucky Charm
	local function freq(lucky: boolean): { [string]: number }
		local rng, n, out = Random.new(11), 200000, { None = 0, Gold = 0, Diamond = 0, Rainbow = 0 }
		for _ = 1, n do
			local id, mult = Collection.rollMutation(rng, lucky)
			out[id] += 1
			for _, m in P.Mutations do
				if m.Id == id then
					check(mult == m.Mult, "mutation multiplier " .. id)
				end
			end
		end
		for k, v in out do
			out[k] = v / n
		end
		return out
	end
	local f, l = freq(false), freq(true)
	check(math.abs(f.Gold - 0.07) < 0.004 and math.abs(f.Diamond - 0.02) < 0.002 and math.abs(f.Rainbow - 0.005) < 0.001, "mutation odds")
	check(math.abs(l.Gold - 0.105) < 0.005 and math.abs(l.Diamond - 0.03) < 0.002 and math.abs(l.Rainbow - 0.0075) < 0.0012, "lucky odds x1.5")

	-- income formula
	check(Collection.itemIncome(15) == 1 and Collection.itemIncome(250) == 2 and Collection.itemIncome(60000) == 600, "item income max(1, floor(v*1%))")
	local d = Collection.default()
	check(d.Cash == 2500 and Collection.slots(d) == 8, "fresh profile")
	local a = Collection.addFind(d, "Diamond", "Gold", 100000) :: string
	local b = Collection.addFind(d, "Toolbox", "None", 50) :: string
	check(a and b and a ~= b, "finds get unique uids")
	check(Collection.incomePerSec(d) == 0, "nothing displayed -> no income")
	check(Collection.display(d, a, 1) and Collection.display(d, b, 2), "display two")
	-- (1000 + 1) * (1 + 0.02 * 2 discovered) = 1041.04
	check(Collection.incomePerSec(d) == 1041, "income with index bonus")
	d.Passes.DoubleCash = true
	check(Collection.incomePerSec(d) == 2082, "2x cash pass")
	d.Passes.DoubleCash = false
	check(Collection.display(d, b, 1) and d.Items[a].Slot == 0 and d.Items[b].Slot == 1, "display on a taken pedestal swaps the old one out")
	check(not Collection.display(d, a, 9), "pedestal 9 locked at start")
	check(not Collection.display(d, a, 1.5) and not Collection.display(d, "nope", 1), "bad slot / uid rejected")
	check(Collection.netWorth(d) == 2500 + 100050, "net worth = cash + item values")
	local ok, _, amount = Collection.sell(d, a)
	check(ok and amount == 100000 and d.Cash == 102500 and d.Index.Diamond, "sell credits value, Collection Book keeps it")

	-- pedestal price curve and caps
	check(Collection.pedestalPrice(0) == 1500 and Collection.pedestalPrice(1) == 2175 and Collection.pedestalPrice(2) == 3153, "pedestal price 1500 * 1.45^n")
	d.Cash = 10 ^ 9
	for _ = 1, 8 do
		check(Collection.buy(d, "ExtraPedestal"), "buy pedestal")
	end
	check(Collection.slots(d) == 16 and not Collection.buy(d, "ExtraPedestal"), "pedestal cap 16")
	d.Passes.VIP = true
	check(Collection.slots(d) == 20, "VIP +4 -> 20")
	check(Collection.buy(d, "Flashlight") and not Collection.buy(d, "Flashlight"), "permanent gadget once")
	Collection.buy(d, "Magnifier")
	check(Collection.buy(d, "Magnifier") and d.Magnifier == 2, "consumables stack")
	local poor = Collection.default()
	check(not Collection.buy(poor, "LuckyCharm") and poor.Cash == 2500, "can't buy without cash")
	check(not Collection.buy(poor, "Robux") and not Collection.buy(poor, "Nope"), "unknown shop id")

	-- inventory cap: past 60 finds auto-sell
	local full = Collection.default()
	for _ = 1, P.InventoryCap do
		Collection.addFind(full, "Letters", "None", 20)
	end
	check(Collection.count(full) == 60 and Collection.addFind(full, "Letters", "None", 20) == nil and full.Cash == 2520, "inventory cap auto-sells")
	local n, total = Collection.sellAllUndisplayed(full)
	check(n == 60 and total == 1200 and Collection.count(full) == 0, "sell all undisplayed")

	-- receipt idempotency
	local r = Collection.default()
	check(Collection.grantProduct(r, "p1", "XRay5") and r.XRay == 5, "grant X-Rays")
	check(not Collection.grantProduct(r, "p1", "XRay5") and r.XRay == 5, "same purchase id never grants twice")
	check(Collection.grantProduct(r, "p2", "Cash25k") and r.Cash == 27500, "grant cash")
	check(not Collection.grantProduct(r, "p3", "Bogus") and not r.Receipts.p3, "unknown product not recorded")

	-- profile migration / normalisation
	local m2 = Collection.normalize({ Cash = 9000, UnitsWon = 4, BestFind = 1234 })
	check(m2.V == 3 and m2.Cash == 9000 and m2.UnitsWon == 4 and m2.BestFind == 1234 and Collection.count(m2) == 0, "v2 save migrates")
	check(Collection.normalize(nil).Cash == 2500 and Collection.normalize("junk").Cash == 2500, "missing/junk -> fresh")
	local weird = Collection.normalize({
		V = 3,
		Cash = -5,
		Extra = 99,
		Gadgets = { Flashlight = true, Magnifier = true, Hack = true },
		Passes = { VIP = true, Fake = true },
		Receipts = { x = true },
		Items = {
			a = { Id = "Diamond", Mut = "Gold", Value = 90000, Slot = 3 },
			b = { Id = "Vase", Mut = "Sparkly", Value = 200, Slot = 3 },
			c = { Id = "NotAnItem", Mut = "None", Value = 5, Slot = 0 },
			d = { Id = "Lamp", Mut = "None", Value = 30, Slot = 99 },
		},
	})
	check(weird.Cash == 0 and weird.Extra == 8 and Collection.slots(weird) == 20, "numbers clamped")
	check(weird.Gadgets.Flashlight and not weird.Gadgets.Magnifier and not weird.Gadgets.Hack, "only known permanent gadgets")
	check(weird.Passes.VIP and weird.Passes.Fake == nil and weird.Receipts.x, "passes/receipts kept")
	check(weird.Items.c == nil and weird.Items.b.Mut == "None", "unknown items dropped, unknown mutation reset")
	check(weird.Items.a.Slot == 3 and weird.Items.b.Slot == 0 and weird.Items.d.Slot == 0, "pedestal clash and out-of-range slots undisplayed")
	check(weird.Index.Diamond and weird.Index.Vase and weird.Index.Lamp, "index rebuilt from items")
	local snap = Collection.snapshot(weird)
	check(snap.Receipts == nil and snap.Slots == 20 and snap.Discovered == 3, "snapshot shape")
end

return "ok"
