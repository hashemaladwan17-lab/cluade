--!strict
-- In the field: a compass, the state of the front, your magazine, and very little else.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.War.Config)
local Gun = require(script.Parent.Gun)
local Ui = require(script.Parent.Ui)
local World = require(script.Parent.World)

local me = Players.LocalPlayer
local battle = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Battle")
local field = workspace:WaitForChild("Soldiers")
local C, V2 = Ui.C, Vector2.new
local X = Enum.TextXAlignment

local Hud = {}
local playerGui = me:WaitForChild("PlayerGui")
local gui = Ui.new("ScreenGui", { Name = "WarHud", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 2, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = playerGui })
local field2d = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = gui }) -- only while deployed
local always = Ui.new("ScreenGui", { Name = "WarNotes", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 8, Parent = playerGui })

local calls = Ui.new("ScreenGui", { Name = "WarCalls", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 3, Parent = playerGui }) -- feed and headlines: never over a menu

local function teamColor(team: any): Color3
	local t = Config.Teams[team or ""]
	return if t then t.Color else C.Sub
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
local glass = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.92, 0.92), SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundTransparency = 1, Parent = scope }, { Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }), Ui.new("UIStroke", { Color = Color3.new(), Thickness = 1400 }) })
for _, l in { { 0.5, 0.25 }, { 0.5, 0.75 }, { 0.25, 0.5 }, { 0.75, 0.5 } } do
	local tall = l[1] == 0.5
	Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(l[1], l[2]), Size = if tall then UDim2.new(0, 1, 0.49, 0) else UDim2.new(0.49, 0, 0, 1), BackgroundColor3 = Color3.new(), Parent = glass })
end
for i = 1, 4 do -- holdover marks
	Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5 + i * 0.05), Size = UDim2.fromOffset(16 - i * 2, 1), BackgroundColor3 = Color3.new(), Parent = glass })
end

----------------------------------------------------------------------------------------------------
-- Top: compass and the front line
----------------------------------------------------------------------------------------------------
local top = Ui.cluster(field2d, V2(0.5, 0), UDim2.new(0.5, 0, 0, 14), V2(520, 92))
local strip = Ui.new("Frame", { Size = UDim2.fromOffset(420, 22), Position = UDim2.fromOffset(50, 0), BackgroundTransparency = 1, ClipsDescendants = true, Parent = top })
local marks: { { Label: TextLabel, Deg: number } } = {}
for deg = 0, 345, 15 do
	local names: { [number]: string } = { [0] = "N", [45] = "NE", [90] = "E", [135] = "SE", [180] = "S", [225] = "SW", [270] = "W", [315] = "NW" }
	local label = Ui.text(strip, names[deg] or tostring(deg), if names[deg] then 17 else 12, { Size = UDim2.fromOffset(40, 22), AnchorPoint = V2(0.5, 0), TextXAlignment = X.Center, TextColor3 = if names[deg] then C.Text else C.Sub, FontFace = Ui.Head })
	table.insert(marks, { Label = label, Deg = deg })
end
local goalMark = Ui.new("Frame", { Size = UDim2.fromOffset(2, 8), AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), BackgroundColor3 = C.Accent, Parent = strip })
Ui.new("Frame", { Size = UDim2.fromOffset(1, 5), AnchorPoint = V2(0.5, 0), Position = UDim2.fromOffset(260, 24), BackgroundColor3 = C.Text, Parent = top })
local pips: { Frame } = {}
for i = 1, #Config.Sectors do
	pips[i] = Ui.new("Frame", { Size = UDim2.fromOffset(44, 4), Position = UDim2.fromOffset(140 + (i - 1) * 49, 34), BackgroundColor3 = C.Sub, Parent = top })
end
local sectorName = Ui.text(top, "", 16, { Position = UDim2.fromOffset(0, 42), TextXAlignment = X.Center, FontFace = Ui.Head })
local bar = Ui.new("Frame", { Size = UDim2.fromOffset(160, 2), Position = UDim2.fromOffset(180, 66), BackgroundColor3 = C.Ink, BackgroundTransparency = 0.4, Parent = top })
local fill = Ui.new("Frame", { Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = C.Sub, Parent = bar })
local clock = Ui.text(top, "", 14, { Position = UDim2.fromOffset(0, 70), TextXAlignment = X.Center, TextColor3 = C.Sub })

