--!strict
-- Shop menu. Gadgets tab: cash prices with owned / count state. Robux tab: R$ products and passes.
-- Codes tab: Redeem {Code}. The R$ tab lists Mega Vault keys first (hidden when PaidRandomRestricted).
-- Every purchase goes through the Action remote (`Buy {Id}` / `Robux {Id}`); the server decides.
-- Also puts a local "Shop" ProximityPrompt on the SOLD_ShopKiosk stall.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SOLD = ReplicatedStorage:WaitForChild("SOLD")
local Client = SOLD:WaitForChild("Client")
local Shared = SOLD:WaitForChild("Shared")
local Format = require(Shared:WaitForChild("Format"))
local Config = require(Shared:WaitForChild("Config")) :: any
local Ui = require(Client:WaitForChild("Ui"))
local Net = require(Client:WaitForChild("Net"))
local Audio = require(Client:WaitForChild("Audio"))

local C, F = Ui.C, Ui.F
local new = Ui.new

local Shop = {}

type Row = { Id: string, Icon: string, Name: string, Desc: string, Price: number, Kind: string }

-- Prices from V3_PROGRESSION; Config (Gadgets[id].Price, Products/Passes[id].Robux) wins if present.
local function cfgPrice(group: string, id: string, fallback: number): number
	local g = Config[group]
	local e = type(g) == "table" and g[id]
	local v = type(e) == "table" and (e.Price or e.Robux)
	return if type(v) == "number" then v else fallback
end

local GADGETS: { Row } = {
	{ Id = "Magnifier", Icon = "🔍", Name = "Magnifier", Desc = "Use on one container while peeking: see its value range.", Price = cfgPrice("Gadgets", "Magnifier", 300), Kind = "Consumable" },
	{ Id = "XRay", Icon = "👁", Name = "X-Ray", Desc = "Reveal the rarity of EVERY container in the unit.", Price = cfgPrice("Gadgets", "XRay", 4000), Kind = "Consumable" },
	{ Id = "Flashlight", Icon = "🔦", Name = "Flashlight", Desc = "Rare+ containers glint for you when the door goes up.", Price = cfgPrice("Gadgets", "Flashlight", 1500), Kind = "Permanent" },
	{ Id = "Crowbar", Icon = "🔧", Name = "Crowbar", Desc = "Pop containers open instantly.", Price = cfgPrice("Gadgets", "Crowbar", 2500), Kind = "Permanent" },
	{ Id = "LuckyCharm", Icon = "🍀", Name = "Lucky Charm", Desc = "Gold, Diamond & Rainbow finds are 1.5x more likely.", Price = cfgPrice("Gadgets", "LuckyCharm", 12000), Kind = "Permanent" },
	{ Id = "ExtraPedestal", Icon = "🏛", Name = "Extra Pedestal", Desc = "+1 pedestal in your showroom = more $/s.", Price = 1500, Kind = "Upgrade" },
}

local ROBUX: { Row } = {
	{ Id = "VaultKey1", Icon = "🔑", Name = "1 Vault Key", Desc = "Open the MEGA VAULT once: 6 items, Rare or better most times.", Price = cfgPrice("Products", "VaultKey1", 99), Kind = "Key" },
	{ Id = "VaultKey3", Icon = "🔑", Name = "3 Vault Keys", Desc = "Best value: three Mega Vault openings (18 items).", Price = cfgPrice("Products", "VaultKey3", 249), Kind = "Key" },
	{ Id = "XRay1", Icon = "👁", Name = "1 X-Ray", Desc = "See every container's rarity once.", Price = cfgPrice("Products", "XRay1", 25), Kind = "Product" },
	{ Id = "XRay5", Icon = "👁", Name = "5 X-Rays", Desc = "Best value: five peeks behind the boxes.", Price = cfgPrice("Products", "XRay5", 99), Kind = "Product" },
	{ Id = "Cash25k", Icon = "💵", Name = "$25,000", Desc = "A stack of cash for bigger units.", Price = cfgPrice("Products", "Cash25k", 49), Kind = "Product" },
	{ Id = "Cash150k", Icon = "💰", Name = "$150,000", Desc = "A vault of cash.", Price = cfgPrice("Products", "Cash150k", 199), Kind = "Product" },
	{ Id = "DoubleCash", Icon = "✖️", Name = "2x Cash", Desc = "Forever: your showroom earns double.", Price = cfgPrice("Passes", "DoubleCash", 249), Kind = "Pass" },
	{ Id = "VIP", Icon = "👑", Name = "VIP", Desc = "Forever: +4 pedestals and a gold name tag.", Price = cfgPrice("Passes", "VIP", 199), Kind = "Pass" },
}

