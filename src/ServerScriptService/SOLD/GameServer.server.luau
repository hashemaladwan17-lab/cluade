--!strict
-- SOLD! game server: one auction at a time at a random storage unit.
-- Intermission -> Peek -> Bidding -> (PASSED | Opening) -> Closing, forever.
-- v4 (docs/V4_PLAN.md): unit sizes, the Mega Vault, book sets, retention (daily, gifts, offline, friends, codes).
-- v3: finds become collectibles in the winner's inventory (with a rolled mutation), shown on their
-- showroom pedestals where they earn cash every second; cash buys gadgets and pedestals.
-- Contract: docs/V2_PLAN.md + docs/V3_PROGRESSION.md (remotes under ReplicatedStorage.SOLD.Remotes,
-- state attributes on ReplicatedStorage.SOLD.AuctionState). The server is authoritative for every number.

local CollectionService = game:GetService("CollectionService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local SOLD = ReplicatedStorage:WaitForChild("SOLD")
local Shared = SOLD:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))
local Items = require(Shared:WaitForChild("Items"))

local Modules = script.Parent:WaitForChild("Modules")
local Bidding = require(Modules:WaitForChild("Bidding"))
local Profile = require(Modules:WaitForChild("Profile"))
local Collection = require(Modules:WaitForChild("Collection"))
local Showroom = require(Modules:WaitForChild("Showroom"))
local Gadgets = require(Modules:WaitForChild("Gadgets"))
local Monetization = require(Modules:WaitForChild("Monetization"))
local Leaderboard = require(Modules:WaitForChild("Leaderboard"))
local Loot = require(Modules:WaitForChild("Loot"))
local Containers = require(Modules:WaitForChild("Containers"))
local Rivals = require(Modules:WaitForChild("Rivals"))

local IS_STUDIO = RunService:IsStudio()

----------------------------------------------------------------------------------------------------
-- Remotes and replicated state
----------------------------------------------------------------------------------------------------

local function ensure(parent: Instance, className: string, name: string): Instance
	local existing = parent:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end
	local inst = Instance.new(className)
	inst.Name = name
	inst.Parent = parent
	return inst
end

local Remotes = ensure(SOLD, "Folder", "Remotes")
local PlaceBid = ensure(Remotes, "RemoteEvent", "PlaceBid") :: RemoteEvent
local Notice = ensure(Remotes, "RemoteEvent", "Notice") :: RemoteEvent
local Reveal = ensure(Remotes, "RemoteEvent", "Reveal") :: RemoteEvent
local Opened = ensure(Remotes, "RemoteEvent", "Opened") :: RemoteEvent
local Summary = ensure(Remotes, "RemoteEvent", "Summary") :: RemoteEvent
local Action = ensure(Remotes, "RemoteFunction", "Action") :: RemoteFunction
local ProfileRemote = ensure(Remotes, "RemoteEvent", "Profile") :: RemoteEvent
local PeekInfo = ensure(Remotes, "RemoteEvent", "PeekInfo") :: RemoteEvent
local Income = ensure(Remotes, "RemoteEvent", "Income") :: RemoteEvent
local VaultRemote = ensure(Remotes, "RemoteEvent", "Vault") :: RemoteEvent
local Announce = ensure(Remotes, "RemoteEvent", "Announce") :: RemoteEvent
local Welcome = ensure(Remotes, "RemoteEvent", "Welcome") :: RemoteEvent
local State = ensure(SOLD, "Folder", "AuctionState")

local LootFolder = ensure(workspace, "Folder", "SOLD_Loot")

local function set(name: string, value: any)
	State:SetAttribute(name, value)
end

local function phase(): string
	return (State:GetAttribute("Phase") :: string?) or ""
end

local function resetState()
	set("UnitId", "")
	set("UnitSize", "")
	set("Stakes", "")
	set("Opening", 0)
	set("HighBid", 0)
	set("HighBidder", "")
	set("HighBidderId", 0)
	set("NextBid", 0)
	set("Going", 0)
	set("Winner", "")
	set("WinnerId", 0)
	set("Paid", 0)
end

set("Phase", "Intermission")
set("EndsAt", 0)
set("AuctionNo", 0)
resetState()

if script:GetAttribute("TimeScale") == nil then
	script:SetAttribute("TimeScale", 1)
end

-- Phase timer multiplier; only honoured in Studio.
local function scale(): number
	local v = script:GetAttribute("TimeScale")
	if IS_STUDIO and type(v) == "number" and v > 0 then
		return math.clamp(v, 0.05, 10)
	end
	return 1
end

local function now(): number
	return workspace:GetServerTimeNow()
end

local function notify(target: Player?, kind: string, text: string)
	local payload = { Kind = kind, Text = text }
	if target then
		Notice:FireClient(target, payload)
	else
		Notice:FireAllClients(payload)
	end
end

local function rootPart(player: Player): BasePart?
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	return if hrp and hrp:IsA("BasePart") then hrp else nil
end

----------------------------------------------------------------------------------------------------
-- Units
----------------------------------------------------------------------------------------------------

type Unit = {
	Model: Model,
	Id: string,
	Door: BasePart,
	Barrier: BasePart,
	Interior: BasePart,
	Front: BasePart,
	Size: string, -- a Config.Sizes key
}

local rng = Random.new()
local doorClosed: { [BasePart]: CFrame } = {} -- first-seen (closed) door CFrame
local recent: { string } = {}

