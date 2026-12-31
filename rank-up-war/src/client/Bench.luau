--!strict
-- The weapon bench: your gun, large, turned by dragging, with a tag for every place something can be fitted. Below it
-- what fits there and what each part gives and takes; beside it the gun's real numbers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.War.Config)
local Guns = require(ReplicatedStorage.War.Guns)
local Rules = require(ReplicatedStorage.War.Rules)
local Ui = require(script.Parent.Ui)
local World = require(script.Parent.World)

local action = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Action") :: RemoteEvent
local C, V2 = Ui.C, Vector2.new
local X = Enum.TextXAlignment

local Bench = {
	Frame = Ui.new("Frame", { Size = UDim2.fromOffset(1180, 456), BackgroundTransparency = 1, Visible = false }) :: Frame,
	Gun = "Rifle", -- the one on the bench
	Side = false, -- that is the sidearm, not the main gun
}

local STUD = 0.28 -- metres
-- Good: 1 more is better, -1 less is better, 0 depends on the fight.
type Row = { Name: string, Of: (any) -> number, Show: string, Good: number }
local ROWS: { Row } = {
	{ Name = "Zoom", Of = function(w) return math.tan(math.rad(Config.Aim.Fov / 2)) / math.tan(math.rad(w.AimFov / 2)) end, Show = "%.1fx", Good = 0 },
	{ Name = "Sights up in", Of = function(w) return w.AimTime end, Show = "%.2f s", Good = -1 },
	{ Name = "Recoil", Of = function(w) return w.Kick end, Show = "%.2f°", Good = -1 },
	{ Name = "Side kick", Of = function(w) return w.Drift end, Show = "%.2f°", Good = -1 },
	{ Name = "Sway", Of = function(w) return w.Breath * 100 end, Show = "%.0f%%", Good = -1 },
	{ Name = "Spread, hip", Of = function(w) return w.Spread end, Show = "%.1f°", Good = -1 },
	{ Name = "Spread, 100 m", Of = function(w) return math.tan(math.rad(w.AimSpread / 2)) * 20000 end, Show = "%.0f cm", Good = -1 },
	{ Name = "Velocity", Of = function(w) return w.Velocity * STUD end, Show = "%.0f m/s", Good = 1 },
	{ Name = "Full force to", Of = function(w) return w.Range * STUD end, Show = "%.0f m", Good = 1 },
	{ Name = "Magazine", Of = function(w) return w.Mag end, Show = "%.0f", Good = 1 },
	{ Name = "Rounds, all", Of = function(w) return w.Mag * (w.Spare + 1) end, Show = "%.0f", Good = 1 },
	{ Name = "Reload", Of = function(w) return w.Reload end, Show = "%.1f s", Good = -1 },
	{ Name = "Your speed", Of = function(w) return w.Weight * 100 end, Show = "%.0f%%", Good = 1 },
	{ Name = "Heard", Of = function(w) return w.Loud * 100 end, Show = "%.0f%%", Good = -1 },
	{ Name = "Muzzle flash", Of = function(w) return w.Flash * 100 end, Show = "%.0f%%", Good = -1 },
}
-- What changes from one gun to the other: "+12%", and whether that is good, bad or neither.
local function change(row: Row, from: any, to: any): (string?, Color3)
	local a, b = row.Of(from), row.Of(to)
	if row.Show:format(a) == row.Show:format(b) and math.abs(b - a) <= math.abs(a) * 0.005 then
		return nil, C.Sub
	end
	local color = if row.Good == 0 then C.Text elseif (b - a) * row.Good > 0 then C.Good else C.Bad
	return if row.Good == 0 or a == 0 or b == 0 then row.Show:format(b) else ("%+.0f%%"):format((b / a - 1) * 100), color
end


