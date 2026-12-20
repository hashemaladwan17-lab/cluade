-- The auction HUD: a slim status strip, cash, the bid dock, preview notes, toasts and callouts.
-- Display only. Every number shown comes from the server (AuctionState + player attributes);
-- the bid button just asks the server to bid the next increment.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local SOLD = ReplicatedStorage.SOLD
local Ui = require(script.Parent.Ui)
local Format = require(SOLD.Shared.Format)
local Zones = require(SOLD.Shared.Zones)
local Config = require(SOLD.Shared.Config)
local C, F = Ui.C, Ui.F
local new, panel, corner, stroke = Ui.new, Ui.panel, Ui.corner, Ui.stroke

local Hud = {}

local PILL = {
	Preview = { C.Champagne, C.NearBlack },
	Call = { C.Ivory, C.NearBlack },
	Bidding = { C.Signal, C.Ivory },
	Reveal = { C.Champagne, C.NearBlack },
	Results = { C.Champagne, C.NearBlack },
	Passed = { C.Graphite, C.Ivory },
	Intermission = { C.Graphite, C.Ivory },
}
local FAST = TweenInfo.new(0.25, Enum.EasingStyle.Quad)
local SOFT = TweenInfo.new(0.6, Enum.EasingStyle.Quad)

local gui: ScreenGui
local parts: { [string]: any } = {}
local notes: { [string]: { frame: Frame, kind: string } } = {}
local noteOrder = 0
local cinematic = false

local function inBidZone(): boolean
	local char = Players.LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return false
	end
	for _, z in Zones.List do
		if z.Id == Config.BidZone then
			local p = hrp.Position
			return p.X >= z.Min.X and p.X <= z.Max.X and p.Y >= z.Min.Y and p.Y <= z.Max.Y and p.Z >= z.Min.Z and p.Z <= z.Max.Z
		end
	end
	return false
end

