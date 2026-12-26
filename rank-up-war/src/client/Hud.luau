--!strict
-- The battle screen. Layout follows what every top shooter shares: score and flags on top, health
-- bottom-left, ammo bottom-right, and (our hook) the climb to GENERAL front and centre at the bottom.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.War.Config)
local Gun = require(script.Parent.Gun)
local Ui = require(script.Parent.Ui)
local World = require(script.Parent.World)

local me = Players.LocalPlayer
local battle = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Battle")
local C = Ui.C
local V2, U2 = Vector2.new, UDim2.new

local Hud = {}

local gui = Ui.new("ScreenGui", { Name = "WarHud", ResetOnSpawn = false, IgnoreGuiInset = true, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = me:WaitForChild("PlayerGui") })
Hud.Gui = gui

----------------------------------------------------------------------------------------------------
-- Top: score, clock, flags
----------------------------------------------------------------------------------------------------
local top = Ui.cluster(gui, V2(0.5, 0), U2(0.5, 0, 0, 10), V2(560, 92))
local function scoreBox(team: string, x: number): (TextLabel, Frame)
	local color = Config.Teams[team].Color
	local box = Ui.new("Frame", { Size = UDim2.fromOffset(210, 40), Position = UDim2.fromOffset(x, 0), BackgroundColor3 = C.Ink, BackgroundTransparency = 0.35, ClipsDescendants = true, Parent = top }, { Ui.corner(10) })
	local fill = Ui.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = color, Parent = box, AnchorPoint = V2(if team == "Red" then 1 else 0, 0), Position = UDim2.fromScale(if team == "Red" then 1 else 0, 0) }, { Ui.corner(10) })
	return Ui.title(box, "0", 28, { Size = UDim2.fromScale(1, 1) }), fill
end
local redText, redFill = scoreBox("Red", 0)
local blueText, blueFill = scoreBox("Blue", 350)
local clock = Ui.title(top, "8:00", 32, { Size = UDim2.fromOffset(130, 40), Position = UDim2.fromOffset(215, 0) })
local flagRow = Ui.new("Frame", { Size = UDim2.fromOffset(200, 40), Position = UDim2.fromOffset(180, 48), BackgroundTransparency = 1, Parent = top }, { Ui.list(Enum.FillDirection.Horizontal, 14) })
for i, id in { "A", "B", "C" } do
	local chip = Ui.new("Frame", { Size = UDim2.fromOffset(38, 38), BackgroundColor3 = C.Ink, BackgroundTransparency = 0.35, LayoutOrder = i, ClipsDescendants = true, Parent = flagRow }, { Ui.corner(8), Ui.stroke(C.White, 1.5) })
	local fill = Ui.new("Frame", { AnchorPoint = V2(0, 1), Position = UDim2.fromScale(0, 1), Parent = chip }, { Ui.corner(8) })
	Ui.title(chip, id, 22, { Size = UDim2.fromScale(1, 1) })
	local function refresh()
		local p = (battle:GetAttribute("Flag" .. id) or 0.5) :: number
		fill.BackgroundColor3 = Config.Teams[if p < 0.5 then "Red" else "Blue"].Color
		fill.Size = UDim2.fromScale(1, math.abs(p - 0.5) * 2)
	end
	battle:GetAttributeChangedSignal("Flag" .. id):Connect(refresh)
	refresh()
end
local function refreshScore()
	local goal = (battle:GetAttribute("Goal") or 300) :: number
	for _, t in { { "Red", redText, redFill }, { "Blue", blueText, blueFill } } do
		local n = (battle:GetAttribute(t[1] :: string) or 0) :: number
		(t[2] :: TextLabel).Text = tostring(n);
		(t[3] :: Frame).Size = UDim2.fromScale(math.clamp(n / goal, 0, 1), 1)
	end
end
battle.AttributeChanged:Connect(refreshScore)
refreshScore()

----------------------------------------------------------------------------------------------------
-- Bottom-left: health.  Bottom-right: gun.  Bottom-centre: rank climb.
----------------------------------------------------------------------------------------------------
local hp = Ui.cluster(gui, V2(0, 1), U2(0, 18, 1, -18), V2(270, 56))
local hpBar = Ui.new("Frame", { Size = UDim2.fromOffset(270, 26), Position = UDim2.fromOffset(0, 30), BackgroundColor3 = C.Ink, BackgroundTransparency = 0.35, Parent = hp }, { Ui.corner(8) })
local hpFill = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Green, Parent = hpBar }, { Ui.corner(8) })
local hpText = Ui.title(hp, "100", 26, { TextXAlignment = Enum.TextXAlignment.Left })

