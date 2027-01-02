--!strict
-- In the field: the front and its sectors, a compass, the map, what you carry, and who killed whom.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.War.Config)
local Rules = require(ReplicatedStorage.War.Rules)
local Chart = require(script.Parent.Chart)
local Gun = require(script.Parent.Gun)
local Sky = require(script.Parent.Sky)
local Squad = require(script.Parent.Squad)
local Ui = require(script.Parent.Ui)
local World = require(script.Parent.World)

local me = Players.LocalPlayer
local battle = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Battle")
local combat = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Combat") :: RemoteEvent
local field = workspace:WaitForChild("Soldiers")
local C, V2 = Ui.C, Vector2.new
local X = Enum.TextXAlignment

local Hud = {}
local playerGui = me:WaitForChild("PlayerGui")
-- What belongs to a spot in the world or to the middle of the view goes by the whole screen. What lies along the edges
-- keeps clear of the notch of a phone.
local gui = Ui.new("ScreenGui", { Name = "WarHud", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.None, DisplayOrder = 2, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = playerGui })
local field2d = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = gui }) -- only while deployed
local edges = Ui.new("ScreenGui", { Name = "WarEdges", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 3, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false, Parent = playerGui })
local always = Ui.new("ScreenGui", { Name = "WarNotes", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 8, Parent = playerGui })

local calls = Ui.new("ScreenGui", { Name = "WarCalls", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 3, Parent = playerGui }) -- feed and headlines: never over a menu

local teamColor = Ui.team
local function num(name: string): number
	return (battle:GetAttribute(name) or 0) :: number
end

----------------------------------------------------------------------------------------------------
-- Wounds, scope
----------------------------------------------------------------------------------------------------
-- Darkening edges made of four gradients: no image needed.
local wounds: { Frame } = {}
for i, side in { { UDim2.fromScale(0, 0), UDim2.fromScale(0.3, 1), 0 }, { UDim2.fromScale(0.7, 0), UDim2.fromScale(0.3, 1), 180 }, { UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.34), 90 }, { UDim2.fromScale(0, 0.66), UDim2.fromScale(1, 0.34), 270 } } do
	wounds[i] = Ui.new("Frame", { Position = side[1], Size = side[2], BackgroundColor3 = Color3.fromRGB(38, 6, 4), BackgroundTransparency = 1, Parent = field2d }, { Ui.new("UIGradient", { Rotation = side[3], Transparency = NumberSequence.new(0, 1) }) })
end
local pain = 0

local scope = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = field2d })
local lines: { [string]: { Frame } } = { Scope = {}, Prism = {} } -- what is drawn on the glass of each
local function hair(kind: string, props: { [string]: any }): Frame
	props.AnchorPoint, props.BackgroundColor3 = V2(0.5, 0.5), props.BackgroundColor3 or Color3.new()
	local f = Ui.new("Frame", props)
	table.insert(lines[kind], f)
	return f
end
local glass = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.92, 0.92), SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundTransparency = 1, Parent = scope }, { Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }), Ui.new("UIStroke", { Color = Color3.new(), Thickness = 1400 }) })
for _, l in { { 0.5, 0.25 }, { 0.5, 0.75 }, { 0.25, 0.5 }, { 0.75, 0.5 } } do
	local tall = l[1] == 0.5
	hair("Scope", { Position = UDim2.fromScale(l[1], l[2]), Size = if tall then UDim2.new(0, 1, 0.49, 0) else UDim2.new(0.49, 0, 0, 1), Parent = glass })
end
for i = 1, 4 do -- holdover marks
	hair("Scope", { Position = UDim2.fromScale(0.5, 0.5 + i * 0.05), Size = UDim2.fromOffset(16 - i * 2, 1), Parent = glass })
	hair("Prism", { Position = UDim2.fromScale(0.5, 0.52 + i * 0.03), Size = UDim2.fromOffset(20 - i * 3, 2), Parent = glass })
end
for _, x in { -1, 1 } do -- the prism has a red arrow whose tip is the point of aim, and is open to the sides
	hair("Prism", { Position = UDim2.new(0.5, x * 5, 0.5, 6), Size = UDim2.fromOffset(15, 3), Rotation = x * 52, BackgroundColor3 = Color3.fromRGB(255, 52, 36), Parent = glass })
	hair("Prism", { Position = UDim2.fromScale(0.5 + x * 0.29, 0.5), Size = UDim2.new(0.34, 0, 0, 2), Parent = glass })
end
hair("Prism", { Position = UDim2.fromScale(0.5, 0.79), Size = UDim2.new(0, 2, 0.32, 0), Parent = glass })
for _, l in { { 0.5, 0.11 }, { 0.5, 0.89 }, { 0.11, 0.5 }, { 0.89, 0.5 } } do -- thick posts lead the eye in
	local tall = l[1] == 0.5
	hair("Scope", { Position = UDim2.fromScale(l[1], l[2]), Size = if tall then UDim2.new(0, 5, 0.22, 0) else UDim2.new(0.22, 0, 0, 5), Parent = glass })
end
-- A lit dot marks where the round goes: alone in a scope, inside a ring in a red-dot sight.
local RED = Color3.fromRGB(255, 52, 36)
local function lit(parent: Instance): Frame
	return Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = RED, BorderSizePixel = 0, Parent = parent }, { Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
end
table.insert(lines.Scope, lit(glass))
local reticle = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.03, 0.03), SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundTransparency = 1, Visible = false, Parent = field2d }, { Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }), Ui.new("UIStroke", { Color = RED, Thickness = 1.5, Transparency = 0.25 }) })
lit(reticle)
local wideRing = reticle:FindFirstChildOfClass("UIStroke") :: UIStroke
local drawn = ""
local function lookThrough(optic: string) -- the glass you are looking through
	if drawn == optic then
		return
	end
	drawn = optic
	for kind, list in lines do
		for _, f in list do
			f.Visible = (kind == "Prism") == (optic == "Prism")
		end
	end
	-- a holographic sight has a wide ring round its dot, a red dot a small one
	reticle.Size = UDim2.fromScale(if optic == "Holo" then 0.085 else 0.03, if optic == "Holo" then 0.085 else 0.03)
	wideRing.Thickness = if optic == "Holo" then 2.5 else 1.5
