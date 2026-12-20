--!strict
-- Inventory menu: a grid of collectible cards (item art, rarity/mutation colour, value, $/s)
-- and a detail pane to Display (next free pedestal) / Undisplay / Sell, plus Sell-all-undisplayed.
-- Item art ViewportFrames are built lazily, only for cards scrolled into view.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SOLD = ReplicatedStorage:WaitForChild("SOLD")
local Client = SOLD:WaitForChild("Client")
local Format = require(SOLD:WaitForChild("Shared"):WaitForChild("Format"))
local Ui = require(Client:WaitForChild("Ui"))
local Audio = require(Client:WaitForChild("Audio"))

local C, F = Ui.C, Ui.F
local new = Ui.new

local Inventory = {}

local CAP = 60

type Entry = { Id: string, Mut: string?, Value: number, Slot: number? }
type Card = { btn: TextButton, vpf: ViewportFrame, built: boolean, value: TextLabel, badge: Frame, stroke: UIStroke }

-- Two-tap confirm: first tap arms the button for 3 s and shows `armedText`, second tap runs `go`.
local function confirmable(btn: TextButton, lbl: TextLabel, color: Color3, text: () -> string, armedText: () -> string, go: () -> ())
	local armedAt = 0
	local function paint()
		local armed = os.clock() - armedAt < 3
		lbl.Text = if armed then armedText() else text()
		Ui.paintButton(btn, if armed then C.Tomato else color)
	end
	btn.Activated:Connect(function()
		if os.clock() - armedAt < 3 then
			armedAt = 0
			paint()
			go()
		else
			armedAt = os.clock()
			Audio.play("Click")
			paint()
			task.delay(3.05, paint)
		end
	end)
	return paint
end