local P = Config.Progression or {}
local function pedestalPrice(p: any): number
	return tonumber(p and p.ExtraPedestalPrice) or math.floor((P.PedestalBase or 1500) * (P.PedestalGrowth or 1.45) ^ (tonumber(p and p.Extra) or 0))
end
local function pedestalCap(p: any): number
	return (P.MaxSlots or 16) + (if p and type(p.Passes) == "table" and p.Passes.VIP then P.VipSlots or 4 else 0)
end

function Shop.register(Menus: any)
	Menus.register("Shop", {
		Title = "GADGET SHOP",
		Color = C.Sun,
		Build = function(body: Frame)
			local profile: any = nil
			local tab = "Gadgets"
			local refreshers: { () -> () } = {}

			local tabs = new("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, Parent = body }, { Ui.list(Enum.FillDirection.Horizontal, 10, Enum.HorizontalAlignment.Left) })
			local gBtn, _ = Ui.button({ Name = "GadgetsTab", Size = UDim2.fromOffset(180, 42), Radius = 14, LayoutOrder = 1, Parent = tabs }, C.Sun, "GADGETS", 22)
			local rBtn, _ = Ui.button({ Name = "RobuxTab", Size = UDim2.fromOffset(180, 42), Radius = 14, LayoutOrder = 2, Parent = tabs }, C.Mint, "R$ STORE", 22)
			local cBtn, _ = Ui.button({ Name = "CodesTab", Size = UDim2.fromOffset(180, 42), Radius = 14, LayoutOrder = 3, Parent = tabs }, C.Pink, "CODES", 22)

			local function page(): ScrollingFrame
				return new("ScrollingFrame", {
					Position = UDim2.fromOffset(0, 52),
					Size = UDim2.new(1, 0, 1, -52),
					BackgroundColor3 = C.Cream,
					ScrollBarThickness = 8,
					ScrollBarImageColor3 = C.Sub,
					AutomaticCanvasSize = Enum.AutomaticSize.Y,
					CanvasSize = UDim2.new(),
					ScrollingDirection = Enum.ScrollingDirection.Y,
					Selectable = false,
					Parent = body,
				}, { Ui.corner(16), Ui.pad(10), Ui.list(Enum.FillDirection.Vertical, 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Top) })
			end
			local pages = { Gadgets = page(), Robux = page(), Codes = page() }

			-- R$ store: Mega Vault keys first, with the drop rates right there (required before buying)
			local restricted = Net.me():GetAttribute("PaidRandomRestricted") == true
			local keyRows: { Frame } = {}
			local keyHead = new("Frame", { LayoutOrder = 0, Size = UDim2.new(1, -8, 0, 64), BackgroundColor3 = Color3.fromRGB(34, 30, 46), Parent = pages.Robux }, { Ui.corner(14) })
			new("TextLabel", { Position = UDim2.fromOffset(14, 4), Size = UDim2.new(1, -150, 0, 30), Text = "MEGA VAULT KEYS", FontFace = F.Head, TextSize = 26, TextColor3 = C.Sun, TextXAlignment = Enum.TextXAlignment.Left, Parent = keyHead })
			local oddsBits = {}
			for _, o in Menus.vaultOdds() do
				table.insert(oddsBits, string.format('<font color="#%s">%s %s</font>', (if o.Rarity == "Secret" then C.White else Ui.rarity(o.Rarity).Color):ToHex(), Ui.rarity(o.Rarity).Label, Menus.pct(o.Pct)))
			end
			new("TextLabel", { Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -150, 0, 24), Text = "Drop rates per item: " .. table.concat(oddsBits, "  "), RichText = true, TextSize = 14, TextColor3 = C.White, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Parent = keyHead })
			local oddsBtn = Ui.button({ Name = "Odds", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(120, 46), Radius = 14, Parent = keyHead }, C.Sun, "VAULT", 20)
			oddsBtn.Activated:Connect(function()
				Menus.open("Vault")
			end)
			table.insert(keyRows, keyHead)

			-- codes page
			local codeCard = new("Frame", { LayoutOrder = 1, Size = UDim2.new(1, -8, 0, 150), BackgroundColor3 = C.White, Parent = pages.Codes }, { Ui.corner(14) })
			new("TextLabel", { Position = UDim2.fromOffset(16, 10), Size = UDim2.new(1, -32, 0, 30), Text = "Got a code? Type it here!", FontFace = F.Head, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, Parent = codeCard })
			local box: TextBox = new("TextBox", { Position = UDim2.fromOffset(16, 52), Size = UDim2.new(1, -230, 0, 56), BackgroundTransparency = 0, BackgroundColor3 = C.Cream, PlaceholderText = "ENTER CODE", PlaceholderColor3 = C.Sub, Text = "", FontFace = F.Head, TextSize = 26, ClearTextOnFocus = false, Parent = codeCard }, { Ui.corner(12), Ui.stroke(C.Line, 0, 3) })
			local redeem = Ui.button({ Name = "Redeem", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 52), Size = UDim2.fromOffset(190, 56), Radius = 14, Parent = codeCard }, C.Pink, "REDEEM", 24)
			new("TextLabel", { Position = UDim2.fromOffset(16, 114), Size = UDim2.new(1, -32, 0, 26), Text = "New codes drop with every update. Follow the game so you don't miss one!", TextSize = 15, TextColor3 = C.Sub, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Parent = codeCard })
			local busy = false
			local function doRedeem()
				local code = (box.Text:gsub("%s", ""))
				if code == "" or busy then
					Audio.play("Error")
					Ui.shake(codeCard)
					return
				end
				busy = true
				if Menus.act("Redeem", { Code = code }, "Reward") then
					Menus.toast("Code " .. string.upper(code) .. " redeemed!", C.Cash)
					box.Text = ""
				else
					Ui.shake(codeCard)
				end
				busy = false
			end
			redeem.Activated:Connect(doRedeem)
			box.FocusLost:Connect(function(enter)
				if enter then
					doRedeem()
				end
			end)

			local function row(parent: ScrollingFrame, i: number, r: Row, robux: boolean)
				local f = new("Frame", { LayoutOrder = i, Size = UDim2.new(1, -8, 0, 68), BackgroundColor3 = C.White, Parent = parent }, { Ui.corner(14) })
				if r.Kind == "Key" then
					table.insert(keyRows, f)
					Ui.stroke(C.Sun, 0, 3).Parent = f
				end
				new("TextLabel", { Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(52, 68), Text = r.Icon, TextSize = 34, Parent = f })
				new("TextLabel", { Position = UDim2.fromOffset(70, 6), Size = UDim2.new(1, -300, 0, 28), Text = r.Name, FontFace = F.Head, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, Parent = f })
				local desc = new("TextLabel", { Position = UDim2.fromOffset(70, 34), Size = UDim2.new(1, -300, 0, 28), Text = r.Desc, TextSize = 15, TextColor3 = C.Sub, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Parent = f })
				local owned = new("TextLabel", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -196, 0.5, 0), Size = UDim2.fromOffset(70, 30), Text = "", FontFace = F.Head, TextSize = 20, TextColor3 = C.Sky, Parent = f })
				local color = if robux then C.Mint else C.Cash
				local btn, lbl = Ui.button({ Name = r.Id, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(176, 52), Radius = 14, Parent = f }, color, "", 22)
				btn.MouseEnter:Connect(function()
					Audio.play("Hover")
				end)
				local function paint()
					local p = profile
					local text, can = "", true
					if robux then
						text = "R$ " .. r.Price
						if r.Kind == "Pass" and p and type(p.Passes) == "table" and p.Passes[r.Id] then
							text, can = "OWNED", false
						elseif r.Kind == "Key" then
							owned.Text = "x" .. tostring(tonumber(p and p.VaultKeys) or 0)
						end
					elseif r.Kind == "Permanent" then
						local has = p and type(p.Gadgets) == "table" and p.Gadgets[r.Id]
						text, can = if has then "OWNED" else Format.money(r.Price), not has
					elseif r.Kind == "Consumable" then
						text = Format.money(r.Price)
						owned.Text = "x" .. tostring(tonumber(p and p[r.Id]) or 0)
					else -- ExtraPedestal
						local slots = tonumber(p and p.Slots) or 8
						owned.Text = tostring(slots) .. "/" .. pedestalCap(p)
						desc.Text = r.Desc
						if slots >= pedestalCap(p) then
							text, can = "MAX", false
						else
							text = Format.money(pedestalPrice(p))
						end
					end
					lbl.Text = text
					local poor = not robux and can and text ~= "" and Net.cash() < (if r.Kind == "Upgrade" then pedestalPrice(p) else r.Price)
					Ui.paintButton(btn, if not can then C.Sub elseif poor then Color3.fromRGB(190, 196, 214) else color)
					btn:SetAttribute("Can", can)
				end
				table.insert(refreshers, paint)
				btn.Activated:Connect(function()
					if not btn:GetAttribute("Can") then
						Audio.play("Error")
						Ui.shake(f)
						return
					end
					if robux then
						Audio.play("Click")
						Menus.act("Robux", { Id = r.Id }) -- the purchase prompt / Profile update speaks for itself
					else
						Menus.act("Buy", { Id = r.Id }, "Buy")
					end
				end)
			end
			for i, r in GADGETS do
				row(pages.Gadgets, i, r, false)
			end
			for i, r in ROBUX do
				row(pages.Robux, i, r, true)
			end

			local function paintRestricted()
				restricted = Net.me():GetAttribute("PaidRandomRestricted") == true
				for _, f in keyRows do
					f.Visible = not restricted
				end
			end
			Net.me():GetAttributeChangedSignal("PaidRandomRestricted"):Connect(paintRestricted)
			paintRestricted()

			local function show(name: string)
				tab = name
				for n, pg in pages do
					pg.Visible = n == name
				end
				gBtn.Size = UDim2.fromOffset(180, if name == "Gadgets" then 44 else 38)
				rBtn.Size = UDim2.fromOffset(180, if name == "Robux" then 44 else 38)
				cBtn.Size = UDim2.fromOffset(180, if name == "Codes" then 44 else 38)
			end
			cBtn.Activated:Connect(function()
				Audio.play("Click")
				show("Codes")
			end)
			gBtn.Activated:Connect(function()
				Audio.play("Click")
				show("Gadgets")
			end)
			rBtn.Activated:Connect(function()
				Audio.play("Click")
				show("Robux")
			end)
			show(tab)

			return function(p: any)
				profile = p
				for _, f in refreshers do
					f()
				end
			end
		end,
	})

	-- the kiosk stall in the plaza opens the shop
	local function kiosk(part: Instance)
		if not part:IsA("BasePart") or part:FindFirstChild("SOLD_ShopPrompt") then
			return
		end
		local prompt = new("ProximityPrompt", {
			Name = "SOLD_ShopPrompt",
			ActionText = "Shop",
			ObjectText = "Gadget Shop",
			HoldDuration = 0,
			MaxActivationDistance = 14,
			RequiresLineOfSight = false,
			KeyboardKeyCode = Enum.KeyCode.E,
			Parent = part,
		})
		prompt.Triggered:Connect(function()
			Menus.open("Shop")
		end)
	end
	for _, k in CollectionService:GetTagged("SOLD_ShopKiosk") do
		kiosk(k)
	end
	CollectionService:GetInstanceAddedSignal("SOLD_ShopKiosk"):Connect(kiosk)
end

return Shop