local WIDE, HIGH = 850, 300
local slot = "Optic"
local yaw, pitch, wantYaw, wantPitch = 1.35, 0.12, 1.35, 0.12
local middle, wantMiddle, far = Vector3.zero, Vector3.zero, 10
type Tag = { Button: TextButton, Part: TextLabel, Line: Frame, Dot: Frame, At: Vector3, X: number, Stand: number?, Low: boolean }
local tags: { [string]: Tag } = {}
local stage: Frame, view: ViewportFrame?, shown = nil :: any, nil, ""
local shelf: Frame, name: TextLabel, class: TextLabel, versus: TextLabel, swap: TextButton = nil :: any, nil :: any, nil :: any, nil :: any, nil :: any
local cells: { { Value: TextLabel, Change: TextLabel } } = {}
local last: { any } = {} -- what Bench.show was called with
local LOW = { Mag = true, Grip = true, Stock = true, Light = true } -- tags under the gun; the others stand above it

local function build()
	local root = Bench.Frame
	stage = Ui.new("TextButton", { Size = UDim2.fromOffset(WIDE, HIGH), BackgroundColor3 = C.Panel, BackgroundTransparency = 0.25, ClipsDescendants = true, Parent = root }, { Ui.stroke(C.Line) })
	Ui.text(stage, "DRAG TO TURN", 11, { Position = UDim2.new(0, 10, 1, -20), Size = UDim2.fromOffset(120, 14), TextColor3 = C.Sub, ZIndex = 4 })
	shelf = Ui.new("Frame", { Size = UDim2.fromOffset(WIDE, 148), Position = UDim2.fromOffset(0, HIGH + 8), BackgroundTransparency = 1, Parent = root })
	local card = Ui.new("Frame", { Size = UDim2.fromOffset(318, 456), Position = UDim2.fromOffset(WIDE + 10, 0), BackgroundColor3 = C.Panel, BackgroundTransparency = 0.25, Parent = root }, { Ui.stroke(C.Line) })
	name = Ui.text(card, "", 20, { Position = UDim2.fromOffset(12, 8), Size = UDim2.fromOffset(200, 24), FontFace = Ui.Head })
	class = Ui.text(card, "", 13, { Position = UDim2.fromOffset(12, 32), TextColor3 = C.Sub })
	swap = Ui.button(card, "", UDim2.fromOffset(92, 28), false, function()
		Bench.Side = not Bench.Side
		World.sound("Click")
		Bench.show(table.unpack(last))
	end)
	swap.Position, swap.TextSize = UDim2.fromOffset(214, 12), 13
	versus = Ui.text(card, "", 12, { Position = UDim2.fromOffset(12, 58), Size = UDim2.new(1, -24, 0, 16), TextXAlignment = X.Right, TextColor3 = C.Sub })
	for i, row in ROWS do
		local y = 56 + i * 21
		Ui.text(card, row.Name, 14, { Position = UDim2.fromOffset(12, y), Size = UDim2.fromOffset(120, 18), TextColor3 = C.Sub })
		cells[i] = {
			Value = Ui.text(card, "", 15, { Position = UDim2.fromOffset(120, y), Size = UDim2.fromOffset(100, 18), TextXAlignment = X.Right, FontFace = Ui.Head }),
			Change = Ui.text(card, "", 14, { Position = UDim2.fromOffset(226, y), Size = UDim2.fromOffset(80, 18), TextXAlignment = X.Right }),
		}
	end
	local bare = Ui.button(card, "AS ISSUED", UDim2.new(1, -24, 0, 30), false, function()
		World.sound("Click")
		action:FireServer("Setup", { Fit = { Gun = Bench.Gun, Part = "Bare" } })
	end)
	bare.Position, bare.TextSize = UDim2.new(0, 12, 1, -42), 14

	stage.InputBegan:Connect(function(input)
		local touch = input.UserInputType == Enum.UserInputType.Touch
		if not touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		local function point(): Vector2
			return if touch then V2(input.Position.X, input.Position.Y) else UserInputService:GetMouseLocation()
		end
		local from, yaw0, pitch0 = point(), wantYaw, wantPitch
		while input.UserInputState ~= Enum.UserInputState.End and root.Visible do
			local by = point() - from
			wantYaw, wantPitch = yaw0 - by.X * 0.008, math.clamp(pitch0 + by.Y * 0.006, -0.6, 1)
			RunService.RenderStepped:Wait()
		end
	end)
end

