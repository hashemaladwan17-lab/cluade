--!strict
-- The deployment screen: shown whenever you have no body on the field, so nobody dies in a menu.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.War.Config)
local Models = require(ReplicatedStorage.War.Models)
local Rules = require(ReplicatedStorage.War.Rules)
local Gun = require(script.Parent.Gun)
local Hud = require(script.Parent.Hud)
local Ui = require(script.Parent.Ui)
local World = require(script.Parent.World)

local me = Players.LocalPlayer
local net = ReplicatedStorage:WaitForChild("WarNet")
local action, combat = net:WaitForChild("Action") :: RemoteEvent, net:WaitForChild("Combat") :: RemoteEvent
local battle = net:WaitForChild("Battle")
local C, V2 = Ui.C, Vector2.new
local X = Enum.TextXAlignment

local Menu = {}
local state: any = nil
local tab = "DEPLOY"
local readyAt = 0

local gui = Ui.new("ScreenGui", { Name = "WarMenu", ResetOnSpawn = false, IgnoreGuiInset = true, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, DisplayOrder = 5, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false, Parent = me:WaitForChild("PlayerGui") })
-- A visible Modal button frees the mouse, which first person otherwise locks to the centre.
Ui.new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, BackgroundColor3 = C.Ink, Modal = true, Parent = gui }, { Ui.new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(0.45, 0.4), NumberSequenceKeypoint.new(1, 0.72) }) }) })
local page = Ui.cluster(gui, V2(0.5, 0.5), UDim2.fromScale(0.5, 0.5), V2(1180, 660))
Ui.text(page, Config.Title, 44, { Position = UDim2.fromOffset(0, 18), FontFace = Ui.Head })
local sub = Ui.text(page, "", 16, { Position = UDim2.fromOffset(2, 66), TextColor3 = C.Sub })
local money = Ui.text(page, "", 16, { Position = UDim2.fromOffset(0, 14), TextXAlignment = X.Right, TextColor3 = C.Sub })
local nav = Ui.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(190, 300), Position = UDim2.fromOffset(0, 104), Parent = page }, { Ui.list(Enum.FillDirection.Vertical, 4) })
local body = Ui.new("ScrollingFrame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(940, 460), Position = UDim2.fromOffset(240, 104), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4, ScrollBarImageColor3 = C.Line, ScrollingDirection = Enum.ScrollingDirection.Y, Parent = page }, { Ui.list(Enum.FillDirection.Vertical, 8), Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 2), PaddingTop = UDim.new(0, 2), PaddingRight = UDim.new(0, 10) }) })

local function deploy()
	if gui.Enabled and os.clock() >= readyAt and battle:GetAttribute("Phase") == "Live" then
		combat:FireServer("Deploy")
	end
end
local go = Ui.button(page, "DEPLOY", UDim2.fromOffset(260, 54), true, deploy)
go.Position, go.TextSize = UDim2.fromOffset(920, 594), 24
UserInputService.InputBegan:Connect(function(input, taken)
	if not taken and (input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA) then
		deploy()
	end
end)

----------------------------------------------------------------------------------------------------
local order = 0
local function section(text: string)
	order += 1
	Ui.text(body, text, 15, { LayoutOrder = order, TextColor3 = C.Accent, FontFace = Ui.Head, Size = UDim2.fromOffset(900, 26) })
end
local function grid(w: number, h: number): Frame
	order += 1
	return Ui.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(916, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order, Parent = body }, { Ui.new("UIGridLayout", { CellSize = UDim2.fromOffset(w, h), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
end
local cardN = 0
local function card(parent: Instance, lit: boolean?): Frame
	cardN += 1
	return Ui.new("Frame", { BackgroundColor3 = C.Panel, BackgroundTransparency = 0.25, LayoutOrder = cardN, Parent = parent }, { Ui.stroke(if lit then C.Accent else C.Line) })
end
local function put(c: Frame, text: string, size: number, x: number, y: number, props: { [string]: any }?): TextLabel
	local label = Ui.text(c, text, size, { Position = UDim2.fromOffset(x, y), Size = UDim2.new(1, -x - 10, 0, size + 4) })
	for k, v in props or {} do
		(label :: any)[k] = v
	end
	return label
end
local function footer(c: Frame, text: string, strong: boolean, onClick: () -> ())
	Ui.button(c, text, UDim2.new(1, -20, 0, 30), strong, onClick).Position = UDim2.new(0, 10, 1, -40)
end
local function status(c: Frame, text: string, color: Color3?)
	put(c, text, 15, 12, 0, { Position = UDim2.new(0, 12, 1, -36), TextColor3 = color or C.Sub })
end

local function preview(parent: Instance, weaponId: string, skinId: string, size: UDim2, pos: UDim2)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local guns = assets and assets:FindFirstChild("Guns")
	local source = guns and guns:FindFirstChild(weaponId)
	if not (source and source:IsA("Model")) then
		return
	end
	local vf = Ui.new("ViewportFrame", { Size = size, Position = pos, BackgroundTransparency = 1, Ambient = Color3.fromRGB(150, 150, 146), LightColor = Color3.fromRGB(255, 246, 230), LightDirection = Vector3.new(-1, -1.4, -0.4), Parent = parent })
	local model = source:Clone()
	model:PivotTo(CFrame.identity)
	local skin = Config.Skins[skinId]
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and skin and skin.Price ~= 0 then
			p.Color = p.Color:Lerp(skin.Tint, 0.55)
		end
	end
	model.Parent = vf
	local cf, box = model:GetBoundingBox()
	local long = math.max(box.X, box.Y, box.Z)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 24
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(long * 1.55, long * 0.22, -long * 0.3), cf.Position)
	cam.Parent = vf
	vf.CurrentCamera = cam
end

-- The fighter in your army's uniform, seen from the waist up.
local function portrait(parent: Instance, fighter: string)
	local source = Models.soldier(World.side(), fighter)
	if not source then
		return
	end
	local vf = Ui.new("ViewportFrame", { Size = UDim2.new(0, 124, 1, -12), Position = UDim2.fromOffset(6, 6), BackgroundTransparency = 1, Ambient = Color3.fromRGB(140, 142, 142), LightColor = Color3.fromRGB(255, 246, 230), LightDirection = Vector3.new(0.6, -1, 1), Parent = parent })
	local model = source:Clone()
	model:PivotTo(CFrame.identity)
	model.Parent = vf
	local head = model:FindFirstChild("Head") :: BasePart?
	local at = (if head then head.Position else Vector3.new(0, 1.5, 0)) - Vector3.new(0, 1.1, 0)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(at + Vector3.new(-2.6, 0.7, -8.5), at)
	cam.Parent = vf
	vf.CurrentCamera = cam
end

local function rewardText(r: any): string
	local out = {}
	if r.Coins then
		table.insert(out, Ui.comma(r.Coins) .. " pay")
	end
	if r.Skin then
		table.insert(out, Config.Skins[r.Skin].Name)
	end
	return table.concat(out, ", ")
end
local function questDef(id: string): any
	for _, q in Config.Quests do
		if q.Id == id then
			return q
		end
	end
	return nil
end
local function giftReady(): boolean
	local g = Config.Playtime[state.Gifts.Claimed + 1]
	return g ~= nil and state.Gifts.Seconds >= g.Minutes * 60
end
local function toCollect(): boolean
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

----------------------------------------------------------------------------------------------------
-- Pages
----------------------------------------------------------------------------------------------------
local pages: { [string]: () -> () } = {}

function pages.DEPLOY()
	local side = Config.Teams[World.side()]
	local mode = Config.Modes[(battle:GetAttribute("Mode") or "Frontline") :: string]
	section(mode.Name)
	local g = grid(176, 74)
	for i, s in Config.Sectors do
		local active = battle:GetAttribute("Live" .. i) == true
		local holder = battle:GetAttribute("Owner" .. i)
		local c = card(g, active)
		put(c, s.Name, 15, 10, 12, { FontFace = Ui.Head })
		put(c, if active then "FIGHTING NOW" elseif holder and holder ~= "" then Config.Teams[holder :: string].Name else "", 13, 10, 40, { TextColor3 = if active then C.Accent elseif holder and holder ~= "" then Config.Teams[holder :: string].Color else C.Sub })
	end
	section("YOUR ORDERS")
	order += 1
	Ui.text(body, "You fight for the " .. side.Name .. (if World.side() == "Red" then ", in green, against the army in white" else ", in white, against the army in green") .. ". Teammates have a diamond over their heads. Stand in a marked sector with more soldiers than the enemy to take it. " .. mode.Text, 16, { LayoutOrder = order, Size = UDim2.fromOffset(860, 66), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	section("CONTROLS")
	order += 1
	Ui.text(body, "Left mouse  fire      Right mouse  aim      R  reload      Q  switch weapon      Shift  sprint\nC  crouch      G  grenade      H  bandage, or treat a teammate as a medic      Tab  soldiers\nE  revive, resupply at a crate, or drive a tank      T  drone, artillery or rocket, whichever your fighter carries", 15, { LayoutOrder = order, Size = UDim2.fromOffset(860, 64), TextColor3 = C.Sub, TextYAlignment = Enum.TextYAlignment.Top })
	section("YOUR FIGHTER")
	local kitRow = grid(452, 120)
	local c = card(kitRow)
	preview(c, state.Primary, state.Skin, UDim2.fromOffset(240, 110), UDim2.fromOffset(200, 5))
	put(c, Config.Weapons[state.Primary].Class, 20, 14, 14, { FontFace = Ui.Head })
	put(c, Config.Weapons[state.Primary].Name, 14, 14, 42, { TextColor3 = C.Sub })
end

local function skinCard(parent: Instance, id: string)
	local skin = Config.Skins[id]
	local c = card(parent, state.Skin == id)
	preview(c, state.Primary, id, UDim2.new(1, -10, 0, 84), UDim2.fromOffset(5, 4))
	put(c, skin.Name, 15, 12, 92, { FontFace = Ui.Head })
	if state.Skin == id then
		status(c, "In use", C.Accent)
	elseif state.Owned[id] then
		footer(c, "USE", false, function()
			action:FireServer("Equip", id)
		end)
	elseif skin.Price > 0 then
		local sale = table.find(state.Sale, id) ~= nil
		local price = if sale then Rules.salePrice(skin.Price) else skin.Price
		footer(c, Ui.comma(price) .. " PAY" .. (if sale then ", 20% OFF TODAY" else ""), state.Coins >= price, function()
			action:FireServer("Buy", id)
		end)
	else
		status(c, if id == Config.VipSkin then "With Supporter" elseif id == "Service" then "Daily pay, day 7" elseif id == "Recon" then "Enlistment Pack" else "Campaign Pass, tier 20")
	end
end

function pages.FIGHTERS()
	local level = Rules.level(state.Xp)
	section("CHOOSE YOUR FIGHTER FOR THE NEXT DEPLOYMENT")
	local g = grid(452, 206)
	for _, id in Config.PrimaryOrder do
		local w, f = Config.Weapons[id], Config.Fighters[id]
		local open = level >= w.Level
		local c = card(g, state.Primary == id)
		portrait(c, id)
		put(c, string.upper(w.Class), 20, 140, 10, { FontFace = Ui.Head })
		put(c, f.Text, 14, 140, 36, { TextColor3 = C.Sub, TextWrapped = true, Size = UDim2.new(1, -150, 0, 50), TextYAlignment = Enum.TextYAlignment.Top })
		preview(c, id, if open then state.Skin else "Standard", UDim2.fromOffset(170, 62), UDim2.fromOffset(136, 88))
		put(c, ("%s\nGrenades %d\nBandages %d"):format(w.Name, f.Frags, f.Bandages) .. (if f.Gadget then "\n" .. Config.Gadgets[f.Gadget].Name else ""), 13, 318, 92, { Size = UDim2.fromOffset(130, 68), TextYAlignment = Enum.TextYAlignment.Top })
		if state.Primary == id then
			status(c, "Selected", C.Accent)
		elseif open then
			footer(c, "SELECT", false, function()
				action:FireServer("Primary", id)
			end)
		else
			status(c, "Joins you at level " .. w.Level)
		end
		for _, o in c:GetChildren() do -- keep the buttons clear of the portrait
			if o:IsA("TextButton") or (o:IsA("TextLabel") and o.Position.Y.Scale == 1) then
				o.Position += UDim2.fromOffset(130, 0)
				o.Size -= UDim2.fromOffset(130, 0)
			end
		end
	end
	section("FINISHES YOU OWN")
	local s = grid(176, 164)
	for _, id in Config.SkinOrder do
		if state.Owned[id] then
			skinCard(s, id)
		end
	end
end

function pages.STORE()
	local any = false
	for _, def in Config.Passes do
		any = any or def.Id > 0
	end
	for _, def in Config.Products do
		any = any or def.Id > 0
	end
	any = any or RunService:IsStudio()
	if any then
		section("SUPPORT THE GAME")
		local g = grid(222, 128)
		local function offer(def: any, owned: boolean, buy: () -> ())
			if def.Id <= 0 and not RunService:IsStudio() then
				return
			end
			local c = card(g)
			put(c, def.Name, 17, 12, 10, { FontFace = Ui.Head })
			put(c, def.Text, 13, 12, 34, { TextColor3 = C.Sub, TextWrapped = true, Size = UDim2.new(1, -24, 0, 34), TextYAlignment = Enum.TextYAlignment.Top })
			if owned then
				status(c, "Owned", C.Good)
			else
				footer(c, if def.Id > 0 then utf8.char(0xE002) .. " " .. def.Robux else "NOT ON SALE YET", false, function()
					if def.Id > 0 then
						buy()
					end
				end)
			end
		end
		for _, id in Config.PassOrder do
			offer(Config.Passes[id], state.Passes[id] == true, function()
				MarketplaceService:PromptGamePassPurchase(me, Config.Passes[id].Id)
			end)
		end
		for _, id in Config.ProductOrder do
			local p = Config.Products[id]
			if not (p.Once and state.Once[id]) then
				offer(p, false, function()
					MarketplaceService:PromptProductPurchase(me, p.Id)
				end)
			end
		end
	end
	section("WEAPON FINISHES FOR PAY YOU EARN IN BATTLE")
	local s = grid(222, 164)
	for _, id in Config.SkinOrder do
		if Config.Skins[id].Price > 0 then
			skinCard(s, id)
		end
	end
end

function pages.ASSIGNMENTS()
	section("TODAY'S ASSIGNMENTS")
	local g = grid(300, 116)
	for i, q in state.Quests.List do
		local def = questDef(q.Id)
		if def then
			local c = card(g, not q.Claimed and q.N >= def.Goal)
			put(c, def.Text:format(def.Goal), 15, 12, 10)
			local track = Ui.new("Frame", { Size = UDim2.new(1, -24, 0, 3), Position = UDim2.fromOffset(12, 40), BackgroundColor3 = C.Line, Parent = c })
			Ui.new("Frame", { Size = UDim2.fromScale(q.N / def.Goal, 1), BackgroundColor3 = C.Accent, Parent = track })
			if q.Claimed then
				status(c, "Paid", C.Good)
			elseif q.N >= def.Goal then
				footer(c, "COLLECT " .. def.Coins .. " PAY", true, function()
					action:FireServer("Quest", i)
				end)
			else
				status(c, q.N .. " of " .. def.Goal .. "     " .. def.Coins .. " pay")
			end
		end
	end
	section("DAILY PAY.  MISS A DAY AND YOU KEEP YOUR PLACE")
	local d = grid(123, 112)
	local ready = state.Daily.Day < state.Today
	local done = state.Daily.Streak % 7
	if not ready and done == 0 and state.Daily.Streak > 0 then
		done = 7
	end
	for i, r in Config.Daily do
		local today = ready and i == done + 1
		local c = card(d, today)
		put(c, "Day " .. i, 14, 10, 8, { TextColor3 = C.Sub })
		put(c, rewardText(r), 14, 10, 28, { TextWrapped = true, Size = UDim2.new(1, -16, 0, 36), TextYAlignment = Enum.TextYAlignment.Top })
		if today then
			footer(c, "COLLECT", true, function()
				action:FireServer("Daily")
			end)
		elseif i <= done then
			status(c, "Paid", C.Good)
		end
	end
	section("SERVICE PAY FOR TIME IN THE FIELD TODAY")
	local p = grid(300, 92)
	for i, r in Config.Playtime do
		local ok = i == state.Gifts.Claimed + 1 and giftReady()
		local c = card(p, ok)
		put(c, Ui.comma(r.Coins) .. " pay", 16, 12, 10, { FontFace = Ui.Head })
		if i <= state.Gifts.Claimed then
			status(c, "Paid", C.Good)
		elseif ok then
			footer(c, "COLLECT", true, function()
				action:FireServer("Gift")
			end)
		else
			status(c, math.min(r.Minutes, state.Gifts.Seconds // 60) .. " of " .. r.Minutes .. " minutes")
		end
	end
end

function pages.CAMPAIGN()
	local per = Config.Season.XpPerTier
	local tier = math.min(20, state.Season.Xp // per)
	section(("%s     TIER %d OF 20     %d / %d"):format(Config.Season.Name, tier, if tier >= 20 then per else state.Season.Xp % per, per))
	local gold, pass = state.Passes.Season == true, Config.Passes.Season
	if not gold and pass.Id > 0 then
		order += 1
		Ui.button(body, "CAMPAIGN PASS  " .. utf8.char(0xE002) .. " " .. pass.Robux, UDim2.fromOffset(300, 38), true, function()
			MarketplaceService:PromptGamePassPurchase(me, pass.Id)
		end).LayoutOrder = order
	end
	local g = grid(176, 84)
	for i = 1, 20 do
		local c = card(g, i <= tier)
		put(c, "Tier " .. i, 13, 10, 6, { TextColor3 = C.Sub })
		put(c, rewardText(Config.Season.Free[i]), 14, 10, 28, { TextColor3 = if i <= state.Season.Free then C.Good else C.Text })
		put(c, "Pass: " .. rewardText(Config.Season.Gold[i]), 13, 10, 52, { TextColor3 = if i <= state.Season.Gold then C.Good else C.Accent })
	end
	section("Every tier reward arrives by itself. The first line is free for everyone.")
end

----------------------------------------------------------------------------------------------------
local TABS = { "DEPLOY", "FIGHTERS", "STORE", "ASSIGNMENTS", "CAMPAIGN" }
local render: () -> ()
local tabs: { [string]: TextButton } = {}
for i, name in TABS do
	local b = Ui.new("TextButton", { Text = name, TextSize = 20, FontFace = Ui.Head, TextXAlignment = X.Left, Size = UDim2.fromOffset(190, 34), LayoutOrder = i, Parent = nav })
	b.Activated:Connect(function()
		tab = name
		body.CanvasPosition = Vector2.zero
		World.sound("Click")
		render()
	end)
	tabs[name] = b
end

render = function()
	if not state or not gui.Enabled then
		return
	end
	local scroll = body.CanvasPosition
	for _, child in body:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	order, cardN = 0, 0
	for name, b in tabs do
		b.TextColor3 = if name == tab then C.Accent else C.Sub
		b.Text = if name == "ASSIGNMENTS" and toCollect() then name .. "  •" else name
	end
	local level, into, need = Rules.level(state.Xp)
	money.Text = ("%s     Level %d   %d / %d     %s pay%s"):format(me.DisplayName, level, into, need, Ui.comma(state.Coins), if state.Saved then "" else "     NOT SAVING")
	pages[tab]()
	task.defer(function()
		body.CanvasPosition = scroll
	end)
end

;(net:WaitForChild("State") :: RemoteEvent).OnClientEvent:Connect(function(view)
	state = view
	render()
end)
battle.AttributeChanged:Connect(function(name)
	if tab == "DEPLOY" and not name:find("^Progress") and not name:find("^Score") then
		render()
	end
end)

-- The view behind the menu: a slow orbit of the sector being fought over.
local function open()
	if Gun.Alive or gui.Enabled then
		return
	end
	gui.Enabled = true
	render()
end
function Menu.down(info: any)
	readyAt = os.clock() + info.Wait
	sub.Text = if info.By then "Killed by " .. info.By else "Killed in action"
	sub.Text ..= ".  A teammate can still revive you"
end

local fallen: BasePart? = nil
local lastAlive = -10
RunService:BindToRenderStep("WarMenuCam", Enum.RenderPriority.Camera.Value + 2, function()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	if Gun.Alive then
		lastAlive = os.clock()
		gui.Enabled = false
		sub.Text = ""
		local c = me.Character
		fallen = c and c:FindFirstChild("UpperTorso") :: BasePart?
		return
	end
	cam.CameraType = Enum.CameraType.Scriptable
	if os.clock() - lastAlive > 3.2 then
		open()
	end
	if not gui.Enabled and fallen and fallen.Parent then -- the last seconds: looking at where you fell
		cam.FieldOfView = 60
		local at = fallen.Position
		cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(at + Vector3.new(6, 8, 7), at), 0.04)
	else
		local at = Hud.sectorPoint((battle:GetAttribute("Active") or 3) :: number)
		local a = os.clock() * 0.025
		cam.FieldOfView = 55
		cam.CFrame = CFrame.lookAt(at + Vector3.new(math.cos(a) * 150, 46, math.sin(a) * 150), at)
	end
	local wait = math.ceil(readyAt - os.clock())
	local live = battle:GetAttribute("Phase") == "Live"
	go.Text = if not live then "NEXT BATTLE " .. Hud.clock() elseif wait > 0 then "REINFORCING " .. wait else "DEPLOY"
end)

return Menu
