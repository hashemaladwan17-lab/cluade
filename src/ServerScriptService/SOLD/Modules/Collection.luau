--!strict
-- Pure progression rules on a profile table: inventory, mutations, Collection Book, income, net worth,
-- the cash shop and Robux grants. No Instances or services, so SelfTest can drive every rule.
-- Callers (GameServer / Profile) own the side effects: saving, attributes, remotes, showrooms.

local Shared = game:GetService("ReplicatedStorage").SOLD.Shared
local Items = require(Shared.Items)
local Config = require(Shared.Config)

local P = Config.Progression
local R = Config.Retention

-- Book sets: set id -> its item ids
local SET_ITEMS: { [string]: { string } } = {}
for _, it in Items.List do
	SET_ITEMS[it.Set] = SET_ITEMS[it.Set] or {}
	table.insert(SET_ITEMS[it.Set], it.Id)
end

export type Item = { Id: string, Mut: string, Value: number, Slot: number }
export type Data = {
	V: number,
	Cash: number,
	UnitsWon: number,
	BestFind: number,
	NetWorthBest: number,
	Items: { [string]: Item },
	Index: { [string]: boolean },
	Gadgets: { [string]: boolean },
	Magnifier: number,
	XRay: number,
	Extra: number,
	Passes: { [string]: boolean },
	Receipts: { [string]: boolean },
	-- v4
	VaultKeys: number,
	LastSeen: number, -- os.time of the last save
	Daily: { Day: number, Last: number }, -- last claimed streak day (1..7) and its UTC day number
	Codes: { [string]: boolean },
	SetsDone: { [string]: boolean },
	-- v5
	Rank: number, -- 1..#Config.Ranks
	Rebirths: number,
	ShowroomLv: number,
	-- this server's session only; Profile.save strips it
	Session: { Start: number, Gifts: { [number]: boolean }, Friend: number, LastVault: number },
}

local Collection = {}

local function int(v: any, fallback: number): number
	local n = tonumber(v)
	if not n or n ~= n or n == math.huge or n == -math.huge then
		return fallback
	end
	return math.max(0, math.floor(n))
end

function Collection.default(): Data
	return {
		V = 4,
		Cash = Config.StartingCash,
		UnitsWon = 0,
		BestFind = 0,
		NetWorthBest = 0,
		Items = {},
		Index = {},
		Gadgets = {},
		Magnifier = 0,
		XRay = 0,
		Extra = 0,
		Passes = { DoubleCash = false, VIP = false },
		Receipts = {},
		VaultKeys = 0,
		LastSeen = 0,
		Daily = { Day = 0, Last = 0 },
		Codes = {},
		SetsDone = {},
		Rank = 1,
		Rebirths = 0,
		ShowroomLv = 0,
		Session = { Start = os.time(), Gifts = {}, Friend = 0, LastVault = 0 },
	}
end

function Collection.slots(d: Data): number
	return math.min(P.BaseSlots + d.Extra, P.MaxSlots) + (if d.Passes.VIP then P.VipSlots else 0)
end