end

----------------------------------------------------------------------------------------------------
-- Top: the hour, how much of the valley each army holds, the sectors, a compass, and what is happening to the ground you stand on
----------------------------------------------------------------------------------------------------
local FADE = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0), NumberSequenceKeypoint.new(0.8, 0), NumberSequenceKeypoint.new(1, 1) })
local function plate(parent: Instance, size: Vector2, y: number, clear: number): Frame -- a dark strip that fades out at both ends
	return Ui.new("Frame", { Size = UDim2.fromOffset(size.X, size.Y), AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), BackgroundColor3 = C.Ink, BackgroundTransparency = clear, Parent = parent }, { Ui.new("UIGradient", { Transparency = FADE }) })
end
local top = Ui.cluster(edges, V2(0.5, 0), UDim2.new(0.5, 0, 0, 6), V2(520, 150))
plate(top, V2(500, 28), 0, 0.35)
local clock = Ui.text(top, "", 17, { Position = UDim2.fromOffset(0, 3), TextXAlignment = X.Center, FontFace = Ui.Head })
local tallies: { [string]: { Text: TextLabel, Bar: Frame } } = {}
for team, left in { Red = true, Blue = false } :: { [string]: boolean } do
	local text = Ui.text(top, Config.Teams[team].Name, 13, { Position = UDim2.fromOffset(if left then 70 else 350, 1), Size = UDim2.fromOffset(100, 25), TextXAlignment = if left then X.Right else X.Left, TextColor3 = Ui.team(team), FontFace = Ui.Head })
	local line = Ui.new("Frame", { Size = UDim2.fromOffset(48, 2), AnchorPoint = V2(if left then 1 else 0, 0.5), Position = UDim2.fromOffset(if left then 228 else 292, 14), BackgroundColor3 = C.Line, Parent = top })
	tallies[team] = { Text = text, Bar = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), AnchorPoint = V2(if left then 1 else 0, 0), Position = UDim2.fromScale(if left then 1 else 0, 0), BackgroundColor3 = Ui.team(team), Parent = line }) }
end
local signs: { { Sign: Ui.Sign, Bar: Frame, Fill: Frame } } = {}
local pointers: { Ui.Sign } = {} -- the same sectors on the compass
local strip = Ui.new("Frame", { Size = UDim2.fromOffset(420, 38), Position = UDim2.fromOffset(50, 60), BackgroundTransparency = 1, ClipsDescendants = true, Parent = top })
for i = 1, #Config.Sectors do
	local sign = Ui.sign(top, Ui.letter(i), 22)
	sign.Frame.Position = UDim2.fromOffset(260 + (i - (#Config.Sectors + 1) / 2) * 32, 41)
	local bar = Ui.new("Frame", { Size = UDim2.fromOffset(20, 2), AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 1, 2), BackgroundColor3 = C.Line, Parent = sign.Frame })
	signs[i] = { Sign = sign, Bar = bar, Fill = Ui.new("Frame", { Size = UDim2.fromScale(0, 1), Parent = bar }) }
	pointers[i] = Ui.sign(strip, Ui.letter(i), 14)
end
local marks: { { Label: TextLabel, Deg: number } } = {}
for deg = 0, 345, 15 do
	local names: { [number]: string } = { [0] = "N", [45] = "NE", [90] = "E", [135] = "SE", [180] = "S", [225] = "SW", [270] = "W", [315] = "NW" }
	local label = Ui.text(strip, names[deg] or "|", if names[deg] then 14 else 7, { Size = UDim2.fromOffset(40, 16), AnchorPoint = V2(0.5, 0), TextXAlignment = X.Center, TextColor3 = if names[deg] then C.Text else C.Sub, FontFace = Ui.Head })
	table.insert(marks, { Label = label, Deg = deg })
end
local bearing = Ui.text(strip, "", 12, { Position = UDim2.fromOffset(0, 20), TextXAlignment = X.Center, FontFace = Ui.Head })
local zone = plate(top, V2(300, 40), 104, 0.3)
local zoneName = Ui.text(zone, "", 17, { Position = UDim2.fromOffset(0, 0), TextXAlignment = X.Center, FontFace = Ui.Head })
local zoneText = Ui.text(zone, "", 12, { Position = UDim2.fromOffset(0, 20), TextXAlignment = X.Center })
local zoneBar = Ui.new("Frame", { Size = UDim2.fromOffset(160, 2), AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 1, -2), BackgroundColor3 = C.Line, Parent = zone })
local zoneFill = Ui.new("Frame", { Size = UDim2.fromScale(0, 1), Parent = zoneBar })

----------------------------------------------------------------------------------------------------
-- Bottom left: what you carry. Bottom centre: condition. Top right: the map. M: the big map.
----------------------------------------------------------------------------------------------------
local ammo = Ui.cluster(edges, V2(0, 1), UDim2.new(0, 8, 1, -8), V2(250, 260))
local rack = Ui.new("Frame", { Size = UDim2.new(0, 126, 1, 0), BackgroundTransparency = 1, Parent = ammo }, { Ui.list(Enum.FillDirection.Vertical, 4, nil, Enum.VerticalAlignment.Bottom) })
type Row = { Frame: Frame, Name: TextLabel, Count: TextLabel, Edge: UIStroke, Gun: ViewportFrame?, Shown: string }
local rows: { Row } = {}
for i = 1, 5 do
	local edge = Ui.stroke(C.Line)
	local frame = Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 30), LayoutOrder = i, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.3, Parent = rack }, { edge })
	local key = Ui.text(frame, tostring(i), 12, { Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(6, 7), TextXAlignment = X.Center, FontFace = Ui.Head, ZIndex = 2 })
	Ui.stroke(C.Sub).Parent = key
	rows[i] = {
		Frame = frame,
		Name = Ui.text(frame, "", 12, { AnchorPoint = V2(0, 1), FontFace = Ui.Head, ZIndex = 2 }),
		Count = Ui.text(frame, "", 13, { AnchorPoint = V2(1, 1), Position = UDim2.new(1, -7, 1, -6), TextXAlignment = X.Right, FontFace = Ui.Head, ZIndex = 2 }),
		Edge = edge,
		Gun = nil,
		Shown = "",
	}
