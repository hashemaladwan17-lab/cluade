--!strict
-- The playable auction loop (Stage 2). Server-authoritative: phases, bids, contents and money
-- all live here. Clients read ReplicatedStorage.SOLD.AuctionState attributes and a few remotes.
--
-- PREVIEW (walk to the unit, Look + Appraise) -> CALL (back to the floor) -> BIDDING (anti-snipe)
-- -> SOLD + REVEAL (cinematic in the unit) -> RESULTS -> INTERMISSION.  No bids -> PASSED.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SOLD = ReplicatedStorage.SOLD
local Shared = SOLD.Shared
local Config = require(Shared.Config)
local Items = require(Shared.Items)
local Format = require(Shared.Format)
local Zones = require(Shared.Zones)
local Modules = script.Parent.Modules
local Bidding = require(Modules.Bidding)
local Economy = require(Modules.Economy)
local LotService = require(Modules.LotService)

---------------------------------------------------------------- state + remotes
local state = SOLD:FindFirstChild("AuctionState") or Instance.new("Folder")
state.Name = "AuctionState"
state.Parent = SOLD

local remotes = SOLD:FindFirstChild("Remotes") or Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = SOLD
local function remote(name: string): RemoteEvent
	local r = remotes:FindFirstChild(name) or Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
	return r :: RemoteEvent
end
local PlaceBid = remote("PlaceBid") -- client -> server, no arguments: the server decides the amount
local Clue = remote("Clue") -- server -> one client: a private appraisal
local Notice = remote("Notice") -- server -> one client: short feedback line
local Reveal = remote("Reveal") -- server -> all: the hammer fell, here is what was inside

local function notice(player: Player, text: string)
	Notice:FireClient(player, text)
end

-- Studio: an attribute on this script speeds every timer up for testing (e.g. TimeScale = 0.25).
local function seconds(n: number): number
	local scale = script:GetAttribute("TimeScale")
	if RunService:IsStudio() and typeof(scale) == "number" and scale > 0 then
		return n * scale
	end
	return n
end

local bidZone: Zones.Zone? = nil
for _, z in Zones.List do
	if z.Id == Config.BidZone then
		bidZone = z
	end
end

local function inZone(player: Player, z: Zones.Zone?): boolean
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not (z and hrp and hrp:IsA("BasePart")) then
		return false
	end
	local p = hrp.Position
	return p.X >= z.Min.X and p.X <= z.Max.X and p.Y >= z.Min.Y and p.Y <= z.Max.Y and p.Z >= z.Min.Z and p.Z <= z.Max.Z
end

---------------------------------------------------------------- high bidder indicators
local podiums: { BasePart } = {}
local function findPodiums()
	table.clear(podiums)
	local ring = workspace:FindFirstChild("SOLD_World")
	ring = ring and ring:FindFirstChild("AuctionFloor", true)
	if ring then
		for _, d in ring:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "BidLight" then
				table.insert(podiums, d)
			end
		end
	end
end

local tag: BillboardGui? = nil
local function clearIndicators()
	if tag then
		tag:Destroy()
		tag = nil
	end
	for _, light in podiums do
		light.Transparency = 0.35
		light.Color = Color3.fromRGB(201, 170, 110)
	end
end

-- Gold tag over the leader's head; their podium (if they stand at one) glows, the rest dim.
local function showLeader(player: Player?, amount: number): string?
	clearIndicators()
	if not player then
		return nil
	end
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local podiumNo: string? = nil
	if hrp and hrp:IsA("BasePart") then
		for _, light in podiums do
			local mark = light.Parent and light.Parent:FindFirstChild("StandMark")
			if mark and mark:IsA("BasePart") and ((mark.Position - hrp.Position) * Vector3.new(1, 0, 1)).Magnitude < 3.5 then
				podiumNo = string.format("%02d", (light:GetAttribute("Index") :: number?) or 0)
				light.Transparency = 0
				light.Color = Color3.fromRGB(236, 206, 140)
			else
				light.Transparency = 0.75
			end
		end
	end
	if head and head:IsA("BasePart") then
		local b = Instance.new("BillboardGui")
		b.Name = "SOLD_HighBidTag"
		b.Size = UDim2.fromOffset(190, 46)
		b.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
		b.AlwaysOnTop = true
		b.MaxDistance = 140
		b.LightInfluence = 0
		local f = Instance.new("Frame")
		f.Size = UDim2.fromScale(1, 1)
		f.BackgroundColor3 = Color3.fromRGB(201, 170, 110)
		f.BorderSizePixel = 0
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.FontFace = Font.new(Font.fromEnum(Enum.Font.Montserrat).Family, Enum.FontWeight.Bold)
		t.TextSize = 18
		t.TextColor3 = Color3.fromRGB(14, 14, 16)
		t.Text = "HIGH BID  " .. Format.money(amount)
		t.Parent = f
		f.Parent = b
		b.Adornee = head
		b.Parent = head
		tag = b
	end
	return podiumNo
end

---------------------------------------------------------------- bidding
local bidding: Bidding.State? = nil
local ABSENTEE_ID = 0
local absenteeLimit = 0
local absenteeNext = math.huge
local rng = Random.new()