local ammo = Ui.cluster(gui, V2(1, 1), U2(1, -18, 1, -18), V2(260, 76))
local ammoText = Ui.title(ammo, "30", 46, { Size = UDim2.fromOffset(260, 48), TextXAlignment = Enum.TextXAlignment.Right })
local gunText = Ui.title(ammo, "Ranger", 20, { Size = UDim2.fromOffset(260, 24), Position = UDim2.fromOffset(0, 50), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.Sub })

local climb = Ui.cluster(gui, V2(0.5, 1), U2(0.5, 0, 1, -14), V2(460, 74))
local rankText = Ui.title(climb, "PRIVATE", 22, { Size = UDim2.fromOffset(225, 26), TextXAlignment = Enum.TextXAlignment.Left })
local nextText = Ui.title(climb, "", 15, { Size = UDim2.fromOffset(300, 26), Position = UDim2.fromOffset(160, 0), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.Sub })
local climbBar = Ui.new("Frame", { Size = UDim2.fromOffset(460, 16), Position = UDim2.fromOffset(0, 30), BackgroundColor3 = C.Ink, BackgroundTransparency = 0.3, Parent = climb }, { Ui.corner(8) })
local climbFill = Ui.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.Gold, Parent = climbBar }, { Ui.corner(8) })
local pips = Ui.new("Frame", { Size = UDim2.fromOffset(460, 18), Position = UDim2.fromOffset(0, 52), BackgroundTransparency = 1, Parent = climb }, { Ui.list(Enum.FillDirection.Horizontal, 6) })
local pipList = {}
for i, r in Config.Ranks do
	pipList[i] = Ui.new("Frame", { Size = UDim2.fromOffset(60, 8), BackgroundColor3 = r.Color, LayoutOrder = i, Parent = pips }, { Ui.corner(4) })
end
local function refreshRank()
	local rank = (me:GetAttribute("Rank") or 1) :: number
	local xp = (me:GetAttribute("BattleXp") or 0) :: number
	local now, nxt = Config.Ranks[rank], Config.Ranks[rank + 1]
	rankText.Text, rankText.TextColor3 = now.Name, now.Color
	climbFill.BackgroundColor3 = if nxt then nxt.Color else now.Color
	if nxt then
		nextText.Text = "NEXT: " .. nxt.Perk
		Ui.tween(climbFill, 0.3, { Size = UDim2.fromScale(math.clamp((xp - now.Xp) / (nxt.Xp - now.Xp), 0, 1), 1) })
	else
		nextText.Text = "STAY ALIVE: a fallen General is demoted"
		climbFill.Size = UDim2.fromScale(1, 1)
	end
	for i, p in pipList do
		p.BackgroundTransparency = if i <= rank then 0 else 0.75
	end
end
me:GetAttributeChangedSignal("Rank"):Connect(refreshRank)
me:GetAttributeChangedSignal("BattleXp"):Connect(refreshRank)
refreshRank()

----------------------------------------------------------------------------------------------------
-- Abilities, right edge above the ammo
----------------------------------------------------------------------------------------------------
local abilityBox = Ui.cluster(gui, V2(1, 1), U2(1, -18, 1, -104), V2(280, 62))
Ui.list(Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Right).Parent = abilityBox
local abilityUi = {}
for i, a in { { "Grenade", "G", "NADE" }, { "Rocket", "3", "ROCKET" }, { "Radar", "Q", "RADAR" }, { "Airstrike", "E", "STRIKE" } } do
	local id = a[1] :: string
	local b = Ui.new("TextButton", { Size = UDim2.fromOffset(62, 62), BackgroundTransparency = 0.3, BackgroundColor3 = C.Ink, LayoutOrder = i, ClipsDescendants = true, Parent = abilityBox }, { Ui.corner(10) })
	local stroke = Ui.stroke(Config.Ranks[Config.RankIndex[id]].Color, 2)
	stroke.Parent = b
	local shade = Ui.new("Frame", { AnchorPoint = V2(0, 1), Position = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(), BackgroundTransparency = 0.45, Parent = b })
	Ui.text(b, a[3] :: string, 12, { Position = UDim2.fromOffset(0, 40) })
	local big = Ui.title(b, a[2] :: string, 26, { Position = UDim2.fromOffset(0, 8) })
	b.Activated:Connect(function()
		Gun.press(id, true)
	end)
	abilityUi[id] = { Button = b, Shade = shade, Big = big, Key = a[2] :: string }
