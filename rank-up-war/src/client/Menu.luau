--!strict
-- Left-edge buttons and the one menu panel: LOADOUT, SHOP, REWARDS, SEASON.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.War.Config)
local GunModel = require(ReplicatedStorage.War.GunModel)
local Rules = require(ReplicatedStorage.War.Rules)
local Gun = require(script.Parent.Gun)
local Hud = require(script.Parent.Hud)
local Ui = require(script.Parent.Ui)
local World = require(script.Parent.World)

local me = Players.LocalPlayer
local net = ReplicatedStorage:WaitForChild("WarNet")
local action = net:WaitForChild("Action") :: RemoteEvent
local C = Ui.C
local V2 = Vector2.new

local Menu = {}
local state: any = nil
local tab = "LOADOUT"

local gui = Ui.new("ScreenGui", { Name = "WarMenu", ResetOnSpawn = false, IgnoreGuiInset = true, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, DisplayOrder = 5, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = me:WaitForChild("PlayerGui") })

----------------------------------------------------------------------------------------------------
-- Panel frame
----------------------------------------------------------------------------------------------------
-- A visible Modal button frees the mouse, which first person otherwise locks to the centre.
local shade = Ui.new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0.45, BackgroundColor3 = C.Ink, Modal = true, Visible = false, Parent = gui })
local panel = Ui.cluster(gui, V2(0.5, 0.5), UDim2.fromScale(0.5, 0.5), V2(1000, 600))
panel.Visible = false
Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Panel, Active = true, Parent = panel }, { Ui.corner(20), Ui.stroke(C.CardHi, 3) })
local coins = Ui.title(panel, "0", 26, { Size = UDim2.fromOffset(300, 40), Position = UDim2.fromOffset(620, 14), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.Gold })
local tabs = Ui.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(640, 44), Position = UDim2.fromOffset(20, 14), Parent = panel }, { Ui.list(Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Left) })
local body = Ui.new("ScrollingFrame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(964, 516), Position = UDim2.fromOffset(18, 70), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, ScrollingDirection = Enum.ScrollingDirection.Y, Parent = panel }, { Ui.list(Enum.FillDirection.Vertical, 12, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top) })

local order = 0
local function section(text: string)
	order += 1
	Ui.title(body, text, 22, { LayoutOrder = order, TextXAlignment = Enum.TextXAlignment.Left })
end
local function grid(w: number, h: number): Frame
	order += 1
	return Ui.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(950, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order, Parent = body }, { Ui.new("UIGridLayout", { CellSize = UDim2.fromOffset(w, h), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }) })
end
local cardN = 0
local function card(parent: Instance, color: Color3?): Frame
	cardN += 1
	return Ui.new("Frame", { BackgroundColor3 = C.Card, LayoutOrder = cardN, Parent = parent }, { Ui.corner(12), Ui.stroke(color or C.CardHi, 2) })
end

-- 3D gun preview
local function preview(parent: Instance, weaponId: string, skinId: string, size: UDim2)
	local vf = Ui.new("ViewportFrame", { Size = size, BackgroundTransparency = 1, Ambient = Color3.fromRGB(190, 195, 210), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(-1, -1.4, -0.6), Parent = parent })
	local model = GunModel.build(weaponId, skinId)
	model.Parent = vf
	local cf, box = model:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(box.Z * 2, box.Z * 0.35, -box.Z * 0.35), cf.Position)
	cam.Parent = vf
	vf.CurrentCamera = cam
end

----------------------------------------------------------------------------------------------------
-- Pages
----------------------------------------------------------------------------------------------------
local pages: { [string]: () -> () } = {}