local function readUnit(inst: Instance): Unit?
	if not inst:IsA("Model") then
		return nil
	end
	local door, barrier, interior, front = inst:FindFirstChild("Door"), inst:FindFirstChild("Barrier"), inst:FindFirstChild("Interior"), inst:FindFirstChild("Front")
	if not (door and door:IsA("BasePart") and barrier and barrier:IsA("BasePart") and interior and interior:IsA("BasePart") and front and front:IsA("BasePart")) then
		return nil
	end
	local id = inst:GetAttribute("UnitId")
	local size = inst:GetAttribute("Size")
	doorClosed[door] = doorClosed[door] or door.CFrame
	return {
		Model = inst,
		Id = if type(id) == "string" and id ~= "" then id else inst.Name,
		Door = door,
		Barrier = barrier,
		Interior = interior,
		Front = front,
		Size = if type(size) == "string" and Config.Sizes[size] then size else "Medium",
	}
end

local warnedNoUnits = false
local function pickUnit(): Unit?
	local all: { Unit } = {}
	for _, inst in CollectionService:GetTagged("SOLD_Unit") do
		local u = readUnit(inst)
		if u then
			table.insert(all, u)
		end
	end
	if #all == 0 then
		if not warnedNoUnits then
			warn("[SOLD] no valid SOLD_Unit models yet; waiting")
			warnedNoUnits = true
		end
		return nil
	end
	local avoid = math.min(Config.RecentUnits, #all - 1)
	local fresh: { Unit } = {}
	for _, u in all do
		local seen = false
		for i = #recent, math.max(1, #recent - avoid + 1), -1 do
			if recent[i] == u.Id then
				seen = true
			end
		end
		if not seen then
			table.insert(fresh, u)
		end
	end
	local pool = if #fresh > 0 then fresh else all
	-- size first (by Weight, among sizes in the pool), then a unit of that size
	local bySize: { [string]: { Unit } } = {}
	local total = 0
	for _, cand in pool do
		if not bySize[cand.Size] then
			bySize[cand.Size] = {}
			total += Config.Sizes[cand.Size].Weight
		end
		table.insert(bySize[cand.Size], cand)
	end
	local r = rng:NextNumber() * total
	local sized = pool
	for _, name in Config.SizeOrder do
		if bySize[name] then
			sized = bySize[name]
			r -= Config.Sizes[name].Weight
			if r < 0 then
				break
			end
		end
	end
	local u = sized[rng:NextInteger(1, #sized)]
	table.insert(recent, u.Id)
	if #recent > 10 then
		table.remove(recent, 1)
	end
	return u
end

local function moveDoor(u: Unit, up: boolean): Tween
	local closed = doorClosed[u.Door] or u.Door.CFrame
	local lift = (u.Door:GetAttribute("Lift") :: number?) or 10.5
	local goal = if up then closed + Vector3.new(0, lift, 0) else closed
	local tw = TweenService:Create(u.Door, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { CFrame = goal })
	tw:Play()
	return tw
end

----------------------------------------------------------------------------------------------------
-- Current auction
----------------------------------------------------------------------------------------------------

local unit: Unit? = nil
local containers: { Model } = {}
local rolls: { [Model]: Loot.Roll } = {} -- secret until opened
local expected = 0 -- catalog expected value of this unit's containers
local actual = 0 -- true total of the rolls
local bid: Bidding.State? = nil
local rivals: { Rivals.Rival } = {}
local winnerId = 0
local stakes = "" -- v5: "", "Gold" or "Diamond" for the current auction
local stakesGlow: Highlight? = nil
local forcedStakes: string? = nil -- Studio debug: next auction's stakes
local winnerName = ""
local paid = 0
local found = 0 -- total (mutated) value revealed in this unit
local kept = 0 -- collectibles that reached the winner's inventory
local best: Loot.Roll? = nil
local skip = false -- debug: end the current phase now
local lastRequest: { [Player]: number } = {}

local function playerById(id: number): Player?
	return if id > 0 then Players:GetPlayerByUserId(id) else nil
end

-- Waits for the phase to end (timer, debug skip, or done() returning true). EndsAt is published.
local function runTimer(seconds: number, done: (() -> boolean)?)
	local endsAt = now() + seconds * scale()
	set("EndsAt", endsAt)
	skip = false
	while now() < endsAt and not skip do
		if done and done() then
			break
		end
		task.wait(0.1)
	end
	skip = false
end

local function setPhase(name: string)
	set("Phase", name)
end

local function publishBid()
	local s = bid
	if not s then
		return
	end
	set("HighBid", if #s.History > 0 then s.Amount else 0)
	set("HighBidder", s.LeaderName or "")
	set("HighBidderId", s.LeaderId or 0)
	set("NextBid", Bidding.nextAmount(s))
	set("EndsAt", s.EndsAt)
end

-- Places a bid for any bidder (player, rival or debug fake). Non-yielding.
local function applyBid(b: Bidding.Bidder, jump: number?): (boolean, string?, number?)
	local s = bid
	if not s then
		return false, "closed", nil
	end
	local prev = s.LeaderId
	local ok, reason, amount = Bidding.tryBid(s, b, now(), jump)
	if ok then
		publishBid()
		local prevPlayer = if prev and prev ~= b.Id then playerById(prev) else nil
		if prevPlayer then
			notify(prevPlayer, "Outbid", string.format("%s outbid you at %s!", b.Name, Format.money(amount or 0)))
		end
	end
	return ok, reason, amount
end

local function allOpened(): boolean
	for _, m in containers do
		if not m:GetAttribute("Opened") then
			return false
		end
	end
	return true
end

-- Big-find announcements: Legendary+ to this server, Mythic+ to every server (MessagingService).
local ANNOUNCE_TOPIC = "SOLD_Announce"
local function announceFind(p: Player, roll: Loot.Roll, mut: string)
	local r = Items.Rarity[roll.Rarity]
	if not r or r.Order < Items.Rarity.Legendary.Order then
		return
	end
	local payload = { Kind = "Find", Name = p.DisplayName, ItemId = roll.ItemId, ItemName = roll.Name, Rarity = roll.Rarity, Value = roll.Value, Mutation = mut, Global = false }
	Announce:FireAllClients(payload)
	if r.Order >= Items.Rarity.Mythic.Order then
		task.spawn(pcall, function()
			MessagingService:PublishAsync(ANNOUNCE_TOPIC, { Job = game.JobId, Name = p.DisplayName, ItemId = roll.ItemId, Value = roll.Value, Mutation = mut })
		end)
	end
end

-- Rewards any book set this profile just completed (notice + server announcement).
local function checkSets(p: Player, d: Collection.Data)
	for _, set in Collection.completeSets(d) do
		local label = Items.Sets[set].Label
		notify(p, "Won", string.format("SET COMPLETE: %s! +%d%% income and a Vault Key!", label, math.floor(Config.Progression.SetBonus * 100 + 0.5)))
		Announce:FireAllClients({ Kind = "Set", Name = p.DisplayName, Set = set, SetName = label, Global = false })
	end
end

-- A find for a player: into the Bag (auto-sells when full), announcements, set rewards.
-- Returns the new uid, or "" when it auto-sold.
local function creditFind(p: Player, d: Collection.Data, roll: Loot.Roll, mut: string): string
	local uid = Collection.addFind(d, roll.ItemId, mut, roll.Value)
	if not uid then
		notify(p, "Info", string.format("Inventory full! %s auto-sold for %s.", roll.Name, Format.money(roll.Value)))
	end
	announceFind(p, roll, mut)
	checkSets(p, d)
	Profile.changed(p)
	return uid or ""
end

-- Opens one container: animation, mutation roll, Reveal to all. When `credit`, the find goes to the
-- winner's inventory as a collectible (or auto-sells when it's full). Rivals' finds go nowhere.
local function openContainer(m: Model, credit: boolean)
	local base = rolls[m]
	if not base or m:GetAttribute("Opened") then
		return
	end
	Containers.open(m)
	local p = if credit then playerById(winnerId) else nil
	local mut, mult = Collection.rollMutation(rng, p ~= nil and Gadgets.lucky(p))
	local roll: Loot.Roll = { ItemId = base.ItemId, Name = base.Name, Rarity = base.Rarity, Value = base.Value * mult }
	found += roll.Value
	if not best or roll.Value > (best :: Loot.Roll).Value then
		best = roll
	end
	local uid = ""
	local d = p and Profile.get(p)
	if p and d then
		uid = creditFind(p, d, roll, mut)
		kept += if uid ~= "" then 1 else 0
	end
	Reveal:FireAllClients({
		UnitId = m:GetAttribute("UnitId"),
		Container = m,
		ItemId = roll.ItemId,
		Name = roll.Name,
		Rarity = roll.Rarity,
		Value = roll.Value,
		Mutation = mut,
		Uid = uid,
		Winner = winnerName,
		WinnerId = winnerId,
		Total = found,
	})
end

-- Opens whatever is left, one after another for a bit of drama.
local function openRemaining(credit: boolean)
	for _, m in containers do
		if not m:GetAttribute("Opened") then
			openContainer(m, credit)
			task.wait(0.45)
		end
	end
end

local function onPrompt(player: Player, m: Model)
	if phase() ~= "Opening" or not rolls[m] then
		return
	end
	if player.UserId ~= winnerId then
		notify(player, "Error", "Only the winning bidder can open these.")
		return
	end
	local hrp = rootPart(player)
	if not hrp or (hrp.Position - m:GetPivot().Position).Magnitude > Config.Containers.PromptDistance + 4 then
		return
	end
	openContainer(m, true)
end

local function clearContainers()
	for _, m in containers do
		m:Destroy()
	end
	containers = {}
	rolls = {}
end

local function fillUnit(u: Unit)
	clearContainers()
	local kinds: { string } = {}
	actual = 0
	for i, slot in Containers.plan(u.Interior.Size, rng, u.Size) do
		local m = Containers.build(slot, u.Interior, u.Id, i, rng, LootFolder)
		local roll = Loot.roll(slot.Kind, rng)
		local st = Config.Stakes[stakes]
		if st then
			if rng:NextNumber() < st.Lucky then
				local again = Loot.roll(slot.Kind, rng)
				if again.Value > roll.Value then
					roll = again
				end
			end
			roll.Value *= st.Mult
		end
		rolls[m] = roll
		actual += roll.Value
		table.insert(containers, m)
		table.insert(kinds, slot.Kind)
		local body = m.PrimaryPart
		local prompt = body and body:FindFirstChild("OpenPrompt") :: ProximityPrompt?
		if prompt then
			prompt.Triggered:Connect(function(player)
				onPrompt(player, m)
			end)
		end
	end
	expected = Loot.expected(kinds)
	local st = Config.Stakes[stakes]
	if st then
		expected = math.floor(expected * st.Mult * (1 + st.Lucky * 0.3))
	end
end

-- v5: the best rank among loaded players decides which high-stakes auctions can come up.
local function pickStakes(): string
	if forcedStakes then
		local f = forcedStakes
		forcedStakes = nil
		return f
	end
	local top = 0
	for _, p in Players:GetPlayers() do
		local d = Profile.get(p)
		if d then
			top = math.max(top, d.Rank)
		end
	end
	for _, name in Config.StakesOrder do
		local st = Config.Stakes[name]
		if top >= st.Rank and rng:NextNumber() < st.Chance then
			return name
		end
	end
	return ""
end

local function setGlow(u: Unit?)
	if stakesGlow then
		stakesGlow:Destroy()
		stakesGlow = nil
	end
	local st = Config.Stakes[stakes]
	if u and st then
		local h = Instance.new("Highlight")
		h.Name = "SOLD_StakesGlow"
		h.FillTransparency = 0.85
		h.OutlineColor = if stakes == "Diamond" then Color3.fromRGB(110, 230, 255) else Color3.fromRGB(255, 200, 40)
		h.FillColor = h.OutlineColor
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Parent = u.Model
		stakesGlow = h
	end
end

local function rankName(rank: number): string
	local r = Config.Ranks[rank]
	return if r then string.upper(r.Name) else "?"
end

----------------------------------------------------------------------------------------------------
-- Phases
----------------------------------------------------------------------------------------------------

local function step(name: string, fn: () -> ()): boolean
	local ok, err = pcall(fn)
	if not ok then
		warn(string.format("[SOLD] %s step failed: %s", name, tostring(err)))
	end
	return ok
end

local function intermission(u: Unit)
	set("AuctionNo", ((State:GetAttribute("AuctionNo") :: number?) or 0) + 1)
	resetState()
	bid, rivals, winnerId, winnerName, paid, found, kept, best = nil, {}, 0, "", 0, 0, 0, nil
	set("UnitId", u.Id)
	set("UnitSize", u.Size)
	stakes = pickStakes()
	set("Stakes", stakes)
	setPhase("Intermission")
	setGlow(u)
	step("fill", function()
		fillUnit(u)
	end)
	local opening = Loot.openingBid(expected, rng)
	set("Opening", opening)
	set("NextBid", opening)
	local st = Config.Stakes[stakes]
	if st then
		notify(nil, "Info", string.format("%s UNIT at %s! Loot worth x%d. Rank %s+ can bid!", st.Label, u.Id, st.Mult, rankName(st.Rank)))
	elseif u.Size == "Large" then
		notify(nil, "Info", string.format("BIG ONE! A LARGE unit is up next at %s!", u.Id))
	else
		notify(nil, "Info", string.format("Next auction: Unit %s. Head over for a peek!", u.Id))
	end
	runTimer(Config.Phases.Intermission)
end

local function peek(u: Unit)
	setPhase("Peek")
	u.Barrier.CanCollide = true
	moveDoor(u, true)
	notify(nil, "Info", string.format("Doors are up at %s. Have a look inside!", u.Id))
	step("flashlight", function()
		Gadgets.flashlight({ Phase = "Peek", Containers = containers, Rolls = rolls }, rng)
	end)
	runTimer(Config.Phases.Peek)
end

local function bidding(u: Unit)
	local sc = scale()
	local phaseLen = Config.Phases.Bidding * sc
	local t0 = now()
	local s = Bidding.new((State:GetAttribute("Opening") :: number?) or 100, t0, phaseLen, Config.AntiSnipe * sc)
	bid = s
	rivals = Rivals.prepare(rng, expected, actual, t0, sc)
	setPhase("Bidding")
	publishBid()
	notify(nil, "Info", string.format("Bidding is open at %s! Opening bid %s.", u.Id, Format.money(s.Opening)))
	skip = false
	while true do
		local t = now()
		if skip or t >= s.EndsAt then
			break
		end
		local r = Rivals.step(rivals, s, t, phaseLen, rng, sc)
		if r then
			applyBid({ Id = r.Id, Name = r.Name, Cash = r.Max })
		end
		local remaining = s.EndsAt - t
		local going = if #s.History == 0 then 0
			elseif remaining <= Config.GoingTwice * sc then 2
			elseif remaining <= Config.GoingOnce * sc then 1
			else 0
		if State:GetAttribute("Going") ~= going then
			set("Going", going)
		end
		task.wait(0.1)
	end
	skip = false
	set("Going", 0)
end

-- Settles the hammer. Returns true when the unit sold.
local function hammer(u: Unit): boolean
	local s = bid
	if not s then
		return false
	end
	local w = Bidding.winner(s, function(id, amount)
		if id < 0 then
			return true -- rivals / debug fakes always pay
		end
		local p = playerById(id)
		return p ~= nil and Profile.cash(p) >= amount
	end)
	if w then
		local p = playerById(w.Id)
		if w.Id > 0 and not (p and Profile.charge(p, w.Amount)) then
			w = nil
		elseif p then
			Profile.addUnit(p)
		end
	end
	if not w then
		notify(nil, "Passed", string.format("Unit %s PASSED. No sale.", u.Id))
		return false
	end
	winnerId, winnerName, paid = w.Id, w.Name, w.Amount
	set("HighBid", w.Amount)
	set("HighBidder", w.Name)
	set("HighBidderId", w.Id)
	set("Winner", w.Name)
	set("WinnerId", w.Id)
	set("Paid", w.Amount)
	Opened:FireAllClients({ UnitId = u.Id, Winner = w.Name, WinnerId = w.Id, Paid = w.Amount })
	local wp = playerById(w.Id)
	for _, p in Players:GetPlayers() do
		if p == wp then
			notify(p, "Won", string.format("SOLD to you for %s! Walk in and open the boxes.", Format.money(w.Amount)))
		else
			notify(p, "Info", string.format("SOLD! Unit %s to %s for %s.", u.Id, w.Name, Format.money(w.Amount)))
		end
	end
	return true
end

local function opening(u: Unit)
	setPhase("Opening")
	u.Barrier.CanCollide = false
	local p = playerById(winnerId)
	if p then
		Containers.setPromptsEnabled(containers, true)
		local left = false
		runTimer(Config.Phases.Opening, function()
			if not p.Parent then
				left = true
				return true
			end
			return allOpened()
		end)
		Containers.setPromptsEnabled(containers, false)
		if left then
			notify(nil, "Info", string.format("%s left. Opening the rest of %s.", winnerName, u.Id))
			openRemaining(false)
		else
			openRemaining(true)
			Summary:FireClient(p, {
				UnitId = u.Id,
				Paid = paid,
				Found = found,
				Kept = kept,
				Profit = found - paid,
				Best = if best then { ItemId = best.ItemId, Name = best.Name, Rarity = best.Rarity, Value = best.Value } else nil,
			})
		end
	else
		-- a rival (or a winner who already left) opens them one by one for the crowd
		local sc = scale()
		local nextAt = now() + 2 * sc
		runTimer(math.min(Config.Phases.Opening, 3 + #containers * 2.2), function()
			if now() >= nextAt then
				nextAt = now() + 2.2 * sc
				for _, m in containers do
					if not m:GetAttribute("Opened") then
						openContainer(m, false)
						break
					end
				end
			end
			return allOpened()
		end)
		openRemaining(false)
	end
end

local function closing(u: Unit?)
	setPhase("Closing")
	Containers.setPromptsEnabled(containers, false)
	local started = os.clock()
	if u then
		u.Barrier.CanCollide = true
		moveDoor(u, false)
	end
	runTimer(Config.Phases.Closing)
	local doorLeft = 1.7 - (os.clock() - started)
	if doorLeft > 0 then
		task.wait(doorLeft) -- containers vanish only once the door is down
	end
	clearContainers()
	bid, rivals = nil, {}
	stakes = ""
	setGlow(nil)
	resetState()
	setPhase("Intermission")
end

local function runAuction()
	local u = pickUnit()
	if not u then
		setPhase("Intermission")
		resetState()
		runTimer(5)
		return
	end
	unit = u
	local sold = false
	step("Intermission", function()
		intermission(u)
	end)
	step("Peek", function()
		peek(u)
	end)
	step("Bidding", function()
		bidding(u)
	end)
	step("Hammer", function()
		sold = hammer(u)
	end)
	if sold then
		step("Opening", function()
			opening(u)
		end)
	end
	step("Closing", function()
		closing(u)
	end)
	unit = nil
end

----------------------------------------------------------------------------------------------------
-- Players
----------------------------------------------------------------------------------------------------

local BID_ERRORS: { [string]: string } = {
	leading = "You're already the high bidder.",
	closed = "Bidding just closed.",
}

PlaceBid.OnServerEvent:Connect(function(player: Player)
	-- rate limit: drop floods silently before doing any work
	local t = os.clock()
	if t - (lastRequest[player] or 0) < 0.15 then
		return
	end
	lastRequest[player] = t
	local u = unit
	if phase() ~= "Bidding" or not bid or not u then
		notify(player, "Error", "No auction is taking bids right now.")
		return
	end
	if not Profile.isReady(player) then
		notify(player, "Error", "Still loading your wallet. Try again in a moment.")
		return
	end
	local st = Config.Stakes[stakes]
	local pd = Profile.get(player)
	if st and pd and pd.Rank < st.Rank then
		notify(player, "Error", string.format("%s units need rank %s. Rank up in the RANK menu!", st.Label, rankName(st.Rank)))
		return
	end
	local hrp = rootPart(player)
	if not hrp or (hrp.Position - u.Front.Position).Magnitude > Config.BidRange then
		notify(player, "Error", string.format("Get closer to Unit %s to bid.", u.Id))
		return
	end
	local ok, reason, amount = applyBid({ Id = player.UserId, Name = player.DisplayName, Cash = Profile.cash(player) })
	if ok or reason == "cooldown" then
		return
	end
	if reason == "cash" then
		notify(player, "Error", string.format("You need %s to bid.", Format.money(amount or 0)))
	else
		notify(player, "Error", BID_ERRORS[reason or ""] or "Bid not accepted.")
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lastRequest[player] = nil
	local s = bid
	if s and phase() == "Bidding" then
		-- leader left: the price and leader fall back to the best remaining bid
		Bidding.dropBidder(s, player.UserId)
		publishBid()
	end
end)

----------------------------------------------------------------------------------------------------
-- v3 actions (inventory, shop, gadgets, Robux, Home)
----------------------------------------------------------------------------------------------------

local ACTION_INTERVAL = 0.12 -- seconds between accepted actions per player
local lastAction: { [Player]: number } = {}

local function auctionView(): Gadgets.Auction
	return { Phase = phase(), Containers = containers, Rolls = rolls }
end

local function str(v: any): string?
	return if type(v) == "string" and #v > 0 and #v <= 64 then v else nil
end

-- Every handler gets the loaded profile; a successful mutation of it must call Profile.changed.
local ACTIONS: { [string]: (Player, Collection.Data, { [string]: any }) -> (boolean, string?) } = {
	Display = function(player, d, args)
		local uid, slot = str(args.Uid), tonumber(args.Slot)
		if not (uid and slot) then
			return false, "Bad request."
		end
		return Collection.display(d, uid, slot)
	end,
	Undisplay = function(player, d, args)
		local uid = str(args.Uid)
		if not uid then
			return false, "Bad request."
		end
		return Collection.undisplay(d, uid)
	end,
	Sell = function(player, d, args)
		local uid = str(args.Uid)
		if not uid then
			return false, "Bad request."
		end
		local ok, err, amount = Collection.sell(d, uid)
		if ok then
			notify(player, "Info", "Sold for " .. Format.money(amount or 0) .. ".")
		end
		return ok, err
	end,
	SellAllUndisplayed = function(player, d)
		local n, total = Collection.sellAllUndisplayed(d)
		if n == 0 then
			return false, "Nothing to sell."
		end
		notify(player, "Info", string.format("Sold %d item%s for %s.", n, if n == 1 then "" else "s", Format.money(total)))
		return true, nil
	end,
	Buy = function(player, d, args)
		local id = str(args.Id)
		if not id then
			return false, "Bad request."
		end
		return Collection.buy(d, id)
	end,
	-- v5
	RankUp = function(player, d)
		local ok, err = Collection.rankUp(d)
		if ok then
			notify(nil, "Info", string.format("%s ranked up to %s!", player.DisplayName, rankName(d.Rank)))
		end
		return ok, err
	end,
	Rebirth = function(player, d)
		local ok, err = Collection.rebirth(d)
		if ok then
			notify(nil, "Info", string.format("%s REBIRTHED! (Rebirth %d)", player.DisplayName, d.Rebirths))
		end
		return ok, err
	end,
	UpgradeShowroom = function(player, d)
		return Collection.upgradeShowroom(d)
	end,
	-- v4
	OpenVault = function(player, d)
		local t = os.clock()
		if t - d.Session.LastVault < Config.Vault.Cooldown then
			return false, "The vault is still opening!"
		end
		if d.VaultKeys < 1 then
			return false, "You need a Vault Key."
		end
		d.Session.LastVault = t
		d.VaultKeys -= 1
		local lucky = Gadgets.lucky(player)
		local out = {}
		for _ = 1, Config.Vault.Rolls do
			local base = Loot.rollOdds(Config.Vault.Odds, rng)
			local mut, mult = Collection.rollMutation(rng, lucky)
			local roll: Loot.Roll = { ItemId = base.ItemId, Name = base.Name, Rarity = base.Rarity, Value = base.Value * mult }
			local uid = creditFind(player, d, roll, mut)
			table.insert(out, { Uid = uid, ItemId = roll.ItemId, Name = roll.Name, Rarity = roll.Rarity, Value = roll.Value, Mutation = mut })
		end
		VaultRemote:FireClient(player, { Rolls = out })
		for _, vault in CollectionService:GetTagged("SOLD_Vault") do
			vault:SetAttribute("OpenedBy", player.DisplayName)
			vault:SetAttribute("OpenedAt", os.time())
		end
		return true, nil
	end,
	ClaimDaily = function(player, d)
		local ok, err, day = Collection.claimDaily(d, Collection.today())
		if ok then
			notify(player, "Info", string.format("Day %d reward claimed! Come back tomorrow.", day or 0))
		end
		return ok, err
	end,
	ClaimGift = function(player, d, args)
		local tier = tonumber(args.Tier)
		if not tier or tier ~= math.floor(tier) then
			return false, "Bad request."
		end
		local ok, err = Collection.claimGift(d, tier, os.time())
		if ok then
			notify(player, "Info", "Gift claimed!")
		end
		return ok, err
	end,
	Redeem = function(player, d, args)
		local code = str(args.Code)
		if not code then
			return false, "Type a code first."
		end
		local ok, err, name = Collection.redeem(d, code)
		if ok then
			notify(player, "Info", string.format("Code %s redeemed!", name or ""))
		end
		return ok, err
	end,
}

Action.OnServerInvoke = function(player: Player, action: any, args: any): { ok: boolean, err: string? }
	local t = os.clock()
	if t - (lastAction[player] or 0) < ACTION_INTERVAL then
		return { ok = false, err = "Slow down!" }
	end
	lastAction[player] = t
	if type(action) ~= "string" then
		return { ok = false, err = "Bad request." }
	end
	args = if type(args) == "table" then args else {}
	local d = Profile.get(player)
	if not d then
		return { ok = false, err = "Still loading your profile." }
	end
	local ok, err
	if action == "Use" then
		ok, err = Gadgets.use(player, tostring(args.Id), args.Container, auctionView())
	elseif action == "Robux" then
		ok, err = Monetization.request(player, tostring(args.Id))
	elseif action == "Home" then
		ok, err = Showroom.home(player)
	else
		local fn = ACTIONS[action]
		if not fn then
			return { ok = false, err = "Unknown action." }
		end
		local success, a, b = pcall(fn, player, d, args)
		if not success then
			warn("[SOLD] action", action, "failed:", a)
			return { ok = false, err = "Something went wrong." }
		end
		ok, err = a, b
		if ok then
			Profile.changed(player)
		end
	end
	return { ok = ok == true, err = err }
end

Players.PlayerRemoving:Connect(function(player)
	lastAction[player] = nil
end)

Profile.start(ProfileRemote)
Showroom.start(Income)
Gadgets.start(PeekInfo)
Monetization.start(notify)
Leaderboard.start()
-- Offline earnings since the last save; d.LastSeen moves to now so it is never paid twice.
local function welcomeBack(player: Player, d: Collection.Data)
	local away, amount = Collection.offline(d, os.time())
	d.LastSeen = os.time()
	if amount > 0 then
		d.Cash += amount
		Welcome:FireClient(player, { Away = away, Amount = amount })
	end
end

-- Friends boost: +FriendBoost income per friend in the server (cached IsFriendsWith per pair).
local friendCache: { [Player]: { [number]: boolean } } = {}
local function isFriend(a: Player, b: Player): boolean
	local cache = friendCache[a]
	if not cache then
		cache = {}
		friendCache[a] = cache
	end
	if cache[b.UserId] == nil then
		local ok, yes = pcall(function()
			return a:IsFriendsWith(b.UserId)
		end)
		cache[b.UserId] = ok and yes == true
	end
	return cache[b.UserId]
end

local function refreshFriends(leaving: Player?)
	local R = Config.Retention
	for _, p in Players:GetPlayers() do
		if p == leaving then
			continue
		end
		local n = 0
		for _, o in Players:GetPlayers() do
			if o ~= p and o ~= leaving and isFriend(p, o) then
				n += 1
			end
		end
		local boost = math.min(n * R.FriendBoost, R.FriendBoostMax)
		if p.Parent and p:GetAttribute("FriendBoost") ~= boost then
			p:SetAttribute("FriendBoost", boost)
			local d = Profile.get(p)
			if d then
				d.Session.Friend = boost
				Profile.changed(p)
			end
		end
	end
end
for _, p in Players:GetPlayers() do
	p:SetAttribute("FriendBoost", 0)
end
task.spawn(refreshFriends)
Players.PlayerAdded:Connect(function(p)
	p:SetAttribute("FriendBoost", 0)
	refreshFriends()
end)
Players.PlayerRemoving:Connect(function(p)
	friendCache[p] = nil
	refreshFriends(p)
end)

-- Mythic/Secret finds from other servers
task.spawn(function()
	local ok, err = pcall(function()
		MessagingService:SubscribeAsync(ANNOUNCE_TOPIC, function(msg)
			local m = msg.Data
			if type(m) ~= "table" or m.Job == game.JobId then
				return
			end
			local def = Items.get(tostring(m.ItemId))
			if not def or Items.Rarity[def.Rarity].Order < Items.Rarity.Mythic.Order then
				return
			end
			local mut = if type(m.Mutation) == "string" and Items.Mutations[m.Mutation] then m.Mutation else "None"
			Announce:FireAllClients({
				Kind = "Find",
				Name = string.sub(tostring(m.Name), 1, 40),
				ItemId = def.Id,
				ItemName = def.Name,
				Rarity = def.Rarity,
				Value = math.max(0, math.floor(tonumber(m.Value) or 0)),
				Mutation = mut,
				Global = true,
			})
		end)
	end)
	if not ok then
		warn("[SOLD] cross-server announcements off:", err)
	end
end)

-- v5: rank title over the head (above the VIP tag) and Rank/Rebirths attributes for other clients.
local function rankTag(player: Player, d: Collection.Data)
	local text = rankName(d.Rank)
	if d.Rebirths > 0 then
		text = string.format("R%d %s", d.Rebirths, text)
	end
	player:SetAttribute("Rank", d.Rank)
	player:SetAttribute("Rebirths", d.Rebirths)
	local head = player.Character and player.Character:FindFirstChild("Head")
	if not head then
		return
	end
	local gui = head:FindFirstChild("SOLD_Rank") :: BillboardGui?
	if not gui then
		local g = Instance.new("BillboardGui")
		g.Name = "SOLD_Rank"
		g.Size = UDim2.fromOffset(140, 24)
		g.StudsOffset = Vector3.new(0, 3.6, 0)
		g.MaxDistance = 80
		local t = Instance.new("TextLabel")
		t.Name = "T"
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.TextColor3 = Color3.fromRGB(255, 255, 255)
		t.TextStrokeTransparency = 0.3
		t.Parent = g
		g.Parent = head
		gui = g
	end
	local t = (gui :: BillboardGui):FindFirstChild("T") :: TextLabel?
	if t and t.Text ~= text then
		t.Text = text
		t.TextColor3 = if d.Rebirths > 0 then Color3.fromRGB(255, 120, 220) else Color3.fromRGB(255, 255, 255)
	end
end
Profile.onChanged(rankTag)
local function hookRankTag(player: Player)
	player.CharacterAdded:Connect(function(char)
		char:WaitForChild("Head", 10)
		local d = Profile.get(player)
		if d then
			rankTag(player, d)
		end
	end)
end
for _, p in Players:GetPlayers() do
	hookRankTag(p)
end
Players.PlayerAdded:Connect(hookRankTag)

Profile.onLoaded(function(player)
	local d = Profile.get(player)
	if d then
		d.Session.Friend = (player:GetAttribute("FriendBoost") :: number?) or 0
		checkSets(player, d) -- older saves may already hold a full set
		welcomeBack(player, d)
		Profile.changed(player)
	end

	if not Profile.canSave(player) and not IS_STUDIO then
		notify(player, "Error", "Couldn't load your save. Progress this session won't be saved; rejoin to retry.")
	end
end)

----------------------------------------------------------------------------------------------------
-- Studio debug hook
----------------------------------------------------------------------------------------------------

if IS_STUDIO then
	local fakeIds: { [string]: number } = {}
	local nextFake = -100
	local debugFn = Instance.new("BindableFunction")
	debugFn.Name = "SOLD_Debug"
	debugFn.OnInvoke = function(cmd: string, args: any): any
		args = if type(args) == "table" then args else {}
		if cmd == "skip" then
			skip = true
			return { ok = true, phase = phase() }
		elseif cmd == "state" then
			local list = {}
			for _, m in containers do
				local r = rolls[m]
				table.insert(list, {
					Name = m.Name,
					Kind = m:GetAttribute("Kind"),
					Opened = m:GetAttribute("Opened"),
					ItemId = r and r.ItemId,
					Rarity = r and r.Rarity,
					Value = r and r.Value,
				})
			end
			local rivalList = {}
			for _, r in rivals do
				table.insert(rivalList, { Name = r.Name, Max = r.Max })
			end
			return {
				attributes = State:GetAttributes(),
				timeScale = scale(),
				expected = expected,
				actual = actual,
				found = found,
				containers = list,
				rivals = rivalList,
				history = if bid then bid.History else {},
				recent = recent,
			}
		elseif cmd == "fakeBid" then
			if phase() ~= "Bidding" then
				return { ok = false, reason = "phase" }
			end
			local name = tostring(args.Name or "Tester")
			local id = fakeIds[name]
			if not id then
				id = nextFake
				nextFake -= 1
				fakeIds[name] = id
			end
			local ok, reason, amount = applyBid({ Id = id, Name = name, Cash = math.huge }, tonumber(args.Amount))
			return { ok = ok, reason = reason, amount = amount }
		elseif cmd == "setCash" then
			local p = Players:GetPlayerByUserId(tonumber(args.UserId) or 0)
			if not p then
				return { ok = false, reason = "no player" }
			end
			Profile.setCash(p, tonumber(args.Amount) or 0)
			return { ok = true, cash = Profile.cash(p) }
		elseif cmd == "openAll" then
			if phase() ~= "Opening" then
				return { ok = false, reason = "phase" }
			end
			for _, m in containers do
				openContainer(m, true)
			end
			return { ok = true, found = found }
		elseif cmd == "give" then
			-- give {UserId, ItemId, Mutation?, Value?}: adds a collectible (value = item midpoint x mutation)
			local p = Players:GetPlayerByUserId(tonumber(args.UserId) or 0)
			local d = p and Profile.get(p)
			local def = Items.get(tostring(args.ItemId))
			local mut = tostring(args.Mutation or "None")
			if not (p and d and def and Items.Mutations[mut]) then
				return { ok = false, reason = "need a loaded UserId, a valid ItemId and Mutation None|Gold|Diamond|Rainbow" }
			end
			local mult = 1
			for _, m in Config.Progression.Mutations do
				if m.Id == mut then
					mult = m.Mult
				end
			end
			local value = math.floor(tonumber(args.Value) or (def.Min + def.Max) / 2) * mult
			local uid = creditFind(p :: Player, d :: Collection.Data, { ItemId = def.Id, Name = def.Name, Rarity = def.Rarity, Value = value }, mut)
			return { ok = true, uid = uid, value = value, autoSold = uid == "" }
		elseif cmd == "profile" then
			local p = Players:GetPlayerByUserId(tonumber(args.UserId) or 0)
			local d = p and Profile.get(p)
			if not d then
				return { ok = false, reason = "no loaded player" }
			end
			return { ok = true, canSave = Profile.canSave(p :: Player), plot = Showroom.plotIndex(p :: Player), profile = d, snapshot = Collection.snapshot(d) }
		elseif cmd == "grant" then
			-- grant {UserId, Id}: a gadget (free), a product key, or a pass key
			local p = Players:GetPlayerByUserId(tonumber(args.UserId) or 0)
			local d = p and Profile.get(p)
			local id = tostring(args.Id)
			if not (p and d) then
				return { ok = false, reason = "no loaded player" }
			end
			if Config.Passes[id] then
				return { ok = Monetization.grantPass(p, id) }
			elseif Config.Products[id] then
				return { ok = Monetization.grantProduct(p, id, "debug-" .. os.clock()) }
			elseif Config.Gadgets[id] then
				local price = Collection.price(d, id) or 0
				d.Cash += price -- free: refund the price up front, then buy through the normal rules
				local ok, err = Collection.buy(d, id)
				if not ok then
					d.Cash -= price
				end
				Profile.changed(p)
				return { ok = ok, reason = err }
			end
			return { ok = false, reason = "unknown id" }
		elseif cmd == "stakes" then
			-- v5: stakes {Name = "Gold" | "Diamond" | ""} forces the next auction's stakes
			local n = tostring(args.Name or "")
			forcedStakes = if Config.Stakes[n] then n else ""
			return { ok = true }
		elseif cmd == "rank" then
			-- v5: rank {UserId, Rank, Rebirths?, ShowroomLv?}
			local p = Players:GetPlayerByUserId(tonumber(args.UserId) or 0)
			local d = p and Profile.get(p)
			if not (p and d) then
				return { ok = false, reason = "no loaded player" }
			end
			d.Rank = math.clamp(math.floor(tonumber(args.Rank) or d.Rank), 1, #Config.Ranks)
			d.Rebirths = math.max(0, math.floor(tonumber(args.Rebirths) or d.Rebirths))
			d.ShowroomLv = math.clamp(math.floor(tonumber(args.ShowroomLv) or d.ShowroomLv), 0, Config.ShowroomUp.Max)
			Profile.changed(p)
			return { ok = true }
		elseif cmd == "keys" or cmd == "away" or cmd == "daily" or cmd == "session" or cmd == "secret" then
			-- v4: keys {UserId, Count} | away {UserId, Seconds} | daily {UserId, Day} | session {UserId, Minutes} | secret {UserId}
			local p = Players:GetPlayerByUserId(tonumber(args.UserId) or 0)
			local d = p and Profile.get(p)
			if not (p and d) then
				return { ok = false, reason = "no loaded player" }
			end
			local res: { [string]: any } = { ok = true }
			if cmd == "keys" then
				d.VaultKeys = math.max(0, math.floor(tonumber(args.Count) or 0))
			elseif cmd == "away" then
				d.LastSeen = os.time() - math.max(0, tonumber(args.Seconds) or 0)
				local before = d.Cash
				welcomeBack(p, d)
				res.amount = d.Cash - before
			elseif cmd == "daily" then
				local day = math.clamp(math.floor(tonumber(args.Day) or 1), 1, #Config.Retention.Daily)
				d.Daily = { Day = day - 1, Last = Collection.today() - 1 } -- makes `day` claimable now
			elseif cmd == "session" then
				d.Session.Start -= math.floor((tonumber(args.Minutes) or 0) * 60)
			else
				local pool = Items.ofRarity("Secret")
				local def = pool[rng:NextInteger(1, #pool)]
				local roll: Loot.Roll = { ItemId = def.Id, Name = def.Name, Rarity = def.Rarity, Value = def.Min }
				res.uid = creditFind(p, d, roll, "None")
				res.itemId = def.Id
			end
			Profile.changed(p)
			return res
		end
		return { ok = false, reason = "unknown command" }
	end
	debugFn.Parent = script
end

----------------------------------------------------------------------------------------------------
-- Main loop: never dies
----------------------------------------------------------------------------------------------------

while true do
	local ok, err = pcall(runAuction)
	if not ok then
		warn("[SOLD] auction loop error: " .. tostring(err))
		pcall(closing, unit)
		unit = nil
		task.wait(1)
	end
end