end

----------------------------------------------------------------------------------------------------
-- Crosshair, hit marker, scope, hurt flash
----------------------------------------------------------------------------------------------------
local cross = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = C.White, Parent = gui }, { Ui.corner(2), Ui.stroke(Color3.new(), 1) })
local arms = {}
for i = 1, 4 do
	arms[i] = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Size = if i <= 2 then UDim2.fromOffset(10, 2) else UDim2.fromOffset(2, 10), BackgroundColor3 = C.White, Parent = cross }, { Ui.stroke(Color3.new(), 1) })
end
local marker = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(40, 40), BackgroundTransparency = 1, Rotation = 45, Visible = false, Parent = gui })
local markerBars = {}
for i, p in { { 0.5, 0.12, 3, 11 }, { 0.5, 0.88, 3, 11 }, { 0.12, 0.5, 11, 3 }, { 0.88, 0.5, 11, 3 } } do
	markerBars[i] = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(p[1], p[2]), Size = UDim2.fromOffset(p[3], p[4]), Parent = marker })
end
local scope = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = -2, Parent = gui })
do
	local hole = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.9), BackgroundTransparency = 1, Parent = scope }, { Ui.new("UIAspectRatioConstraint", {}), Ui.corner(9999) })
	Ui.new("UIStroke", { Thickness = 1400, Color = Color3.new(), Parent = hole })
	Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = U2(1, 0, 0, 1), BackgroundColor3 = Color3.new(), Parent = hole })
	Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = U2(0, 1, 1, 0), BackgroundColor3 = Color3.new(), Parent = hole })
end
local hurt = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Red, BackgroundTransparency = 1, ZIndex = -1, Parent = gui })
local hurtArrow = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(260, 260), BackgroundTransparency = 1, Visible = false, Parent = gui })
local arrowBar = Ui.new("Frame", { AnchorPoint = V2(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(70, 8), BackgroundColor3 = C.Red, Parent = hurtArrow }, { Ui.corner(4) })

local markToken = 0
function Hud.hit(info: any)
	markToken += 1
	local token = markToken
	local color = if info.Kill then C.Red elseif info.Head then C.Gold else C.White
	for _, b in markerBars do
		b.BackgroundColor3 = color
	end
	marker.Visible = true
	marker.Size = UDim2.fromOffset(56, 56)
	Ui.tween(marker, 0.12, { Size = UDim2.fromOffset(36, 36) })
	task.delay(if info.Kill then 0.35 else 0.15, function()
		if markToken == token then
			marker.Visible = false
		end
	end)
	World.sound(if info.Kill then "Kill" else "Hit", nil, if info.Head then 1.5 else 1)
	-- floating damage number
	local a = Instance.new("Attachment")
	a.WorldPosition = info.At + Vector3.new(math.random(-10, 10) / 10, 2.5, 0)
	a.Parent = workspace.Terrain
	local g = Ui.new("BillboardGui", { Size = UDim2.fromOffset(90, 40), AlwaysOnTop = true, Adornee = a, LightInfluence = 0, Parent = World.Folder })
	local label = Ui.title(g, tostring(info.Amount), if info.Head then 26 else 20, { Size = UDim2.fromScale(1, 1), TextColor3 = color })
	Ui.tween(g, 0.6, { StudsOffsetWorldSpace = Vector3.new(0, 2.5, 0) })
	Ui.tween(label, 0.6, { TextTransparency = 1 }, Enum.EasingStyle.Quint)
	task.delay(0.65, function()
		g:Destroy()
		a:Destroy()
	end)
end

local hurtToken = 0
function Hud.hurt(from: Vector3)
	hurtToken += 1
	local token = hurtToken
	hurt.BackgroundTransparency = 0.72
	Ui.tween(hurt, 0.4, { BackgroundTransparency = 1 })
	local cam = workspace.CurrentCamera
	if cam then
		local dir = cam.CFrame:PointToObjectSpace(from)
		hurtArrow.Rotation = math.deg(math.atan2(dir.X, -dir.Z))
		hurtArrow.Visible = true
		arrowBar.BackgroundTransparency = 0
		Ui.tween(arrowBar, 1, { BackgroundTransparency = 1 })
		task.delay(1, function()
			if hurtToken == token then
				hurtArrow.Visible = false
			end
		end)
	end
end

----------------------------------------------------------------------------------------------------
-- Kill feed (right), score pop (under the crosshair), banners (upper middle), toasts (left)
----------------------------------------------------------------------------------------------------
local feed = Ui.cluster(gui, V2(1, 0), U2(1, -16, 0, 14), V2(380, 180))
Ui.list(Enum.FillDirection.Vertical, 4, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Top).Parent = feed
local feedN = 0
function Hud.kill(info: any)
	feedN += 1
	local function name(n: string?, team: string?): string
		local color = if team then Config.Teams[team].Color else C.Sub
		local safe = (n or "THE WAR"):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
		return ('<font color="#%s">%s</font>'):format(color:Lerp(C.White, 0.35):ToHex(), safe)
	end
	local gun = Config.Weapons[info.Kind]
	local row = Ui.new("TextLabel", {
		RichText = true,
		Text = name(info.Killer, info.KillerTeam) .. "  [" .. (if gun then gun.Name else info.Kind) .. (if info.Head then " HEADSHOT" else "") .. "]  " .. name(info.Victim, info.VictimTeam),
		TextSize = 16,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 26),
		BackgroundTransparency = if info.Killer == me.DisplayName then 0.1 else 0.45,
		BackgroundColor3 = C.Ink,
		LayoutOrder = feedN,
		Parent = feed,
	}, { Ui.corner(6), Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }) })
	task.delay(5, function()
		row:Destroy()
	end)
	local rows = {}
	for _, r in feed:GetChildren() do
		if r:IsA("TextLabel") then
			table.insert(rows, r)
		end
	end
	if #rows > 6 then
		table.sort(rows, function(a: any, b: any)
			return a.LayoutOrder < b.LayoutOrder
		end)
		rows[1]:Destroy()
	end