----------------------------------------------------------------------------------------------------
-- Bottom right: weapon. Bottom left: condition.
----------------------------------------------------------------------------------------------------
local ammo = Ui.cluster(field2d, V2(1, 1), UDim2.new(1, -28, 1, -24), V2(260, 84))
local mag = Ui.text(ammo, "", 40, { TextXAlignment = X.Right, FontFace = Ui.Head })
local gunName = Ui.text(ammo, "", 15, { Position = UDim2.fromOffset(0, 44), TextXAlignment = X.Right, TextColor3 = C.Sub })
local kit = Ui.text(ammo, "", 14, { Position = UDim2.fromOffset(0, 62), TextXAlignment = X.Right, TextColor3 = C.Sub })
local cond = Ui.cluster(field2d, V2(0, 1), UDim2.new(0, 28, 1, -24), V2(260, 46))
local state = Ui.text(cond, "", 16, { FontFace = Ui.Head })
local breathBar = Ui.new("Frame", { Size = UDim2.fromOffset(140, 2), Position = UDim2.fromOffset(0, 28), BackgroundColor3 = C.Text, BackgroundTransparency = 0.35, Parent = cond })

----------------------------------------------------------------------------------------------------
-- Objective marker, friendly names, hit tick
----------------------------------------------------------------------------------------------------
local goals: { { Frame: Frame, Text: TextLabel, Stroke: UIStroke } } = {} -- one per sector
for i = 1, #Config.Sectors do
	local frame = Ui.new("Frame", { Size = UDim2.fromOffset(120, 40), AnchorPoint = V2(0.5, 0.5), BackgroundTransparency = 1, Visible = false, Parent = field2d })
	local line = Ui.stroke(C.Accent, 1.5)
	Ui.new("Frame", { Size = UDim2.fromOffset(8, 8), Rotation = 45, AnchorPoint = V2(0.5, 0), Position = UDim2.fromScale(0.5, 0), BackgroundTransparency = 1, Parent = frame }, { line })
	goals[i] = { Frame = frame, Text = Ui.text(frame, "", 13, { Position = UDim2.fromOffset(0, 16), TextXAlignment = X.Center, TextColor3 = C.Accent }), Stroke = line }
end
local friend = Ui.text(field2d, "", 14, { Size = UDim2.fromOffset(200, 18), AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 40), TextXAlignment = X.Center, TextColor3 = Color3.fromRGB(150, 176, 196) })
local tick = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1, Rotation = 45, Visible = false, Parent = field2d })
for _, p in { { 0.5, 0, 0 }, { 0.5, 1, 1 }, { 0, 0.5, 2 }, { 1, 0.5, 3 } } do
	Ui.new("Frame", { AnchorPoint = V2(p[1], p[2]), Position = UDim2.fromScale(p[1], p[2]), Size = if p[3] < 2 then UDim2.fromOffset(1, 6) else UDim2.fromOffset(6, 1), BackgroundColor3 = C.Text, Parent = tick })
end
local tickUntil = 0
function Hud.struck(info: any)
	tickUntil = os.clock() + (if info.Kill then 0.32 else 0.12)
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
function Hud.hurt(from: Vector3, amount: number)
	pain = math.min(1, pain + amount / 45)
	World.Shake = math.max(World.Shake, 0.35)
	local holder = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(280, 280), BackgroundTransparency = 1, Parent = field2d })
	local mark = Ui.new("Frame", { AnchorPoint = V2(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(70, 3), BackgroundColor3 = Color3.fromRGB(176, 56, 44), Parent = holder }, { Ui.new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }) })
	Ui.tween(mark, 1.3, { BackgroundTransparency = 1 })
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if not cam or not holder.Parent then
			conn:Disconnect()
			return
		end
		local at = cam.CFrame:PointToObjectSpace(from)
		holder.Rotation = math.deg(math.atan2(at.X, -at.Z))
	end)
	task.delay(1.3, function()
		conn:Disconnect()
		holder:Destroy()
	end)
end

----------------------------------------------------------------------------------------------------
-- Kill feed (top right), pay (under the centre), notices (left)
----------------------------------------------------------------------------------------------------
local feed = Ui.cluster(calls, V2(1, 0), UDim2.new(1, -24, 0, 18), V2(460, 150))
Ui.list(Enum.FillDirection.Vertical, 2, Enum.HorizontalAlignment.Right).Parent = feed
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
	local how = (if w then w.Name elseif k.Weapon == "Drone" then "FPV drone" elseif k.Weapon == "Shell" then "Artillery" elseif k.Weapon == "Cannon" then "Tank gun" elseif k.Weapon == "Rocket" then "Rocket" elseif k.Weapon == "Tank" then "Run over" else "Grenade") .. (if k.Head then ", headshot" else "") .. (if k.Metres > 60 then ", " .. k.Metres .. " m" else "")
	local who = ('<font color="%s">%s</font>'):format(hex(teamColor(k.Team)), clean(k.Who))
	local text = if k.By then ('<font color="%s">%s</font>  <font color="%s">%s</font>  %s'):format(hex(teamColor(k.ByTeam)), clean(k.By), hex(C.Sub), how, who) else who .. " was killed in action"
	local label = Ui.text(feed, text, 14, { RichText = true, TextXAlignment = X.Right, LayoutOrder = n })
	task.delay(5, function()
		Ui.tween(label, 0.5, { TextTransparency = 1, TextStrokeTransparency = 1 })
		task.wait(0.5)
		label:Destroy()
	end)
	local rows: { TextLabel } = {}
	for _, c in feed:GetChildren() do
		if c:IsA("TextLabel") then
			table.insert(rows, c)
		end
	end
	if #rows > 6 then
		table.sort(rows, function(a: TextLabel, b: TextLabel)
			return a.LayoutOrder < b.LayoutOrder
		end)
		rows[1]:Destroy()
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
function Hud.note(text: string, color: Color3?)
	n += 1
	local label = Ui.text(notes, text, 16, { LayoutOrder = n, TextColor3 = color or C.Text, Size = UDim2.fromOffset(420, 22) })
	task.delay(5, function()
		Ui.tween(label, 0.5, { TextTransparency = 1, TextStrokeTransparency = 1 })
		task.wait(0.5)
		label:Destroy()
	end)