local function tagOf(id: string): Tag
	if not tags[id] then
		local b = Ui.new("TextButton", { Size = UDim2.fromOffset(150, 38), AnchorPoint = V2(0.5, 0.5), BackgroundColor3 = C.Ink, BackgroundTransparency = 0.2, ZIndex = 5, Parent = stage }, { Ui.stroke(C.Line) })
		Ui.text(b, string.upper(Config.SlotNames[id]), 11, { Position = UDim2.fromOffset(8, 3), Size = UDim2.new(1, -12, 0, 13), TextColor3 = C.Sub, ZIndex = 5 })
		local line = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), BackgroundColor3 = C.Sub, ZIndex = 3, Parent = stage })
		local dot = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(7, 7), ZIndex = 4, Parent = stage }, { Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		b.Activated:Connect(function()
			slot = id
			wantYaw, wantPitch = if id == "Light" then -1.35 else 1.35, if id == "Laser" or id == "Light" then 0.3 else 0.12
			World.sound("Click")
			Bench.show(table.unpack(last))
		end)
		tags[id] = { Button = b, Part = Ui.text(b, "", 14, { Position = UDim2.fromOffset(8, 16), Size = UDim2.new(1, -12, 0, 18), FontFace = Ui.Head, ZIndex = 5 }), Line = line, Dot = dot, At = Vector3.zero, X = WIDE / 2, Low = LOW[id] == true }
	end
	return tags[id]
end

local function numbers(to: any, from: any, text: string)
	versus.Text = text
	for i, row in ROWS do
		local word, color = change(row, from, to)
		cells[i].Value.Text = row.Show:format(row.Of(to))
		cells[i].Change.Text, cells[i].Change.TextColor3 = word or "", color
	end
end

local function partName(id: string, part: string): string
	return if part ~= "" then Config.Parts[part].Name elseif id == "Mag" or id == "Stock" or id == "Guard" then "As issued" else "Nothing"
end

function Bench.show(kit: Config.Setup, level: number, skin: string)
	last = { kit, level, skin }
	if not stage then
		build()
	end
	local gun = if Bench.Side then kit.Side else kit.Gun
	Bench.Gun = gun
	local build = kit.Builds[gun] or {}
	local code = Rules.code(Config, gun, build, level)
	local now, fit = Rules.weapon(Config, code), Config.Fit[gun]
	if not fit[slot] then
		slot = "Optic"
	end
	name.Text, class.Text = now.Name, now.Class
	swap.Text = if Bench.Side then "MAIN GUN" else "SIDEARM"
	local issued = Rules.weapon(Config, gun)
	numbers(now, issued, "AGAINST HOW IT IS ISSUED")

	if shown ~= code .. skin then
		shown = code .. skin
		if view then
			view:Destroy()
		end
		view = Ui.gun(stage, code, skin, UDim2.fromScale(1, 1), UDim2.new())
		local model = view and view:FindFirstChildOfClass("Model")
		if view and model then
			view.ZIndex = 2;
			(view.CurrentCamera :: Camera).FieldOfView = 10
			local cf, box = model:GetBoundingBox()
			wantMiddle = cf.Position
			far = math.max(math.max(box.X, box.Z) * 0.62 / (WIDE / HIGH), box.Y * 0.95) / math.tan(math.rad(5))
		end
	end
	for id, t in tags do
		local on = fit[id] ~= nil
		t.Button.Visible, t.Line.Visible, t.Dot.Visible = on, on, on
	end
	local points = Guns.points(gun)
	for id in fit do
		local t = tagOf(id)
		t.At = points[id] or Vector3.zero
		t.Part.Text = partName(id, now.Parts[id])
		local color = if id == slot then C.Accent else C.Line;
		(t.Button:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = color
		t.Line.BackgroundColor3, t.Dot.BackgroundColor3 = if id == slot then C.Accent else C.Sub, if id == slot then C.Accent else C.Sub
	end

	shelf:ClearAllChildren()
	Ui.text(shelf, string.upper(Config.SlotNames[slot]), 14, { FontFace = Ui.Head, TextColor3 = C.Accent, Size = UDim2.fromOffset(200, 18) })
	local list = fit[slot]
	local wide = math.min(200, (WIDE - 8 * (#list - 1)) / #list)
	for i, part in list do
		local def = Config.Parts[part]
		local on, open = now.Parts[slot] == part, not def or i == 1 or level >= def.Level
		local tried = table.clone(build)
		tried[slot] = part
		local new = Rules.weapon(Config, (Rules.code(Config, gun, tried, math.huge)))
		local b = Ui.button(shelf, "", UDim2.fromOffset(wide, 128), false, function()
			if on or not open then
				return
			end
			World.sound("Switch")
			action:FireServer("Setup", { Fit = { Gun = gun, Slot = slot, Part = part } })
		end)
		b.Position = UDim2.fromOffset((i - 1) * (wide + 8), 20)
		Ui.text(b, partName(slot, part), 14, { Position = UDim2.fromOffset(8, 5), Size = UDim2.new(1, -12, 0, 18), FontFace = Ui.Head, TextColor3 = if open then C.Text else C.Sub })
		local y = 24
		local function say(text: string, color: Color3)
			Ui.text(b, text, 12, { Position = UDim2.fromOffset(8, y), Size = UDim2.new(1, -12, 0, 14), TextColor3 = color, TextTransparency = if open then 0 else 0.35 })
			y += 14
		end
		if on then
			(b:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = C.Good
			say("ON THE GUN", C.Good)
		elseif not open then
			say("ISSUED AT LEVEL " .. def.Level, C.Accent)
		end
		if part == "Bipod" then
			say(("Lying still: recoil %d%%"):format(Config.Parts.Bipod.Steady * 100), C.Good)
		end
		for _, good in { 1, 0, -1 } do -- what you gain first
			for _, row in ROWS do
				local word, color = change(row, now, new)
				if word and not on and (if color == C.Good then 1 elseif color == C.Bad then -1 else 0) == good and y < 110 then
					say(row.Name .. " " .. word, color)
				end
			end
		end
		if def and def.Seen then
			say("The enemy sees it too", C.Bad)
		end
		b.MouseEnter:Connect(function()
			if not on then
				numbers(new, now, "WITH: " .. string.upper(partName(slot, part)))
			end
		end)
		b.MouseLeave:Connect(function()
			numbers(now, issued, "AGAINST HOW IT IS ISSUED")
		end)
	end
end

RunService.RenderStepped:Connect(function(dt)
	if not (view and Bench.Frame.Visible) then
		return
	end
	local ease = math.min(1, dt * 10)
	yaw += (wantYaw - yaw) * ease
	pitch += (wantPitch - pitch) * ease
	middle = middle:Lerp(wantMiddle, ease)
	local cam = view.CurrentCamera :: Camera
	cam.CFrame = CFrame.new(middle) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(-pitch, 0, 0) * CFrame.new(0, 0, far)
	view.LightDirection = cam.CFrame:VectorToWorldSpace(Vector3.new(0.35, -0.9, -1))
	local rows: { { Tag } } = { {}, {} }
	local tall = math.tan(math.rad(cam.FieldOfView / 2))
	for id, t in tags do
		if t.Button.Visible then
			local p = cam.CFrame:PointToObjectSpace(t.At)
			t.X = WIDE / 2 + p.X / -p.Z / tall * HIGH / 2
			t.Dot.Position = UDim2.fromOffset(t.X, HIGH / 2 - p.Y / -p.Z / tall * HIGH / 2)
			table.insert(rows[if t.Low then 2 else 1], t)
		end
	end
	for low, row in rows do
		table.sort(row, function(a: Tag, b: Tag)
			return a.X < b.X
		end)
		for i, t in row do -- side by side in the order the places have on the gun, so no line crosses another
			local x, y = (i - 0.5) * WIDE / #row, if low == 2 then HIGH - 26 else 26
			local was = t.Stand or x
			x = was + (x - was) * ease
			t.Stand = x
			t.Button.Position = UDim2.fromOffset(x, y)
			local a, b = V2(x, y + (if low == 2 then -19 else 19)), V2(t.X, t.Dot.Position.Y.Offset)
			t.Line.Position, t.Line.Size = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2), UDim2.fromOffset((b - a).Magnitude, 1)
			t.Line.Rotation = math.deg(math.atan2(b.Y - a.Y, b.X - a.X))
		end
	end
end)

return Bench