end

local pops = Ui.cluster(gui, V2(0.5, 0), UDim2.fromScale(0.5, 0.58), V2(420, 110))
Ui.list(Enum.FillDirection.Vertical, 2, nil, Enum.VerticalAlignment.Top).Parent = pops
local popN = 0
function Hud.xp(info: any)
	popN -= 1
	local label = Ui.title(pops, "+" .. info.Amount .. "  " .. info.Why, 24, { TextColor3 = C.Gold, LayoutOrder = popN })
	local s = Ui.new("UIScale", { Scale = 1.5, Parent = label })
	Ui.tween(s, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(1.3, function()
		Ui.tween(label, 0.3, { TextTransparency = 1 })
		task.wait(0.3)
		label:Destroy()
	end)
end

local bannerBox = Ui.cluster(gui, V2(0.5, 0), UDim2.fromScale(0.5, 0.17), V2(760, 130))
local bannerQueue: { { any } } = {}
local bannerBusy = false
function Hud.banner(titleText: string, sub: string, color: Color3, seconds: number?)
	if #bannerQueue >= 3 then
		return
	end
	table.insert(bannerQueue, { titleText, sub, color, seconds or 2 })
	if bannerBusy then
		return
	end
	bannerBusy = true
	task.spawn(function()
		while #bannerQueue > 0 do
			local b = table.remove(bannerQueue, 1) :: { any }
			local t = Ui.title(bannerBox, b[1], 60, { TextColor3 = b[3] })
			local d = Ui.title(bannerBox, b[2], 24, { Position = UDim2.fromOffset(0, 68) })
			local s = Ui.new("UIScale", { Scale = 0.3, Parent = t })
			Ui.tween(s, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
			task.wait(b[4])
			Ui.tween(t, 0.2, { TextTransparency = 1 })
			Ui.tween(d, 0.2, { TextTransparency = 1 })
			task.wait(0.2)
			t:Destroy()
			d:Destroy()
		end
		bannerBusy = false
	end)
end

local toasts = Ui.cluster(gui, V2(0, 1), U2(0, 18, 1, -96), V2(360, 200))
Ui.list(Enum.FillDirection.Vertical, 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Bottom).Parent = toasts
function Hud.toast(text: string, color: Color3?)
	local row = Ui.new("TextLabel", { Text = text, TextSize = 18, TextWrapped = true, Size = UDim2.fromOffset(340, 44), BackgroundTransparency = 0.1, BackgroundColor3 = C.Panel, Parent = toasts }, { Ui.corner(10), Ui.stroke(color or C.Sub, 2) })
	task.delay(4, function()
		row:Destroy()
	end)
end

----------------------------------------------------------------------------------------------------
-- Death card and results
----------------------------------------------------------------------------------------------------
local death = Ui.cluster(gui, V2(0.5, 0.5), UDim2.fromScale(0.5, 0.42), V2(480, 170))
death.Visible = false
Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Ink, BackgroundTransparency = 0.2, Parent = death }, { Ui.corner(16), Ui.stroke(C.Red, 3) })
local deathTitle = Ui.title(death, "", 30, { Position = UDim2.fromOffset(0, 18) })
local deathSub = Ui.text(death, "", 20, { Position = UDim2.fromOffset(0, 62), TextColor3 = C.Sub })
local deathTime = Ui.title(death, "", 26, { Position = UDim2.fromOffset(0, 112), TextColor3 = C.Gold })
function Hud.died(info: any)
	deathTitle.Text = if info.By then "TAKEN OUT BY " .. string.upper(info.By) else "YOU WENT DOWN"
	deathSub.Text = if info.Demoted then "Demoted to COLONEL. Climb back up!" elseif info.Rank then Config.Ranks[info.Rank].Name .. (if info.Health then "  -  " .. info.Health .. " health left" else "") else "Watch your step, soldier"
	death.Visible = true
	local ends = os.clock() + info.Seconds
	task.spawn(function()
		while death.Visible and not Gun.Alive and os.clock() < ends + 6 do
			deathTime.Text = "Back in " .. math.max(0, math.ceil(ends - os.clock())) .. "..."
			task.wait(0.1)
		end
		death.Visible = false
	end)
