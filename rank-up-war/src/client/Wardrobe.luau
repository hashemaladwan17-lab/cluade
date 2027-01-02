--!strict
-- What you wear: your soldier, turned by dragging, with a tag for every place, and beside him what there is for it, each
-- shown on him. Looks only, but for the vest, which is the real one with its real numbers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.War.Config)
local Dress = require(ReplicatedStorage.War.Dress)
local Models = require(ReplicatedStorage.War.Models)
local Rules = require(ReplicatedStorage.War.Rules)
local Ui = require(script.Parent.Ui)
local World = require(script.Parent.World)

local action = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Action") :: RemoteEvent
local C, V2, V = Ui.C, Vector2.new, Vector3.new

local Wardrobe = { Frame = Ui.new("Frame", { Size = UDim2.fromOffset(1180, 456), BackgroundTransparency = 1, Visible = false }) :: Frame }

local WIDE, HIGH, FOV = 610, 456, 20
-- Tag: which side it stands on and how far down. On and Off: the body part it points at, and how far from its middle in
-- halves of its size. Tall: how many studs of him you see. Turn: from the front, in radians.
type Place = { Left: boolean, Row: number, On: string, Off: Vector3, Tall: number, Turn: number }
local PLACES: { [string]: Place } = {
	Head = { Left = true, Row = 1, On = "Head", Off = V(0, 0.9, 0), Tall = 2.6, Turn = 0.35 },
	Eyes = { Left = true, Row = 2, On = "Head", Off = V(0.3, 0.1, -1), Tall = 2, Turn = 0.25 },
	Face = { Left = true, Row = 3, On = "Head", Off = V(0, -0.5, -1), Tall = 2, Turn = 0.25 },
	Gloves = { Left = true, Row = 4, On = "RightHand", Off = V(0.6, 0, 0), Tall = 3.4, Turn = 0.15 },
	Belt = { Left = true, Row = 5, On = "RightUpperLeg", Off = V(0.8, 0.3, 0), Tall = 4.4, Turn = 0.7 },
	Ears = { Left = false, Row = 1, On = "Head", Off = V(-1, 0, 0), Tall = 2.2, Turn = -0.7 },
	Vest = { Left = false, Row = 2, On = "UpperTorso", Off = V(-0.3, 0.1, -0.9), Tall = 4, Turn = -0.3 },
	Uniform = { Left = false, Row = 3, On = "LeftLowerArm", Off = V(-0.8, 0, 0), Tall = 7.4, Turn = -0.3 },
	Back = { Left = false, Row = 4, On = "UpperTorso", Off = V(0, 0, 1), Tall = 4.4, Turn = 2.5 },
	Knees = { Left = false, Row = 5, On = "LeftLowerLeg", Off = V(0, 0.8, -0.8), Tall = 4.4, Turn = -0.35 },
}
local COLUMNS, CARD_W, CARD_H, GAP = 3, 180, 138, 9

local slot = "Head"
local yaw, pitch, wantYaw, wantPitch = 0.35, 0.05, 0.35, 0.05
local middle, tall = V(0, 0, 0), 7.4
local stage: TextButton, view: ViewportFrame, shelf: Frame, title: TextLabel = nil :: any, nil :: any, nil :: any, nil :: any
local model: Model?, shown = nil, ""
type Tag = { Button: TextButton, Item: TextLabel, Line: Frame, Dot: Frame }
local tags: { [string]: Tag } = {}
local last: { any } = {} -- what Wardrobe.show was called with

local function booth(parent: Instance, size: UDim2): ViewportFrame
	local vf = Ui.new("ViewportFrame", { Size = size, BackgroundTransparency = 1, Ambient = Color3.fromRGB(140, 142, 142), LightColor = Color3.fromRGB(255, 246, 230), Parent = parent })
	local cam = Instance.new("Camera")
	cam.FieldOfView = FOV
	cam.Parent = vf
	vf.CurrentCamera = cam
	return vf
end
-- Points a booth at the soldier in it, who looks along -Z.
local function look(vf: ViewportFrame, at: Vector3, high: number, turn: number, up: number)
	local cam = vf.CurrentCamera :: Camera
	cam.CFrame = CFrame.new(at) * CFrame.Angles(0, math.pi + turn, 0) * CFrame.Angles(-up, 0, 0) * CFrame.new(0, 0, high / 2 / math.tan(math.rad(FOV / 2)))
	vf.LightDirection = cam.CFrame:VectorToWorldSpace(V(0.5, -0.8, -1))