end
local fire = Ui.new("Frame", { Size = UDim2.fromOffset(108, 48), AnchorPoint = V2(0, 1), Position = UDim2.new(0, 134, 1, 0), BackgroundColor3 = C.Ink, BackgroundTransparency = 0.3, Parent = ammo })
local fireEdge = Ui.new("Frame", { Size = UDim2.new(0, 2, 1, 0), Parent = fire })
local mode = Ui.text(fire, "", 11, { Position = UDim2.fromOffset(10, 3), TextColor3 = C.Sub })
local mag = Ui.text(fire, "", 25, { Position = UDim2.fromOffset(10, 15), FontFace = Ui.Head })
local spare = Ui.text(fire, "", 14, { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, -10, 0, 18), TextXAlignment = X.Right, TextColor3 = C.Sub, FontFace = Ui.Head })
local cond = Ui.cluster(edges, V2(0.5, 1), UDim2.new(0.5, 0, 1, -8), V2(260, 60))
local state = Ui.text(cond, "", 15, { FontFace = Ui.Head, TextXAlignment = X.Center })
local breathText = Ui.text(cond, "STAMINA", 10, { Position = UDim2.fromOffset(0, 34), TextColor3 = C.Sub })
local breathBar = Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 2), Position = UDim2.fromOffset(0, 50), BackgroundColor3 = C.Text, Parent = cond })
local safe = Ui.cluster(edges, V2(0.5, 0), UDim2.fromScale(0.5, 0.78), V2(260, 26))
plate(safe, V2(260, 24), 0, 0.35)
local safeText = Ui.text(safe, "", 14, { TextXAlignment = X.Center, FontFace = Ui.Head, Position = UDim2.fromOffset(0, 2) })

local corner = Ui.cluster(edges, V2(1, 0), UDim2.new(1, -8, 0, 8), V2(176, 176), 0.62)
local small = Chart.new(corner, V2(176, 176), 0.42, true)
local facing = Ui.text(small.Frame, "", 11, { Position = UDim2.new(0, 6, 1, -17), ZIndex = 6, TextStrokeTransparency = 0.3 })
local sheetGui = Ui.new("ScreenGui", { Name = "WarMap", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 4, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false, Parent = playerGui })
local large = Chart.new(Ui.cluster(sheetGui, V2(0.5, 0.5), UDim2.fromScale(0.5, 0.52), V2(930, 620)), V2(930, 620), 0.645, false)
local supplies = Ui.text(large.Frame, "", 15, { Position = UDim2.fromOffset(12, 8), FontFace = Ui.Head, ZIndex = 6, TextStrokeTransparency = 0.3 })
-- Without keys the map opens with a tap on the small one and closes with a tap beside it.
local away = Ui.new("TextButton", { Size = UDim2.fromScale(1, 1), ZIndex = 0, Selectable = false, Parent = sheetGui })
local function spread(on: boolean)
	sheetGui.Enabled = on and Gun.Alive and not Gun.Reading
	Gun.Used.Map = true
	away.Visible = Ui.input() == "Touch" -- a mouse goes on shooting
	World.sound("Click")
end
away.Activated:Connect(function()
	spread(false)
end)
Ui.new("TextButton", { Size = UDim2.fromScale(1, 1), ZIndex = 8, Selectable = false, Parent = corner }).Activated:Connect(function()
	spread(true)
end)
-- The leader of a squad picks its objective on the field map; only he has the mouse there. A ring is round the one it has.
local orders = Ui.text(large.Frame, "", 15, { Position = UDim2.new(0, 12, 1, -26), FontFace = Ui.Head, ZIndex = 6, TextStrokeTransparency = 0.3 })
local picks: { { Button: TextButton, Ring: UIStroke } } = {}
for i in Config.Sectors do
	local b = Ui.new("TextButton", { Size = UDim2.fromOffset(46, 46), AnchorPoint = V2(0.5, 0.5), ZIndex = 7, Parent = large.Frame })
	local ring = Ui.stroke(C.Good, 2)
	Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = b }, { Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }), ring })
	b.Activated:Connect(function()
		if Squad.leads() then
			combat:FireServer("Goal", i)
			World.sound("Click")
		end
	end)
	picks[i] = { Button = b, Ring = ring }
end
local function plan()
	local _, goal = Squad.goal()
	local leads = Squad.leads()
	for i, p in picks do
		p.Button.Position, p.Button.Modal = large.Signs[i].Sign.Frame.Position, leads
		p.Ring.Enabled = i == goal
	end
	orders.Text = Config.Squads[Squad.mine()] .. ":  " .. Squad.goalText() .. (if leads then (if Ui.input() == "Touch" then "      TAP" elseif Ui.input() == "Pad" then "      PICK" else "      CLICK") .. " A SECTOR TO CHANGE IT" else "")