end

local results: Frame? = nil
function Hud.results(info: any)
	if results then
		results:Destroy()
	end
	death.Visible = false
	local won = info.Winner == World.side()
	local color = if info.Winner == "" then C.Sub elseif won then C.Gold else C.Red
	local box = Ui.cluster(gui, V2(0.5, 0.5), UDim2.fromScale(0.5, 0.5), V2(680, 430))
	results = box
	Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Ink, BackgroundTransparency = 0.12, Parent = box }, { Ui.corner(20), Ui.stroke(color, 4) })
	Ui.title(box, if info.Winner == "" then "DRAW" elseif won then "VICTORY!" else "DEFEAT", 64, { Position = UDim2.fromOffset(0, 16), TextColor3 = color })
	Ui.text(box, "You: " .. info.Kills .. " takedowns, " .. info.Captures .. " flags, finished as " .. Config.Ranks[info.Rank].Name, 20, { Position = UDim2.fromOffset(0, 94), TextColor3 = C.Sub })
	Ui.title(box, "+" .. Ui.comma(info.Coins) .. " COINS", 30, { Position = UDim2.fromOffset(0, 124), TextColor3 = C.Gold })
	for i, s in info.Top do
		local card = Ui.new("Frame", { Size = UDim2.fromOffset(204, 150), Position = UDim2.fromOffset(18 + (i - 1) * 220, 180), BackgroundColor3 = C.Card, Parent = box }, { Ui.corner(14), Ui.stroke(Config.Teams[s.Team].Color, 3) })
		Ui.title(card, if i == 1 then "MVP" else "#" .. i, 30, { Position = UDim2.fromOffset(0, 10), TextColor3 = if i == 1 then C.Gold else C.White })
		Ui.text(card, s.Name, 19, { Position = UDim2.fromOffset(0, 52), TextTruncate = Enum.TextTruncate.AtEnd })
		Ui.text(card, Config.Ranks[s.Rank].Name, 16, { Position = UDim2.fromOffset(0, 80), TextColor3 = Config.Ranks[s.Rank].Color })
		Ui.text(card, s.Kills .. " takedowns  " .. s.Captures .. " flags", 16, { Position = UDim2.fromOffset(0, 108), TextColor3 = C.Sub })
	end
	local nextLabel = Ui.title(box, "", 24, { Position = UDim2.fromOffset(0, 372) })
	World.sound(if won then "Win" else "Lose")
	task.spawn(function()
		while results == box and battle:GetAttribute("Phase") == "Results" do
			local left = ((battle:GetAttribute("EndsAt") or 0) :: number) - workspace:GetServerTimeNow()
			nextLabel.Text = "NEXT BATTLE IN " .. math.max(0, math.ceil(left))
			task.wait(0.2)
		end
		if results == box then
			results = nil
		end
		box:Destroy()
	end)