end
local function point(of: Model, id: string): Vector3
	local place = PLACES[id]
	local p = of:FindFirstChild(place.On)
	return if p and p:IsA("BasePart") then p.CFrame * (p.Size / 2 * place.Off) else Vector3.zero
end
local function focus(of: Model, id: string): Vector3 -- all of him: he stands on his pivot, a stud into it
	return if id == "Uniform" then V(0, 1.95, 0) else point(of, id) * V(if id == "Gloves" then 0 else 0.4, 1, 0) -- both hands
end
local function stand(vf: ViewportFrame, team: string, fighter: string, wears: Dress.Look, vest: string): Model?
	local m = Dress.figure(team, fighter, wears, vest)
	if m then
		m:PivotTo(CFrame.identity)
		m.Parent = vf
	end
	return m
end

local function build()
	local root = Wardrobe.Frame
	stage = Ui.new("TextButton", { Size = UDim2.fromOffset(WIDE, HIGH), BackgroundColor3 = C.Panel, BackgroundTransparency = 0.25, ClipsDescendants = true, Parent = root }, { Ui.stroke(C.Line) })
	view = booth(stage, UDim2.fromScale(1, 1))
	Ui.text(stage, "DRAG TO TURN", 11, { Position = UDim2.new(0, 10, 1, -20), Size = UDim2.fromOffset(120, 14), TextColor3 = C.Sub, ZIndex = 4 })
	local bare = Ui.button(stage, "ALL AS ISSUED", UDim2.fromOffset(130, 28), false, function()
		World.sound("Click")
		action:FireServer("Look", { Bare = true })
	end)
	bare.Position, bare.TextSize, bare.ZIndex = UDim2.new(1, -140, 1, -36), 13, 5
	title = Ui.text(root, "", 14, { Position = UDim2.fromOffset(WIDE + 12, 0), Size = UDim2.fromOffset(550, 18), FontFace = Ui.Head, TextColor3 = C.Accent })
	shelf = Ui.new("Frame", { Size = UDim2.fromOffset(558, 434), Position = UDim2.fromOffset(WIDE + 12, 22), BackgroundTransparency = 1, Parent = root })
	for id, place in PLACES do
		local b = Ui.new("TextButton", { Size = UDim2.fromOffset(136, 38), Position = UDim2.fromOffset(if place.Left then 10 else WIDE - 146, 14 + (place.Row - 1) * 80), BackgroundColor3 = C.Ink, BackgroundTransparency = 0.2, ZIndex = 5, Parent = stage }, { Ui.stroke(C.Line) })
		Ui.text(b, string.upper(Config.WearNames[id]), 11, { Position = UDim2.fromOffset(8, 3), Size = UDim2.new(1, -12, 0, 13), TextColor3 = C.Sub, ZIndex = 5 })
		b.Activated:Connect(function()
			slot = id
			wantYaw, wantPitch = place.Turn, 0.05
			World.sound("Click")
			Wardrobe.show(table.unpack(last))
		end)
		tags[id] = {
			Button = b,
			Item = Ui.text(b, "", 14, { Position = UDim2.fromOffset(8, 16), Size = UDim2.new(1, -12, 0, 18), FontFace = Ui.Head, ZIndex = 5 }),
			Line = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), BackgroundColor3 = C.Sub, ZIndex = 3, Parent = stage }),
			Dot = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(7, 7), ZIndex = 4, Parent = stage }, { Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }) }),
		}
	end
	Ui.turn(stage, function()
		return wantYaw, wantPitch
	end, function(y, p)
		wantYaw, wantPitch = y, math.clamp(p, -0.35, 0.8)
	end)
end