end
UserInputService.InputBegan:Connect(function(input, taken)
	if not taken and (input.KeyCode == Enum.KeyCode.M or input.KeyCode == Enum.KeyCode.ButtonSelect) then
		spread(not sheetGui.Enabled)
	end
end)
sheetGui:GetPropertyChangedSignal("Enabled"):Connect(function()
	local _, goal = Squad.goal()
	Ui.focus(if sheetGui.Enabled and Squad.leads() then sheetGui else nil, picks[math.max(1, goal)].Button)
end)

----------------------------------------------------------------------------------------------------
-- Objective markers, friendly names, hit tick
----------------------------------------------------------------------------------------------------
local goals: { { Sign: Ui.Sign, Text: TextLabel } } = {} -- one per sector
for i = 1, #Config.Sectors do
	local sign = Ui.sign(field2d, Ui.letter(i), 22)
	goals[i] = { Sign = sign, Text = Ui.text(sign.Frame, "", 12, { AnchorPoint = V2(0.5, 0), Size = UDim2.fromOffset(80, 16), Position = UDim2.fromScale(0.5, 1), TextXAlignment = X.Center }) }
end
local friend = Ui.text(field2d, "", 14, { Size = UDim2.fromOffset(200, 18), AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 40), TextXAlignment = X.Center, TextColor3 = Color3.fromRGB(150, 176, 196) })
local tick = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1, Rotation = 45, Visible = false, Parent = field2d })
for _, p in { { 0.5, 0, 0 }, { 0.5, 1, 1 }, { 0, 0.5, 2 }, { 1, 0.5, 3 } } do
	Ui.new("Frame", { AnchorPoint = V2(p[1], p[2]), Position = UDim2.fromScale(p[1], p[2]), Size = if p[3] < 2 then UDim2.fromOffset(2, 7) else UDim2.fromOffset(7, 2), BackgroundColor3 = C.Text, Parent = tick })
end
local tickUntil = 0
function Hud.struck(info: any)
	tickUntil = os.clock() + (if info.Kill then 0.4 else 0.2)
	for _, f in tick:GetChildren() do
		if f:IsA("Frame") then
			f.BackgroundColor3 = if info.Kill then Color3.fromRGB(196, 84, 68) else C.Text
		end
	end
	World.sound("Hit", nil, if info.Kill then 0.7 else 1.1)
end

----------------------------------------------------------------------------------------------------
-- Where fire is coming from
----------------------------------------------------------------------------------------------------
-- A short bar around the middle of the view, on the side where something is. `where` is nil while it need not be seen.
local function toward(color: Color3, where: () -> Vector3?): (Frame, () -> ())
	local holder = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(280, 280), BackgroundTransparency = 1, Visible = false, Parent = field2d })
	local mark = Ui.new("Frame", { AnchorPoint = V2(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(70, 3), BackgroundColor3 = color, Parent = holder }, { Ui.new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }) })
	local conn = RunService.RenderStepped:Connect(function()
		local cam, from = workspace.CurrentCamera, where()
		holder.Visible = from ~= nil
		if from then
			local at = cam.CFrame:PointToObjectSpace(from)
			holder.Rotation = math.deg(math.atan2(at.X, -at.Z))
		end
	end)
	return mark, function()
		conn:Disconnect()
		holder:Destroy()
	end
end
function Hud.hurt(from: Vector3, amount: number)
	pain = math.min(1, pain + amount / 45)
	World.jolt(0.35)
	local mark, stop = toward(Color3.fromRGB(176, 56, 44), function()
		return from
	end)
	Ui.tween(mark, 1.3, { BackgroundTransparency = 1 })
	task.delay(1.3, stop)
end
-- A live grenade of the enemy's lands near you: run from it, or put a wall in between.
field.ChildAdded:Connect(function(thing)
	local side = thing:GetAttribute("Side")
	if thing.Name == "Frag" and thing:IsA("BasePart") and side ~= "" and side ~= me:GetAttribute("Side") then
		local word: TextLabel
		local mark, stop = toward(C.Accent, function()
			if word then
				word.Rotation = -(word.Parent :: Frame).Rotation -- upright
			end
			return if (thing.Position - workspace.CurrentCamera.CFrame.Position).Magnitude < Config.Frag.Radius * 1.2 then thing.Position else nil
		end)
		word = Ui.text(mark.Parent, "GRENADE", 13, { AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 0, 0, -20), Size = UDim2.fromOffset(90, 16), TextColor3 = C.Accent, TextXAlignment = X.Center })
		thing.AncestryChanged:Once(function()
			stop()
		end)
	end
end)

----------------------------------------------------------------------------------------------------
-- Kill feed (top right), pay (under the centre), notices (left)
----------------------------------------------------------------------------------------------------
local feed = Ui.cluster(calls, V2(1, 0), UDim2.new(1, -8, 0, 192), V2(460, 170))
Ui.list(Enum.FillDirection.Vertical, 4, Enum.HorizontalAlignment.Right).Parent = feed
local n = 0
local function hex(c: Color3): string
	return "#" .. c:ToHex()
end
local function clean(s: string): string
	return (s:gsub("[<>&]", ""))