local function publishBid(s: Bidding.State)
	state:SetAttribute("BidLabel", "HIGHEST BID")
	state:SetAttribute("Bid", Format.money(s.Amount))
	state:SetAttribute("BidAmount", s.Amount)
	state:SetAttribute("NextBid", Bidding.nextAmount(s))
	state:SetAttribute("LeaderId", s.LeaderId or -1)
	state:SetAttribute("EndsAt", s.EndsAt)
	local leader = if s.LeaderId and s.LeaderId > 0 then Players:GetPlayerByUserId(s.LeaderId) else nil
	local podium = showLeader(leader, s.Amount)
	local name = s.LeaderName or "No bids yet"
	state:SetAttribute("Bidder", if podium then name .. "  ·  PODIUM " .. podium else name)
	-- a bid always pulls the clock back out of "going once / twice"
	state:SetAttribute("Phase", "BIDDING")
	-- the absentee answers after a human-like pause
	absenteeNext = workspace:GetServerTimeNow() + rng:NextNumber(Config.Absentee.ThinkMin, Config.Absentee.ThinkMax)
end

local function bid(bidder: Bidding.Bidder, player: Player?)
	local s = bidding
	if not s or state:GetAttribute("PhaseKey") ~= "Bidding" then
		if player then
			notice(player, "Bidding isn't open right now.")
		end
		return
	end
	local ok, why, amount = Bidding.tryBid(s, bidder, workspace:GetServerTimeNow())
	if ok then
		publishBid(s)
	elseif player then
		if why == "cash" then
			notice(player, "Not enough cash for " .. Format.money(amount or 0) .. ".")
		elseif why == "leading" then
			notice(player, "You already hold the highest bid.")
		elseif why == "closed" then
			notice(player, "The hammer has already fallen.")
		end
		-- cooldown: silently ignore double taps
	end
end

PlaceBid.OnServerEvent:Connect(function(player: Player)
	if not inZone(player, bidZone) then
		notice(player, "Return to the Auction Floor to bid.")
		return
	end
	bid({ Id = player.UserId, Name = player.DisplayName, Cash = Economy.cash(player) }, player)
end)

---------------------------------------------------------------- Studio test hooks
-- A BindableFunction so playtests can simulate rival bidders and skip waits. Studio only.
local skip = false
if RunService:IsStudio() then
	local dbg = Instance.new("BindableFunction")
	dbg.Name = "SOLD_Debug"
	dbg.OnInvoke = function(cmd: string, arg: any)
		if cmd == "skip" then
			skip = true
			return true
		elseif cmd == "fakeBid" then
			-- arg = { Id = negative number, Name = string, Cash = number }
			bid(arg, nil)
			return bidding and { Amount = bidding.Amount, Leader = bidding.LeaderName, EndsAt = bidding.EndsAt } or nil
		elseif cmd == "state" then
			return state:GetAttributes()
		elseif cmd == "manifest" then
			return LotService.manifest()
		end
		return nil
	end
	dbg.Parent = script
end

local function waitUntil(t: number, during: (() -> ())?)
	while workspace:GetServerTimeNow() < t and not skip do
		if during then
			during()
		end
		task.wait(0.1)
	end
	skip = false
end

local function phase(key: string, label: string, countLabel: string, gate: string, secs: number): number
	local endsAt = workspace:GetServerTimeNow() + seconds(secs)
	state:SetAttribute("PhaseKey", key)
	state:SetAttribute("Phase", label)
	state:SetAttribute("CountLabel", countLabel)
	state:SetAttribute("GateA", gate)
	state:SetAttribute("EndsAt", endsAt)
	return endsAt
end

---------------------------------------------------------------- recent sales
local sales: { string } = {}
local function recordSale(line: string)
	table.insert(sales, 1, line)
	while #sales > 4 do
		table.remove(sales)
	end
	state:SetAttribute("RecentSales", table.concat(sales, "\n"))
end

---------------------------------------------------------------- main loop
Economy.start()
LotService.start(function(player, clue, left)
	Clue:FireClient(player, clue, left)
end, notice)
Players.PlayerAdded:Connect(function(p)
	p:SetAttribute("Appraisals", LotService.appraisalsLeft(p))
end)
state:SetAttribute("RecentSales", "No lots sold yet today.\nThe first hammer falls soon.")
findPodiums()

