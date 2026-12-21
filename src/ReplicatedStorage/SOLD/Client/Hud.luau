--!strict
-- The on-screen HUD: status pill, cash chip + music toggle, bid dock, big callouts
-- (GOING ONCE / TWICE / SOLD! / PASSED), toasts, the find feed and the winner's summary card.
-- Everything here only displays state; the server re-checks every bid.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local SOLD = ReplicatedStorage:WaitForChild("SOLD")
local Client = SOLD:WaitForChild("Client")
local Format = require(SOLD:WaitForChild("Shared"):WaitForChild("Format"))
local Config = require(SOLD:WaitForChild("Shared"):WaitForChild("Config"))
local Ui = require(Client:WaitForChild("Ui"))
local Net = require(Client:WaitForChild("Net"))
local Audio = require(Client:WaitForChild("Audio"))

local C, F = Ui.C, Ui.F
local new = Ui.new

local Hud = {}

local gui: ScreenGui
local me = Net.me()

---------------------------------------------------------------- helpers
local function label(props: { [string]: any }, children: { Instance }?): TextLabel
	return new("TextLabel", props, children)
end

local function hoverSounds(btn: GuiButton)
	btn.MouseEnter:Connect(function()
		Audio.play("Hover")
	end)
	btn.SelectionGained:Connect(function()
		Audio.play("Hover")
	end)
end

local function gamepadish(): boolean
	local last = UserInputService:GetLastInputType()
	return last.Name:find("Gamepad") ~= nil
end

---------------------------------------------------------------- status pill (top centre)
local pill: { holder: Frame, badge: Frame, phase: TextLabel, unit: TextLabel, timer: TextLabel, size: Frame, sizeLabel: TextLabel }
local sizePulse: Tween? = nil

local function buildPill()
	local holder, body = Ui.card({ Name = "StatusPill", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(440, 62), Parent = gui }, 31)
	Ui.stroke(C.Line, 0, 3).Parent = body
	local badge = new("Frame", { Name = "Badge", BackgroundColor3 = C.Sky, Position = UDim2.fromOffset(6, 6), Size = UDim2.new(0, 140, 1, -12), Parent = body }, { Ui.corner() })
	local phase = label({ Size = UDim2.fromScale(1, 1), Text = "NEXT UP", FontFace = F.Head, TextSize = 24, TextColor3 = C.White, Parent = badge })
	local mid = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(156, 0), Size = UDim2.new(1, -266, 1, 0), Parent = body }, { Ui.list(Enum.FillDirection.Horizontal, 6, Enum.HorizontalAlignment.Left) })
	local unit = label({ Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Text = "Unit —", FontFace = F.Heavy, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 1, Parent = mid })
	-- v4 unit size chip (Large = gold + pulse)
	local size = new("Frame", { Name = "Size", LayoutOrder = 2, Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.Sky, Visible = false, Parent = mid }, { Ui.corner(), Ui.pad(8, 0, 8, 0) })
	local sizeLabel = label({ Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Text = "", FontFace = F.Head, TextSize = 15, TextColor3 = C.White, Parent = size })
	local timer = label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 0), Size = UDim2.new(0, 100, 1, 0), Text = "00:00", FontFace = F.Head, TextSize = 32, TextXAlignment = Enum.TextXAlignment.Right, Parent = body })
	pill = { holder = holder, badge = badge, phase = phase, unit = unit, timer = timer, size = size, sizeLabel = sizeLabel }
end

local function paintPill()
	local acc = Ui.phase(Net.phase())
	pill.phase.Text = acc.Label
	Ui.tween(pill.badge, 0.3, { BackgroundColor3 = acc.Color })
	local id = Net.get("UnitId")
	pill.unit.Text = if id then "Unit " .. tostring(id) else "Unit —"
	local sz = if id then Net.unitSize() else nil
	local sacc = sz and Ui.Size[sz]
	pill.size.Visible = sacc ~= nil
	if sizePulse then
		sizePulse:Cancel()
		sizePulse = nil
		Ui.scaler(pill.size).Scale = 1
	end
	local stakes = Net.get("Stakes")
	local st = if id and type(stakes) == "string" then (Config :: any).Stakes[stakes] else nil
	if sacc then
		pill.size.BackgroundColor3 = if st then (if stakes == "Diamond" then Color3.fromRGB(40, 190, 235) else Color3.fromRGB(235, 165, 20)) else sacc.Color
		pill.sizeLabel.Text = if st then st.Label .. " " .. sacc.Label else sacc.Label
		if sz == "Large" or st then
			local sc = Ui.scaler(pill.size)
			sc.Scale = 1
			sizePulse = TweenService:Create(sc, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.15 })
			;(sizePulse :: Tween):Play()
		end
	end
	Ui.pop(pill.holder, 0.85)