end
function Hud.kill(k: any)
	n += 1
	local w = Config.Weapons[k.Weapon]
	local how = (if w then w.Name elseif k.Weapon == "Drone" then "FPV drone" elseif k.Weapon == "Shell" then "Artillery" elseif Config.Shells[k.Weapon] then "Tank gun" elseif k.Weapon == "Rocket" then "Rocket" elseif k.Weapon == "Charge" then "Demolition charge" elseif k.Weapon == "Mine" then "Mine" elseif Config.Vehicles[k.Weapon] then "Run over" elseif k.Weapon == "Bullet" then "Vehicle shot up" elseif k.Weapon == "Crash" then "Shot down" else "Grenade") .. (if k.Metres > 60 then "  " .. k.Metres .. " m" else "")
	local who = ('<font color="%s">%s</font>'):format(hex(teamColor(k.Team)), clean(k.Who))
	local text = if k.By then ('<font color="%s">%s</font>  <font color="%s">%s</font>%s  %s'):format(hex(teamColor(k.ByTeam)), clean(k.By), hex(C.Accent), how, if k.Head then ('  <font color="%s">HEADSHOT</font>'):format(hex(C.Bad)) else "", who) else who .. " was killed in action"
	local label = Ui.text(feed, text, 14, { RichText = true, Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = n, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.35, FontFace = Ui.Head })
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), Parent = label })
	if k.By == me.Name or k.Who == me.Name then -- about you
		Ui.stroke(teamColor(k.ByTeam)).Parent = label
	end
	task.delay(7, function()
		Ui.tween(label, 0.5, { TextTransparency = 1, TextStrokeTransparency = 1, BackgroundTransparency = 1 })
		task.wait(0.5)
		label:Destroy()
	end)
	local lines: { TextLabel } = {}
	for _, c in feed:GetChildren() do
		if c:IsA("TextLabel") then
			table.insert(lines, c)
		end
	end
	if #lines > 6 then
		table.sort(lines, function(a: TextLabel, b: TextLabel)
			return a.LayoutOrder < b.LayoutOrder
		end)
		lines[1]:Destroy()
	end
end

local pay = Ui.cluster(calls, V2(0.5, 0), UDim2.fromScale(0.5, 0.62), V2(400, 80))
Ui.list(Enum.FillDirection.Vertical, 0).Parent = pay
function Hud.pay(text: string, coins: number)
	n += 1
	local label = Ui.text(pay, text .. "   +" .. coins, 15, { TextXAlignment = X.Center, LayoutOrder = -n })
	task.delay(1.6, function()
		Ui.tween(label, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 })
		task.wait(0.4)
		label:Destroy()
	end)
end

local notes = Ui.cluster(always, V2(0, 0), UDim2.new(0, 28, 0.28, 0), V2(420, 160))
Ui.list(Enum.FillDirection.Vertical, 6).Parent = notes
function Hud.note(text: string, color: Color3?, seconds: number?) -- seconds: longer than usual, for several lines
	n += 1
	local label = Ui.text(notes, Ui.keys(text), 16, { LayoutOrder = n, TextColor3 = color or C.Text, Size = UDim2.fromOffset(420, 22), TextWrapped = seconds ~= nil, AutomaticSize = if seconds then Enum.AutomaticSize.Y else Enum.AutomaticSize.None })
	task.delay(seconds or 5, function()
		Ui.tween(label, 0.5, { TextTransparency = 1, TextStrokeTransparency = 1 })
		task.wait(0.5)
		label:Destroy()
	end)
end

-- A banner in the colour of the army it is about, for sectors changing hands and the end of a battle.
local head = Ui.cluster(calls, V2(0.5, 0), UDim2.new(0.5, 0, 0.2, 14), V2(620, 58))
local cloth = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = head }, { Ui.new("UIGradient", { Transparency = FADE }) })
local h1 = Ui.text(head, "", 24, { Position = UDim2.fromOffset(0, 4), TextXAlignment = X.Center, FontFace = Ui.Head, TextTransparency = 1, TextStrokeTransparency = 1 })
local h2 = Ui.text(head, "", 14, { Position = UDim2.fromOffset(0, 34), TextXAlignment = X.Center, TextTransparency = 1, TextStrokeTransparency = 1 })
local shown = 0
function Squad.note(text: string)
	Hud.note(text, C.Bad)
end
function Hud.headline(a: string, b: string, seconds: number, team: string?)
	if not Gun.Alive then
		Hud.note(a .. ".  " .. b)
		return
	end
	shown += 1
	local mine = shown
	h1.Text, h2.Text = a, b
	cloth.BackgroundColor3 = if team then teamColor(team):Lerp(C.Ink, 0.45) else C.Ink
	Ui.tween(cloth, 0.3, { BackgroundTransparency = 0.25 })
	for _, l in { h1, h2 } do
		Ui.tween(l, 0.3, { TextTransparency = 0, TextStrokeTransparency = 0.75 })
	end
	task.delay(seconds, function()
		if shown == mine then
			Ui.tween(cloth, 0.6, { BackgroundTransparency = 1 })
			for _, l in { h1, h2 } do
				Ui.tween(l, 0.6, { TextTransparency = 1, TextStrokeTransparency = 1 })
			end
		end
	end)
end