end

-- Two quiet lines in the upper middle, for the front moving and the end of a battle.
local head = Ui.cluster(calls, V2(0.5, 0), UDim2.fromScale(0.5, 0.2), V2(900, 90))
local h1 = Ui.text(head, "", 34, { TextXAlignment = X.Center, FontFace = Ui.Head, TextTransparency = 1, TextStrokeTransparency = 1 })
local h2 = Ui.text(head, "", 18, { Position = UDim2.fromOffset(0, 42), TextXAlignment = X.Center, TextTransparency = 1, TextStrokeTransparency = 1 })
local shown = 0
function Hud.headline(a: string, b: string, seconds: number)
	if not Gun.Alive then
		Hud.note(a .. ".  " .. b)
		return
	end
	shown += 1
	local mine = shown
	h1.Text, h2.Text = a, b
	for _, l in { h1, h2 } do
		Ui.tween(l, 0.3, { TextTransparency = 0, TextStrokeTransparency = 0.75 })
	end
	task.delay(seconds, function()
		if shown == mine then
			for _, l in { h1, h2 } do
				Ui.tween(l, 0.6, { TextTransparency = 1, TextStrokeTransparency = 1 })
			end
		end
	end)
end

----------------------------------------------------------------------------------------------------
function Hud.sectorPoint(i: number): Vector3
	local s = Config.Sectors[i]
	local focus = workspace:FindFirstChild("Focus") :: BasePart?
	return Vector3.new(s.X, if focus then focus.Position.Y - 25 else 30, s.Z)
end
-- The sector to show: the one being fought over, or with several open, the nearest.
function Hud.active(): number
	local best, bestAt = (battle:GetAttribute("Active") or 3) :: number, math.huge
	if battle:GetAttribute("Mode") == "Points" and Gun.Alive then
		local eye = World.eye()
		for i in Config.Sectors do
			local d = (Hud.sectorPoint(i) - eye).Magnitude
			if battle:GetAttribute("Live" .. i) and d < bestAt then
				best, bestAt = i, d
			end
		end
	end
	return best