end

---------------------------------------------------------------- cash chip + music toggle (top right)
local cashLabel: TextLabel
local cashHolder: Frame
local shownCash = -1
local incomeLabel: TextLabel
local lastIncome = 0 -- last Income tick amount; cash rises of about this size are quiet

local function floatDelta(delta: number)
	local good = delta >= 0
	local t = label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 90),
		Size = UDim2.fromOffset(200, 34),
		Text = Format.signed(delta),
		FontFace = F.Head,
		TextSize = 30,
		TextColor3 = if good then C.Cash else C.Danger,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = gui,
	}, { Ui.textStroke(C.White, 3) })
	Ui.pop(t, 0.4)
	Ui.tween(t, 1.6, { Position = UDim2.new(1, -16, 0, 136), TextTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local s = t:FindFirstChildOfClass("UIStroke")
	if s then
		Ui.tween(s, 1.6, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	task.delay(1.7, function()
		t:Destroy()
	end)
end

local function buildCash()
	local holder, body = Ui.card({ Name = "Cash", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 10), Size = UDim2.fromOffset(210, 54), Parent = gui }, 27)
	Ui.stroke(C.Line, 0, 3).Parent = body
	local coin = new("Frame", { BackgroundColor3 = C.Cash, Position = UDim2.fromOffset(7, 7), Size = UDim2.fromOffset(40, 40), Parent = body }, { Ui.corner() })
	label({ Size = UDim2.fromScale(1, 1), Text = "$", FontFace = F.Head, TextSize = 28, TextColor3 = C.White, Parent = coin })
	cashLabel = label({ Position = UDim2.fromOffset(54, 0), Size = UDim2.new(1, -66, 1, 0), Text = "$0", FontFace = F.Head, TextSize = 30, TextColor3 = C.Ink, TextXAlignment = Enum.TextXAlignment.Right, Parent = body })
	cashHolder = holder
	-- showroom income pill under the chip
	local inc = new("Frame", { Name = "Income", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 62), Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.Cash, Visible = false, Parent = gui }, { Ui.corner(), Ui.pad(10, 0, 10, 0) })
	incomeLabel = label({ Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Text = "+$0/s", FontFace = F.Head, TextSize = 18, TextColor3 = C.White, Parent = inc })
	local function paintIncome()
		local v = tonumber(me:GetAttribute("IncomePerSec")) or 0
		incomeLabel.Text = "+" .. Format.money(v) .. "/s"
		inc.Visible = v > 0
	end
	me:GetAttributeChangedSignal("IncomePerSec"):Connect(paintIncome)
	paintIncome()

	-- music toggle: round button left of the cash chip (M key / D-pad up)
	local btn, lbl = Ui.button({ Name = "MusicToggle", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -232, 0, 10), Size = UDim2.fromOffset(58, 58), Radius = 29, Parent = gui }, C.Pink, "♪", 30)
	hoverSounds(btn)
	local function paint(muted: boolean)
		Ui.paintButton(btn, if muted then C.Sub else C.Pink)
		lbl.Text = if muted then "♪×" else "♪"
	end
	btn.Activated:Connect(function()
		Audio.play("Click")
		Audio.toggleMusic()
	end)
	Audio.MuteChanged:Connect(paint)
	paint(Audio.isMusicMuted())
	ContextActionService:BindAction("SOLD_Music", function(_, st)
		if st == Enum.UserInputState.Begin then
			Audio.play("Click")
			Audio.toggleMusic()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.M, Enum.KeyCode.DPadUp)
end