-- On deploying: who you are, where and when, and what is to be done, a letter at a time.
local brief = Ui.cluster(calls, V2(0, 1), UDim2.new(0, 8, 1, -8), V2(720, 142)) -- above the count of rounds, beside the weapons
local briefLines = { Ui.text(brief, "", 20, { Position = UDim2.fromOffset(136, 0), FontFace = Ui.Head }), Ui.text(brief, "", 15, { Position = UDim2.fromOffset(136, 27) }), Ui.text(brief, "", 15, { Position = UDim2.fromOffset(136, 48), TextColor3 = C.Accent, FontFace = Ui.Head }) }
local briefed = 0
function Hud.briefing()
	briefed += 1
	local mine, until_ = briefed, os.clock() + 4
	while not Gun.Alive and os.clock() < until_ do -- the order to appear comes before the body does
		task.wait(0.1)
	end
	local here = if me.Character and me.Character.PrimaryPart then me.Character.PrimaryPart.Position else World.eye()
	local place, far = "VARNA VALLEY", 190 ^ 2
	if math.abs(here.X) > Config.World.HalfX then
		place = "THE AIRFIELD BEHIND THE HILLS"
	else
		for _, s in Config.Sectors do
			local d = (here.X - s.X) ^ 2 + (here.Z - s.Z) ^ 2
			if d < far then
				place, far = (if d < Config.Match.CaptureRadius ^ 2 then "" else "NEAR ") .. s.Name, d
			end
		end
	end
	local board = me:FindFirstChild("leaderstats")
	local rank = board and board:FindFirstChild("Rank") :: StringValue?
	local squad, goal = Config.Squads[Squad.mine()], Squad.goalText()
	local texts = {
		place .. ", " .. Sky.text(),
		("%s %s, %s, %s squad"):format(if rank then rank.Value else "", me.DisplayName, string.lower(Config.Fighters[Gun.Fighter].Name), squad:sub(1, 1) .. squad:sub(2):lower()),
		if goal ~= "" then "ORDERS: " .. goal else "ORDERS: FIGHT FOR " .. Config.Sectors[num("Active")].Name,
	}
	for i, l in briefLines do
		l.Text, l.MaxVisibleGraphemes, l.TextTransparency, l.TextStrokeTransparency = texts[i], 0, 0, 0.75
	end
	for _, l in briefLines do
		for shown = 2, #l.Text + 1, 2 do
			if briefed ~= mine then
				return
			end
			l.MaxVisibleGraphemes = shown
			task.wait(0.03)
		end
		l.MaxVisibleGraphemes = -1
	end
	task.wait(4.5)
	for _, l in briefLines do
		if briefed == mine then
			Ui.tween(l, 0.8, { TextTransparency = 1, TextStrokeTransparency = 1 })
		end
	end
end

-- On a phone both lower corners belong to the thumbs, and what you carry stands on the buttons under the right one.
Ui.fit(function(phone)
	rack.Visible = not phone
	fire.Position = UDim2.new(0, if phone then 142 else 134, 1, 0)
	ammo.AnchorPoint, ammo.Position = V2(if phone then 1 else 0, 1), if phone then UDim2.new(0.5, -102, 1, -8) else UDim2.new(0, 8, 1, -8)
	feed.Position = if phone then UDim2.new(1, -126, 0, 78) else UDim2.new(1, -8, 0, 192)
	head.Position = UDim2.new(0.5, 0, 0.2, if phone then 40 else 14)
	brief.Position = if phone then UDim2.new(0, -86, 1, -46) else UDim2.new(0, 8, 1, -8)
end)

----------------------------------------------------------------------------------------------------
function Hud.sectorPoint(i: number): Vector3
	local s = Config.Sectors[i]
	return Vector3.new(s.X, ((battle:GetAttribute("Y" .. i) or 10) :: number) + 20, s.Z)
end
-- The open sector you are standing in.
local function standing(at: Vector3): number?
	for i, z in Config.Sectors do
		if battle:GetAttribute("Live" .. i) and (at.X - z.X) ^ 2 + (at.Z - z.Z) ^ 2 < Config.Match.CaptureRadius ^ 2 then
			return i
		end
	end
	return nil
end
local function owners(): { string }
	local list = {}
	for i in Config.Sectors do
		list[i] = (battle:GetAttribute("Owner" .. i) or "") :: string
	end
	return list
end
function Hud.held(team: string): number -- sectors
	return Rules.held(owners(), team)
end

-- The five things you carry, the gun in your hands drawn large.
local function carry()
	local gadget = Config.Gadgets[Gun.Kit]
	for i, row in rows do
		local slot = Gun.Slots[i]
		local held = i == Gun.Slot
		local count = if slot then nil elseif i == 3 then Gun.Frags elseif i == 4 then Gun.Bandages else Gun.Gadget
		row.Frame.Visible = i < 5 or gadget.Count > 0
		row.Frame.Size = UDim2.new(1, 0, 0, if held then 78 else 30)
		row.Edge.Color = if held then teamColor(World.side()) else C.Line
		row.Name.Text = string.upper(if slot then Config.Weapons[slot.Id].Name elseif i == 3 then "Grenade" elseif i == 4 then "Bandage" else gadget.Name)
		row.Name.Position = if held then UDim2.new(0, 8, 1, -4) else UDim2.new(0, 29, 1, -7)
		row.Name.TextTransparency = if count == 0 then 0.6 else 0
		row.Count.Text = if count then tostring(count) else ""
		if slot then
			local skin = (me:GetAttribute("Skin") :: string?) or "Standard"
			if row.Shown ~= slot.Code .. skin then
				if row.Gun then
					row.Gun:Destroy()
				end
				row.Shown = slot.Code .. skin
				row.Gun = Ui.gun(row.Frame, slot.Code, skin, UDim2.new(1, -10, 1, -22), UDim2.fromOffset(5, 8))
			end
			if row.Gun then
				row.Gun.Visible = held
			end
		end
	end
end

