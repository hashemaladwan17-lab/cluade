--!strict
-- Server-authoritative auction schedule (Stage 1).
-- Owns ReplicatedStorage.SOLD.AuctionState; clients only read its attributes.
-- Stage 1 runs the schedule and drives every display in the world. There is no bidding yet:
-- Stage 2 replaces the BIDDING step with real bids, the reveal and results.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local state = ReplicatedStorage.SOLD:FindFirstChild("AuctionState") or Instance.new("Folder")
state.Name = "AuctionState"
state.Parent = ReplicatedStorage.SOLD

type Lot = { Number: number, Title: string, Location: string, Unit: string, Blurb: string, OpeningBid: number }

local LOTS: { Lot } = {
	{
		Number = 1,
		Title = "The Locked Steamer Trunk",
		Location = "STORAGE UNITS",
		Unit = "UNIT B-07",
		Blurb = "Unit B-07, sealed since 1962. Contents unknown. Inspect it in the B-Wing before bidding opens.",
		OpeningBid = 1200,
	},
}

type Step = { Key: string, Phase: string, Seconds: number, CountLabel: string, GateA: string, Bidder: string? }

local SCHEDULE: { Step } = {
	{ Key = "Preview", Phase = "PREVIEW OPEN", Seconds = 120, CountLabel = "BIDDING OPENS IN", GateA = "OPEN FOR PREVIEW" },
	{ Key = "Call", Phase = "TAKE YOUR SEATS", Seconds = 20, CountLabel = "AUCTION STARTS IN", GateA = "PREVIEW CLOSING", Bidder = "Return to the Auction Floor" },
	{ Key = "Bidding", Phase = "BIDDING", Seconds = 30, CountLabel = "TIME LEFT", GateA = "PREVIEW CLOSED", Bidder = "Paddles open in the next update" },
	{ Key = "Intermission", Phase = "NEXT LOT", Seconds = 20, CountLabel = "PREVIEW OPENS IN", GateA = "PREPARING NEXT LOT", Bidder = "Next lot is being prepared" },
}

local function money(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return "$" .. out:gsub("^,", "")
end

state:SetAttribute("RecentSales", "No lots sold yet today.\nThe first hammer falls soon.")

local lotIndex = 1
while true do
	local lot = LOTS[lotIndex]
	state:SetAttribute("LotTitle", lot.Title)
	state:SetAttribute("LotMeta", string.format("LOT %03d  ·  %s  ·  %s", lot.Number, lot.Location, lot.Unit))
	state:SetAttribute("LotBlurb", lot.Blurb)
	state:SetAttribute("BidLabel", "OPENING BID")
	state:SetAttribute("Bid", money(lot.OpeningBid))
	for _, step in SCHEDULE do
		state:SetAttribute("PhaseKey", step.Key)
		state:SetAttribute("Phase", step.Phase)
		state:SetAttribute("CountLabel", step.CountLabel)
		state:SetAttribute("GateA", step.GateA)
		state:SetAttribute("Bidder", step.Bidder or "No bids yet")
		-- clients count down locally against the shared server clock
		state:SetAttribute("EndsAt", workspace:GetServerTimeNow() + step.Seconds)
		task.wait(step.Seconds)
	end
	lotIndex = lotIndex % #LOTS + 1
end