-- Turns anything loaded from a DataStore (a v3 profile, a v2 save {Cash, UnitsWon, BestFind}, junk, nil)
-- into a clean v3 profile. Unknown items/gadgets/passes are dropped; pedestal clashes are undisplayed.
function Collection.normalize(raw: any): Data
	local d = Collection.default()
	if type(raw) ~= "table" then
		return d
	end
	d.Cash = int(raw.Cash, Config.StartingCash)
	d.UnitsWon = int(raw.UnitsWon, 0)
	d.BestFind = int(raw.BestFind, 0)
	d.NetWorthBest = int(raw.NetWorthBest, 0)
	d.Magnifier = int(raw.Magnifier, 0)
	d.XRay = int(raw.XRay, 0)
	d.Extra = math.min(int(raw.Extra, 0), P.MaxSlots - P.BaseSlots)
	d.VaultKeys = int(raw.VaultKeys, 0)
	d.LastSeen = int(raw.LastSeen, 0)
	d.Rank = math.clamp(int(raw.Rank, 1), 1, #Config.Ranks)
	d.Rebirths = int(raw.Rebirths, 0)
	d.ShowroomLv = math.min(int(raw.ShowroomLv, 0), Config.ShowroomUp.Max)
	if type(raw.Daily) == "table" then
		d.Daily = { Day = math.min(int(raw.Daily.Day, 0), #R.Daily), Last = int(raw.Daily.Last, 0) }
	end
	if type(raw.Codes) == "table" then
		for code, v in raw.Codes do
			if type(code) == "string" and v then
				d.Codes[code] = true
			end
		end
	end
	if type(raw.SetsDone) == "table" then
		for set, v in raw.SetsDone do
			if v and type(set) == "string" and Items.Sets[set] then
				d.SetsDone[set] = true
			end
		end
	end
	if type(raw.Gadgets) == "table" then
		for id, owned in raw.Gadgets do
			local g = Config.Gadgets[id]
			if owned == true and g and g.Kind == "Permanent" then
				d.Gadgets[id] = true
			end
		end
	end
	if type(raw.Passes) == "table" then
		for id in Config.Passes do
			d.Passes[id] = raw.Passes[id] == true
		end
	end
	if type(raw.Receipts) == "table" then
		for id, v in raw.Receipts do
			if type(id) == "string" and v then
				d.Receipts[id] = true
			end
		end
	end
	if type(raw.Index) == "table" then
		for id, v in raw.Index do
			if v and type(id) == "string" and Items.get(id) then
				d.Index[id] = true
			end
		end
	end
	if type(raw.Items) == "table" then
		local slots = Collection.slots(d)
		local taken: { [number]: boolean } = {}
		-- sorted so a pedestal clash always resolves the same way
		local uids = {}
		for uid in raw.Items do
			if type(uid) == "string" then
				table.insert(uids, uid)
			end
		end
		table.sort(uids)
		for _, uid in uids do
			local it = raw.Items[uid]
			if type(it) == "table" and type(it.Id) == "string" and Items.get(it.Id) then
				local mut = if type(it.Mut) == "string" and Items.Mutations[it.Mut] then it.Mut else "None"
				local slot = int(it.Slot, 0)
				if slot > slots or taken[slot] then
					slot = 0
				end
				if slot > 0 then
					taken[slot] = true
				end
				d.Items[uid] = { Id = it.Id, Mut = mut, Value = math.max(1, int(it.Value, 1)), Slot = slot }
				d.Index[it.Id] = true
			end
		end
	end
	return d
end

----------------------------------------------------------------------------------------------------
-- Numbers
----------------------------------------------------------------------------------------------------

-- Mutation chances, rarest first, after the Lucky Charm.
function Collection.mutationOdds(lucky: boolean): { { Id: string, Mult: number, Chance: number } }
	local out = {}
	for _, m in P.Mutations do
		table.insert(out, { Id = m.Id, Mult = m.Mult, Chance = m.Chance * (if lucky then P.LuckyMult else 1) })
	end
	return out
end

-- One roll per find. Returns the mutation id and its value multiplier.
function Collection.rollMutation(rng: Random, lucky: boolean): (string, number)
	local r = rng:NextNumber()
	for _, m in Collection.mutationOdds(lucky) do
		r -= m.Chance
		if r < 0 then
			return m.Id, m.Mult
		end
	end
	return "None", 1
end

function Collection.itemIncome(value: number): number
	return math.max(1, math.floor(value * P.IncomeRate))
end

function Collection.discovered(d: Data): number
	local n = 0
	for _ in d.Index do
		n += 1
	end
	return n
end

function Collection.setCount(d: Data): number
	local n = 0
	for _ in d.SetsDone do
		n += 1
	end
	return n
end

function Collection.multiplier(d: Data): number
	local add = P.IndexBonus * Collection.discovered(d) + P.SetBonus * Collection.setCount(d) + d.Session.Friend
		+ Config.RankBonus * (d.Rank - 1) + Config.ShowroomUp.Bonus * d.ShowroomLv
	local reb = 1 + Config.Rebirth.Bonus * d.Rebirths
	return (1 + add) * reb * (if d.Passes.DoubleCash then P.DoubleCashMult else 1)
end

----------------------------------------------------------------------------------------------------
-- v5 ranks, rebirth, showroom upgrades
----------------------------------------------------------------------------------------------------

-- Cash price of the next rank, or nil at max rank.
function Collection.rankCost(d: Data): number?
	local nxt = Config.Ranks[d.Rank + 1]
	return if nxt then nxt.Cost * (1 + d.Rebirths) else nil
end

function Collection.rebirthCost(d: Data): number
	return math.floor(Config.Rebirth.Base * Config.Rebirth.Growth ^ d.Rebirths)
end

function Collection.showroomCost(d: Data): number?
	if d.ShowroomLv >= Config.ShowroomUp.Max then
		return nil
	end
	return math.floor(Config.ShowroomUp.Base * Config.ShowroomUp.Growth ^ d.ShowroomLv)
end

function Collection.rankUp(d: Data): (boolean, string?)
	local cost = Collection.rankCost(d)
	local nxt = Config.Ranks[d.Rank + 1]
	if not (cost and nxt) then
		return false, "You're already the top rank. Time to Rebirth!"
	end
	if Collection.discovered(d) < nxt.Need then
		return false, string.format("Discover %d different items in your Book first.", nxt.Need)
	end
	if d.Cash < cost then
		return false, "Not enough cash."
	end
	d.Cash -= cost
	d.Rank += 1
	return true, nil
end

function Collection.rebirth(d: Data): (boolean, string?)
	if d.Rank < #Config.Ranks then
		return false, "Reach the top rank first."
	end
	local cost = Collection.rebirthCost(d)
	if d.Cash < cost then
		return false, "Not enough cash."
	end
	d.Rebirths += 1
	d.Rank = 1
	d.Cash = Config.Rebirth.StartCash
	d.VaultKeys += Config.Rebirth.Keys
	return true, nil
end

function Collection.upgradeShowroom(d: Data): (boolean, string?)
	local cost = Collection.showroomCost(d)
	if not cost then
		return false, "Your showroom is maxed out!"
	end
	if d.Cash < cost then
		return false, "Not enough cash."
	end
	d.Cash -= cost
	d.ShowroomLv += 1
	return true, nil
end

function Collection.incomePerSec(d: Data): number
	local sum = 0
	for _, it in d.Items do
		if it.Slot > 0 then
			sum += Collection.itemIncome(it.Value)
		end
	end
	return math.floor(sum * Collection.multiplier(d))
end

function Collection.netWorth(d: Data): number
	local w = d.Cash
	for _, it in d.Items do
		w += it.Value
	end
	return w
end

function Collection.count(d: Data): number
	local n = 0
	for _ in d.Items do
		n += 1
	end
	return n
end

function Collection.pedestalPrice(extra: number): number
	return math.floor(P.PedestalBase * P.PedestalGrowth ^ extra)
end

----------------------------------------------------------------------------------------------------
-- Inventory
----------------------------------------------------------------------------------------------------

local uidCounter = 0
local function newUid(d: Data): string
	repeat
		uidCounter += 1
		local uid = tostring(os.time()) .. uidCounter
		if not d.Items[uid] then
			return uid
		end
	until false
end

-- Adds a find. Returns its uid, or nil when the inventory was full and it auto-sold for its value.
function Collection.addFind(d: Data, itemId: string, mut: string, value: number): string?
	d.Index[itemId] = true
	d.BestFind = math.max(d.BestFind, value)
	if Collection.count(d) >= P.InventoryCap then
		d.Cash += value
		return nil
	end
	local uid = newUid(d)
	d.Items[uid] = { Id = itemId, Mut = mut, Value = value, Slot = 0 }
	return uid
end

-- Puts an item on a pedestal; whatever stood there goes back to the inventory.
function Collection.display(d: Data, uid: string, slot: number): (boolean, string?)
	local it = d.Items[uid]
	if not it then
		return false, "Item not found."
	end
	if slot ~= math.floor(slot) or slot < 1 or slot > Collection.slots(d) then
		return false, "That pedestal is locked."
	end
	for _, other in d.Items do
		if other.Slot == slot then
			other.Slot = 0
		end
	end
	it.Slot = slot
	return true, nil
end

function Collection.undisplay(d: Data, uid: string): (boolean, string?)
	local it = d.Items[uid]
	if not it then
		return false, "Item not found."
	end
	it.Slot = 0
	return true, nil
end

function Collection.sell(d: Data, uid: string): (boolean, string?, number?)
	local it = d.Items[uid]
	if not it then
		return false, "Item not found.", nil
	end
	d.Items[uid] = nil
	d.Cash += it.Value
	return true, nil, it.Value
end

function Collection.sellAllUndisplayed(d: Data): (number, number)
	local n, total = 0, 0
	for uid, it in d.Items do
		if it.Slot == 0 then
			d.Items[uid] = nil
			d.Cash += it.Value
			n += 1
			total += it.Value
		end
	end
	return n, total
end

----------------------------------------------------------------------------------------------------
-- v4 rewards and retention
----------------------------------------------------------------------------------------------------

-- Adds a reward bundle {Cash, Magnifier, XRay, VaultKey} to the profile.
function Collection.grant(d: Data, r: Config.Reward)
	d.Cash += r.Cash or 0
	d.Magnifier += r.Magnifier or 0
	d.XRay += r.XRay or 0
	d.VaultKeys += r.VaultKey or 0
end

function Collection.setItems(set: string): { string }
	return SET_ITEMS[set] or {}
end

-- Marks and rewards every set whose items are all in the Index (once per profile). Returns the new ones.
function Collection.completeSets(d: Data): { string }
	local done = {}
	for _, set in Items.SetOrder do
		local ids = SET_ITEMS[set]
		if d.SetsDone[set] or not ids then
			continue
		end
		local all = true
		for _, id in ids do
			all = all and d.Index[id] == true
		end
		if all then
			d.SetsDone[set] = true
			Collection.grant(d, { Cash = R.SetReward.Cash * #ids, VaultKey = R.SetReward.VaultKey })
			table.insert(done, set)
		end
	end
	return done
end

-- UTC day number
function Collection.today(t: number?): number
	return (t or os.time()) // 86400
end

-- The streak day claimable today (1..7), or nil when already claimed today.
function Collection.dailyPending(d: Data, today: number): number?
	if today <= d.Daily.Last then
		return nil
	end
	return if today == d.Daily.Last + 1 then d.Daily.Day % #R.Daily + 1 else 1
end

function Collection.claimDaily(d: Data, today: number): (boolean, string?, number?)
	local day = Collection.dailyPending(d, today)
	if not day then
		return false, "Come back tomorrow!", nil
	end
	Collection.grant(d, R.Daily[day])
	d.Daily = { Day = day, Last = today }
	return true, nil, day
end

function Collection.claimGift(d: Data, tier: number, t: number): (boolean, string?)
	local g = R.Gifts[tier]
	if not g then
		return false, "Bad request."
	end
	if d.Session.Gifts[tier] then
		return false, "Already claimed."
	end
	if t - d.Session.Start < g.Minutes * 60 then
		return false, "Not ready yet!"
	end
	d.Session.Gifts[tier] = true
	Collection.grant(d, g.Reward)
	return true, nil
end

-- Codes are case-insensitive; spaces ignored. Returns the normalized code on success.
function Collection.redeem(d: Data, raw: string): (boolean, string?, string?)
	local code = raw:upper():gsub("%s", "")
	local r = Config.Codes[code]
	if not r then
		return false, "That code doesn't exist.", nil
	end
	if d.Codes[code] then
		return false, "Already redeemed.", nil
	end
	d.Codes[code] = true
	Collection.grant(d, r)
	return true, nil, code
end

-- Offline earnings since LastSeen: (seconds away counted, cash). LastSeen 0 = never saved, nothing.
function Collection.offline(d: Data, t: number): (number, number)
	if d.LastSeen <= 0 then
		return 0, 0
	end
	local away = math.min(t - d.LastSeen, R.OfflineMax)
	if away < R.OfflineMin then
		return 0, 0
	end
	return away, math.floor(Collection.incomePerSec(d) * away * R.OfflineRate)
end

----------------------------------------------------------------------------------------------------
-- Shop and Robux
----------------------------------------------------------------------------------------------------

function Collection.price(d: Data, id: string): number?
	if id == "ExtraPedestal" then
		return Collection.pedestalPrice(d.Extra)
	end
	local g = Config.Gadgets[id]
	return g and g.Price
end

function Collection.buy(d: Data, id: string): (boolean, string?)
	local g = Config.Gadgets[id]
	if not g then
		return false, "Unknown item."
	end
	if g.Kind == "Permanent" and d.Gadgets[id] then
		return false, "You already own that."
	end
	if id == "ExtraPedestal" and P.BaseSlots + d.Extra >= P.MaxSlots then
		return false, "All pedestals unlocked."
	end
	local price = Collection.price(d, id) :: number
	if d.Cash < price then
		return false, "Not enough cash."
	end
	d.Cash -= price
	if g.Kind == "Permanent" then
		d.Gadgets[id] = true
	elseif id == "ExtraPedestal" then
		d.Extra += 1
	else
		(d :: any)[id] += 1 -- consumables are counters on the profile (Magnifier, XRay)
	end
	return true, nil
end

-- Developer product grant, idempotent per purchase id. Returns false when already granted.
function Collection.grantProduct(d: Data, purchaseId: string, key: string): boolean
	local p = Config.Products[key]
	if not p or d.Receipts[purchaseId] then
		return false
	end
	d.Receipts[purchaseId] = true
	d.XRay += p.XRay
	d.Cash += p.Cash
	d.VaultKeys += p.VaultKey
	return true
end

-- What the owner's client gets: the profile minus internals, plus derived numbers.
function Collection.snapshot(d: Data): { [string]: any }
	local pending = Collection.dailyPending(d, Collection.today())
	local gifts = {} -- string keys: sparse number keys don't survive a remote
	for tier in d.Session.Gifts do
		gifts[tostring(tier)] = true
	end
	local items = {}
	for uid, it in d.Items do
		items[uid] = table.clone(it)
	end
	return {
		V = d.V,
		Cash = d.Cash,
		UnitsWon = d.UnitsWon,
		BestFind = d.BestFind,
		NetWorthBest = d.NetWorthBest,
		Items = items,
		Index = table.clone(d.Index),
		Gadgets = table.clone(d.Gadgets),
		Magnifier = d.Magnifier,
		XRay = d.XRay,
		Extra = d.Extra,
		Passes = table.clone(d.Passes),
		Slots = Collection.slots(d),
		IncomePerSec = Collection.incomePerSec(d),
		NetWorth = Collection.netWorth(d),
		Discovered = Collection.discovered(d),
		ExtraPedestalPrice = Collection.pedestalPrice(d.Extra),
		VaultKeys = d.VaultKeys,
		Daily = { Day = pending or d.Daily.Day, Claimable = pending ~= nil },
		GiftsClaimed = gifts,
		SessionStart = d.Session.Start,
		SetsDone = table.clone(d.SetsDone),
		SetCount = Collection.setCount(d),
		FriendBoost = d.Session.Friend,
		IncomeMult = Collection.multiplier(d),
		Rank = d.Rank,
		Rebirths = d.Rebirths,
		ShowroomLv = d.ShowroomLv,
		RankCost = Collection.rankCost(d) or 0,
		RebirthCost = Collection.rebirthCost(d),
		ShowroomCost = Collection.showroomCost(d) or 0,
	}
end

return Collection
