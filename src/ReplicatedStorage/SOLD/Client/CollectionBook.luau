--!strict
-- Collection Book (v4): one page per set (Items.SetOrder) with a progress bar, the set reward and
-- a CLAIMED badge, plus "54/116 found" and the income bonus. Undiscovered items are black
-- silhouettes with "???"; undiscovered Secret items are plain black "SECRET" cards. Found
-- Mythic/Secret cards shimmer. Tapping a card shows where it can be found.
-- Pages and their ViewportFrames are built lazily, only for the page being looked at.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SOLD = ReplicatedStorage:WaitForChild("SOLD")
local Client = SOLD:WaitForChild("Client")
local Shared = SOLD:WaitForChild("Shared")
local Items = require(Shared:WaitForChild("Items"))
local Format = require(Shared:WaitForChild("Format"))
local Ui = require(Client:WaitForChild("Ui"))
local Audio = require(Client:WaitForChild("Audio"))

local C, F = Ui.C, Ui.F
local new = Ui.new

local CollectionBook = {}

type Tile = { btn: TextButton, vpf: ViewportFrame, name: TextLabel, shown: boolean?, found: boolean, item: Items.Item, shimmer: UIGradient? }
type Page = { frame: ScrollingFrame, tiles: { Tile } }
type Tab = { btn: TextButton, label: TextLabel, fill: Frame }

local CONTAINER_PLURAL = { Box = "Boxes", Tote = "Totes", Crate = "Crates", Sheet = "Covered Furniture", Trunk = "Trunks", Safe = "Safes" }

-- "Found in: Safes, Mega Vault" from the container odds and the vault odds.
local function foundIn(rarity: string, vaultOdds: { { Rarity: string, Pct: number } }): string
	local where = {}
	for _, kind in Items.ContainerOrder do
		local k = Items.Containers[kind]
		if k and (k.Odds[rarity] or 0) > 0 then
			table.insert(where, CONTAINER_PLURAL[kind] or k.Name)
		end
	end
	for _, o in vaultOdds do
		if o.Rarity == rarity then
			table.insert(where, "Mega Vault")
		end
	end
	return if #where > 0 then "Found in: " .. table.concat(where, ", ") else ""
end

local function setItems(): { [string]: { Items.Item } }
	local by: { [string]: { Items.Item } } = {}
	for _, it in Items.List do
		local s = it.Set or "Garage"
		by[s] = by[s] or {}
		table.insert(by[s], it)
	end
	for _, list in by do
		table.sort(list, function(a: Items.Item, b: Items.Item)
			local ra, rb = (Ui.RarityOrder :: any)[a.Rarity] or 0, (Ui.RarityOrder :: any)[b.Rarity] or 0
			if ra ~= rb then
				return ra < rb
			end
			return a.Name < b.Name
		end)
	end
	return by
end