local function build(parent: Instance)
	gui = new("ScreenGui", { Name = "SOLD_Hud", ResetOnSpawn = false, DisplayOrder = 10, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = parent })
	Ui.autoscale(gui)

	-- status strip ------------------------------------------------------------
	local strip = panel({ Name = "Strip", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(560, 52), Parent = gui },
		{ corner(26), stroke(C.Champagne, 0.7) })
	local pill = new("Frame", { Name = "Pill", Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(150, 36), BackgroundColor3 = C.Champagne, Parent = strip }, { corner(18) })
	local phase = new("TextLabel", { Size = UDim2.fromScale(1, 1), FontFace = F.SansBold, TextSize = 14, TextColor3 = C.NearBlack, Text = "PREVIEW OPEN", Parent = pill })
	local title = new("TextLabel", { Position = UDim2.fromOffset(170, 0), Size = UDim2.new(1, -270, 1, 0), FontFace = F.Serif, TextSize = 24, Text = "", TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = strip })
	local clock = new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 0), Size = UDim2.fromOffset(90, 52), FontFace = F.Mono, TextSize = 24, Text = "00:00", TextXAlignment = Enum.TextXAlignment.Right, Parent = strip })
	parts.strip, parts.pill, parts.phase, parts.title, parts.clock = strip, pill, phase, title, clock

	-- cash ----------------------------------------------------------------------
	local cash = panel({ Name = "Cash", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 12), Size = UDim2.fromOffset(190, 52), Parent = gui },
		{ corner(14), stroke(C.Champagne, 0.75), Ui.pad(14, 6) })
	new("TextLabel", { Size = UDim2.new(1, 0, 0, 14), FontFace = F.Mono, TextSize = 12, TextColor3 = C.Parchment, Text = "CASH", TextXAlignment = Enum.TextXAlignment.Left, Parent = cash })
	local cashAmt = new("TextLabel", { Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 26), FontFace = F.SansBold, TextSize = 22, Text = "$0", TextXAlignment = Enum.TextXAlignment.Left, Parent = cash })
	local tools = new("TextLabel", { Name = "Tools", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 70), Size = UDim2.fromOffset(190, 18), FontFace = F.Mono, TextSize = 12, TextColor3 = C.Champagne, Text = "", TextXAlignment = Enum.TextXAlignment.Right, Parent = gui })
	parts.cash, parts.cashAmt, parts.tools = cash, cashAmt, tools

	-- bid dock ------------------------------------------------------------------
	local dock = panel({ Name = "Dock", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -22), Size = UDim2.fromOffset(580, 96), Visible = false, Parent = gui },
		{ corner(20), stroke(C.Champagne, 0.6) })
	new("TextLabel", { Position = UDim2.fromOffset(24, 14), Size = UDim2.fromOffset(300, 14), FontFace = F.Mono, TextSize = 12, TextColor3 = C.Parchment, Text = "HIGHEST BID", TextXAlignment = Enum.TextXAlignment.Left, Name = "Label", Parent = dock })
	local high = new("TextLabel", { Position = UDim2.fromOffset(22, 28), Size = UDim2.fromOffset(300, 36), FontFace = F.SansBold, TextSize = 32, Text = "$0", TextXAlignment = Enum.TextXAlignment.Left, Parent = dock })
	local who = new("TextLabel", { Position = UDim2.fromOffset(24, 64), Size = UDim2.fromOffset(300, 18), FontFace = F.Sans, TextSize = 14, TextColor3 = C.Champagne, Text = "", TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = dock })
	local btn = new("TextButton", { Name = "Bid", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Size = UDim2.fromOffset(232, 66), BackgroundColor3 = C.Champagne, Text = "", Parent = dock }, { corner(16) })
	local btnText = new("TextLabel", { Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 6), FontFace = F.SansBold, TextSize = 22, TextColor3 = C.NearBlack, Text = "BID", Parent = btn })
	local btnSub = new("TextLabel", { Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 42), FontFace = F.Mono, TextSize = 11, TextColor3 = C.NearBlack, Text = "", Parent = btn })
	local btnStroke = stroke(C.Champagne, 1, 2)
	btnStroke.Parent = btn
	parts.dock, parts.high, parts.who, parts.btn, parts.btnText, parts.btnSub, parts.btnStroke = dock, high, who, btn, btnText, btnSub, btnStroke

	-- preview notes ---------------------------------------------------------------
	local notesPanel = panel({ Name = "Notes", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Size = UDim2.fromOffset(300, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false, Parent = gui },
		{ corner(14), stroke(C.Champagne, 0.75), Ui.pad(16, 14), new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }) })
	new("TextLabel", { LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 14), FontFace = F.Mono, TextSize = 12, TextColor3 = C.Champagne, Text = "PREVIEW NOTES", TextXAlignment = Enum.TextXAlignment.Left, Parent = notesPanel })
	parts.notes = notesPanel

	-- inspection card (bottom-left) --------------------------------------------
	local card = panel({ Name = "Card", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -130), Size = UDim2.fromOffset(380, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false, Parent = gui },
		{ corner(16), stroke(C.Champagne, 0.6), Ui.pad(18, 14), new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }) })
	parts.cardKicker = new("TextLabel", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 14), FontFace = F.Mono, TextSize = 12, TextColor3 = C.Champagne, TextXAlignment = Enum.TextXAlignment.Left, Parent = card })
	parts.cardTitle = new("TextLabel", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 30), FontFace = F.Serif, TextSize = 28, TextXAlignment = Enum.TextXAlignment.Left, Parent = card })
	parts.cardBody = new("TextLabel", { LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, FontFace = F.Sans, TextSize = 16, TextColor3 = C.Parchment, TextXAlignment = Enum.TextXAlignment.Left, Parent = card })
	parts.card = card

	-- toast + callout ------------------------------------------------------------
	local toast = panel({ Name = "Toast", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 76), Size = UDim2.fromOffset(0, 36), AutomaticSize = Enum.AutomaticSize.X, Visible = false, Parent = gui },
		{ corner(18), Ui.pad(18, 0) })
	parts.toastText = new("TextLabel", { Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, FontFace = F.SansBold, TextSize = 15, Parent = toast })
	parts.toast = toast
	parts.callout = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.32), Size = UDim2.fromOffset(900, 90), FontFace = F.Serif, TextSize = 72, TextTransparency = 1, Text = "", Parent = gui },
		{ new("UIStroke", { Color = C.NearBlack, Transparency = 1, Thickness = 1 }) })
end