function Inventory.register(Menus: any)
	Menus.register("Inventory", {
		Title = "MY COLLECTIBLES",
		Color = C.Sky,
		Build = function(body: Frame)
			local profile: any = nil
			local selected: string? = nil
			local cards: { [string]: Card } = {}

			-- top bar
			local count = new("TextLabel", { Position = UDim2.fromOffset(4, 0), Size = UDim2.fromOffset(200, 40), Text = "0 / 60", FontFace = F.Head, TextSize = 26, TextXAlignment = Enum.TextXAlignment.Left, Parent = body })
			local income = new("TextLabel", { Position = UDim2.fromOffset(150, 0), Size = UDim2.fromOffset(260, 40), Text = "", FontFace = F.Head, TextSize = 24, TextColor3 = C.Cash, TextXAlignment = Enum.TextXAlignment.Left, Parent = body })
			local sellAll, sellAllLbl = Ui.button({ Name = "SellAll", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(250, 42), Radius = 14, Parent = body }, C.Sun, "SELL UNDISPLAYED", 20)

			local function undisplayedTotal(): (number, number)
				local n, sum = 0, 0
				for _, it: Entry in (profile and profile.Items or {}) :: any do
					if (tonumber(it.Slot) or 0) == 0 then
						n += 1
						sum += tonumber(it.Value) or 0
					end
				end
				return n, sum
			end
			local paintSellAll = confirmable(sellAll, sellAllLbl, C.Sun, function()
				return "SELL UNDISPLAYED"
			end, function()
				local n, sum = undisplayedTotal()
				return string.format("SELL %d FOR %s?", n, Format.money(sum))
			end, function()
				if select(1, undisplayedTotal()) == 0 then
					Audio.play("Error")
					return
				end
				Menus.act("SellAllUndisplayed", {}, "Sell")
			end)

			-- grid
			local scroll: ScrollingFrame = new("ScrollingFrame", {
				Position = UDim2.fromOffset(0, 50),
				Size = UDim2.new(1, -250, 1, -50),
				BackgroundColor3 = C.Cream,
				ScrollBarThickness = 8,
				ScrollBarImageColor3 = C.Sub,
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				CanvasSize = UDim2.new(),
				ScrollingDirection = Enum.ScrollingDirection.Y,
				Selectable = false,
				Parent = body,
			}, {
				Ui.corner(16),
				Ui.pad(10),
				new("UIGridLayout", { CellSize = UDim2.fromOffset(116, 144), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			local empty = new("TextLabel", { Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, -250, 1, -50), Text = "Nothing yet!\nWin a unit and open the boxes —\nevery find lands here.", TextSize = 22, TextColor3 = C.Sub, Visible = false, Parent = body })

			-- detail pane
			local _, pane = Ui.card({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 50), Size = UDim2.new(0, 238, 1, -50), Parent = body }, 18, C.Cream)
			local paneVp: ViewportFrame? = nil
			local paneArt = new("Frame", { Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 0, 110), BackgroundColor3 = C.White, Parent = pane }, { Ui.corner(14) })
			local pName = new("TextLabel", { Position = UDim2.fromOffset(10, 120), Size = UDim2.new(1, -20, 0, 30), Text = "Pick a collectible", FontFace = F.Head, TextSize = 21, TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd, Parent = pane })
			local chips = new("Frame", { Position = UDim2.fromOffset(10, 152), Size = UDim2.new(1, -20, 0, 22), BackgroundTransparency = 1, Parent = pane }, { Ui.list(Enum.FillDirection.Horizontal, 6, Enum.HorizontalAlignment.Center) })
			local pValue = new("TextLabel", { Position = UDim2.fromOffset(10, 178), Size = UDim2.new(1, -20, 0, 26), Text = "", FontFace = F.Head, TextSize = 24, TextColor3 = C.Cash, Parent = pane })
			local pWhere = new("TextLabel", { Position = UDim2.fromOffset(10, 204), Size = UDim2.new(1, -20, 0, 20), Text = "", TextSize = 16, TextColor3 = C.Sub, Parent = pane })
			local showBtn, showLbl = Ui.button({ Name = "Display", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -60), Size = UDim2.new(1, -20, 0, 46), Radius = 14, Parent = pane }, C.Mint, "DISPLAY", 22)
			local sellBtn, sellLbl = Ui.button({ Name = "Sell", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -20, 0, 46), Radius = 14, Parent = pane }, C.Sun, "SELL", 22)

			local function entry(uid: string?): Entry?
				local items = profile and profile.Items
				return if uid and type(items) == "table" then items[uid] else nil
			end

			local function freeSlot(): number?
				local slots = tonumber(profile and profile.Slots) or 8
				local used: { [number]: boolean } = {}
				for _, it: Entry in (profile and profile.Items or {}) :: any do
					local s = tonumber(it.Slot) or 0
					if s > 0 then
						used[s] = true
					end
				end
				for s = 1, slots do
					if not used[s] then
						return s
					end
				end
				return nil
			end

			local paintSell = confirmable(sellBtn, sellLbl, C.Sun, function()
				local e = entry(selected)
				return if e then "SELL " .. Format.money(tonumber(e.Value) or 0) else "SELL"
			end, function()
				return "SURE?"
			end, function()
				if selected and entry(selected) then
					Menus.act("Sell", { Uid = selected }, "Sell")
				end
			end)

			showBtn.Activated:Connect(function()
				local e = entry(selected)
				if not e then
					return
				end
				if (tonumber(e.Slot) or 0) > 0 then
					Menus.act("Undisplay", { Uid = selected }, "Click")
				else
					local slot = freeSlot()
					if not slot then
						Audio.play("Error")
						Menus.toast("All pedestals are full! Take one down or buy more in the Shop.", C.Danger)
						return
					end
					Menus.act("Display", { Uid = selected, Slot = slot }, "Display")
				end
			end)

			local function paintPane()
				local e = entry(selected)
				for _, c in chips:GetChildren() do
					if c:IsA("Frame") then
						c:Destroy()
					end
				end
				if paneVp then
					paneVp:Destroy()
					paneVp = nil
				end
				showBtn.Visible, sellBtn.Visible = e ~= nil, e ~= nil
				if not e then
					pName.Text, pValue.Text, pWhere.Text = "Pick a collectible", "", ""
					return
				end
				local it = Menus.item(e.Id)
				local acc = Ui.rarity(it and it.Rarity)
				local mut = Ui.mutation(e.Mut)
				pName.Text = if it then it.Name else e.Id
				pName.TextColor3 = if mut then Ui.darken(mut.Color, 0.15) else C.Ink
				Menus.chip(chips, acc.Label, acc.Color, { LayoutOrder = 1 })
				if mut then
					Menus.chip(chips, mut.Label, mut.Color, { LayoutOrder = 2 })
				end
				local value = tonumber(e.Value) or 0
				pValue.Text = string.format("%s · +%s/s", Format.money(value), Format.money(Menus.incomeOf(value, profile)))
				local slot = tonumber(e.Slot) or 0
				pWhere.Text = if slot > 0 then "On pedestal #" .. slot else "In storage — display it to earn!"
				showLbl.Text = if slot > 0 then "TAKE DOWN" else "DISPLAY"
				Ui.paintButton(showBtn, if slot > 0 then C.Sky else C.Mint)
				local vpf = new("ViewportFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = paneArt })
				paneVp = vpf
				Menus.art(vpf, e.Id, e.Mut)
				paintSell()
			end

			local function buildVisible()
				local top = scroll.AbsolutePosition.Y - 160
				local bottom = scroll.AbsolutePosition.Y + scroll.AbsoluteSize.Y + 160
				for uid, card in cards do
					if not card.built then
						local y = card.btn.AbsolutePosition.Y
						if y > top and y < bottom then
							card.built = true
							local e = entry(uid)
							if e then
								Menus.art(card.vpf, e.Id, e.Mut)
							end
						end
					end
				end
			end
			scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(buildVisible)
			scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(buildVisible)

			local function makeCard(uid: string, e: Entry): Card
				local btn: TextButton = new("TextButton", { Name = uid, Text = "", BackgroundColor3 = C.White, Selectable = true, Parent = scroll }, { Ui.corner(14) })
				local stroke = Ui.stroke(C.Line, 0, 3)
				stroke.Parent = btn
				local vpf: ViewportFrame = new("ViewportFrame", { Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, 80), BackgroundTransparency = 1, Active = false, Parent = btn })
				local it = Menus.item(e.Id)
				local acc = Ui.rarity(it and it.Rarity)
				local mut = Ui.mutation(e.Mut)
				new("TextLabel", { Position = UDim2.fromOffset(6, 86), Size = UDim2.new(1, -12, 0, 20), Text = if it then it.Name else e.Id, FontFace = F.Heavy, TextSize = 15, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = if mut then Ui.darken(mut.Color, 0.2) else C.Ink, Parent = btn })
				local value = new("TextLabel", { Position = UDim2.fromOffset(6, 106), Size = UDim2.new(1, -12, 0, 20), Text = "", FontFace = F.Head, TextSize = 17, TextColor3 = C.Cash, Parent = btn })
				new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.new(1, -16, 0, 6), BackgroundColor3 = acc.Color, Parent = btn }, { Ui.corner() })
				if mut then
					Menus.chip(btn, mut.Label, mut.Color, { Position = UDim2.fromOffset(4, 4), ZIndex = 3 })
				end
				local badge = new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(30, 22), BackgroundColor3 = C.Mint, ZIndex = 3, Visible = false, Parent = btn }, { Ui.corner() })
				new("TextLabel", { Size = UDim2.fromScale(1, 1), Text = "#", FontFace = F.Head, TextSize = 14, TextColor3 = C.White, ZIndex = 3, Parent = badge })
				btn.MouseEnter:Connect(function()
					Audio.play("Hover")
				end)
				btn.Activated:Connect(function()
					Audio.play("Click")
					Ui.bounce(btn, 0.06)
					selected = uid
					for u, c in cards do
						c.stroke.Color = if u == uid then C.Sky else ((c.stroke:GetAttribute("Base") :: Color3?) or C.Line)
					end
					paintPane()
				end)
				btn.SelectionGained:Connect(function()
					Audio.play("Hover")
				end)
				return { btn = btn, vpf = vpf, built = false, value = value, badge = badge, stroke = stroke }
			end

			return function(p: any)
				profile = p
				local items: { [string]: Entry } = if p and type(p.Items) == "table" then p.Items else {}
				-- remove gone cards
				for uid, card in cards do
					if not items[uid] then
						card.btn:Destroy()
						cards[uid] = nil
					end
				end
				-- add / update, then order: on show first, then by value
				local order: { string } = {}
				local n, perSec = 0, 0
				for uid, e in items do
					n += 1
					if not cards[uid] then
						cards[uid] = makeCard(uid, e)
					end
					local card = cards[uid]
					local value = tonumber(e.Value) or 0
					local slot = tonumber(e.Slot) or 0
					card.value.Text = Format.money(value)
					card.badge.Visible = slot > 0
					local label = card.badge:FindFirstChildOfClass("TextLabel")
					if label then
						label.Text = "#" .. slot
					end
					local base = if slot > 0 then C.Mint else C.Line
					card.stroke:SetAttribute("Base", base)
					card.stroke.Color = if uid == selected then C.Sky else base
					if slot > 0 then
						perSec += Menus.incomeOf(value, p)
					end
					table.insert(order, uid)
				end
				table.sort(order, function(a, b)
					local sa, sb = (tonumber(items[a].Slot) or 0) > 0, (tonumber(items[b].Slot) or 0) > 0
					if sa ~= sb then
						return sa
					end
					return (tonumber(items[a].Value) or 0) > (tonumber(items[b].Value) or 0)
				end)
				for i, uid in order do
					cards[uid].btn.LayoutOrder = i
				end
				if selected and not items[selected] then
					selected = nil
				end
				count.Text = string.format("%d / %d", n, CAP)
				count.TextColor3 = if n >= CAP then C.Danger else C.Ink
				local shown = tonumber(p and p.IncomePerSec) or perSec
				income.Text = string.format("Showroom: +%s/s", Format.money(shown))
				empty.Visible = n == 0
				paintPane()
				paintSellAll()
				task.defer(buildVisible)
			end
		end,
	})
end

return Inventory
