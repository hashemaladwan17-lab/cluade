--!strict
-- SOLD! v2 game server: one auction at a time at a random storage unit.
-- Intermission -> Peek -> Bidding -> (PASSED | Opening) -> Closing, forever.
-- Contract: docs/V2_PLAN.md (remotes under ReplicatedStorage.SOLD.Remotes, state attributes on
-- ReplicatedStorage.SOLD.AuctionState). The server is authoritative for every number.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local SOLD = ReplicatedStorage:WaitForChild("SOLD")
local Shared = SOLD:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))

local Modules = script.Parent:WaitForChild("Modules")
local Bidding = require(Modules:WaitForChild("Bidding"))
local Economy = require(Modules:WaitForChild("Economy"))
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
}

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
	doorClosed[door] = doorClosed[door] or door.CFrame
	return {
		Model = inst,
		Id = if type(id) == "string" and id ~= "" then id else inst.Name,
		Door = door,
		Barrier = barrier,
		Interior = interior,
		Front = front,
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
	local u = pool[math.random(1, #pool)]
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

local rng = Random.new()
local unit: Unit? = nil
local containers: { Model } = {}
local rolls: { [Model]: Loot.Roll } = {} -- secret until opened
local expected = 0 -- catalog expected value of this unit's containers
local actual = 0 -- true total of the rolls
local bid: Bidding.State? = nil
local rivals: { Rivals.Rival } = {}
local winnerId = 0
local winnerName = ""
local paid = 0
local found = 0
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

-- Opens one container: animation, Reveal to all, credit to the winner when `credit`.
local function openContainer(m: Model, credit: boolean)
	local roll = rolls[m]
	if not roll or m:GetAttribute("Opened") then
		return
	end
	Containers.open(m)
	found += roll.Value
	if not best or roll.Value > (best :: Loot.Roll).Value then
		best = roll
	end
	local p = playerById(winnerId)
	if credit and p then
		Economy.credit(p, roll.Value)
	end
	Reveal:FireAllClients({
		UnitId = m:GetAttribute("UnitId"),
		Container = m,
		ItemId = roll.ItemId,
		Name = roll.Name,
		Rarity = roll.Rarity,
		Value = roll.Value,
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
	for i, slot in Containers.plan(u.Interior.Size, rng) do
		local m = Containers.build(slot, u.Interior, u.Id, i, rng, LootFolder)
		local roll = Loot.roll(slot.Kind, rng)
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
	bid, rivals, winnerId, winnerName, paid, found, best = nil, {}, 0, "", 0, 0, nil
	set("UnitId", u.Id)
	setPhase("Intermission")
	step("fill", function()
		fillUnit(u)
	end)
	local opening = Loot.openingBid(expected, rng)
	set("Opening", opening)
	set("NextBid", opening)
	notify(nil, "Info", string.format("Next auction: Unit %s. Head over for a peek!", u.Id))
	runTimer(Config.Phases.Intermission)
end

local function peek(u: Unit)
	setPhase("Peek")
	u.Barrier.CanCollide = true
	moveDoor(u, true)
	notify(nil, "Info", string.format("Doors are up at %s. Have a look inside!", u.Id))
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
		return p ~= nil and Economy.cash(p) >= amount
	end)
	if w then
		local p = playerById(w.Id)
		if w.Id > 0 and not (p and Economy.charge(p, w.Amount)) then
			w = nil
		elseif p then
			Economy.addUnit(p)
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
	if not Economy.isReady(player) then
		notify(player, "Error", "Still loading your wallet. Try again in a moment.")
		return
	end
	local hrp = rootPart(player)
	if not hrp or (hrp.Position - u.Front.Position).Magnitude > Config.BidRange then
		notify(player, "Error", string.format("Get closer to Unit %s to bid.", u.Id))
		return
	end
	local ok, reason, amount = applyBid({ Id = player.UserId, Name = player.DisplayName, Cash = Economy.cash(player) })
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

Economy.start()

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
			Economy.setCash(p, tonumber(args.Amount) or 0)
			return { ok = true, cash = Economy.cash(p) }
		elseif cmd == "openAll" then
			if phase() ~= "Opening" then
				return { ok = false, reason = "phase" }
			end
			for _, m in containers do
				openContainer(m, true)
			end
			return { ok = true, found = found }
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