-- A vehicle of your army that you walk round and look at: what shape it is in.
local function machine(eye: Vector3, look: Vector3): string
	for _, v in (workspace:WaitForChild("Vehicles") :: Instance):GetChildren() do
		local hull, spec = (v :: Model).PrimaryPart, Config.Vehicles[(v:GetAttribute("Kind") or "") :: string]
		local d = if hull then hull.Position - eye else Vector3.zero
		if hull and spec and not spec.Fixed and v:GetAttribute("Side") == World.side() and d.Magnitude < 45 and d.Unit:Dot(look) > 1 - 0.0025 * (45 - d.Magnitude) - 0.02 then
			local health, out = (v:GetAttribute("Health") or 1) :: number, {}
			if health <= 0 then
				continue
			end
			for part in spec.Parts do
				local left = v:GetAttribute(part)
				if type(left) == "number" and left < 1 then
					table.insert(out, string.lower(Config.Breaks[part]) .. (if left <= 0 then " broken" else " damaged"))
				end
			end
			table.sort(out)
			local checked = ((v:GetAttribute("Checked") or 0) :: number) - workspace:GetServerTimeNow()
			return ("%s, armour %d%%%s"):format(spec.Name, math.ceil(health * 100), if #out > 0 then ", " .. table.concat(out, ", ") elseif checked > 0 then ", inspected" else ", everything works")
		end
	end
	return ""
end

-- A diamond in your own colour over every teammate, nothing over an enemy; the name when you look at them. Ten times a
-- second will do: it goes through every soldier there is.
local looked = 0
local function friends(cam: Camera, look: Vector3)
	if os.clock() < looked + 0.1 then
		return
	end
	looked = os.clock()
	local nameText = ""
	for _, m in field:GetChildren() do
		if m ~= me.Character and m:GetAttribute("Team") == World.side() then
			local head = m:FindFirstChild("Head") :: BasePart?
			local h = m:FindFirstChildOfClass("Humanoid")
			local mark = head and head:FindFirstChild("Friend")
			if head and h and h.Health <= 0 then
				local down = m:GetAttribute("Down")
				if mark and (not down or mark:GetAttribute("Down") == nil) then
					mark:Destroy()
				end
				if down and not (mark and mark:GetAttribute("Down")) then -- a cross: this one can still be saved
					local cross = Ui.new("BillboardGui", { Name = "Friend", Size = UDim2.fromOffset(22, 22), StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 260, Parent = head })
					cross:SetAttribute("Down", true)
					for _, size in { UDim2.fromOffset(16, 5), UDim2.fromOffset(5, 16) } do
						Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = size, BackgroundColor3 = C.Bad, Parent = cross })
					end
				end
			elseif head then
				if mark and mark:GetAttribute("Down") then -- back on their feet
					mark:Destroy()
					mark = nil
				end
				if not mark then
					Ui.new("BillboardGui", { Name = "Friend", Size = UDim2.fromOffset(18, 18), StudsOffsetWorldSpace = Vector3.new(0, 2.3, 0), AlwaysOnTop = true, LightInfluence = 0, Parent = head }, {
						Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(10, 10), Rotation = 45, BackgroundColor3 = if m:GetAttribute("Squad") == (me:GetAttribute("Squad") or 1) then C.Good else teamColor(World.side()) }, { Ui.stroke(C.Ink, 1.5) }),
					})
				end
				local d = head.Position - cam.CFrame.Position
				if d.Magnitude < 160 and d.Unit:Dot(look) > 0.998 - 0.4 / d.Magnitude ^ 1.2 then
					local is = Config.Fighters[(m:GetAttribute("Fighter") or "") :: string]
					nameText = m.Name .. (if m:GetAttribute("Squad") == Config.Guard.Squad then ", gate guard" elseif is then ", " .. string.lower(is.Name) else "")
				end
			end
		end
	end
	friend.Text = if nameText == "" and not Gun.Flying then machine(cam.CFrame.Position, look) else nameText
end