function CollectionBook.register(Menus: any)
	Menus.register("Collection", {
		Title = "COLLECTION BOOK",
		Color = C.Grape,
		Build = function(body: Frame)
			local bySet = setItems()
			local order: { string } = {}
			for _, s in Items.SetOrder do
				if bySet[s] then
					table.insert(order, s)
				end
			end
			local vaultOdds = Menus.vaultOdds()
			local reward = Menus.retention("SetReward")
			local profile: any = nil
			local current = order[1]

			-- header: total + bonus
			local head = new("TextLabel", { Position = UDim2.fromOffset(4, 0), Size = UDim2.new(0.5, 0, 0, 34), Text = "", FontFace = F.Head, TextSize = 26, TextXAlignment = Enum.TextXAlignment.Left, Parent = body })
			local bonus = new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 0), Size = UDim2.new(0.5, 0, 0, 34), Text = "", FontFace = F.Head, TextSize = 20, TextColor3 = C.Cash, TextXAlignment = Enum.TextXAlignment.Right, Parent = body })

			-- set tabs (horizontal scroll)
			local tabRow: ScrollingFrame = new("ScrollingFrame", {
				Position = UDim2.fromOffset(0, 36),
				Size = UDim2.new(1, 0, 0, 56),
				BackgroundTransparency = 1,
				ScrollBarThickness = 4,
				ScrollBarImageColor3 = C.Sub,
				AutomaticCanvasSize = Enum.AutomaticSize.X,
				CanvasSize = UDim2.new(),
				ScrollingDirection = Enum.ScrollingDirection.X,
				Selectable = false,
				Parent = body,
			}, { Ui.list(Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top) })

			-- set banner: name, progress, reward
			local banner = new("Frame", { Position = UDim2.fromOffset(0, 96), Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = C.Grape, Parent = body }, { Ui.corner(14) })
			local setName = new("TextLabel", { Position = UDim2.fromOffset(14, 2), Size = UDim2.new(0.45, -14, 0, 28), Text = "", FontFace = F.Head, TextSize = 24, TextColor3 = C.White, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = banner }, { Ui.textStroke(C.Shadow, 1.5) })
			local barBg = new("Frame", { Position = UDim2.fromOffset(14, 32), Size = UDim2.new(0.45, -70, 0, 12), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.6, Parent = banner }, { Ui.corner() })
			local bar = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.White, Parent = barBg }, { Ui.corner() })
			local count = new("TextLabel", { Position = UDim2.new(0.45, -50, 0, 26), Size = UDim2.fromOffset(50, 24), Text = "", FontFace = F.Head, TextSize = 20, TextColor3 = C.White, Parent = banner }, { Ui.textStroke(C.Shadow, 1.5) })
			local rewardChip = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.new(0.55, -16, 0, 38), BackgroundColor3 = C.White, Parent = banner }, { Ui.corner(12) })
			local rewardText = new("TextLabel", { Size = UDim2.fromScale(1, 1), Text = "", FontFace = F.Head, TextSize = 17, TextWrapped = true, Parent = rewardChip }, { Ui.pad(8, 0, 8, 0) })

			-- detail line (tap a card)
			local detail = new("TextLabel", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 4, 1, 0), Size = UDim2.new(1, -8, 0, 26), Text = "Tap a card to see where it's found", TextSize = 16, TextColor3 = C.Sub, TextTruncate = Enum.TextTruncate.AtEnd, RichText = true, Parent = body })

			local pages: { [string]: Page } = {}
			local tabs: { [string]: Tab } = {}

			local function showDetail(it: Items.Item, found: boolean)
				local acc = Ui.rarity(it.Rarity)
				local secret = it.Rarity == "Secret"
				local name = if found then it.Name elseif secret then "SECRET" else "???"
				local range = if found then string.format(" · %s-%s", Format.money(it.Min), Format.money(it.Max)) else ""
				local color = if secret then "#FFFFFF" else "#" .. acc.Color:ToHex()
				detail.Text = string.format('<b>%s</b> · <font color="%s"><b>%s</b></font>%s · %s', name, color, acc.Label, range, foundIn(it.Rarity, vaultOdds))
				detail.TextColor3 = C.Ink
			end

			local function paintTile(t: Tile)
				local it = t.item
				local acc = Ui.rarity(it.Rarity)
				local secret = it.Rarity == "Secret"
				local stroke = t.btn:FindFirstChildOfClass("UIStroke")
				if t.found then
					t.name.Text = it.Name
					t.name.TextColor3 = if secret then C.White else acc.Color
					t.btn.BackgroundColor3 = if secret then acc.Color elseif it.Rarity == "Mythic" then Ui.lighten(acc.Color, 0.85) else C.White
				elseif secret then
					t.name.Text = "SECRET"
					t.name.TextColor3 = C.White
					t.btn.BackgroundColor3 = acc.Color
				else
					t.name.Text = "???"
					t.name.TextColor3 = C.Sub
					t.btn.BackgroundColor3 = C.White
				end
				if stroke then
					stroke.Color = if secret then (if t.found then C.White else C.Sub) else acc.Color
				end
				if t.shimmer then
					t.shimmer.Enabled = t.found
				end
			end

			local function buildPage(set: string): Page
				local frame: ScrollingFrame = new("ScrollingFrame", {
					Position = UDim2.fromOffset(0, 154),
					Size = UDim2.new(1, 0, 1, -184),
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
					new("UIGridLayout", { CellSize = UDim2.fromOffset(110, 118), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
				})
				local tiles: { Tile } = {}
				for i, it in bySet[set] do
					local acc = Ui.rarity(it.Rarity)
					local btn: TextButton = new("TextButton", { Name = it.Id, Text = "", LayoutOrder = i, BackgroundColor3 = C.White, Selectable = true, Parent = frame }, { Ui.corner(14), Ui.stroke(acc.Color, 0.2, 3) })
					local vpf: ViewportFrame = new("ViewportFrame", { Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, 70), BackgroundTransparency = 1, Parent = btn })
					local name = new("TextLabel", { Position = UDim2.fromOffset(4, 78), Size = UDim2.new(1, -8, 0, 34), Text = "???", FontFace = F.Heavy, TextSize = 14, TextWrapped = true, TextColor3 = C.Sub, Parent = btn })
					local shimmer: UIGradient? = nil
					if it.Rarity == "Mythic" or it.Rarity == "Secret" then
						-- a bright band that sweeps across found Mythic/Secret cards
						local sheen = new("Frame", { Name = "Sheen", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.White, BackgroundTransparency = 0.35, ZIndex = 2, Active = false, Parent = btn }, { Ui.corner(14) })
						shimmer = new("UIGradient", {
							Rotation = 25,
							Transparency = NumberSequence.new({
								NumberSequenceKeypoint.new(0, 1),
								NumberSequenceKeypoint.new(0.42, 1),
								NumberSequenceKeypoint.new(0.5, 0.2),
								NumberSequenceKeypoint.new(0.58, 1),
								NumberSequenceKeypoint.new(1, 1),
							}),
							Enabled = false,
							Parent = sheen,
						})
					end
					local t: Tile = { btn = btn, vpf = vpf, name = name, found = false, item = it, shimmer = shimmer }
					btn.Activated:Connect(function()
						Audio.play("Click")
						Ui.bounce(btn, 0.06)
						showDetail(it, t.found)
					end)
					table.insert(tiles, t)
				end
				return { frame = frame, tiles = tiles }
			end

			local function buildArt(page: Page)
				for _, t in page.tiles do
					if t.shown ~= t.found then
						t.vpf:ClearAllChildren()
						t.shown = t.found
						if t.found or t.item.Rarity ~= "Secret" then -- unfound Secrets stay a plain black card
							t.vpf.Ambient, t.vpf.LightColor = Color3.fromRGB(200, 200, 200), Color3.fromRGB(140, 140, 140)
							Menus.art(t.vpf, t.item.Id, nil, not t.found)
						end
					end
				end
			end

			local function index(): { [string]: boolean }
				return if profile and type(profile.Index) == "table" then profile.Index else {}
			end
			local function setDone(set: string): boolean
				return profile ~= nil and type(profile.SetsDone) == "table" and profile.SetsDone[set] == true
			end
			local function progress(set: string): (number, number)
				local idx, n = index(), 0
				for _, it in bySet[set] do
					if idx[it.Id] then
						n += 1
					end
				end
				return n, #bySet[set]
			end

			local function paintBanner()
				local set = current
				local info = Items.Sets[set]
				local color = if info then info.Color else C.Grape
				banner.BackgroundColor3 = color
				setName.Text = if info then info.Label else set
				local n, total = progress(set)
				count.Text = string.format("%d/%d", n, total)
				Ui.tween(bar, 0.35, { Size = UDim2.fromScale(n / math.max(total, 1), 1) })
				local done = setDone(set) or n >= total
				local cash = tonumber(type(reward) == "table" and reward.Cash) or 2500
				local keys = tonumber(type(reward) == "table" and reward.VaultKey) or 1
				local prize = string.format("+%d%% income + %s", math.floor(Menus.setBonus() * 100 + 0.5), Format.money(cash * total))
				if keys > 0 then
					prize ..= if keys == 1 then " + Vault Key" else string.format(" + %d Vault Keys", keys)
				end
				if done then
					rewardText.Text = "SET COMPLETE! CLAIMED: " .. prize
					rewardChip.BackgroundColor3 = Ui.lighten(C.Mint, 0.7)
					rewardText.TextColor3 = Ui.darken(C.Mint, 0.45)
				else
					rewardText.Text = "Fill it: " .. prize
					rewardChip.BackgroundColor3 = C.White
					rewardText.TextColor3 = C.Ink
				end
			end

			local function paintTab(set: string)
				local tb = tabs[set]
				local info = Items.Sets[set]
				local color = if info then info.Color else C.Grape
				local n, total = progress(set)
				local done = setDone(set) or n >= total
				tb.label.Text = string.format("%s  %s", if info then info.Label else set, if done then "DONE" else n .. "/" .. total)
				tb.fill.Size = UDim2.fromScale(n / math.max(total, 1), 1)
				tb.fill.BackgroundColor3 = color
				tb.btn.BackgroundColor3 = if set == current then Ui.lighten(color, 0.55) else C.White
				local st = tb.btn:FindFirstChildOfClass("UIStroke")
				if st then
					st.Color = color
					st.Thickness = if set == current then 4 else 2
				end
			end

			local function show(set: string)
				current = set
				if not pages[set] then
					pages[set] = buildPage(set)
				end
				for s, pg in pages do
					pg.frame.Visible = s == set
				end
				local idx = index()
				for _, t in pages[set].tiles do
					t.found = idx[t.item.Id] == true
					paintTile(t)
				end
				for s in tabs do
					paintTab(s)
				end
				paintBanner()
				buildArt(pages[set])
				detail.Text = "Tap a card to see where it's found"
				detail.TextColor3 = C.Sub
			end

			for i, set in order do
				local info = Items.Sets[set]
				local btn: TextButton = new("TextButton", { Name = set, LayoutOrder = i, Size = UDim2.fromOffset(0, 46), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.White, Text = "", Selectable = true, Parent = tabRow }, { Ui.corner(14), Ui.stroke(if info then info.Color else C.Grape, 0, 2) })
				local track = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -5), Size = UDim2.new(1, -20, 0, 5), BackgroundColor3 = C.Line, Parent = btn }, { Ui.corner() })
				local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.Grape, Parent = track }, { Ui.corner() })
				local label = new("TextLabel", { Size = UDim2.new(0, 0, 1, -8), AutomaticSize = Enum.AutomaticSize.X, Text = "", FontFace = F.Head, TextSize = 17, Parent = btn }, { Ui.pad(12, 0, 12, 0) })
				tabs[set] = { btn = btn, label = label, fill = fill }
				btn.Activated:Connect(function()
					Audio.play("Click")
					show(set)
				end)
			end

			-- shimmer sweep, only while the book's page is on screen
			RunService.RenderStepped:Connect(function()
				local pg = pages[current]
				if not pg or not body.Visible or not pg.frame.Visible or not body:FindFirstAncestorOfClass("ScreenGui") then
					return
				end
				local off = (os.clock() * 0.6) % 2 - 1
				for _, t in pg.tiles do
					if t.shimmer and t.found then
						t.shimmer.Offset = Vector2.new(off * 1.4, 0)
					end
				end
			end)

			return function(p: any)
				profile = p
				local idx = index()
				local n, total = 0, #Items.List
				for _, it in Items.List do
					if idx[it.Id] then
						n += 1
					end
				end
				local sets = tonumber(p and p.SetCount)
				if not sets then
					sets = 0
					for _, s in order do
						if setDone(s) then
							sets += 1
						end
					end
				end
				local disc = tonumber(p and p.Discovered) or n
				head.Text = string.format("%d / %d found", n, total)
				bonus.Text = string.format("Income bonus +%d%%  ·  %d/%d sets", math.floor((Menus.indexBonus() * disc + Menus.setBonus() * sets) * 100 + 0.5), sets, #order)
				show(current)
			end
		end,
	})
end

return CollectionBook