local function updateCash()
	local cash = Net.cash()
	if shownCash < 0 then
		shownCash = cash
		cashLabel.Text = Format.money(cash)
		return
	end
	if cash ~= shownCash then
		local from = shownCash
		shownCash = cash
		-- showroom income ticks: quiet (the Income remote shows its own small "+$")
		local perSec = math.max(lastIncome, tonumber(me:GetAttribute("IncomePerSec")) or 0)
		if cash > from and perSec > 0 and cash - from <= perSec * 1.05 + 1 then
			Ui.tickNumber(cashLabel, from, cash, 0.5, Format.money)
			return
		end
		Ui.tickNumber(cashLabel, from, cash, 0.9, Format.money)
		Ui.pop(cashHolder, 1.12, 0.4)
		floatDelta(cash - from)
		if cash > from then
			Audio.play("CashRegister")
		end
	end
end

-- Small "+$X" that floats up off the income pill every Income tick.
local function incomeTick(amount: number)
	lastIncome = amount
	if amount <= 0 then
		return
	end
	local t = label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -24, 0, 62),
		Size = UDim2.fromOffset(160, 26),
		Text = "+" .. Format.money(amount),
		FontFace = F.Head,
		TextSize = 22,
		TextColor3 = C.Cash,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = gui,
	}, { Ui.textStroke(C.White, 2) })
	Ui.tween(t, 1, { Position = UDim2.new(1, -24, 0, 34), TextTransparency = 1 })
	local s = t:FindFirstChildOfClass("UIStroke")
	if s then
		Ui.tween(s, 1, { Transparency = 1 })
	end
	Ui.pop(incomeLabel, 1.15, 0.25)
	task.delay(1.05, function()
		t:Destroy()
	end)
end

---------------------------------------------------------------- toasts (right) + feed (left)
local toastStack: Frame
local feedStack: Frame

local function kindColor(kind: string?): Color3
	local k = string.lower(kind or "")
	if k:find("err") or k:find("warn") or k:find("deny") or k:find("fail") then
		return C.Danger
	elseif k:find("outbid") then
		return C.Tomato
	elseif k:find("win") or k:find("success") or k:find("sold") or k:find("cash") then
		return C.Cash
	end
	return C.Sky
end

-- A toast: coloured stripe + text. `big` adds a headline.
local function toast(text: string, color: Color3, headline: string?, hold: number?)
	local h = if headline then 92 else 58
	local holder, body = Ui.card({ Size = UDim2.fromOffset(330, h), Parent = toastStack }, 16)
	new("Frame", { BackgroundColor3 = color, Size = UDim2.new(0, 10, 1, 0), Parent = body }, { Ui.corner(16) })
	if headline then
		label({ Position = UDim2.fromOffset(22, 8), Size = UDim2.new(1, -32, 0, 34), Text = headline, FontFace = F.Head, TextSize = 28, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = body })
	end
	label({
		Position = UDim2.fromOffset(22, if headline then 44 else 0),
		Size = UDim2.new(1, -32, 0, if headline then 40 else h),
		Text = text,
		TextWrapped = true,
		TextSize = 19,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = body,
	})
	Ui.pop(holder, 0.5)
	Audio.play("Toast")
	-- keep at most 4
	local items: { Instance } = {}
	for _, c in toastStack:GetChildren() do
		if c:IsA("Frame") then
			table.insert(items, c)
		end
	end
	if #items > 4 then
		items[1]:Destroy()
	end
	task.delay(hold or 4, function()
		if holder.Parent then
			Ui.tween(Ui.scaler(holder), 0.25, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
			task.wait(0.26)
			holder:Destroy()
		end
	end)
end
Hud.toast = toast

local function feed(text: string, color: Color3)
	local line = new("Frame", { BackgroundColor3 = C.White, BackgroundTransparency = 0.08, Size = UDim2.fromOffset(340, 40), Parent = feedStack }, { Ui.corner(12), Ui.stroke(color, 0, 3) })
	label({ Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -20, 1, 0), Text = text, RichText = true, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = line })
	Ui.pop(line, 0.7)
	local items: { Instance } = {}
	for _, c in feedStack:GetChildren() do
		if c:IsA("Frame") then
			table.insert(items, c)
		end
	end
	if #items > 5 then
		items[1]:Destroy()
	end
	task.delay(9, function()
		if line.Parent then
			Ui.tween(Ui.scaler(line), 0.3, { Scale = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.wait(0.31)
			line:Destroy()
		end
	end)
end
Hud.feed = feed

local function esc(s: string): string
	return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function buildStacks()
	toastStack = new("Frame", { Name = "Toasts", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 130), Size = UDim2.fromOffset(330, 430), Parent = gui }, {
		Ui.list(Enum.FillDirection.Vertical, 10, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Top),
	})
	feedStack = new("Frame", { Name = "Feed", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 100, 1, -150), Size = UDim2.fromOffset(340, 270), Parent = gui }, {
		Ui.list(Enum.FillDirection.Vertical, 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Bottom),
	})