local function skinCard(parent: Instance, id: string)
	local skin = Config.Skins[id]
	local rarity = Config.Rarity[skin.Rarity]
	local c = card(parent, rarity)
	preview(c, state.Primary, id, UDim2.new(1, 0, 0, 92))
	Ui.title(c, skin.Name, 18, { Position = UDim2.fromOffset(0, 92) })
	Ui.text(c, string.upper(skin.Rarity), 13, { Position = UDim2.fromOffset(0, 114), TextColor3 = rarity })
	local size, pos = UDim2.new(1, -20, 0, 34), UDim2.new(0, 10, 1, -42)
	if state.Skin == id then
		Ui.title(c, "EQUIPPED", 18, { Size = size, Position = pos, TextColor3 = C.Green })
	elseif state.Owned[id] then
		Ui.button(c, "EQUIP", C.Blue, size, function()
			action:FireServer("Equip", id)
		end).Position = pos
	elseif skin.Price > 0 then
		local sale = table.find(state.Sale, id) ~= nil
		local price = if sale then Rules.salePrice(skin.Price) else skin.Price
		Ui.button(c, Ui.comma(price) .. (if sale then "  (-20%)" else ""), if state.Coins >= price then C.Green else C.CardHi, size, function()
			action:FireServer("Buy", id)
		end).Position = pos
	else
		Ui.text(c, if id == "Vip" then "With VIP" elseif id == "Veteran" then "Daily reward, day 7" elseif id == "Recruit" then "Starter Pack" else "Season 1, gold tier 20", 14, { Size = size, Position = pos, TextColor3 = C.Sub })
	end
end

function pages.LOADOUT()
	local level = Rules.level(state.Xp)
	section("YOUR GUN  (you spawn with it next time)")
	local g = grid(308, 150)
	for _, id in Config.PrimaryOrder do
		local w = Config.Weapons[id]
		local open = level >= w.Level
		local c = card(g, if state.Primary == id then C.Green else nil)
		preview(c, id, if open then state.Skin else "Standard", UDim2.fromOffset(150, 100))
		Ui.title(c, w.Name, 22, { Size = UDim2.fromOffset(150, 26), Position = UDim2.fromOffset(150, 10) })
		Ui.text(c, w.Blurb, 14, { Size = UDim2.fromOffset(144, 36), Position = UDim2.fromOffset(152, 38), TextWrapped = true, TextColor3 = C.Sub })
		Ui.text(c, ("DMG %d   RPM %d   MAG %d"):format(w.Damage * w.Pellets, w.Rpm, w.Mag), 12, { Size = UDim2.fromOffset(150, 18), Position = UDim2.fromOffset(150, 78), TextColor3 = C.Sub })
		local size, pos = UDim2.new(1, -20, 0, 34), UDim2.new(0, 10, 1, -42)
		if state.Primary == id then
			Ui.title(c, "SELECTED", 18, { Size = size, Position = pos, TextColor3 = C.Green })
		elseif open then
			Ui.button(c, "SELECT", C.Blue, size, function()
				action:FireServer("Primary", id)
			end).Position = pos
		else
			Ui.title(c, "UNLOCKS AT LEVEL " .. w.Level, 16, { Size = size, Position = pos, TextColor3 = C.Sub })
		end
	end
	section("SKINS YOU OWN  (every skin fits every gun)")
	local s = grid(180, 188)
	for _, id in Config.SkinOrder do
		if state.Owned[id] then
			skinCard(s, id)
		end
	end
end