---------------------------------------------------------------------------- public helpers
local toastToken = 0
function Hud.toast(text: string, color: Color3?)
	toastToken += 1
	local my = toastToken
	parts.toastText.Text = text
	parts.toastText.TextColor3 = color or C.Ivory
	parts.toast.Visible = not cinematic
	task.delay(3, function()
		if my == toastToken then
			parts.toast.Visible = false
		end
	end)
end

function Hud.callout(text: string, color: Color3?)
	local c = parts.callout
	c.Text = text
	c.TextColor3 = color or C.Ivory
	c.TextTransparency = 1
	c.Size = UDim2.fromOffset(900, 90)
	TweenService:Create(c, FAST, { TextTransparency = 0 }):Play()
	task.delay(1.1, function()
		if c.Text == text then
			TweenService:Create(c, SOFT, { TextTransparency = 1 }):Play()
		end
	end)
end

local cardToken = 0
function Hud.card(kicker: string, title: string, body: string)
	cardToken += 1
	local my = cardToken
	parts.cardKicker.Text = kicker
	parts.cardTitle.Text = title
	parts.cardBody.Text = body
	parts.card.Visible = not cinematic
	task.delay(6, function()
		if my == cardToken then
			parts.card.Visible = false
		end
	end)
end

-- kind: "look" | "appraisal". An appraisal replaces a look note for the same object.
function Hud.addNote(slot: string, label: string, text: string, kind: string)
	local existing = notes[slot]
	if existing then
		if existing.kind == "appraisal" and kind == "look" then
			return
		end
		existing.frame:Destroy()
	end
	noteOrder += 1
	local f = new("Frame", { LayoutOrder = noteOrder, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = parts.notes },
		{ new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }) })
	new("TextLabel", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 18), FontFace = F.SansBold, TextSize = 15, Text = label, TextXAlignment = Enum.TextXAlignment.Left, Parent = f })
	new("TextLabel", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, FontFace = if kind == "appraisal" then F.Mono else F.Sans,
		TextSize = 14, TextColor3 = if kind == "appraisal" then C.Champagne else C.Parchment, Text = text, TextXAlignment = Enum.TextXAlignment.Left, Parent = f })
	notes[slot] = { frame = f, kind = kind }
	Hud.refresh()
end

function Hud.hasAppraisal(slot: string): boolean
	local n = notes[slot]
	return n ~= nil and n.kind == "appraisal"
end

function Hud.clearNotes()
	for _, n in notes do
		n.frame:Destroy()
	end
	table.clear(notes)
end

function Hud.setCinematic(on: boolean)
	cinematic = on
	gui.Enabled = not on
end

---------------------------------------------------------------------------- live state
local state: Folder
local function attr(name: string): any
	return state:GetAttribute(name)
end

function Hud.refresh()
	if not state then
		return
	end
	local key = attr("PhaseKey") or "Preview"
	local look = PILL[key] or PILL.Preview
	parts.pill.BackgroundColor3 = look[1]
	parts.phase.TextColor3 = look[2]
	parts.phase.Text = attr("Phase") or ""
	parts.title.Text = attr("LotTitle") or ""

	local player = Players.LocalPlayer
	parts.cashAmt.Text = Format.money(player:GetAttribute("Cash") or 0)
	local left = player:GetAttribute("Appraisals") or 0
	parts.tools.Text = if key == "Preview" then string.format("APPRAISALS  %s", string.rep("● ", left) .. string.rep("○ ", math.max(0, Config.AppraisalsPerLot - left))) else ""

	-- notes stay up from preview until the hammer falls
	local hasNotes = next(notes) ~= nil
	parts.notes.Visible = hasNotes and (key == "Preview" or key == "Call" or key == "Bidding")

	-- bid dock
	local dockOn = key == "Call" or key == "Bidding"
	parts.dock.Visible = dockOn
	if dockOn then
		local leaderId = attr("LeaderId") or -1
		local mine = leaderId == player.UserId
		local nextBid = attr("NextBid") or 0
		parts.dock.Label.Text = attr("BidLabel") or "OPENING BID"
		parts.high.Text = attr("Bid") or ""
		parts.who.Text = if mine then "That's you." else (attr("Bidder") or "")
		local cash = player:GetAttribute("Cash") or 0
		local btn, txt, sub = parts.btn, parts.btnText, parts.btnSub
		local enabled = false
		if key == "Call" then
			txt.Text, sub.Text = "OPENS SOON", if inBidZone() then "STAY ON THE FLOOR" else "RETURN TO THE FLOOR"
		elseif mine then
			txt.Text, sub.Text = "YOU LEAD", "HIGHEST BIDDER"
		elseif not inBidZone() then
			txt.Text, sub.Text = "BID " .. Format.money(nextBid), "RETURN TO THE FLOOR"
		elseif cash < nextBid then
			txt.Text, sub.Text = "BID " .. Format.money(nextBid), "NOT ENOUGH CASH"
		else
			txt.Text, sub.Text = "BID " .. Format.money(nextBid), if game:GetService("UserInputService").GamepadEnabled then "PRESS R1" else "PRESS B"
			enabled = true
		end
		btn.BackgroundTransparency = if enabled then 0 elseif mine then 1 else 0.75
		parts.btnStroke.Transparency = if mine then 0 else 1
		txt.TextColor3 = if enabled then C.NearBlack elseif mine then C.Champagne else C.Ivory
		sub.TextColor3 = txt.TextColor3
		btn.Active = enabled
	end