end

---------------------------------------------------------------- callouts (centre)
local calloutSeq = 0
local function callout(text: string, color: Color3, sub: string?, hold: number?)
	calloutSeq += 1
	local seq = calloutSeq
	local old = gui:FindFirstChild("Callout")
	if old then
		old:Destroy()
	end
	local holder = new("Frame", { Name = "Callout", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromOffset(900, 170), Parent = gui })
	local big = label({ Size = UDim2.new(1, 0, 0, 110), Text = text, FontFace = F.Head, TextSize = 96, TextColor3 = C.White, Rotation = -4, Parent = holder }, { Ui.textStroke(Ui.darken(color, 0.1), 7) })
	local subL: TextLabel? = nil
	if sub then
		subL = label({ Position = UDim2.fromOffset(0, 112), Size = UDim2.new(1, 0, 0, 40), Text = sub, FontFace = F.Heavy, TextSize = 30, TextColor3 = C.Ink, Parent = holder }, { Ui.textStroke(C.White, 4) })
	end
	Ui.pop(holder, 0.2, 0.45)
	Ui.tween(big, 0.45, { Rotation = 2 }, Enum.EasingStyle.Back)
	task.delay(hold or 1.6, function()
		if seq ~= calloutSeq or not holder.Parent then
			return
		end
		Ui.tween(Ui.scaler(holder), 0.3, { Scale = 1.25 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		Ui.tween(big, 0.3, { TextTransparency = 1 })
		for _, s in holder:GetDescendants() do
			if s:IsA("UIStroke") then
				Ui.tween(s, 0.3, { Transparency = 1 })
			end
		end
		if subL then
			Ui.tween(subL, 0.3, { TextTransparency = 1 })
		end
		task.wait(0.32)
		holder:Destroy()
	end)
end
Hud.callout = callout

---------------------------------------------------------------- bid dock (bottom centre)
type Dock = {
	holder: Frame,
	body: Frame,
	title: TextLabel,
	amount: TextLabel,
	who: TextLabel,
	btn: TextButton,
	btnLabel: TextLabel,
	key: TextLabel,
	reason: TextLabel,
}
local dock: Dock
local dockShown = false
local canBid = false
local whyNot = ""

local function buildDock()
	local holder, body = Ui.card({ Name = "BidDock", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 200), Size = UDim2.fromOffset(580, 128), Parent = gui }, 24)
	Ui.stroke(C.Line, 0, 3).Parent = body
	local title = label({ Position = UDim2.fromOffset(22, 12), Size = UDim2.fromOffset(260, 22), Text = "HIGH BID", FontFace = F.Heavy, TextSize = 18, TextColor3 = C.Sub, TextXAlignment = Enum.TextXAlignment.Left, Parent = body })
	local amount = label({ Position = UDim2.fromOffset(20, 32), Size = UDim2.fromOffset(280, 50), Text = "$0", FontFace = F.Head, TextSize = 46, TextColor3 = C.Tomato, TextXAlignment = Enum.TextXAlignment.Left, Parent = body })
	local who = label({ Position = UDim2.fromOffset(22, 84), Size = UDim2.fromOffset(280, 26), Text = "No bids yet", TextSize = 20, TextColor3 = C.Ink, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = body })
	local btn, btnLabel = Ui.button({ Name = "Bid", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 14), Size = UDim2.fromOffset(250, 78), Radius = 20, Parent = body }, C.Tomato, "BID $0", 32)
	local key = label({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(38, 30), BackgroundTransparency = 0, BackgroundColor3 = C.Ink, Text = "B", FontFace = F.Head, TextSize = 18, TextColor3 = C.White, ZIndex = 3, Parent = btn }, { Ui.corner(10), Ui.stroke(C.White, 0, 2) })
	local reason = label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 96), Size = UDim2.fromOffset(250, 24), Text = "", TextSize = 17, TextColor3 = C.Sub, Parent = body })
	hoverSounds(btn)
	dock = { holder = holder, body = body, title = title, amount = amount, who = who, btn = btn, btnLabel = btnLabel, key = key, reason = reason }