end
function Hud.clock(): string
	local left = math.max(0, ((battle:GetAttribute("EndsAt") or 0) :: number) - workspace:GetServerTimeNow())
	return ("%d:%02d"):format(left // 60, left % 60)
end
function Hud.pipColors(list: { Frame })
	for i, p in list do
		local on = battle:GetAttribute("Live" .. i)
		p.BackgroundColor3 = teamColor(battle:GetAttribute("Owner" .. i))
		p.BackgroundTransparency = if on then 0 else 0.5
		p.Size = UDim2.fromOffset(p.Size.X.Offset, if on then 6 else 3)
	end
end

RunService.RenderStepped:Connect(function(dt)
	local cam = workspace.CurrentCamera
	field2d.Visible, calls.Enabled = Gun.Alive and Gun.Flying ~= "Drone", Gun.Alive
	ammo.Visible, cond.Visible = not Gun.Flying, not Gun.Flying
	notes.Position = UDim2.new(0, 28, if Gun.Alive then 0.28 else 0.74, 0)
	if not (Gun.Alive and cam) then
		pain = 0
		return
	end
	local humanoid = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
	local health = if humanoid then humanoid.Health / humanoid.MaxHealth else 1
	pain = math.max(0, pain - dt * 0.6)
	for _, w in wounds do
		w.BackgroundTransparency = 1 - math.clamp((1 - health) * 0.6 + pain * 0.45, 0, 0.9)
	end
	scope.Visible = Gun.Scoped
	tick.Visible = os.clock() < tickUntil

	-- compass: north is -Z
	local look = cam.CFrame.LookVector
	local heading = math.deg(math.atan2(look.X, -look.Z)) % 360
	local function offset(deg: number): number
		return ((deg - heading + 540) % 360 - 180) * 3.6
	end
	for _, m in marks do
		local x = offset(m.Deg)
		m.Label.Position = UDim2.new(0.5, x, 0, 0)
		m.Label.TextTransparency = math.clamp(math.abs(x) / 210, 0, 1)
	end
	local active = Hud.active()
	local at = Hud.sectorPoint(active)
	local to = at - cam.CFrame.Position
	goalMark.Position = UDim2.new(0.5, math.clamp(offset(math.deg(math.atan2(to.X, -to.Z)) % 360), -208, 208), 1, 0)
	Hud.pipColors(pips)
	sectorName.Text = Config.Sectors[active].Name
	local ours, theirs = World.side(), if World.side() == "Red" then "Blue" else "Red"
	local goalScore = Config.Modes[(battle:GetAttribute("Mode") or "Frontline") :: string].Goal
	clock.Text = if goalScore > 0 then ("US %d     %s     THEM %d"):format((battle:GetAttribute("Score" .. ours) or 0) :: number, Hud.clock(), (battle:GetAttribute("Score" .. theirs) or 0) :: number) else Hud.clock()
	local side = if World.side() == "Red" then -1 else 1
	local p = ((battle:GetAttribute("Progress" .. active) or 0) :: number) * side
	fill.Size = UDim2.fromScale((p + 1) / 2, 1)
	fill.BackgroundColor3 = if p >= 0 then teamColor(World.side()) else teamColor(if World.side() == "Red" then "Blue" else "Red")

	for i, g in goals do
		local spot = Hud.sectorPoint(i)
		local flat = ((spot - cam.CFrame.Position) * Vector3.new(1, 0, 1)).Magnitude
		local screen, on = cam:WorldToViewportPoint(spot)
		g.Frame.Visible = on and battle:GetAttribute("Live" .. i) == true and flat > Config.Match.CaptureRadius and not Gun.Scoped and Gun.Aim < 0.5
		g.Frame.Position = UDim2.fromOffset(screen.X, screen.Y)
		g.Text.Text = math.floor(flat * 0.28) .. " m"
		local holder = battle:GetAttribute("Owner" .. i)
		local color = if goalScore > 0 and holder and holder ~= "" then teamColor(holder) else C.Accent
		g.Text.TextColor3, g.Stroke.Color = color, color
	end

	-- a diamond in your own colour over every teammate, nothing over an enemy; the name when you look at them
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
				if not mark then
					Ui.new("BillboardGui", { Name = "Friend", Size = UDim2.fromOffset(18, 18), StudsOffsetWorldSpace = Vector3.new(0, 2.3, 0), AlwaysOnTop = true, LightInfluence = 0, Parent = head }, {
						Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(10, 10), Rotation = 45, BackgroundColor3 = teamColor(World.side()) }, { Ui.stroke(C.Ink, 1.5) }),
					})
				end
				local d = head.Position - cam.CFrame.Position
				if d.Magnitude < 160 and d.Unit:Dot(look) > 0.998 - 0.4 / d.Magnitude ^ 1.2 then
					nameText = m.Name
				end
			end
		end
	end
	friend.Text = nameText

	local slot, w = Gun.Slots[Gun.Slot], Gun.weapon()
	if slot and w then
		mag.Text = if Gun.Busy and Gun.Busy.Kind == "Reload" then "--" else tostring(slot.Mag)
		mag.TextColor3 = if slot.Mag <= w.Mag * 0.2 then C.Bad else C.Text
		gunName.Text = w.Name .. "   " .. slot.Spare
		kit.Text = "Grenades " .. Gun.Frags .. "   Bandages " .. Gun.Bandages
		local gadget = Config.Fighters[Gun.Slots[1].Id].Gadget
		if gadget then
			kit.Text ..= "   T  " .. Config.Gadgets[gadget].Name .. " " .. Gun.Gadget
		end
	end
	local patient = Gun.patient()
	state.Text = if patient and not Gun.Busy then "H TO TREAT " .. string.upper(patient.Name) elseif Gun.Busy and Gun.Busy.Kind == "Bandage" then "BANDAGING" elseif health > 0.75 then "" elseif Gun.Bandages > 0 then (if health > 0.4 then "WOUNDED" else "BADLY WOUNDED") .. "   H TO BANDAGE" else "WOUNDED"
	state.TextColor3 = if health > 0.4 then C.Text else C.Bad
	breathBar.Size = UDim2.fromOffset(140 * Gun.Stamina, 2)
	breathBar.Visible = Gun.Stamina < 0.99
end)

return Hud