end

----------------------------------------------------------------------------------------------------
-- Phone buttons. The jump button and thumbstick are Roblox's own.
----------------------------------------------------------------------------------------------------
local touchBox = Ui.cluster(gui, V2(1, 1), U2(1, -10, 1, -10), V2(420, 330))
local function touchButton(text: string, x: number, y: number, size: number, action: string, hold: boolean?)
	local b = Ui.new("TextButton", { Text = text, TextSize = 18, FontFace = Ui.Head, AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 0.45, BackgroundColor3 = C.Ink, Parent = touchBox }, { Ui.corner(9999), Ui.stroke(C.White, 2) })
	b.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			Gun.press(action, true)
			if hold then
				local c: RBXScriptConnection
				c = input.Changed:Connect(function()
					if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
						c:Disconnect()
						Gun.press(action, false)
					end
				end)
			end
		end
	end)
end
touchButton("FIRE", 225, 215, 104, "Fire", true)
touchButton("AIM", 340, 120, 80, "Aim", true)
touchButton("RELOAD", 215, 110, 74, "Reload")
touchButton("SLIDE", 120, 285, 74, "Slide")
touchButton("SWAP", 120, 185, 74, "Swap")
local function layoutForInput()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	touchBox.Visible = touch
	-- clear the thumbs' corners
	ammo.Position = if touch then U2(1, -18, 0.42, 0) else U2(1, -18, 1, -18)
	abilityBox.Position = if touch then U2(1, -18, 0.42, -84) else U2(1, -18, 1, -104)
	hp.Position = if touch then U2(0, 18, 0, 64) else U2(0, 18, 1, -18)
	for _, a in abilityUi do
		a.Key = if touch then "!" else a.Key
	end
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layoutForInput)
layoutForInput()

----------------------------------------------------------------------------------------------------
RunService.RenderStepped:Connect(function()
	local left = math.max(0, ((battle:GetAttribute("EndsAt") or 0) :: number) - workspace:GetServerTimeNow())
	clock.Text = ("%d:%02d"):format(left // 60, math.floor(left % 60))
	clock.TextColor3 = if left < 30 then C.Red else C.White

	local char = me.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local health, max = if hum then hum.Health else 0, if hum then hum.MaxHealth else 100
	hpText.Text = tostring(math.ceil(health))
	hpFill.Size = UDim2.fromScale(math.clamp(health / max, 0, 1), 1)
	hpFill.BackgroundColor3 = if health / max < 0.35 then C.Red else C.Green

	local w = Config.Weapons[Gun.WeaponId]
	gunText.Text = w.Name
	if Gun.Slot == "Rocket" then
		ammoText.Text = if os.clock() >= (Gun.Ready.Rocket or 0) then "READY" else tostring(math.ceil(Gun.Ready.Rocket - os.clock()))
	else
		local n = Gun.Ammo[Gun.Slot] or 0
		ammoText.Text = if Gun.Reloading then "..." else n .. " / " .. w.Mag
		ammoText.TextColor3 = if n <= w.Mag * 0.25 then C.Red else C.White
	end

	local rank = (me:GetAttribute("Rank") or 1) :: number
	for id, a in abilityUi do
		local open = rank >= Config.RankIndex[id]
		a.Button.Visible = open
		if open then
			local wait = (Gun.Ready[id] or 0) - os.clock()
			a.Shade.Size = UDim2.fromScale(1, math.clamp(wait / Config.Abilities[id].Cooldown, 0, 1))
			a.Big.Text = if wait > 0 then tostring(math.ceil(wait)) else a.Key
		end
	end

	UserInputService.MouseIconEnabled = Gun.Menu or UserInputService.PreferredInput == Enum.PreferredInput.Touch
	cross.Visible = Gun.Alive and not Gun.Scoped and not Gun.Menu
	scope.Visible = Gun.Scoped
	local cam = workspace.CurrentCamera
	if cam then
		local gap = 5 + math.tan(math.rad(Gun.Spread / 2)) / math.tan(math.rad(cam.FieldOfView / 2)) * cam.ViewportSize.Y / 2
		for i, a in arms do
			a.Visible = not Gun.Aiming
			a.Position = U2(0.5, if i == 1 then -gap - 5 elseif i == 2 then gap + 5 else 0, 0.5, if i == 3 then -gap - 5 elseif i == 4 then gap + 5 else 0)
		end
	end
end)

return Hud