end

-- Tick the dock's big number without the 10 Hz repaint stomping on it.
local function tickDock(from: number, to: number, t: number)
	dock.amount:SetAttribute("Ticking", true)
	Ui.tickNumber(dock.amount, from, to, t, Format.money)
	Ui.pop(dock.amount, 1.3, 0.3)
	task.delay(t + 0.02, function()
		dock.amount:SetAttribute("Ticking", nil)
	end)
end

local function showDock(on: boolean)
	if on == dockShown then
		return
	end
	dockShown = on
	Ui.tween(dock.holder, 0.45, { Position = UDim2.new(0.5, 0, 1, if on then -14 else 200) }, Enum.EasingStyle.Back, if on then Enum.EasingDirection.Out else Enum.EasingDirection.In)
end

-- Mirror of the server's bid checks so the button can say why it's off.
local function evaluateBid(): (boolean, string)
	local phase = Net.phase()
	if phase == "Peek" then
		return false, "Bidding opens soon"
	elseif phase ~= "Bidding" then
		return false, ""
	end
	if Net.get("HighBidderId") == me.UserId then
		return false, "You're in the lead!"
	end
	local unitId = Net.get("UnitId")
	local front = Net.unitPart(unitId, "Front")
	local root = Net.rootPart()
	if not front or not root then
		return false, "Head to unit " .. tostring(unitId or "")
	end
	local dist = (root.Position - front.Position).Magnitude
	if dist > Net.BidRange then
		return false, string.format("Get closer! (%d m away)", math.floor((dist - Net.BidRange) * 0.28 + 0.5))
	end
	local nextBid = Net.get("NextBid") or 0
	if Net.cash() < nextBid then
		return false, "Not enough cash"
	end
	return true, ""
end

local function paintDock()
	local phase = Net.phase()
	local high = Net.get("HighBid") or 0
	local leader = Net.get("HighBidder")
	local leading = Net.get("HighBidderId") == me.UserId
	if phase == "Opening" then
		dock.title.Text = "UNIT HAUL"
		dock.amount.TextColor3 = C.Sun
		if not dock.amount:GetAttribute("Ticking") then
			dock.amount.Text = Format.money(tonumber(dock.amount:GetAttribute("Haul")) or 0)
		end
		dock.who.Text = string.format("%s paid %s", tostring(Net.get("Winner") or "?"), Format.money(Net.get("Paid") or 0))
		dock.btn.Visible = false
		dock.reason.Text = ""
		return
	end
	dock.btn.Visible = true
	dock.amount.TextColor3 = C.Tomato
	dock.title.Text = if high > 0 then "HIGH BID" else "OPENING BID"
	if not dock.amount:GetAttribute("Ticking") then
		dock.amount.Text = Format.money(if high > 0 then high else (Net.get("Opening") or 0))
	end
	dock.who.Text = if high <= 0 then "No bids yet" elseif leading then "by YOU!" else "by " .. tostring(leader or "?")
	dock.who.TextColor3 = if leading then C.Cash else C.Ink
	canBid, whyNot = evaluateBid()
	local nextBid = Net.get("NextBid") or 0
	if leading and phase == "Bidding" then
		dock.btnLabel.Text = "WINNING!"
		Ui.paintButton(dock.btn, C.Cash)
	else
		dock.btnLabel.Text = "BID " .. Format.money(nextBid)
		Ui.paintButton(dock.btn, if canBid then C.Tomato else Color3.fromRGB(190, 196, 214))
	end
	dock.reason.Text = whyNot
	dock.reason.TextColor3 = if leading then C.Cash else C.Sub
	-- input hint: keyboard B / gamepad R1 / nothing on touch
	if gamepadish() then
		dock.key.Visible, dock.key.Text = true, "R1"
	elseif UserInputService.KeyboardEnabled then
		dock.key.Visible, dock.key.Text = true, "B"
	else
		dock.key.Visible = false
	end