function pages.SHOP()
	local robux = grid(308, 118)
	local any = false
	local function offer(def: any, color: Color3, owned: boolean, buy: () -> ())
		if def.Id <= 0 and not RunService:IsStudio() then
			return
		end
		any = true
		local c = card(robux, color)
		Ui.title(c, def.Name, 22, { Position = UDim2.fromOffset(0, 8), TextColor3 = color })
		Ui.text(c, def.Text, 14, { Size = UDim2.new(1, -20, 0, 36), Position = UDim2.fromOffset(10, 34), TextWrapped = true, TextColor3 = C.Sub })
		local size, pos = UDim2.new(1, -20, 0, 34), UDim2.new(0, 10, 1, -42)
		if owned then
			Ui.title(c, "OWNED", 18, { Size = size, Position = pos, TextColor3 = C.Green })
		else
			Ui.button(c, if def.Id > 0 then utf8.char(0xE002) .. " " .. def.Robux else "NO ID YET (Studio only)", C.Green, size, function()
				if def.Id > 0 then
					buy()
				end
			end).Position = pos
		end
	end
	for _, id in Config.ProductOrder do
		local p = Config.Products[id]
		if p.Once and not state.Once[id] then
			offer(p, C.Gold, false, function()
				MarketplaceService:PromptProductPurchase(me, p.Id)
			end)
		end
	end
	for _, id in Config.PassOrder do
		local p = Config.Passes[id]
		offer(p, C.Gold, state.Passes[id] == true, function()
			MarketplaceService:PromptGamePassPurchase(me, p.Id)
		end)
	end
	for _, id in Config.ProductOrder do
		local p = Config.Products[id]
		if not p.Once then
			offer(p, C.Blue, false, function()
				MarketplaceService:PromptProductPurchase(me, p.Id)
			end)
		end
	end
	robux.Visible = any
	section("TODAY'S DEALS  (new ones every day)")
	local d = grid(180, 188)
	for _, id in state.Sale do
		skinCard(d, id)
	end
	section("ALL SKINS")
	local s = grid(180, 188)
	for _, id in Config.SkinOrder do
		if Config.Skins[id].Price ~= 0 and not table.find(state.Sale, id) then
			skinCard(s, id)
		end
	end
end

local function giftReady(): boolean
	local g = Config.Playtime[state.Gifts.Claimed + 1]
	return g ~= nil and state.Gifts.Seconds >= g.Minutes * 60
end
local function questDef(id: string): any
	for _, q in Config.Quests do
		if q.Id == id then
			return q
		end
	end
	return nil
end
local function rewardsReady(): boolean
	if state.Daily.Day < state.Today or giftReady() then
		return true
	end
	for _, q in state.Quests.List do
		local def = questDef(q.Id)
		if def and not q.Claimed and q.N >= def.Goal then
			return true
		end
	end
	return false
end