local serial = 0
local lotIndex = 1
while true do
	serial += 1
	local lot = Items.Lots[lotIndex]
	lotIndex = lotIndex % #Items.Lots + 1
	local pub = LotService.roll(lot, serial)
	for _, p in Players:GetPlayers() do
		p:SetAttribute("Appraisals", Config.AppraisalsPerLot)
	end
	clearIndicators()
	state:SetAttribute("LotSerial", serial)
	state:SetAttribute("LotNo", string.format("LOT %03d", serial))
	state:SetAttribute("LotId", lot.Id)
	state:SetAttribute("LotTitle", pub.Title)
	state:SetAttribute("LotMeta", string.format("LOT %03d  ·  %s  ·  %s", serial, lot.Location, lot.UnitLabel))
	state:SetAttribute("LotBlurb", pub.Blurb)
	state:SetAttribute("BidLabel", "OPENING BID")
	state:SetAttribute("Bid", Format.money(lot.OpeningBid))
	state:SetAttribute("BidAmount", lot.OpeningBid)
	state:SetAttribute("NextBid", lot.OpeningBid)
	state:SetAttribute("LeaderId", -1)
	state:SetAttribute("Bidder", "Preview open in the B-Wing")

	-- PREVIEW
	LotService.setOpen(true)
	waitUntil(phase("Preview", "PREVIEW OPEN", "BIDDING OPENS IN", "OPEN FOR PREVIEW", Config.Phases.Preview))
	LotService.setOpen(false)

	-- CALL
	state:SetAttribute("Bidder", "Return to the Auction Floor")
	waitUntil(phase("Call", "TAKE YOUR SEATS", "AUCTION STARTS IN", "PREVIEW CLOSED", Config.Phases.Call))

	-- BIDDING
	local now = workspace:GetServerTimeNow()
	local s = Bidding.new(lot.OpeningBid, now, seconds(Config.Phases.Bidding))
	bidding = s
	absenteeLimit = if Config.Absentee.Enabled then LotService.absenteeLimit() else 0
	absenteeNext = now + rng:NextNumber(4, 8) -- give people the first chance to open
	phase("Bidding", "BIDDING", "TIME LEFT", "AUCTION IN PROGRESS", Config.Phases.Bidding)
	state:SetAttribute("EndsAt", s.EndsAt)
	state:SetAttribute("Bidder", "No bids yet")
	state:SetAttribute("NextBid", Bidding.nextAmount(s))
	while true do
		local t = workspace:GetServerTimeNow()
		if t >= s.EndsAt or skip then
			skip = false
			break
		end
		-- phone bidder
		if absenteeLimit > 0 and t >= absenteeNext and s.LeaderId ~= ABSENTEE_ID and Bidding.nextAmount(s) <= absenteeLimit then
			bid({ Id = ABSENTEE_ID, Name = Config.Absentee.Name, Cash = absenteeLimit }, nil)
			absenteeNext = t + rng:NextNumber(Config.Absentee.ThinkMin, Config.Absentee.ThinkMax)
		end
		local left = s.EndsAt - t
		local label = if left <= Config.GoingTwice then "GOING TWICE" elseif left <= Config.GoingOnce then "GOING ONCE" else "BIDDING"
		if #s.History > 0 and state:GetAttribute("Phase") ~= label then
			state:SetAttribute("Phase", label)
		end
		task.wait(0.1)
	end
	bidding = nil

	-- HAMMER
	local winner = Bidding.winner(s, function(id, amount)
		if id == ABSENTEE_ID then
			return true
		end
		local p = Players:GetPlayerByUserId(id)
		return p ~= nil and id > 0 and Economy.cash(p) >= amount
	end)
	-- fake (Studio) bidders have negative ids: they win like the house does

	if not winner then
		clearIndicators()
		state:SetAttribute("Bidder", "No sale")
		waitUntil(phase("Passed", "PASSED", "NEXT LOT IN", "PREPARING NEXT LOT", Config.Phases.Passed))
	else
		local buyer = if winner.Id > 0 then Players:GetPlayerByUserId(winner.Id) else nil
		if buyer then
			Economy.charge(buyer, winner.Amount)
		end
		local manifest = LotService.manifest()
		local total = LotService.total()
		local ids = {}
		for _, m in manifest do
			table.insert(ids, m.Id)
		end
		local revealSecs = Items.revealDuration(ids)
		state:SetAttribute("BidLabel", "SOLD FOR")
		state:SetAttribute("Bid", Format.money(winner.Amount))
		state:SetAttribute("Bidder", winner.Name)
		phase("Reveal", "SOLD", "REVEAL", "PREPARING NEXT LOT", revealSecs)
		Reveal:FireAllClients({
			Serial = serial,
			Unit = lot.Unit,
			LotId = lot.Id,
			Title = pub.Title,
			WinnerId = winner.Id,
			WinnerName = winner.Name,
			Price = winner.Amount,
			Items = manifest,
			Total = total,
		})
		task.wait(revealSecs + 0.5) -- the reveal is never skipped: it's the payoff
		if buyer and buyer.Parent then
			Economy.settle(buyer, winner.Amount, manifest, lot.Id)
		end
		local profit = total - winner.Amount
		state:SetAttribute("LotBlurb", string.format("Sold to %s for %s. Contents appraised at %s (%s).", winner.Name, Format.money(winner.Amount), Format.money(total), Format.signed(profit)))
		recordSale(string.format("LOT %03d  %s  %s  →  %s", serial, winner.Name, Format.money(winner.Amount), Format.signed(profit)))
		clearIndicators()
		waitUntil(phase("Results", "SOLD", "NEXT LOT IN", "PREPARING NEXT LOT", Config.Phases.Results))
	end

	-- INTERMISSION
	waitUntil(phase("Intermission", "NEXT LOT", "PREVIEW OPENS IN", "PREPARING NEXT LOT", Config.Phases.Intermission))
end