RunService.RenderStepped:Connect(function(dt)
	local cam = workspace.CurrentCamera
	local open = not Gun.Alive or Gun.Reading
	field2d.Visible, calls.Enabled = not open and Gun.Flying ~= "Drone", not open
	edges.Enabled = field2d.Visible
	ammo.Visible, cond.Visible = not Gun.Flying, not Gun.Flying
	notes.AnchorPoint, notes.Position = V2(if open then 0.5 else 0, 0), if open then (if Ui.phone() then UDim2.new(0.5, 0, 0, 34) else UDim2.fromScale(0.5, 0.87)) elseif Ui.phone() then UDim2.fromOffset(12, 164) else UDim2.new(0, 28, 0.28, 0) -- in the menu between its two lowest buttons
	sheetGui.Enabled = sheetGui.Enabled and not open
	corner.Visible = not sheetGui.Enabled
	if not (Gun.Alive and cam) then
		pain = 0
		return
	end
	local humanoid = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
	local health = if humanoid then humanoid.Health / humanoid.MaxHealth else 1
	pain = math.max(0, pain - dt * 0.6)
	for _, w in wounds do
		w.BackgroundTransparency = 1 - math.clamp((1 - health) * 0.6 + pain * 0.45 + World.Pressed * 0.3, 0, 0.9)
	end
	scope.Visible, reticle.Visible = Gun.Scoped, Gun.Dot
	if Gun.Scoped or Gun.Dot then
		lookThrough(Gun.weapon().Parts.Optic)
	end
	tick.Visible = os.clock() < tickUntil

	-- the war
	local side = World.side()
	clock.Text = Sky.clock()
	for team, t in tallies do
		t.Bar.Size = UDim2.fromScale(Hud.held(team) / #Config.Sectors, 1)
	end
	supplies.Text = "SUPPLIES " .. num("Stock" .. side)

	-- compass: north is -Z
	local look = cam.CFrame.LookVector
	local heading = math.deg(math.atan2(look.X, -look.Z)) % 360
	local function offset(deg: number): number
		return ((deg - heading + 540) % 360 - 180) * 3
	end
	for _, m in marks do
		local x = offset(m.Deg)
		m.Label.Position = UDim2.new(0.5, x, 0, if m.Label.Text ~= "|" then 0 else 4)
		m.Label.TextTransparency = math.clamp(math.abs(x) / 210, 0, 1)
	end
	bearing.Text = ("%03d"):format(heading)
	facing.Text = ({ "N", "NE", "E", "SE", "S", "SW", "W", "NW" })[(heading + 22.5) // 45 % 8 + 1] .. (" %03d"):format(heading)

	local eye = cam.CFrame.Position
	local onStrip: { Vector2 }, onScreen: { Vector2 } = {}, {}
	for i, g in goals do
		local owner, live, hot = battle:GetAttribute("Owner" .. i), battle:GetAttribute("Live" .. i) == true, battle:GetAttribute("Hot" .. i) == true
		local p = num("Progress" .. i)
		Ui.paint(signs[i].Sign, owner, hot)
		signs[i].Sign.Frame.Size = UDim2.fromOffset(if live then 22 else 15, if live then 22 else 15)
		signs[i].Bar.Visible = live and math.abs(p) < 1 and p ~= 0
		signs[i].Fill.Size = UDim2.fromScale(math.abs(p), 1)
		signs[i].Fill.BackgroundColor3 = teamColor(if p < 0 then "Red" else "Blue")
		local spot = Hud.sectorPoint(i)
		local to = spot - eye
		local x = offset(math.deg(math.atan2(to.X, -to.Z)) % 360)
		pointers[i].Frame.Visible = live
		if live then
			x = math.clamp(x, -200, 200)
			x = Ui.apart(onStrip, V2(x, 0), V2(22, 1), V2(if x > 0 then -22 else 22, 0)).X
		end
		pointers[i].Frame.Position = UDim2.new(0.5, x, 0, 28)
		Ui.paint(pointers[i], owner, hot)
		local flat = (to * Vector3.new(1, 0, 1)).Magnitude
		local screen, on = cam:WorldToViewportPoint(spot)
		g.Sign.Frame.Visible = on and live and flat > Config.Match.CaptureRadius and not Gun.Scoped and Gun.Aim < 0.5
		if g.Sign.Frame.Visible then -- the ones behind go on top
			local free = Ui.apart(onScreen, V2(screen.X, screen.Y), V2(44, 38), V2(0, -38))
			g.Sign.Frame.Position = UDim2.fromOffset(free.X, free.Y)
		end
		g.Text.Text = math.floor(flat * 0.28) .. " M"
		Ui.paint(g.Sign, owner, hot)
	end

	-- the ground you stand on
	local here = if me.Character and me.Character.PrimaryPart then me.Character.PrimaryPart.Position else eye
	local i = standing(here)
	zone.Visible = i ~= nil
	if i then
		local sign = if side == "Red" then -1 else 1
		local p, push = num("Progress" .. i) * sign, num("Push" .. i) * sign
		local opens = num("Opens") - workspace:GetServerTimeNow()
		local letter = Ui.letter(i)
		if opens > 0 then
			zoneName.Text, zoneText.Text = "GET READY AT " .. letter, ("CAPTURING STARTS IN %d S"):format(math.ceil(opens))
		elseif p >= 1 and push >= 0 then
			zoneName.Text, zoneText.Text = "HOLDING " .. letter, "THE POINT IS YOURS"
		elseif push > 0 then
			local owner = owners()
			zoneName.Text = (if owner[i] == side then "DEFENDING " else "CAPTURING ") .. letter
			zoneText.Text = ("STAY IN THE ZONE  ~%d S"):format(math.ceil((1 - p) * Rules.captureTime(Config.War, owner, i, side) / push))
		elseif push < 0 then
			zoneName.Text, zoneText.Text = "LOSING " .. letter, "MORE OF THEM THAN OF YOU"
		else
			zoneName.Text, zoneText.Text = "CONTESTED " .. letter, "CLEAR THE ENEMY OUT"
		end
		zoneName.TextColor3 = if push < 0 then C.Bad else teamColor(side)
		zoneFill.Size = UDim2.fromScale((p + 1) / 2, 1)
		zoneFill.BackgroundColor3 = teamColor(side)
	end
	Chart.update(small)
	if sheetGui.Enabled then
		Chart.update(large)
		plan()
	end

	friends(cam, look)

	local slot, w = Gun.Slots[Gun.Slot], Gun.weapon()
	if slot and w then
		carry()
		fireEdge.BackgroundColor3 = teamColor(side)
		mode.Text = if Gun.auto() then "AUTO" else w.Works or "SEMI"
		mag.Text = if Gun.Busy and Gun.Busy.Kind == "Reload" then "--" else tostring(slot.Mag)
		mag.TextColor3 = if slot.Mag <= w.Mag * 0.2 then C.Bad else C.Text
		spare.Text = "/ " .. slot.Spare
	end
	local left = ((me.Character and me.Character:GetAttribute("SafeUntil") or 0) :: number) - workspace:GetServerTimeNow()
	safe.Visible = Gun.Quiet and left > 0
	safeText.Text = "SPAWN PROTECTION " .. math.ceil(left)
	local patient = Gun.patient()
	state.Text = if patient and not Gun.Busy then Ui.keys("<Bandage> TO TREAT ") .. string.upper(patient.Name) elseif Gun.Busy and Gun.Busy.Kind == "Bandage" then "BANDAGING" elseif health > 0.75 then "" elseif Gun.Bandages > 0 then (if health > 0.4 then "WOUNDED" else "BADLY WOUNDED") .. (if Ui.input() == "Touch" then "" else Ui.keys("   <Bandage> TO BANDAGE")) else "WOUNDED"
	state.TextColor3 = if health > 0.4 then C.Text else C.Bad
	breathBar.Size = UDim2.new(Gun.Stamina, 0, 0, 2)
	breathBar.Visible, breathText.Visible = Gun.Stamina < 0.99, Gun.Stamina < 0.99
end)

return Hud
