--!strict
-- The deployment screen: shown whenever you have no body on the field, so nobody dies in a menu.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.War.Config)
local Dress = require(ReplicatedStorage.War.Dress)
local Models = require(ReplicatedStorage.War.Models)
local Rules = require(ReplicatedStorage.War.Rules)
local Bench = require(script.Parent.Bench)
local Chart = require(script.Parent.Chart)
local Down = require(script.Parent.Down)
local Gun = require(script.Parent.Gun)
local Hud = require(script.Parent.Hud)
local Options = require(script.Parent.Options)
local Papers = require(script.Parent.Papers)
local Sky = require(script.Parent.Sky)
local Squad = require(script.Parent.Squad)
local Ui = require(script.Parent.Ui)
local Wardrobe = require(script.Parent.Wardrobe)
local World = require(script.Parent.World)

local me = Players.LocalPlayer
local net = ReplicatedStorage:WaitForChild("WarNet")
local combat = net:WaitForChild("Combat") :: RemoteEvent
local action = net:WaitForChild("Action") :: RemoteEvent
local battle = net:WaitForChild("Battle")
local C, V2 = Ui.C, Vector2.new
local X = Enum.TextXAlignment

local Menu = {}
local state: any = nil
local tab = "DEPLOYMENT"

local gui = Ui.new("ScreenGui", { Name = "WarMenu", ResetOnSpawn = false, IgnoreGuiInset = true, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, DisplayOrder = 5, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false, Parent = me:WaitForChild("PlayerGui") })
-- A visible Modal button frees the mouse, which first person otherwise locks to the centre.
local sheet = Ui.new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, BackgroundColor3 = C.Ink, Modal = true, Selectable = false, Parent = gui }, { Ui.new("UIGradient", { Transparency = NumberSequence.new(0.06, 0.24) }) })
local page = Ui.cluster(gui, V2(0.5, 0.5), UDim2.fromScale(0.5, 0.5), V2(1180, 660), 1)
-- along the top: title, pages, pay and level
Ui.new("Frame", { Size = UDim2.new(0, 4000, 0, 1), AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 40), BackgroundColor3 = C.Line, Parent = page })
local banner = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = page }) -- what a phone has no room for
Ui.text(banner, Config.Title, 20, { Position = UDim2.fromOffset(150, 8), FontFace = Ui.Head })
local nav = Ui.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(560, 40), Position = UDim2.fromOffset(290, 0), Parent = page }, { Ui.list(Enum.FillDirection.Horizontal, 0, Enum.HorizontalAlignment.Center) })
local money = Ui.text(page, "", 16, { Position = UDim2.fromOffset(780, 10), Size = UDim2.fromOffset(160, 20), TextXAlignment = X.Right, TextColor3 = C.Accent, FontFace = Ui.Head })
-- the special operation that runs now, or the next one
local special = Ui.text(banner, "", 15, { Position = UDim2.fromOffset(620, 58), Size = UDim2.fromOffset(560, 18), TextXAlignment = X.Right, TextColor3 = C.Accent, FontFace = Ui.Head })
local specialSub = Ui.text(banner, "", 13, { Position = UDim2.fromOffset(520, 77), Size = UDim2.fromOffset(660, 17), TextXAlignment = X.Right, TextColor3 = C.Sub })
local rank = Ui.text(page, "", 14, { Position = UDim2.fromOffset(950, 4), Size = UDim2.fromOffset(230, 18), TextXAlignment = X.Right, FontFace = Ui.Head })
local rankBar = Ui.new("Frame", { Size = UDim2.fromOffset(150, 2), AnchorPoint = V2(1, 0), Position = UDim2.fromOffset(1180, 30), BackgroundColor3 = C.Line, Parent = page })
local rankFill = Ui.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.Accent, Parent = rankBar })
local title = Ui.text(banner, "", 38, { Position = UDim2.fromOffset(0, 52), FontFace = Ui.Head })
local sub = Ui.text(page, "", 14, { Position = UDim2.fromOffset(2, 98), TextColor3 = C.Sub })
local body = Ui.new("ScrollingFrame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(1180, 456), Position = UDim2.fromOffset(0, 124), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4, ScrollBarImageColor3 = C.Line, ScrollingDirection = Enum.ScrollingDirection.Y, Parent = page }, { Ui.list(Enum.FillDirection.Vertical, 8), Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 2), PaddingTop = UDim.new(0, 2), PaddingRight = UDim.new(0, 10) }) })

-- Opened by somebody who stands on the field: "SETTINGS" with O, "ARMOURY" at the counter of one. Otherwise nil.
local visit: string? = nil
local KIT = { DEPLOYMENT = true, FIGHTERS = true, LOADOUT = true, EQUIPMENT = true } -- the pages an armoury has
local leave: () -> ()
local function deploy()
	if visit then
		if visit == "ARMOURY" and tab == "DEPLOYMENT" then
			combat:FireServer("Deploy", Down.Where)
		elseif visit == "ARMOURY" then
			combat:FireServer("Refit")
		end
		leave()
	elseif gui.Enabled and battle:GetAttribute("Phase") == "Live" then
		Down.redeploy()
	end
end
local go = Ui.button(page, "DEPLOY", UDim2.fromOffset(260, 54), true, deploy)
go.Position, go.TextSize, go.TextColor3 = UDim2.fromOffset(920, 594), 22, C.Text
UserInputService.InputBegan:Connect(function(input, taken)
	if not taken and not visit and (input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA) then
		deploy()
	elseif gui.Enabled and (input.KeyCode == Enum.KeyCode.ButtonL1 or input.KeyCode == Enum.KeyCode.ButtonR1) then
		Menu.turn(if input.KeyCode == Enum.KeyCode.ButtonL1 then -1 else 1)
	elseif input.KeyCode == Enum.KeyCode.O and not UserInputService:GetFocusedTextBox() or visit and input.KeyCode == Enum.KeyCode.ButtonB then
		if visit then
			leave()
		elseif Gun.Alive then
			Menu.visit("SETTINGS")
		end
	end
end)
function Gun.settings()
	Menu.visit("SETTINGS")
end

----------------------------------------------------------------------------------------------------
local order = 0
local function section(text: string)
	order += 1
	Ui.text(body, text, 15, { LayoutOrder = order, TextColor3 = C.Accent, FontFace = Ui.Head, Size = UDim2.fromOffset(900, 26) })
end
local function grid(w: number, h: number): Frame
	order += 1
	return Ui.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(1164, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order, Parent = body }, { Ui.new("UIGridLayout", { CellSize = UDim2.fromOffset(w, h), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
end
local cardN = 0
local function card(parent: Instance, lit: boolean?): Frame
	cardN += 1
	return Ui.new("Frame", { BackgroundColor3 = C.Panel, BackgroundTransparency = 0.25, LayoutOrder = cardN, Parent = parent }, { Ui.stroke(if lit then Ui.team(World.side()) else C.Line) })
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

-- A fighter seen from the waist up: dressed as you are, or as `team` issues him.
local function portrait(parent: Instance, fighter: string, team: string?, wide: number?)
	local mine, level = World.side(), Rules.level(state.Xp)
	local wears = if team then {} else Rules.look(Config, mine, fighter, state.Looks and state.Looks[mine], level, Models.hasWear)
	local model = Dress.figure(team or mine, fighter, wears, if team then nil else Rules.setup(Config, fighter, state.Setups and state.Setups[fighter], level, Models.hasGun).Vest)
	if not model then
		return
	end
	local vf = Ui.new("ViewportFrame", { Size = UDim2.new(0, wide or 124, 1, -12), Position = UDim2.fromOffset(6, 6), BackgroundTransparency = 1, Ambient = Color3.fromRGB(140, 142, 142), LightColor = Color3.fromRGB(255, 246, 230), LightDirection = Vector3.new(0.6, -1, 1), Parent = parent })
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
local ORDERS = { "Special", "Quests", "Weekly" }
local function giftReady(): boolean
	local g = Config.Playtime[state.Gifts.Claimed + 1]
	return g ~= nil and state.Gifts.Seconds >= g.Minutes * 60
end
local function toCollect(): boolean
	if state.Daily.Day < state.Today or giftReady() then
		return true
	end
	for _, kind in ORDERS do
		for _, q in state[kind].List do
			local def = Rules.order(Config, kind, q.Id)
			if def and not q.Claimed and q.N >= def.Goal then
				return true
			end
		end
	end
	return false
end

----------------------------------------------------------------------------------------------------
-- Pages
----------------------------------------------------------------------------------------------------
local pages: { [string]: () -> () } = {}

-- The deployment page is built once and kept: a live map in the middle, your fighter on the left and
-- the points on the right.
local pane = Ui.new("Frame", { Size = body.Size, Position = body.Position, BackgroundTransparency = 1, Visible = false, Parent = page })
local kitCard = Ui.new("Frame", { Size = UDim2.fromOffset(240, 456), BackgroundColor3 = C.Panel, BackgroundTransparency = 0.25, Parent = pane }, { Ui.stroke(C.Line) })
local map = Chart.new(pane, V2(670, 447), 0.4653, false)
map.Frame.Position = UDim2.fromOffset(254, 0)
local spots: { [number]: TextButton } = {} -- 0 the rear, 1..5 the sectors
local ring = Ui.new("Frame", { Size = UDim2.fromOffset(40, 40), AnchorPoint = V2(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 6, Parent = map.Frame }, { Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }), Ui.stroke(C.Text, 2) })
for i = 0, #Config.Sectors do
	local s = Config.Sectors[i]
	local b = Ui.new("TextButton", { Size = UDim2.fromOffset(44, 44), AnchorPoint = V2(0.5, 0.5), ZIndex = 7, Parent = map.Frame })
	if s then
		b.Position = UDim2.fromOffset((s.X + Config.World.HalfX) * map.Scale, (s.Z + Config.World.HalfZ) * map.Scale)
	else
		Ui.new("Frame", { Name = "Base", Size = UDim2.fromOffset(16, 16), AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = b }, { Ui.stroke(C.Text, 1) })
		Ui.text(b, "BEHIND THE FRONT", 12, { Position = UDim2.fromOffset(-40, -4), Size = UDim2.fromOffset(124, 16), TextXAlignment = X.Center, TextStrokeTransparency = 0.3 })
	end
	b.Activated:Connect(function()
		if i == 0 or battle:GetAttribute("Owner" .. i) == World.side() then
			Down.Where = i
			World.sound("Click")
		end
	end)
	spots[i] = b
end
-- your headquarters, where the vehicles are
local home = Ui.new("TextButton", { Size = UDim2.fromOffset(30, 26), AnchorPoint = V2(0.5, 0.5), ZIndex = 7, Parent = map.Frame })
home.Activated:Connect(function()
	Down.Where = -2
	World.sound("Click")
end)
spots[-2] = home
local points = Ui.new("Frame", { Size = UDim2.fromOffset(240, 456), Position = UDim2.fromOffset(938, 0), BackgroundColor3 = C.Panel, BackgroundTransparency = 0.25, Parent = pane }, { Ui.stroke(C.Line) })
Ui.text(points, "THE FRONT", 15, { Position = UDim2.fromOffset(12, 10), FontFace = Ui.Head })
local holding: { { Sign: Ui.Sign, Text: TextLabel } } = {}
for i, s in Config.Sectors do
	local y = 26 + i * 44
	local sign = Ui.sign(points, Ui.letter(i), 26)
	sign.Frame.Position = UDim2.fromOffset(26, y)
	Ui.text(points, s.Name, 15, { Position = UDim2.fromOffset(50, y - 18), FontFace = Ui.Head })
	holding[i] = { Sign = sign, Text = Ui.text(points, "", 12, { Position = UDim2.fromOffset(50, y + 2), TextColor3 = C.Sub }) }
end
local rulesText = Ui.text(points, "", 12, { Position = UDim2.fromOffset(12, 268), Size = UDim2.new(1, -24, 0, 98), TextColor3 = C.Sub, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
Ui.text(points, "YOUR SQUAD", 13, { Position = UDim2.fromOffset(12, 368), FontFace = Ui.Head })
local squadText = Ui.text(points, "", 12, { Position = UDim2.fromOffset(12, 385), Size = UDim2.new(1, -24, 0, 30), TextColor3 = C.Sub, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
local squads: { TextButton } = {}
for i, name in Config.Squads do
	local b = Ui.button(points, name, UDim2.fromOffset(68, 30), false, function()
		combat:FireServer("Squad", i)
		World.sound("Click")
	end)
	b.Position, b.TextSize = UDim2.fromOffset(12 + (i - 1) * 74, 418), 13
	squads[i] = b
end
local withSquad = Ui.button(map.Frame, "DEPLOY WITH YOUR SQUAD", UDim2.fromOffset(180, 30), false, function()
	Down.Where = -1
	World.sound("Click")
end)
withSquad.Position, withSquad.TextSize, withSquad.ZIndex = UDim2.fromOffset(10, 407), 13, 8
local field = Ui.button(map.Frame, "AIRFIELD BEHIND THE HILLS", UDim2.fromOffset(190, 30), false, function()
	Down.Where = -3
	World.sound("Click")
end)
field.Position, field.TextSize, field.ZIndex = UDim2.fromOffset(200, 407), 13, 8
local where = Ui.text(page, "", 24, { Position = UDim2.fromOffset(268, 606), Size = UDim2.fromOffset(560, 30), FontFace = Ui.Head })
local whereSub = Ui.text(page, "DEPLOYING AT", 12, { Position = UDim2.fromOffset(268, 590), Size = UDim2.fromOffset(560, 16), TextColor3 = C.Sub })
local whereEdge = Ui.new("Frame", { Size = UDim2.fromOffset(2, 48), Position = UDim2.fromOffset(256, 590), Parent = page })

local function updateMap()
	local side = World.side()
	if Down.Where > 0 and battle:GetAttribute("Owner" .. Down.Where) ~= side then
		Down.Where = 0 -- it fell while you were choosing
	end
	Chart.update(map)
	local front = (battle:GetAttribute("Active") or 3) :: number
	local x = math.clamp(Config.Sectors[front].X + (if side == "Red" then -160 else 160), -Config.World.HalfX + 30, Config.World.HalfX - 30)
	spots[0].Position = UDim2.fromOffset(math.clamp((x + Config.World.HalfX) * map.Scale, 30, 640), (Config.Sectors[front].Z + Config.World.HalfZ) * map.Scale);
	(spots[0]:FindFirstChild("Base") :: Frame).BackgroundColor3 = Ui.team(side)
	home.Position = UDim2.fromOffset((Config.Base.X * (if side == "Red" then 1 else -1) + Config.World.HalfX) * map.Scale, (Config.Base.Z * (if side == "Red" then 1 else -1) + Config.World.HalfZ) * map.Scale)
	field.Visible = Models.hasVehicle(side, "Plane") or Models.hasVehicle(side, "Fighter")
	ring.Visible = spots[Down.Where] ~= nil
	if ring.Visible then
		ring.Position = spots[Down.Where].Position
	end
	local function lit(b: TextButton, on: boolean)
		(b:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = if on then C.Good else C.Line
		b.TextColor3 = if on then C.Good else C.Text
	end
	lit(withSquad, Down.Where == -1)
	lit(field, Down.Where == -3)
	for i, b in squads do
		local players = 0
		for _, p in Players:GetPlayers() do
			players += if p:GetAttribute("Side") == side and p:GetAttribute("Squad") == i then 1 else 0
		end
		b.Visible = not visit -- you change squads between two lives
		b.Text = Config.Squads[i] .. (if players > 0 then " " .. players else "")
		lit(b, i == Squad.mine())
	end
	squadText.Text = Config.SquadText[Squad.mine()] .. (if Squad.leads() then ". You lead it" else "")
	for i, h in holding do
		local owner, hot = battle:GetAttribute("Owner" .. i), battle:GetAttribute("Hot" .. i) == true
		Ui.paint(h.Sign, owner, hot)
		local up = battle:GetAttribute("Post" .. i) ~= false
		h.Text.Text = if hot then "UNDER ATTACK" elseif not up then "COMMAND POST DESTROYED" elseif owner == side then "YOURS, YOU CAN DEPLOY HERE" elseif owner and owner ~= "" then "HELD BY THE ENEMY" else "NOBODY HOLDS IT"
		h.Text.TextColor3 = if hot or not up and owner == side then C.Bad elseif owner == side then C.Good else C.Sub
	end
	local stock, up = (battle:GetAttribute("Stock" .. side) or 0) :: number, {}
	local owners = {}
	for i in Config.Sectors do
		owners[i], up[i] = (battle:GetAttribute("Owner" .. i) or "") :: string, battle:GetAttribute("Post" .. i) ~= false
	end
	local costs = {}
	for kind, spec in Config.Vehicles do
		if not (spec.Fixed or spec.Called) and Models.hasVehicle(side, kind) then
			table.insert(costs, ("%s %d"):format(string.lower(spec.Name), Rules.cost(Config, battle:GetAttribute("Event"), kind)))
		end
	end
	table.sort(costs)
	for _, kind in { "Artillery", "Strike", "Drop", "Uav", "Screen" } do -- what somebody asks for
		local q = Config.Requests[kind]
		if not (q and q.Plane) or Models.hasVehicle(side, q.Plane) then
			table.insert(costs, ("%s %d"):format(if q then string.lower(q.Name) else "artillery", Rules.cost(Config, battle:GetAttribute("Event"), kind)))
		end
	end
	rulesText.Text = ("SUPPLIES %d, %+d A MINUTE\nMore for every sector whose command post works."):format(stock, Rules.supplies(owners, up, Config.Sectors, side, Config.War.Reserve, 60)) .. (if Ui.phone() then "" else " What they pay for: " .. table.concat(costs, ", ") .. ".")
	where.Text = if Down.Where == -3 then "THE AIRFIELD, WITH THE PLANES" elseif Down.Where == -2 then "HEADQUARTERS, WITH THE VEHICLES" elseif Down.Where == -1 then "WITH YOUR SQUAD, " .. Config.Squads[(me:GetAttribute("Squad") or 1) :: number] elseif Down.Where == 0 then "BEHIND THE FRONT" else Ui.letter(Down.Where) .. ", " .. Config.Sectors[Down.Where].Name
	whereEdge.BackgroundColor3 = Ui.team(side)
end

local function setup(): Config.Setup
	return Rules.setup(Config, state.Primary, state.Setups and state.Setups[state.Primary], (Rules.level(state.Xp)), Models.hasGun)
end

local function mainGun(): string -- with what is on it
	local kit = setup()
	return (Rules.code(Config, kit.Gun, kit.Builds[kit.Gun], (Rules.level(state.Xp))))
end

-- One gun with bars, each compared with the gun you carry: green is what you would gain, red what you'd lose.
local STATS: { { Name: string, Of: (Config.Weapon) -> number } } = {
	{ Name = "DAMAGE", Of = function(w) return math.min(1, w.Damage * w.Pellets / 110) end },
	{ Name = "RANGE", Of = function(w) return math.min(1, w.Range / 600) end },
	{ Name = "RATE OF FIRE", Of = function(w) return math.min(1, w.Rpm / 850) end },
	{ Name = "CONTROL", Of = function(w) return math.clamp(1 - w.Kick / 5, 0.05, 1) end },
	{ Name = "HANDLING", Of = function(w) return math.clamp(1 - (w.AimTime - 0.12) / 0.36, 0.05, 1) end },
	{ Name = "MOVEMENT", Of = function(w) return math.clamp((w.Weight - 0.7) / 0.36, 0.05, 1) end },
}
-- `part` is what the gun is to you: "Gun", the main one, or "Side".
local function gunCard(parent: Instance, part: "Gun" | "Side", id: string, kit: Config.Setup, level: number)
	local using: string = (kit :: any)[part]
	local code = Rules.code(Config, id, kit.Builds[id], level)
	local w, now = Rules.weapon(Config, code), Rules.weapon(Config, (Rules.code(Config, using, kit.Builds[using], level)))
	local c = card(parent, id == using)
	put(c, w.Name, 18, 12, 8, { FontFace = Ui.Head })
	put(c, ("%d rounds, %s"):format(w.Mag, if w.Auto then "automatic" elseif w.Works == "BOLT" then "bolt action" elseif w.Works == "PUMP" then "pump action" else "semi-automatic"), 13, 12, 32, { TextColor3 = C.Sub })
	Ui.gun(c, code, state.Skin, UDim2.fromOffset(250, 90), UDim2.fromOffset(6, 48))
	for i, stat in STATS do
		local y = 14 + (i - 1) * 22
		put(c, stat.Name, 11, 270, y - 3, { Size = UDim2.fromOffset(96, 15), TextColor3 = C.Sub })
		local a, b = stat.Of(w), stat.Of(now)
		local bar = Ui.new("Frame", { Size = UDim2.fromOffset(180, 5), Position = UDim2.fromOffset(370, y + 2), BackgroundColor3 = C.Line, Parent = c })
		Ui.new("Frame", { Size = UDim2.fromScale(math.min(a, b), 1), Parent = bar })
		if a ~= b then
			Ui.new("Frame", { Size = UDim2.fromScale(math.abs(a - b), 1), Position = UDim2.fromScale(math.min(a, b), 0), BackgroundColor3 = if a > b then C.Good else C.Bad, Parent = bar })
		end
	end
	if id == using then
		local n = 0
		for _ in kit.Builds[id] or {} do
			n += 1
		end
		footer(c, "YOU CARRY THIS     ATTACHMENTS" .. (if n > 0 then ", " .. n .. " CHANGED" else ""), true, function()
			Bench.Side = part == "Side"
			Menu.go("BENCH")
		end)
	elseif level >= w.Level then
		footer(c, "CARRY", false, function()
			action:FireServer("Setup", { [part] = id })
		end)
	else
		status(c, "Issued at level " .. w.Level)
	end
end
local function choices(parent: Instance, title: string, part: string, order: { string }, using: string, text: (string) -> (string, string))
	local c = card(parent)
	put(c, title, 14, 12, 8, { FontFace = Ui.Head })
	for i, id in order do
		local name, note = text(id)
		local b = Ui.button(c, "", UDim2.new(1, -20, 0, 34), false, function()
			World.sound("Click")
			action:FireServer("Setup", { [part] = id })
		end)
		b.Position = UDim2.fromOffset(10, 34 + (i - 1) * 40)
		Ui.text(b, name, 14, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0), FontFace = Ui.Head, TextColor3 = if id == using then C.Good else C.Text })
		Ui.text(b, note, 13, { Position = UDim2.fromOffset(180, 0), Size = UDim2.new(1, -190, 1, 0), TextXAlignment = X.Right, TextColor3 = C.Sub })
		if id == using then
			(b:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = C.Good
		end
	end
end
local function gadgetName(fighter: string, id: string): string -- with how many he carries
	local count = Rules.carries(Config, fighter, id)
	return Config.Gadgets[id].Name .. (if count > 1 then ", " .. count else "")
end
local function skinCard(parent: Instance, id: string)
	local skin = Config.Skins[id]
	local c = card(parent, state.Skin == id)
	Ui.gun(c, mainGun(), id, UDim2.new(1, -10, 0, 84), UDim2.fromOffset(5, 4))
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

function pages.LOADOUT()
	local level, kit = Rules.level(state.Xp), setup()
	section(string.upper(Config.Fighters[state.Primary].Name) .. "'S LOADOUT, KEPT FOR EVERY DEPLOYMENT AS THIS FIGHTER")
	local g = grid(574, 206)
	for _, id in Config.Fighters[state.Primary].Guns do
		if id == state.Primary or Models.hasGun(id) then
			gunCard(g, "Gun", id, kit, level)
		end
	end
	for _, id in Config.SideOrder do
		if Models.hasGun(id) then
			gunCard(g, "Side", id, kit, level)
		end
	end
	choices(g, Ui.keys("GADGET, <Gadget>"), "Gadget", Config.Fighters[state.Primary].Gadgets, kit.Gadget, function(id)
		return gadgetName(state.Primary, id), Config.Gadgets[id].Text
	end)
	choices(g, "VEST", "Vest", Config.VestOrder, kit.Vest, function(id)
		return Config.Vests[id].Name, Ui.vest(id)
	end)
	section("FINISHES YOU OWN")
	local s = grid(176, 164)
	for _, id in Config.SkinOrder do
		if state.Owned[id] then
			skinCard(s, id)
		end
	end
end

Bench.Frame.Position, Bench.Frame.Parent = body.Position, page
function pages.BENCH()
	Bench.show(setup(), (Rules.level(state.Xp)), state.Skin)
end

Wardrobe.Frame.Position, Wardrobe.Frame.Parent = body.Position, page
function pages.EQUIPMENT()
	Wardrobe.show(World.side(), state.Primary, state.Looks and state.Looks[World.side()], setup(), (Rules.level(state.Xp)))
end

local function padKeys(): string
	local K = Enum.KeyCode
	local out = {}
	for i, k in { { K.ButtonL3, "sprint, or steady your aim" }, { K.ButtonB, "crouch, lie down, get up" }, { K.ButtonX, "reload" }, { K.ButtonY, "switch gun" }, { K.ButtonR1, "grenade" }, { K.DPadUp, "bandage" }, { K.DPadLeft, "gadget" }, { K.DPadRight, "mark, hold: orders" }, { K.ButtonL1, "lean, light, settings" }, { K.ButtonSelect, "map" } } do
		out[i] = Ui.pad(k[1] :: Enum.KeyCode) .. "  " .. k[2] :: string .. (if i == 3 then "    " else "\n")
	end
	return table.concat(out)
end
function pages.DEPLOYMENT()
	for _, child in kitCard:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local fighter, kit = Config.Fighters[state.Primary], setup()
	local gadget = Config.Gadgets[kit.Gadget]
	put(kitCard, string.upper(fighter.Name), 20, 12, 8, { FontFace = Ui.Head })
	put(kitCard, Config.Weapons[kit.Gun].Name, 13, 12, 34, { TextColor3 = C.Sub })
	Ui.gun(kitCard, mainGun(), state.Skin, UDim2.fromOffset(220, 90), UDim2.fromOffset(10, 50))
	put(kitCard, ("Grenades %d     Bandages %d"):format(fighter.Frags + (gadget.Frags or 0), fighter.Bandages) .. "\n" .. (if gadget.Count > 0 then gadgetName(state.Primary, kit.Gadget) .. "     " else "") .. Config.Vests[kit.Vest].Name, 13, 12, 142, { Size = UDim2.new(1, -24, 0, 36), TextYAlignment = Enum.TextYAlignment.Top })
	for i, to in { { "FIGHTER", "FIGHTERS", 62 }, { "LOADOUT", "LOADOUT", 66 }, { "EQUIPMENT", "EQUIPMENT", 80 } } :: { { any } } do
		local b = Ui.button(kitCard, to[1], UDim2.fromOffset(to[3], 30), false, function()
			Menu.go(to[2])
		end)
		b.Position, b.TextSize = UDim2.fromOffset(({ 12, 78, 148 })[i], 180), 13
	end
	local with = Ui.input()
	put(kitCard, if with == "Touch" then "YOUR THUMBS" elseif with == "Pad" then "BUTTONS" else "KEYS", 13, 12, 222, { FontFace = Ui.Head })
	put(kitCard, if with == "Touch" then "Left  walk.  Right  look, also while it\nholds a button: fire and follow at once\nMARK  what you look at. Hold it to talk\nto your squad\nMORE  lean, salute, light, settings\nTap the small map for the large one" elseif with == "Pad" then padKeys() else "Shift  sprint, or steady your aim\nC  crouch    Z  lie down    Q E  lean\nSpace  jump, or climb a low wall\nR  reload    X  switch gun    B  fire mode\nG  grenade    H  bandage    I  look at gun\nF  revive, resupply, enter a vehicle\nT  gadget    V  mark, hold: orders    J  support\nM  map    N  salute    O  settings\nK  laser    L  light    Tab  soldiers", 12, 12, 242, { Size = UDim2.new(1, -20, 0, 124), TextColor3 = C.Sub, TextYAlignment = Enum.TextYAlignment.Top })
	put(kitCard, "You fight for the " .. Config.Teams[World.side()].Name .. (if World.side() == "Red" then ", in green." else ", in white.") .. " Teammates have a diamond, green for your squad." .. (if Ui.phone() then "" else " Enemies have nothing."), 13, 12, 362, { Size = UDim2.new(1, -24, 0, 56), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	local change = Ui.button(kitCard, "CHANGE ARMY", UDim2.fromOffset(216, 26), false, function()
		Menu.go("ENLIST")
	end)
	change.Position, change.TextSize, change.Visible = UDim2.fromOffset(12, 422), 13, not visit
end

-- The first page a new player sees, and the way to the other army later.
local ENLIST = "ENLIST"
function pages.ENLIST()
	local mine = me:GetAttribute("Side")
	section(if mine == "" then "TWO ARMIES FIGHT FOR THE VARNA VALLEY. THE WAR GOES ON WHETHER YOU ARE HERE OR NOT." else "YOU CAN CHANGE ARMIES EVERY TEN MINUTES")
	local g = grid(574, 400)
	local function num(name: string): number
		return (battle:GetAttribute(name) or 0) :: number
	end
	local needed = Rules.pickTeam(num("PlayersRed"), num("PlayersBlue"), Hud.held("Red"), Hud.held("Blue"))
	for _, team in { "Red", "Blue" } do
		local t = Config.Teams[team]
		local c = card(g, false)
		Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = t.Color, Parent = c })
		portrait(c, "Rifle", team, 230)
		put(c, t.Name, 30, 250, 20, { FontFace = Ui.Head, TextColor3 = t.Color:Lerp(C.Text, 0.25) })
		put(c, t.Text, 15, 250, 60, { TextColor3 = C.Sub, TextWrapped = true, Size = UDim2.new(1, -266, 0, 80), TextYAlignment = Enum.TextYAlignment.Top })
		put(c, ("Sectors held now: %d of %d\nPlayers on this front: %d\nOperations won, all servers: %s"):format(Hud.held(team), #Config.Sectors, num("Players" .. team), Ui.comma(num("Won" .. team))), 15, 250, 160, { Size = UDim2.new(1, -266, 0, 70), TextYAlignment = Enum.TextYAlignment.Top })
		if team == needed and mine ~= team then
			put(c, "NEEDS SOLDIERS", 15, 250, 250, { TextColor3 = C.Good, FontFace = Ui.Head })
		end
		if mine == team then
			put(c, "YOUR ARMY", 18, 250, 340, { TextColor3 = C.Good, FontFace = Ui.Head })
		else
			Ui.button(c, "ENLIST", UDim2.fromOffset(300, 44), true, function()
				combat:FireServer("Enlist", team)
				World.sound("Click")
			end).Position = UDim2.fromOffset(250, 334)
		end
	end
end

function pages.FIGHTERS()
	local level = Rules.level(state.Xp)
	section("CHOOSE YOUR FIGHTER FOR THE NEXT DEPLOYMENT")
	local g = grid(574, 206)
	for _, id in Config.PrimaryOrder do
		local w, f = Config.Weapons[id], Config.Fighters[id]
		local open = level >= w.Level
		local c = card(g, state.Primary == id)
		portrait(c, id)
		put(c, string.upper(f.Name), 20, 140, 10, { FontFace = Ui.Head })
		put(c, Ui.keys(f.Text), 14, 140, 36, { TextColor3 = C.Sub, TextWrapped = true, Size = UDim2.new(1, -150, 0, 50), TextYAlignment = Enum.TextYAlignment.Top })
		Ui.gun(c, id, if open then state.Skin else "Standard", UDim2.fromOffset(260, 66), UDim2.fromOffset(136, 86))
		put(c, ("%s\nGrenades %d\nBandages %d"):format(w.Name, f.Frags, f.Bandages) .. "\n" .. gadgetName(id, f.Gadgets[1]), 13, 430, 92, { Size = UDim2.fromOffset(130, 68), TextYAlignment = Enum.TextYAlignment.Top })
		if state.Primary == id then
			footer(c, "SELECTED, OPEN LOADOUT", false, function()
				Menu.go("LOADOUT")
			end)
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

-- "2 days", "5 hours", "12 minutes"
local function left(seconds: number): string
	local m = math.max(1, seconds // 60)
	local n, unit = if m >= 2880 then m // 1440 elseif m >= 120 then m // 60 else m, if m >= 2880 then " days" elseif m >= 120 then " hours" else " minutes"
	return n .. unit
end
local function unix(): number
	return workspace:GetServerTimeNow() // 1
end

local function orders(kind: string)
	local g = grid(382, 116)
	for i, q in state[kind].List do
		local def = Rules.order(Config, kind, q.Id)
		if def then
			local c = card(g, not q.Claimed and q.N >= def.Goal)
			put(c, def.Text:format(def.Goal), 15, 12, 10)
			local track = Ui.new("Frame", { Size = UDim2.new(1, -24, 0, 3), Position = UDim2.fromOffset(12, 40), BackgroundColor3 = C.Line, Parent = c })
			Ui.new("Frame", { Size = UDim2.fromScale(math.min(1, q.N / def.Goal), 1), BackgroundColor3 = C.Accent, Parent = track })
			local pay = ("%s pay, %s experience"):format(Ui.comma(def.Coins), Ui.comma(def.Xp))
			if q.Claimed then
				status(c, "Paid", C.Good)
			elseif q.N >= def.Goal then
				footer(c, "COLLECT " .. string.upper(pay), true, function()
					action:FireServer("Order", { kind, i })
				end)
			else
				status(c, q.N .. " of " .. def.Goal .. "     " .. pay)
			end
		end
	end
end

function pages.MISSIONS()
	local now = unix()
	local event, on, ends = Rules.event(Config, now)
	if on and battle:GetAttribute("Event") == event.Id then
		section(("SPECIAL OPERATION, %s MORE:  %s"):format(string.upper(left(ends - now)), event.Name))
		orders("Special")
	end
	section("TODAY")
	orders("Quests")
	section(("THIS WEEK, %s LEFT"):format(string.upper(left(((Rules.week(now) + 1) * 7 - 3) * 86400 - now))))
	orders("Weekly")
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
	local week = Rules.week(unix())
	-- the contest of the week
	local red, blue = (battle:GetAttribute("WeekRed") or 0) :: number, (battle:GetAttribute("WeekBlue") or 0) :: number
	section(("THIS WEEK'S CONTEST, ALL SERVERS TOGETHER, %s LEFT"):format(string.upper(left(((week + 1) * 7 - 3) * 86400 - unix()))))
	order += 1
	local top = Ui.new("Frame", { Size = UDim2.fromOffset(1156, 92), BackgroundColor3 = C.Panel, BackgroundTransparency = 0.25, LayoutOrder = order, Parent = body }, { Ui.stroke(C.Line) })
	put(top, Config.Teams.Red.Name .. "   " .. Ui.comma(red), 18, 14, 10, { TextColor3 = Ui.team("Red"), FontFace = Ui.Head })
	put(top, Ui.comma(blue) .. "   " .. Config.Teams.Blue.Name, 18, 14, 10, { TextColor3 = Ui.team("Blue"), FontFace = Ui.Head, Size = UDim2.new(1, -28, 0, 22), TextXAlignment = X.Right })
	local bar = Ui.new("Frame", { Size = UDim2.new(1, -28, 0, 6), Position = UDim2.fromOffset(14, 40), BackgroundColor3 = Ui.team("Blue"), Parent = top })
	Ui.new("Frame", { Size = UDim2.fromScale(if red + blue > 0 then red / (red + blue) else 0.5, 1), BackgroundColor3 = Ui.team("Red"), Parent = bar })
	local mine = (state.Served.Week == week and state.Served[World.side()] or 0) :: number
	local con = Config.Contest
	put(top, ("A point for every soldier who helps take a sector, %d for each one there when the valley is won. Winners get %s pay, the others %s, if they earned %s experience in that army this week. You have %s."):format(con.Operation, Ui.comma(con.Won), Ui.comma(con.Lost), Ui.comma(con.Need), Ui.comma(mine)), 13, 14, 52, { TextColor3 = if mine >= con.Need then C.Good else C.Sub, TextWrapped = true, Size = UDim2.new(1, -28, 0, 36), TextYAlignment = Enum.TextYAlignment.Center })
	local per = Config.Season.XpPerTier
	local tier = math.min(20, state.Season.Xp // per)
	local campaign, weeks = Rules.campaign(Config.Season, week)
	section(("CAMPAIGN %d, %s     TIER %d OF 20     %d / %d"):format(campaign, if weeks > 1 then weeks .. " WEEKS LEFT" else "THE LAST WEEK", tier, if tier >= 20 then per else state.Season.Xp % per, per))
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

-- Your service record: rank, what was counted, medals, and what you did as each fighter.
function pages.RECORD()
	local s, level = state.Stats, Rules.level(state.Xp)
	local function n(id: string): number
		return s[id] or 0
	end
	local at = Rules.rank(Config.Ranks, level)
	local now, nxt = Config.Ranks[at], Config.Ranks[at + 1]
	order += 1
	local c = Ui.new("Frame", { Size = UDim2.fromOffset(1156, 104), BackgroundColor3 = C.Panel, BackgroundTransparency = 0.25, LayoutOrder = order, Parent = body }, { Ui.stroke(Ui.team(World.side())) })
	Ui.rank(c, at, 80, UDim2.fromOffset(12, 12))
	put(c, string.upper(now.Name .. " " .. me.DisplayName), 26, 108, 12, { FontFace = Ui.Head })
	put(c, ("%s     Level %d     %s experience"):format(if World.side() == "" then "" else Config.Teams[World.side()].Name, level, Ui.comma(state.Xp)), 14, 108, 44, { TextColor3 = C.Sub })
	if nxt then
		local bar = Ui.new("Frame", { Size = UDim2.fromOffset(420, 3), Position = UDim2.fromOffset(108, 72), BackgroundColor3 = C.Line, Parent = c })
		Ui.new("Frame", { Size = UDim2.fromScale((level - now.Level) / (nxt.Level - now.Level), 1), BackgroundColor3 = C.Accent, Parent = bar })
		put(c, ("%s at level %d, with %s pay"):format(nxt.Name, nxt.Level, Ui.comma(Config.RankPay)), 13, 108, 78, { TextColor3 = C.Sub })
		for i = at + 1, math.min(at + 5, #Config.Ranks) do -- what lies ahead
			Ui.rank(c, i, 48, UDim2.fromOffset(600 + (i - at - 1) * 108, 14))
			put(c, Config.Ranks[i].Name, 11, 572 + (i - at - 1) * 108, 66, { Size = UDim2.fromOffset(104, 28), TextXAlignment = X.Center, TextWrapped = true, TextColor3 = C.Sub, TextYAlignment = Enum.TextYAlignment.Top })
		end
	end
	local ahead: Frame? = nil
	local to, shown = level, 0
	while shown < 4 and to < 60 and World.side() ~= "" do -- the next four levels that bring something
		to += 1
		local new = Rules.issued(Config, World.side(), to - 1, to, Models.hasGun, Models.hasWear)
		if #new > 0 then
			if not ahead then
				section("ISSUED TO YOU NEXT")
			end
			ahead, shown = ahead or grid(284, 64), shown + 1
			local box = card(ahead :: Frame)
			put(box, "LEVEL " .. to, 14, 10, 6, { FontFace = Ui.Head })
			put(box, table.concat(new, ", "), 12, 10, 26, { TextColor3 = C.Sub, Size = UDim2.new(1, -16, 0, 32), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
		end
	end
	section("YOUR RECORD")
	local g = grid(138, 58)
	local hours = n("Minutes") / 60
	for _, cell in {
		{ "ELIMINATED", Ui.comma(n("Kills")) }, { "FALLEN", Ui.comma(n("Deaths")) },
		{ "PER LIFE", ("%.2f"):format(n("Kills") / math.max(1, n("Deaths"))) }, { "ASSISTS", Ui.comma(n("Assists")) },
		{ "ROUNDS ON TARGET", if n("Shots") > 0 then ("%.0f%%"):format(math.min(1, n("Hits") / n("Shots")) * 100) else "-" }, { "HEADSHOTS", if n("Kills") > 0 then ("%.0f%%"):format(n("Headshots") / n("Kills") * 100) else "-" },
		{ "LONGEST SHOT", if n("Longest") > 0 then n("Longest") .. " m" else "-" }, { "BEST LIFE", Ui.comma(n("Streak")) },
		{ "REVIVED", Ui.comma(n("Revives")) }, { "TREATED", Ui.comma(n("Treated")) }, { "VEHICLES", Ui.comma(n("Vehicles")) }, { "SECTORS", Ui.comma(n("Captures")) },
		{ "SQUAD OBJECTIVES", Ui.comma(n("Objectives")) }, { "COMMAND POSTS", Ui.comma(n("Posts")) },
		{ "OPERATIONS WON", ("%d of %d"):format(n("Wins"), n("Operations")) }, { "AT THE FRONT", if hours < 2 then n("Minutes") .. " min" else ("%d h"):format(hours) },
	} :: { { string } } do
		local box = card(g)
		put(box, cell[2], 20, 10, 6, { FontFace = Ui.Head })
		put(box, cell[1], 11, 10, 34, { TextColor3 = C.Sub })
	end
	section("AS EACH FIGHTER")
	local f = grid(159, 64)
	for _, id in Config.PrimaryOrder do
		local box, minutes = card(f, state.Primary == id), n("Minutes." .. id)
		put(box, string.upper(Config.Fighters[id].Name), 14, 10, 6, { FontFace = Ui.Head })
		put(box, ("%s eliminated\n%s"):format(Ui.comma(n("Kills." .. id)), if minutes < 120 then minutes .. " minutes" else minutes // 60 .. " hours"), 12, 10, 26, { TextColor3 = C.Sub, Size = UDim2.new(1, -16, 0, 32), TextYAlignment = Enum.TextYAlignment.Top })
	end
	local earned = 0
	for _, grade in state.Medals do
		earned += grade
	end
	section(("MEDALS, %d OF %d"):format(earned, #Config.Medals * 3))
	local m = grid(if Ui.phone() then 382 else 284, 84)
	for i, medal in Config.Medals do
		local grade = state.Medals[medal.Id] or 0
		local goal = medal.Goals[math.min(3, grade + 1)]
		local box = card(m, false)
		Ui.medal(box, i, grade, UDim2.fromOffset(8, 11))
		put(box, medal.Name, 15, 58, 8, { FontFace = Ui.Head, TextColor3 = if grade > 0 then C.Text else C.Sub })
		put(box, if grade > 0 then Config.Grades[grade] else "NOT EARNED YET", 11, 58, 28, { TextColor3 = if grade > 0 then C.Accent else C.Sub })
		put(box, medal.Text:format(Ui.comma(goal)), 12, 58, 43, { TextColor3 = C.Sub })
		local bar = Ui.new("Frame", { Size = UDim2.new(1, -70, 0, 3), Position = UDim2.fromOffset(58, 68), BackgroundColor3 = C.Line, Parent = box })
		Ui.new("Frame", { Size = UDim2.fromScale(math.clamp(n(medal.Id) / goal, 0, 1), 1), BackgroundColor3 = if grade == 3 then C.Good else C.Accent, Parent = bar })
	end
	section(("WHAT PEOPLE LEFT BEHIND, %d OF %d"):format(n("Papers"), #Config.Papers))
	local w = grid(574, 124)
	for _, paper in Config.Papers do
		local box, has = card(w), state.Papers[paper.Id]
		put(box, string.upper(paper.Name), 14, 12, 8, { FontFace = Ui.Head, TextColor3 = if has then C.Text else C.Sub })
		put(box, if has then paper.Text else "Not found yet. " .. paper.Where, if has then 15 else 13, 12, 30, { Size = UDim2.new(1, -24, 1, -36), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = C.Sub, FontFace = if has and not paper.Print then Papers.Hand else Ui.Body })
	end
end

-- Your own settings: see Config.Settings.
function pages.SETTINGS()
	section("KEPT FOR EVERY DEPLOYMENT, ON EVERY SERVER." .. (if Ui.input() == "Keys" then "  O OPENS THIS PAGE IN THE FIELD" elseif Ui.input() == "Pad" then "  IN THE FIELD: " .. Ui.pad(Enum.KeyCode.ButtonL1) .. ", SETTINGS" else "  IN THE FIELD: MORE, SETTINGS"))
	local g = grid(574, 62)
	for _, s in Config.Settings do
		if s.Name == "" or s.Words and s.Words[1] == "HOLD" and Ui.input() == "Touch" then -- there is nothing to hold on a phone
			continue
		end
		local c = card(g)
		put(c, s.Name, 15, 12, 6, { FontFace = Ui.Head })
		put(c, s.Text, 12, 12, 26, { Size = UDim2.fromOffset(238, 34), TextColor3 = C.Sub, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
		if s.Words then
			local both: { TextButton } = {}
			local function lit()
				for i, b in both do
					(b:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = if Options.get(s.Id) == i - 1 then C.Good else C.Line
					b.TextColor3 = if Options.get(s.Id) == i - 1 then C.Good else C.Text
				end
			end
			for i, word in s.Words do
				both[i] = Ui.button(c, word, UDim2.fromOffset(140, 32), false, function()
					Options.set(s.Id, i - 1)
					World.sound("Click")
					lit()
				end)
				both[i].Position, both[i].TextSize = UDim2.fromOffset(264 + (i - 1) * 150, 15), 15
			end
			lit()
		else
			local value = put(c, "", 16, 500, 20, { FontFace = Ui.Head, TextXAlignment = X.Right, Size = UDim2.fromOffset(62, 20) })
			Ui.slider(c, V2(262, 16), 160, s.Low, s.High, s.Step, function()
				return Options.get(s.Id)
			end, function(n)
				Options.set(s.Id, n)
				value.Text = if s.Step >= 1 then tostring(Options.get(s.Id)) else ("%d%%"):format(Options.get(s.Id) * 100 + 0.5)
			end)
		end
	end
	local all = card(g)
	footer(all, "BACK TO HOW THEY WERE", false, function()
		for _, s in Config.Settings do
			Options.set(s.Id, s.Start)
		end
		Menu.go("SETTINGS")
	end)
end
local options = Ui.button(page, "SETTINGS", UDim2.fromOffset(240, 34), false, function()
	Menu.go("SETTINGS")
end)
options.Position, options.TextSize = UDim2.fromOffset(0, 600), 14
local out = Ui.button(page, "LEAVE AS YOU ARE", UDim2.fromOffset(240, 34), false, function()
	leave()
end)
out.Position, out.TextSize = UDim2.fromOffset(0, 600), 14

----------------------------------------------------------------------------------------------------
local TABS = { "DEPLOYMENT", "FIGHTERS", "LOADOUT", "EQUIPMENT", "MISSIONS", "CAMPAIGN", "RECORD", "STORE" }
local render: () -> ()
local tabs: { [string]: TextButton } = {}
function Menu.turn(by: number) -- to the page beside this one, with the shoulder buttons of a gamepad
	local at = table.find(TABS, tab) or 3 -- the bench belongs to the loadout
	for _ = 1, #TABS do
		at = (at + by - 1) % #TABS + 1
		if tabs[TABS[at]].Visible and nav.Visible then
			Menu.go(TABS[at])
			return
		end
	end
end
function Menu.go(name: string)
	tab = name
	body.CanvasPosition = Vector2.zero
	World.sound("Click")
	render()
end
for i, name in TABS do
	local b = Ui.new("TextButton", { Text = name, TextSize = 13, FontFace = Ui.Head, Size = UDim2.fromOffset(#name * 7.5 + 13, 40), LayoutOrder = i, Parent = nav }, { Ui.new("Frame", { Name = "Line", Size = UDim2.new(1, -20, 0, 2), Position = UDim2.new(0, 10, 1, -1) }) })
	b.Activated:Connect(function()
		Menu.go(name)
	end)
	tabs[name] = b
end

render = function()
	local side = me:GetAttribute("Side")
	if not state or not gui.Enabled or side == nil then
		return
	end
	if side == "" then
		tab = ENLIST
	end
	nav.Visible, go.Visible, options.Visible, out.Visible = side ~= "" and visit ~= "SETTINGS", side ~= "", not visit, visit == "ARMOURY"
	special.Visible, specialSub.Visible = not visit, not visit;
	(sheet:FindFirstChildOfClass("UIGradient") :: UIGradient).Transparency = if visit == "SETTINGS" then NumberSequence.new(0.3, 0.6) else NumberSequence.new(0.06, 0.24)
	local scroll = body.CanvasPosition
	for _, child in body:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	order, cardN = 0, 0
	for name, b in tabs do
		local line = b:FindFirstChild("Line") :: Frame
		local here = name == tab or name == "LOADOUT" and tab == "BENCH"
		b.Visible = not visit or KIT[name] == true
		line.Visible, line.BackgroundColor3 = here, Ui.team(World.side())
		b.TextColor3 = if here then C.Text elseif name == "STORE" or name == "MISSIONS" and toCollect() then C.Accent else C.Sub
		b.Text = if name == "MISSIONS" and toCollect() then name .. "  •" else name
	end
	local level, into, need = Rules.level(state.Xp)
	money.Text = Ui.comma(state.Coins) .. " PAY"
	rank.Text = ("%s %s     LV %d     %d / %d"):format(Config.Ranks[Rules.rank(Config.Ranks, level)].Short, me.DisplayName, level, into, need) .. (if state.Saved then "" else "     NOT SAVING")
	rankFill.Size = UDim2.fromScale(into / need, 1)
	title.Text = if tab == ENLIST then "CHOOSE YOUR ARMY" elseif tab == "BENCH" then "WEAPON BENCH" else tab
	pane.Visible, Bench.Frame.Visible, Wardrobe.Frame.Visible = tab == "DEPLOYMENT", tab == "BENCH", tab == "EQUIPMENT"
	body.Visible = not (pane.Visible or Bench.Frame.Visible or Wardrobe.Frame.Visible)
	where.Visible, whereSub.Visible, whereEdge.Visible = pane.Visible, pane.Visible and not Ui.phone(), pane.Visible
	sub.Visible = not (pane.Visible and Ui.phone())
	pages[tab]()
	task.defer(function()
		body.CanvasPosition = scroll
		Ui.focus(if gui.Enabled then page else nil, if tab == "DEPLOYMENT" then go else nil)
	end)
end
gui:GetPropertyChangedSignal("Enabled"):Connect(function()
	Ui.focus(if gui.Enabled then page else nil, go)
end)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function() -- a gamepad is picked up, or put away
	Ui.focus(nil)
	render()
end)

-- On a phone: no title, the pages close together, and every text larger.
local function larger(t: Instance)
	if Ui.phone() and (t:IsA("TextLabel") or t:IsA("TextButton")) and not t:GetAttribute("Plain") then
		t:SetAttribute("Plain", t.TextSize)
		t.TextSize += math.max(0, 24 - t.TextSize) * 0.3
	end
end
page.DescendantAdded:Connect(function(t)
	task.defer(larger, t) -- when the one who makes it has set its size
end)
Ui.fit(function(phone)
	Ui.resize(page, V2(1180, if phone then 548 else 660))
	banner.Visible = not phone
	nav.Position, nav.Size = UDim2.fromOffset(if phone then 0 else 290, 0), UDim2.fromOffset(if phone then 730 else 560, 40)
	for tab, b in tabs do
		b.Size = UDim2.fromOffset(#tab * (if phone then 9.6 else 7.5) + (if phone then 17 else 13), 40)
	end
	money.Position = UDim2.fromOffset(if phone then 720 else 780, 10)
	local y = if phone then 46 else 124
	for _, one in { body, pane, Bench.Frame, Wardrobe.Frame } :: { GuiObject } do
		one.Position = UDim2.fromOffset(0, y)
	end
	sub.Position, sub.Size = if phone then UDim2.fromOffset(262, 508) else UDim2.fromOffset(2, 98), if phone then UDim2.fromOffset(640, 40) else UDim2.new(1, 0, 0, 18)
	sub.TextWrapped = phone
	y = if phone then 508 else 594
	go.Position, go.Size = UDim2.fromOffset(920, y), UDim2.fromOffset(260, if phone then 40 else 54)
	options.Position, out.Position = UDim2.fromOffset(0, y + (if phone then 1 else 6)), UDim2.fromOffset(0, y + (if phone then 1 else 6))
	options.Size, out.Size = UDim2.fromOffset(240, if phone then 38 else 34), UDim2.fromOffset(240, if phone then 38 else 34)
	where.Position, whereEdge.Position = UDim2.fromOffset(268, y + (if phone then 7 else 12)), UDim2.fromOffset(256, y - (if phone then 0 else 4))
	whereEdge.Size = UDim2.fromOffset(2, if phone then 40 else 48)
	for _, t in page:GetDescendants() do
		larger(t)
	end
end)

;(net:WaitForChild("State") :: RemoteEvent).OnClientEvent:Connect(function(view)
	state = view
	Options.load(view.Settings)
	render()
end)
me:GetAttributeChangedSignal("Side"):Connect(function()
	if tab == ENLIST and me:GetAttribute("Side") ~= "" then
		Menu.go("DEPLOYMENT")
	else
		render()
	end
end)

-- The view behind the menu: a slow orbit of the sector being fought over.
local function open()
	if Gun.Alive or gui.Enabled then
		return
	end
	gui.Enabled = true
	tab = if tab == "SETTINGS" then "DEPLOYMENT" else tab
	render()
end
leave = function()
	visit, gui.Enabled = nil, false
	Gun.read(false)
	World.sound("Click")
end
-- Over the field, while your soldier stands there. Being hit closes it.
local hurt: RBXScriptConnection? = nil
function Menu.visit(kind: string)
	local h = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
	if visit or not (Gun.Alive and h) or Gun.Flying == "Drone" then
		return
	end
	visit, gui.Enabled = kind, true
	Gun.read(true)
	Menu.go(if kind == "ARMOURY" then "FIGHTERS" else kind)
	local was = h.Health
	if hurt then
		hurt:Disconnect()
	end
	hurt = h.HealthChanged:Connect(function(now)
		if now < was and visit then
			leave()
		end
		was = now
	end)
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
		gui.Enabled = visit ~= nil
		go.Text, go.BackgroundColor3 = if visit ~= "ARMOURY" then "BACK TO THE FIELD" elseif tab == "DEPLOYMENT" then "GO THERE" else "TAKE IT", Ui.team(World.side())
		if visit == "ARMOURY" then
			sub.Text = "WHAT YOU TAKE HERE YOU HAVE AT ONCE, AND FOR EVERY DEPLOYMENT AFTER THIS ONE"
			if pane.Visible then
				updateMap()
			end
		end
		Down.hide()
		local c = me.Character
		fallen = c and c:FindFirstChild("UpperTorso") :: BasePart?
		return
	end
	if visit then
		leave()
	end
	if os.clock() - lastAlive < 0.25 then -- a new body from the armoury is there in a moment
		return
	end
	cam.CameraType = Enum.CameraType.Scriptable
	local live = battle:GetAttribute("Phase") == "Live"
	Down.update(if fallen and fallen.Parent then fallen.Position else nil, live)
	if not Down.Open and os.clock() - lastAlive > 1 then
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
	if gui.Enabled and pane.Visible then
		updateMap()
	end
	local at = Config.Sectors[(battle:GetAttribute("Active") or 3) :: number]
	local now = workspace:GetServerTimeNow() // 1
	local event, on, when = Rules.event(Config, now)
	on = on and battle:GetAttribute("Event") == event.Id
	special.Text = if on then event.Name .. ", " .. string.upper(left(when - now)) .. " LEFT" else "NEXT SPECIAL OPERATION:  " .. event.Name
	specialSub.Text = event.Text
	sub.Text = ("VARNA VALLEY     %s     FIGHTING FOR %s     OPERATIONS WON:  FEDERATION %s,  COALITION %s"):format(Sky.text(), at.Name, Ui.comma((battle:GetAttribute("WonRed") or 0) :: number), Ui.comma((battle:GetAttribute("WonBlue") or 0) :: number))
	go.BackgroundColor3, (go:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = Ui.team(World.side()), Ui.team(World.side())
	local wait = math.ceil(Down.ReadyAt - os.clock())
	go.Text = if not live then "LOADING THE VALLEY" elseif wait > 0 then "DEPLOY IN " .. wait else "DEPLOY"
end)

return Menu