end

local lastBidPress = 0
local function pressBid()
	if not parts.btn.Active or os.clock() - lastBidPress < 0.2 then
		return
	end
	lastBidPress = os.clock()
	SOLD.Remotes.PlaceBid:FireServer()
	-- small press feedback; the real state arrives from the server
	parts.btn.Size = UDim2.fromOffset(224, 62)
	TweenService:Create(parts.btn, FAST, { Size = UDim2.fromOffset(232, 66) }):Play()
end

function Hud.start()
	local player = Players.LocalPlayer
	build(player:WaitForChild("PlayerGui"))
	state = SOLD:WaitForChild("AuctionState")
	local remotes = SOLD:WaitForChild("Remotes")

	local lastSerial = attr("LotSerial")
	state.AttributeChanged:Connect(function(name)
		if name == "LotSerial" and attr("LotSerial") ~= lastSerial then
			lastSerial = attr("LotSerial")
			Hud.clearNotes()
		elseif name == "Phase" then
			local p = attr("Phase")
			if p == "GOING ONCE" or p == "GOING TWICE" then
				Hud.callout(if p == "GOING ONCE" then "Going once…" else "Going twice…")
			elseif p == "BIDDING" and attr("PhaseKey") == "Bidding" and (attr("LeaderId") or -1) == -1 then
				Hud.callout("Bidding is open", C.Champagne)
			elseif p == "PASSED" then
				Hud.callout("No sale", C.Parchment)
			end
		elseif name == "LeaderId" then
			local id = attr("LeaderId")
			if attr("PhaseKey") == "Bidding" and typeof(id) == "number" and id ~= -1 and id ~= player.UserId then
				-- someone else took the lead
				if parts.who then
					TweenService:Create(parts.high, TweenInfo.new(0.12), { TextColor3 = C.Champagne }):Play()
					task.delay(0.2, function()
						TweenService:Create(parts.high, SOFT, { TextColor3 = C.Ivory }):Play()
					end)
				end
			end
		end
		Hud.refresh()
	end)
	player.AttributeChanged:Connect(Hud.refresh)
	remotes:WaitForChild("Notice").OnClientEvent:Connect(function(text: string)
		Hud.toast(text)
	end)

	parts.btn.Activated:Connect(pressBid)
	ContextActionService:BindAction("SOLD_Bid", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			pressBid()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.B, Enum.KeyCode.ButtonR1)

	-- clock + zone-dependent button state, 4x a second
	task.spawn(function()
		while true do
			local endsAt = attr("EndsAt")
			if typeof(endsAt) == "number" then
				local left = endsAt - workspace:GetServerTimeNow()
				parts.clock.Text = Format.clock(left)
				parts.clock.TextColor3 = if left <= 10 and attr("PhaseKey") == "Bidding" then C.Signal else C.Ivory
			end
			if parts.dock.Visible then
				Hud.refresh()
			end
			task.wait(0.25)
		end
	end)
	Hud.refresh()
end

return Hud