function pages.REWARDS()
	section("DAILY REWARD  (miss a day? You keep your place)")
	local d = grid(126, 126)
	local ready = state.Daily.Day < state.Today
	local done = state.Daily.Streak % 7
	if not ready and done == 0 and state.Daily.Streak > 0 then
		done = 7
	end
	for i, r in Config.Daily do
		local today = ready and i == done + 1
		local c = card(d, if today then C.Gold elseif i <= done then C.Green else nil)
		Ui.title(c, "DAY " .. i, 18, { Position = UDim2.fromOffset(0, 6) })
		Ui.title(c, Ui.comma(r.Coins or 0), 24, { Position = UDim2.fromOffset(0, 32), TextColor3 = C.Gold })
		Ui.text(c, if r.Skin then "+ " .. Config.Skins[r.Skin].Name .. " skin" else "coins", 14, { Position = UDim2.fromOffset(0, 60), TextColor3 = C.Sub })
		if today then
			Ui.button(c, "CLAIM", C.Green, UDim2.new(1, -16, 0, 32), function()
				action:FireServer("Daily")
			end).Position = UDim2.new(0, 8, 1, -40)
		elseif i <= done then
			Ui.title(c, "DONE", 16, { Position = UDim2.new(0, 0, 1, -34), TextColor3 = C.Green })
		end
	end
	section("PLAYTIME GIFTS  (today)")
	local p = grid(228, 96)
	for i, r in Config.Playtime do
		local c = card(p, if i <= state.Gifts.Claimed then C.Green else nil)
		Ui.title(c, Ui.comma(r.Coins) .. " coins", 22, { Position = UDim2.fromOffset(0, 10), TextColor3 = C.Gold })
		if i <= state.Gifts.Claimed then
			Ui.title(c, "DONE", 18, { Position = UDim2.fromOffset(0, 54), TextColor3 = C.Green })
		elseif i == state.Gifts.Claimed + 1 and giftReady() then
			Ui.button(c, "CLAIM", C.Green, UDim2.new(1, -20, 0, 34), function()
				action:FireServer("Gift")
			end).Position = UDim2.new(0, 10, 1, -42)
		else
			Ui.text(c, math.min(r.Minutes, state.Gifts.Seconds // 60) .. " / " .. r.Minutes .. " min", 17, { Position = UDim2.fromOffset(0, 54), TextColor3 = C.Sub })
		end
	end
	section("DAILY QUESTS")
	local qs = grid(308, 104)
	for i, q in state.Quests.List do
		local def = questDef(q.Id)
		if def then
			local c = card(qs, if q.Claimed then C.Green else nil)
			Ui.text(c, def.Text:format(def.Goal), 17, { Position = UDim2.fromOffset(0, 10) })
			local bar = Ui.new("Frame", { Size = UDim2.new(1, -28, 0, 10), Position = UDim2.fromOffset(14, 40), BackgroundColor3 = C.Ink, Parent = c }, { Ui.corner(5) })
			Ui.new("Frame", { Size = UDim2.fromScale(q.N / def.Goal, 1), BackgroundColor3 = C.Gold, Parent = bar }, { Ui.corner(5) })
			if q.Claimed then
				Ui.title(c, "DONE", 18, { Position = UDim2.fromOffset(0, 64), TextColor3 = C.Green })
			elseif q.N >= def.Goal then
				Ui.button(c, "CLAIM " .. def.Coins, C.Green, UDim2.new(1, -20, 0, 34), function()
					action:FireServer("Quest", i)
				end).Position = UDim2.new(0, 10, 1, -42)
			else
				Ui.text(c, q.N .. " / " .. def.Goal .. "    " .. def.Coins .. " coins", 16, { Position = UDim2.fromOffset(0, 64), TextColor3 = C.Sub })
			end
		end
	end
end

function pages.SEASON()
	local tier = math.min(20, state.Season.Xp // Config.Season.XpPerTier)
	local into = if tier >= 20 then Config.Season.XpPerTier else state.Season.Xp % Config.Season.XpPerTier
	section(Config.Season.Name .. "   TIER " .. tier .. " / 20      " .. into .. " / " .. Config.Season.XpPerTier .. " XP to the next")
	local gold = state.Passes.Season == true
	local pass = Config.Passes.Season
	if not gold and pass.Id > 0 then
		order += 1
		Ui.button(body, "UNLOCK THE GOLD ROW   " .. utf8.char(0xE002) .. " " .. pass.Robux, Color3.fromRGB(214, 150, 20), UDim2.fromOffset(420, 44), function()
			MarketplaceService:PromptGamePassPurchase(me, pass.Id)
		end).LayoutOrder = order
	end
	local g = grid(180, 104)
	local function cell(c: Frame, y: number, r: any, got: boolean, color: Color3)
		local text = if r.Skin then Config.Skins[r.Skin].Name .. " skin" else Ui.comma(r.Coins) .. " coins"
		Ui.text(c, (if got then "GOT  " else "") .. text, 15, { Position = UDim2.fromOffset(0, y), TextColor3 = if got then C.Green else color })
	end
	for i = 1, 20 do
		local c = card(g, if i <= tier then C.Green elseif Config.Season.Gold[i].Skin then C.Gold else nil)
		Ui.title(c, "TIER " .. i, 18, { Position = UDim2.fromOffset(0, 8) })
		cell(c, 38, Config.Season.Free[i], i <= state.Season.Free, C.White)
		cell(c, 66, Config.Season.Gold[i], i <= state.Season.Gold, C.Gold)
	end
	section("White = free for everyone.  Gold = with the Season Pass. Rewards arrive on their own.")
end

local function render()
	if not state or not panel.Visible then
		return
	end
	local scroll = body.CanvasPosition
	for _, child in body:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	order, cardN = 0, 0
	coins.Text = Ui.comma(state.Coins) .. " COINS"
	pages[tab]()
	task.defer(function()
		body.CanvasPosition = scroll
	end)
end

----------------------------------------------------------------------------------------------------
-- Open / close and the side buttons
----------------------------------------------------------------------------------------------------
function Menu.open(which: string?)
	if which then
		tab = which
		body.CanvasPosition = Vector2.zero
	end
	Gun.Menu = true
	panel.Visible, shade.Visible = true, true
	for _, b in tabs:GetChildren() do
		if b:IsA("TextButton") then
			b.BackgroundColor3 = if b.Name == tab then C.Blue else C.CardHi
		end
	end
	World.sound("Click")
	render()
end
function Menu.close()
	Gun.Menu = false
	panel.Visible, shade.Visible = false, false
end
shade.Activated:Connect(Menu.close)
for i, name in { "LOADOUT", "SHOP", "REWARDS", "SEASON" } do
	local b = Ui.button(tabs, name, C.CardHi, UDim2.fromOffset(142, 42), function()
		Menu.open(name)
	end)
	b.Name, b.LayoutOrder = name, i
end
Ui.button(panel, "X", C.Red, UDim2.fromOffset(42, 42), Menu.close).Position = UDim2.fromOffset(940, 14)

local side = Ui.cluster(gui, V2(0, 0.5), UDim2.new(0, 14, 0.46, 0), V2(120, 236))
Ui.list(Enum.FillDirection.Vertical, 8, Enum.HorizontalAlignment.Left).Parent = side
local dots: { [string]: Frame } = {}
for i, s in { { "LOADOUT", C.Blue }, { "SHOP", Color3.fromRGB(36, 178, 90) }, { "REWARDS", Color3.fromRGB(226, 150, 24) }, { "SEASON", Color3.fromRGB(150, 86, 236) } } do
	local name = s[1] :: string
	local b = Ui.button(side, name, s[2] :: Color3, UDim2.fromOffset(112, 40), function()
		Menu.open(name)
	end)
	b.TextSize, b.LayoutOrder = 16, i
	dots[name] = Ui.new("Frame", { Size = UDim2.fromOffset(16, 16), Position = UDim2.new(1, -8, 0, -6), BackgroundColor3 = C.Red, Visible = false, Parent = b }, { Ui.corner(8), Ui.stroke(C.White, 2) })
end
local invite = Ui.button(side, "+10% INVITE", C.CardHi, UDim2.fromOffset(112, 32), function()
	pcall(function()
		if SocialService:CanSendGameInviteAsync(me) then
			SocialService:PromptGameInvite(me)
		end
	end)
end)
invite.TextSize, invite.LayoutOrder = 14, 5
local hint = Ui.text(side, "[M] MENU", 14, { LayoutOrder = 6, Size = UDim2.fromOffset(112, 18) })
Ui.stroke(C.Ink, 1.5, true).Parent = hint

UserInputService.InputBegan:Connect(function(input, processed)
	if input.KeyCode == Enum.KeyCode.M and not processed or input.KeyCode == Enum.KeyCode.DPadDown then
		if panel.Visible then
			Menu.close()
		else
			Menu.open()
		end
	elseif input.KeyCode == Enum.KeyCode.ButtonB and panel.Visible then
		Menu.close()
	end
end)

local warned = false
;(net:WaitForChild("State") :: RemoteEvent).OnClientEvent:Connect(function(new)
	state = new
	dots.REWARDS.Visible = rewardsReady()
	render()
	if not state.Saved and not warned then
		warned = true
		Hud.toast("Saving is offline right now: progress from this session won't be kept", C.Red)
	end
end)

return Menu