-- `saved` is the look of the army you are in, `kit` the setup of your fighter.
function Wardrobe.show(team: string, fighter: string, saved: any, kit: Config.Setup, level: number)
	last = { team, fighter, saved, kit, level }
	if not stage then
		build()
	end
	local wears = Rules.look(Config, team, fighter, saved, level, Models.hasWear)
	local parts = { team, fighter, kit.Vest }
	for id in PLACES do
		table.insert(parts, wears[id] or "-")
	end
	local code = table.concat(parts, " ")
	if code ~= shown then
		shown = code
		if model then
			model:Destroy()
		end
		model = stand(view, team, fighter, wears, kit.Vest)
	end
	for id, t in tags do
		t.Item.Text = if id == "Vest" then Config.Vests[kit.Vest].Name elseif wears[id] then Config.Wear[wears[id]].Name else "As issued"
		local color = if id == slot then C.Accent else C.Line;
		(t.Button:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = color
		t.Line.BackgroundColor3, t.Dot.BackgroundColor3 = if id == slot then C.Accent else C.Sub, if id == slot then C.Accent else C.Sub
	end

	shelf:ClearAllChildren()
	local list: { string } = { "" }
	if slot == "Vest" then
		list = Config.VestOrder
	elseif not (slot == "Back" and Config.Fighters[fighter].Heals) then
		for _, id in Config.WearOrder[slot] do
			local item = Config.Wear[id]
			if (item.Army or team) == team and Models.hasWear(team, item) then
				table.insert(list, id)
			end
		end
	end
	title.Text = string.upper(Config.WearNames[slot]) .. (if slot == "Vest" then ": THE ONE CHOICE HERE THAT COUNTS IN A FIGHT" elseif #list > 1 then ": LOOKS ONLY, FOR ALL YOUR FIGHTERS OF THIS ARMY" elseif slot == "Back" then ": THE MEDIC KEEPS THE MEDICAL PACK, SO THE WOUNDED CAN FIND YOU" else ": NOTHING TO CHOOSE FROM YET")
	for i, id in list do
		local vest = slot == "Vest"
		local item = Config.Wear[id]
		local on = if vest then kit.Vest == id else (wears[slot] or "") == id
		local open = vest or id == "" or level >= item.Level
		local b = Ui.button(shelf, "", UDim2.fromOffset(CARD_W, CARD_H), false, function()
			if on or not open then
				return
			end
			World.sound("Switch")
			if vest then
				action:FireServer("Setup", { Vest = id })
			else
				action:FireServer("Look", { Slot = slot, Item = id })
			end
		end)
		b.Position, b.ClipsDescendants = UDim2.fromOffset((i - 1) % COLUMNS * (CARD_W + GAP), (i - 1) // COLUMNS * (CARD_H + GAP)), true
		local tried = table.clone(wears)
		tried[slot] = if vest or id == "" then nil else id
		local vf = booth(b, UDim2.new(1, 0, 1, -40))
		local m = stand(vf, team, fighter, tried, if vest then id else kit.Vest)
		if m then
			look(vf, focus(m, slot), PLACES[slot].Tall * (if slot == "Uniform" then 1 else 0.85), PLACES[slot].Turn, 0.05)
		end
		if not open then
			vf.ImageTransparency = 0.45
		end
		Ui.text(b, if vest then Config.Vests[id].Name elseif id == "" then "As issued" else item.Name, 14, { Position = UDim2.new(0, 8, 1, -38), Size = UDim2.new(1, -12, 0, 18), FontFace = Ui.Head, TextColor3 = if open then C.Text else C.Sub })
		local note, color = "", C.Sub
		if vest then
			note = Ui.vest(id)
		elseif not open then
			note, color = "ISSUED AT LEVEL " .. item.Level, C.Accent
		elseif id == "" then
			note = "How your army sends you out"
		end
		if on then
			(b:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = C.Good
			note, color = if vest then note else "WORN", C.Good
		end
		Ui.text(b, note, 12, { Position = UDim2.new(0, 8, 1, -20), Size = UDim2.new(1, -12, 0, 14), TextColor3 = color })
	end
end

RunService.RenderStepped:Connect(function(dt)
	local m = model
	if not (Wardrobe.Frame.Visible and m) then
		return
	end
	local ease = math.min(1, dt * 8)
	yaw += (wantYaw - yaw) * ease
	pitch += (wantPitch - pitch) * ease
	middle = middle:Lerp(focus(m, slot), ease)
	tall += (PLACES[slot].Tall - tall) * ease
	look(view, middle, tall, yaw, pitch)
	local cam = view.CurrentCamera :: Camera
	local k = math.tan(math.rad(FOV / 2))
	for id, t in tags do
		local p = cam.CFrame:PointToObjectSpace(point(m, id))
		local to = V2(WIDE / 2 + p.X / -p.Z / k * HIGH / 2, HIGH / 2 - p.Y / -p.Z / k * HIGH / 2)
		local seen = to.X > 0 and to.X < WIDE and to.Y > 0 and to.Y < HIGH
		t.Line.Visible, t.Dot.Visible = seen, seen
		if seen then
			local at = t.Button.Position
			local from = V2(at.X.Offset + (if PLACES[id].Left then 136 else 0), at.Y.Offset + 19)
			t.Dot.Position = UDim2.fromOffset(to.X, to.Y)
			t.Line.Position, t.Line.Size = UDim2.fromOffset((from.X + to.X) / 2, (from.Y + to.Y) / 2), UDim2.fromOffset((to - from).Magnitude, 1)
			t.Line.Rotation = math.deg(math.atan2(to.Y - from.Y, to.X - from.X))
		end
	end
end)

return Wardrobe