end

local placeBid: RemoteEvent? = nil
local lastBidAt = 0
local function tryBid()
	paintDock()
	if not canBid then
		if Net.phase() == "Bidding" and whyNot ~= "" then
			Audio.play("Error")
			Ui.shake(dock.reason)
		end
		return
	end
	if os.clock() - lastBidAt < 0.3 then
		return
	end
	lastBidAt = os.clock()
	Audio.play("Click")
	if placeBid then
		placeBid:FireServer()
	end
end

---------------------------------------------------------------- summary card (winner)
local function summary(data: { [string]: any })
	local old = gui:FindFirstChild("Summary")
	if old then
		old:Destroy()
	end
	local root = new("Frame", { Name = "Summary", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
	local dim = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(4, 4), BackgroundColor3 = C.Shadow, BackgroundTransparency = 1, Parent = root })
	Ui.tween(dim, 0.3, { BackgroundTransparency = 0.6 })
	local holder, body = Ui.card({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromOffset(460, 420), Parent = root }, 28)
	local profit = tonumber(data.Profit) or 0
	local accent = if profit >= 0 then C.Cash else C.Tomato
	local head = new("Frame", { BackgroundColor3 = accent, Size = UDim2.new(1, 0, 0, 96), Parent = body }, { Ui.corner(28) })
	new("Frame", { BackgroundColor3 = accent, Position = UDim2.new(0, 0, 1, -28), Size = UDim2.new(1, 0, 0, 28), Parent = head })
	label({ Position = UDim2.fromOffset(0, 10), Size = UDim2.new(1, 0, 0, 48), Text = if profit >= 0 then "NICE HAUL!" else "TOUGH BREAK", FontFace = F.Head, TextSize = 44, TextColor3 = C.White, Parent = head }, { Ui.textStroke(Ui.darken(accent, 0.35), 3) })
	local kept = tonumber(data.Kept)
	local sub = "Unit " .. tostring(data.UnitId or "?") .. (if kept then string.format(" · %d to your inventory", kept) else "")
	label({ Position = UDim2.fromOffset(0, 58), Size = UDim2.new(1, 0, 0, 26), Text = sub, FontFace = F.Heavy, TextSize = 22, TextColor3 = C.White, Parent = head })

	local rows = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(28, 112), Size = UDim2.new(1, -56, 0, 210), Parent = body }, { Ui.list(Enum.FillDirection.Vertical, 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Top) })
	local function row(order: number, name: string, color: Color3): TextLabel
		local r = new("Frame", { BackgroundColor3 = C.Cream, Size = UDim2.new(1, 0, 0, 44), LayoutOrder = order, Parent = rows }, { Ui.corner(12) })
		label({ Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0.5, 0, 1, 0), Text = name, FontFace = F.Heavy, TextSize = 20, TextColor3 = C.Sub, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
		return label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0), Size = UDim2.new(0.6, 0, 1, 0), Text = "", FontFace = F.Head, TextSize = 26, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd, Parent = r })
	end
	local paid = row(1, "Paid", C.Ink)
	local found = row(2, "Found", C.Sky)
	local prof = row(3, "Profit", accent)
	local best = row(4, "Best find", C.Ink)
	paid.Text = Format.money(tonumber(data.Paid) or 0)
	Ui.tickNumber(found, 0, tonumber(data.Found) or 0, 1.4, Format.money)
	task.delay(0.5, function()
		Ui.tickNumber(prof, 0, profit, 1.4, Format.signed)
	end)
	local b = data.Best
	if type(b) == "table" then
		best.Text = tostring(b.Name or "?") .. "  " .. Format.money(tonumber(b.Value) or 0)
		best.TextColor3 = Ui.rarity(b.Rarity).Color
		best.TextSize = 20
	elseif b ~= nil then
		best.Text = tostring(b)
		best.TextSize = 20
	else
		best.Text = "—"
	end

	local close = Ui.button({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(200, 64), Parent = body }, accent, "NICE!", 30)
	hoverSounds(close)
	local closed = false
	local function shut()
		if closed then
			return
		end
		closed = true
		if GuiService.SelectedObject == close then
			GuiService.SelectedObject = nil
		end
		Ui.tween(Ui.scaler(holder), 0.25, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		Ui.tween(dim, 0.25, { BackgroundTransparency = 1 })
		task.delay(0.27, function()
			root:Destroy()
		end)
	end
	close.Activated:Connect(function()
		Audio.play("Click")
		shut()
	end)
	Ui.pop(holder, 0.5, 0.5)
	Audio.play(if profit >= 0 then "ProfitSting" else "LossSting")
	if gamepadish() then
		GuiService.SelectedObject = close
	end
	task.delay(14, shut)
end

---------------------------------------------------------------- state reactions
local prevPhase = ""
local prevLeaderId: number? = nil
local prevHigh = 0
local lastTick = -1

local function onPhase()
	local phase = Net.phase()
	if phase == prevPhase then
		return
	end
	local was = prevPhase
	prevPhase = phase
	paintPill()
	showDock(phase == "Peek" or phase == "Bidding" or phase == "Opening")
	lastTick = -1
	local unitId = tostring(Net.get("UnitId") or "?")
	local acc = Ui.phase(phase)
	-- Winner/Paid may land a moment after Phase; read them a beat later
	task.delay(0.15, function()
		if Net.phase() ~= phase then
			return
		end
		if phase == "Intermission" then
			callout("NEXT UP: " .. unitId, acc.Color, "Head over and take a look!", 2)
			Audio.play("PhaseStart")
		elseif phase == "Peek" then
			callout("DOOR'S UP!", acc.Color, "Peek inside unit " .. unitId .. " — bidding soon", 2)
			Audio.play("PhaseStart")
		elseif phase == "Bidding" then
			callout("BIDDING OPEN!", acc.Color, "Opening bid " .. Format.money(Net.get("Opening") or 0), 1.8)
			Audio.play("Gavel")
		elseif phase == "Opening" then
			local winnerId = Net.get("WinnerId")
			local sub = if winnerId == me.UserId
				then "YOU WON! Walk in and open the boxes"
				else string.format("to %s for %s", tostring(Net.get("Winner") or "?"), Format.money(Net.get("Paid") or 0))
			callout("SOLD!", C.Tomato, sub, 2.4)
			Audio.play("Sold")
		elseif phase == "Closing" and was == "Bidding" then
			callout("PASSED", C.Grape, "No bids on " .. unitId, 2)
			Audio.play("Passed")
		end
	end)
	paintDock()
end

local function onBidChange()
	local high = Net.get("HighBid") or 0
	local leaderId = Net.get("HighBidderId")
	if Net.phase() == "Bidding" and high > prevHigh then
		if dockShown then
			tickDock(prevHigh, high, 0.35)
		end
		if leaderId == me.UserId then
			Audio.play("Bid")
		elseif prevLeaderId == me.UserId then
			Audio.play("Outbid")
			Ui.shake(dock.holder)
			local flash = dock.body
			flash.BackgroundColor3 = Color3.fromRGB(255, 214, 206)
			Ui.tween(flash, 0.8, { BackgroundColor3 = C.White })
		else
			Audio.play("Click", { pitch = 0.8 })
		end
	end
	prevHigh = high
	prevLeaderId = leaderId
	paintDock()
end

local function onGoing()
	local g = Net.get("Going") or 0
	if Net.phase() ~= "Bidding" then
		return
	end
	if g == 1 then
		callout("GOING ONCE…", C.Sun, nil, 1.3)
		Audio.play("GoingOnce")
	elseif g == 2 then
		callout("GOING TWICE…", C.Tomato, nil, 1.3)
		Audio.play("GoingTwice")
	end
end

-- 10 Hz: countdown, ticks in the last 5 s, live bid checks, cash.
local function heartbeat()
	local phase = Net.phase()
	local left = Net.timeLeft()
	pill.timer.Text = Format.clock(left)
	local secs = math.ceil(left)
	local urgent = secs <= 5 and secs >= 1 and (phase == "Intermission" or phase == "Peek" or phase == "Bidding")
	pill.timer.TextColor3 = if urgent then C.Danger else C.Ink
	if urgent and secs ~= lastTick then
		lastTick = secs
		Audio.play("Tick", { pitch = 1 + (5 - secs) * 0.08 })
		Ui.pop(pill.timer, 1.35, 0.3)
	end
	if dockShown then
		paintDock()
	end
	updateCash()
end

---------------------------------------------------------------- start
function Hud.start()
	gui = Ui.screen("SOLD_Hud", 5)
	buildPill()
	buildCash()
	buildStacks()
	buildDock()
	dock.btn.Activated:Connect(tryBid)
	ContextActionService:BindAction("SOLD_Bid", function(_, st)
		if Net.phase() ~= "Bidding" then
			return Enum.ContextActionResult.Pass
		end
		if st == Enum.UserInputState.Begin then
			tryBid()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.B, Enum.KeyCode.ButtonR1)

	task.spawn(function()
		while true do
			pcall(heartbeat)
			task.wait(0.1)
		end
	end)

	-- state (yields until the server publishes it)
	Net.state()
	prevHigh = Net.get("HighBid") or 0
	prevLeaderId = Net.get("HighBidderId")
	Net.watch({ "Phase" }, onPhase)
	Net.watch({ "HighBid", "HighBidderId", "NextBid", "Opening" }, onBidChange)
	Net.watch({ "Going" }, onGoing)
	Net.watch({ "UnitId", "UnitSize", "Stakes" }, paintPill)
	onPhase()

	placeBid = Net.remote("PlaceBid")

	Net.remote("Notice").OnClientEvent:Connect(function(n: any)
		if type(n) ~= "table" then
			return
		end
		toast(tostring(n.Text or ""), kindColor(n.Kind))
	end)

	Net.remote("Opened").OnClientEvent:Connect(function(d: any)
		if type(d) ~= "table" then
			return
		end
		if d.WinnerId == me.UserId then
			toast("It's yours! Walk in and open everything.", C.Cash, "UNIT " .. tostring(d.UnitId or ""), 5)
		else
			feed(string.format("<b>%s</b> won %s for <b>%s</b>", esc(tostring(d.Winner or "?")), esc(tostring(d.UnitId or "")), Format.money(tonumber(d.Paid) or 0)), C.Tomato)
		end
	end)

	Net.remote("Reveal").OnClientEvent:Connect(function(d: any)
		if type(d) ~= "table" then
			return
		end
		local acc = Ui.rarity(d.Rarity)
		local mut = Ui.mutation(d.Mutation)
		local value = tonumber(d.Value) or 0
		local tag = if mut then mut.Label .. " " .. acc.Label else acc.Label
		if d.WinnerId == me.UserId then
			toast(string.format("%s  ·  %s  to your Bag", tag, Format.money(value)), if mut then mut.Color else acc.Color, tostring(d.Name or "Something!"), 3.5)
		else
			local hex = (if mut then mut.Color else acc.Color):ToHex()
			local name = (if mut then mut.Label .. " " else "") .. tostring(d.Name or "?")
			feed(string.format('<b>%s</b> found <font color="#%s"><b>%s</b></font> · %s', esc(tostring(d.Winner or "?")), hex, esc(name), Format.money(value)), acc.Color)
		end
		if dockShown and Net.phase() == "Opening" then
			local total = tonumber(d.Total) or 0
			local from = tonumber(dock.amount:GetAttribute("Haul")) or 0
			dock.amount:SetAttribute("Haul", total)
			tickDock(from, total, 0.8)
		end
	end)

	task.spawn(function()
		Net.remote("Income").OnClientEvent:Connect(function(d: any)
			if type(d) == "table" then
				incomeTick(tonumber(d.Amount) or 0)
			end
		end)
	end)

	Net.remote("Summary").OnClientEvent:Connect(function(d: any)
		if type(d) == "table" then
			summary(d)
		end
	end)

	-- haul counter resets each auction
	Net.watch({ "AuctionNo" }, function()
		dock.amount:SetAttribute("Haul", 0)
	end)
end

return Hud
