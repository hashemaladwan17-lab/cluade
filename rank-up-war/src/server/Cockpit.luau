--!strict
-- The inside of the helicopter. The model from the asset file has a hull, a floor and a bench; everything a pilot or a
-- door gunner has in front of him is built here: the instruments, the sticks, the seats, and the guns on their arms.
-- Spots are studs at the size of the game, as seen from the ground under the middle of the hull: x right, -z forward.
local Config = require(game:GetService("ReplicatedStorage").War.Config)

local V, C, M, rgb = Vector3.new, CFrame.new, Enum.Material, Color3.fromRGB
local DARK, FRAME, CLOTH, WEB, METAL = rgb(30, 31, 30), rgb(62, 65, 60), rgb(70, 74, 56), rgb(104, 98, 74), rgb(84, 86, 82)
local TUBE = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder lies along X; this stands it up

local Cockpit = {
	Gun = { X = 4.4, Y = 6.85, Z = -10.5 }, -- what a door gun tips on, on either side
}

type Make = (size: Vector3, at: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?) -> BasePart

-- One sheet of glass and dials. Every needle is named: client Tank turns them while you sit in front of them.
local function dials(panel: BasePart, size: Vector2)
	local gui = Instance.new("SurfaceGui")
	gui.Name, gui.Face, gui.SizingMode, gui.PixelsPerStud = "Dials", Enum.NormalId.Back, Enum.SurfaceGuiSizingMode.PixelsPerStud, 100
	gui.LightInfluence, gui.MaxDistance, gui.ClipsDescendants = 0.55, 45, true
	gui.Parent = panel
	local function frame(parent: Instance, at: Vector2, s: Vector2, color: Color3, turn: number?): Frame
		local f = Instance.new("Frame")
		f.AnchorPoint, f.Position, f.Size = Vector2.new(0.5, 0.5), UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(s.X, s.Y)
		f.BackgroundColor3, f.BorderSizePixel, f.Rotation = color, 0, turn or 0
		f.Parent = parent
		return f
	end
	local function text(parent: Instance, words: string, at: Vector2, tall: number, color: Color3)
		local t = Instance.new("TextLabel")
		t.AnchorPoint, t.Position, t.Size = Vector2.new(0.5, 0.5), UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(90, tall + 2)
		t.BackgroundTransparency, t.Text, t.TextSize, t.TextColor3, t.Font = 1, words, tall, color, Enum.Font.RobotoCondensed
		t.Parent = parent
	end
	local white, glass = rgb(222, 222, 208), rgb(9, 10, 10)
	local function dial(name: string, at: Vector2, wide: number, label: string, ticks: number, numbers: { string })
		local face = frame(gui, at, Vector2.new(wide, wide), glass)
		local round, rim = Instance.new("UICorner"), Instance.new("UIStroke")
		round.CornerRadius, rim.Color, rim.Thickness = UDim.new(0.5, 0), rgb(96, 98, 92), 2
		round.Parent, rim.Parent = face, face
		local r, big = wide / 2, ticks / math.max(4, #numbers)
		for i = 0, ticks - 1 do
			local a, long = i * 2 * math.pi / ticks, if i % big == 0 then 0.2 else 0.12
			frame(face, Vector2.new(r + math.sin(a) * r * (0.94 - long / 2), r - math.cos(a) * r * (0.94 - long / 2)), Vector2.new(if i % big == 0 then 2 else 1, r * long), white, math.deg(a))
		end
		for i, n in numbers do
			local a = (i - 1) * 2 * math.pi / #numbers
			text(face, n, Vector2.new(r + math.sin(a) * r * 0.58, r - math.cos(a) * r * 0.58), 10, white)
		end
		text(face, label, Vector2.new(r, r * (if #numbers > 0 then 1.32 else 1.42)), 7, rgb(168, 170, 158))
		local arm = frame(face, Vector2.new(r, r), Vector2.new(wide, wide), white)
		arm.Name, arm.BackgroundTransparency = name, 1
		if name == "Bank" then -- the horizon: a line that stays level, and a small aircraft that does not
			frame(arm, Vector2.new(r, r), Vector2.new(wide * 0.76, 2), rgb(120, 176, 214))
			frame(face, Vector2.new(r, r), Vector2.new(wide * 0.34, 2), rgb(236, 176, 52))
			frame(face, Vector2.new(r, r + 3), Vector2.new(2, 6), rgb(236, 176, 52))
		else
			frame(arm, Vector2.new(r, r * 0.62), Vector2.new(2, r * 0.8), white)
			frame(face, Vector2.new(r, r), Vector2.new(wide * 0.12, wide * 0.12), rgb(44, 46, 44))
		end
	end
	local wide = 62
	for _, middle in { size.X / 2 - 170, size.X / 2 + 170 } do -- one set for each pilot
		for i, d in { -- what a full turn is: 60 knots, 50 metres, 120 %, 360 degrees, 36 metres a second
			{ "Speed", "KNOTS", 12, { "0", "15", "30", "45" } },
			{ "Bank", "", 12, {} },
			{ "Height", "M", 10, { "0", "10", "20", "30", "40" } },
			{ "Rotor", "ROTOR %", 12, { "0", "30", "60", "90" } },
			{ "Course", "", 12, { "N", "E", "S", "W" } },
			{ "Climb", "M / SEC", 12, { "9", "", "9", "0" } },
		} :: { { any } } do
			dial(d[1], Vector2.new(middle + ((i - 1) % 3 - 1) * 69, if i < 4 then 39 else 109), wide, d[2], d[3], d[4])
		end
	end
	for i, d in { { "Oil", "OIL" }, { "Fuel", "FUEL" }, { "Heat", "TEMP" }, { "Volts", "VOLT" } } do
		dial(d[1], Vector2.new(size.X / 2 + (if i % 2 == 1 then -24 else 24), if i < 3 then 50 else 98), 38, d[2], 8, {})
	end
	for i, d in { { "ENGINE", "EngineOut" }, { "TAIL", "TailOut" } } do -- dark as long as all is well
		local lamp = frame(gui, Vector2.new(size.X / 2 + (if i == 1 then -25 else 25), 15), Vector2.new(46, 15), rgb(48, 14, 12))
		lamp.Name = d[2]
		text(lamp, d[1], Vector2.new(23, 7), 10, rgb(214, 196, 186))
	end
	text(gui, "BLACK RIDGE  CREW OF 3", Vector2.new(size.X / 2, 136), 8, rgb(150, 152, 140))
end

local function seat(part: Make, x: number, z: number, top: number)
	part(V(1.7, 0.32, 1.7), C(x, top - 0.16, z), CLOTH, M.Fabric)
	part(V(1.9, 0.5, 1.8), C(x, top - 0.55, z), FRAME, M.Metal)
	part(V(1.7, 2.7, 0.3), C(x, top + 1.3, z + 1.05) * CFrame.Angles(0.1, 0, 0), CLOTH, M.Fabric)
	part(V(1.9, 2.9, 0.14), C(x, top + 1.3, z + 1.26) * CFrame.Angles(0.1, 0, 0), FRAME, M.Metal)
	part(V(0.9, 0.6, 0.3), C(x, top + 2.95, z + 1.2) * CFrame.Angles(0.1, 0, 0), CLOTH, M.Fabric)
	for _, side in { -1, 1 } do
		part(V(0.12, 1.5, 1.1), C(x + side * 0.95, top + 1, z + 0.75), FRAME, M.Metal) -- armour beside him
		part(V(0.16, 2.1, 0.06), C(x + side * 0.42, top + 1.5, z + 0.86) * CFrame.Angles(0.1, 0, 0), WEB, M.Fabric) -- belts
		part(V(0.1, 0.5, 1.5), C(x + side * 0.6, 3.8, z), METAL, M.Metal) -- rails
	end
end

-- `gun`: puts a machine gun into a group so that it tips on the point it is given.
function Cockpit.fit(model: Model, floor: CFrame, gun: (Model, CFrame) -> ())
	local hull = model:FindFirstChild("Hull")
	if not hull then
		return
	end
	for _, p in hull:GetChildren() do
		for _, old in { "^Stool", "^Arm", "^Dash", "^Console", "^PilotSeat" } do
			if p:IsA("BasePart") and p.Name:match(old) then
				p:Destroy()
				break
			end
		end
	end
	local function into(group: Instance): Make
		return function(size, at, color, material, shape)
			local p = Instance.new("Part")
			p.Name, p.Shape = "Fitting", shape or Enum.PartType.Block
			p.Size, p.CFrame, p.Color, p.Material = size, floor * at, color, material or M.SmoothPlastic
			p.CastShadow = size.X * size.Y * size.Z > 0.6
			p.Parent = group
			return p
		end
	end
	local function rod(part: Make, from: Vector3, to: Vector3, wide: number, color: Color3)
		part(V((to - from).Magnitude, wide, wide), CFrame.lookAt((from + to) / 2, to, if math.abs((to - from).Unit.Y) > 0.99 then V(1, 0, 0) else V(0, 1, 0)) * CFrame.Angles(0, math.pi / 2, 0), color, M.Metal, Enum.PartType.Cylinder)
	end
	local function move(name: string, to: Vector3)
		local a = model:FindFirstChild(name, true)
		if a and a:IsA("Attachment") then
			a.CFrame = (a.Parent :: BasePart).CFrame:ToObjectSpace(floor * C(to))
		end
	end
	local part = into(hull)

	-- the cockpit
	local lean = CFrame.Angles(-0.38, 0, 0) -- toward the eyes of the two pilots
	part(V(5.9, 2.1, 0.9), C(0, 5.05, -24.1), DARK, M.SmoothPlastic)
	local panel = part(V(5.6, 1.5, 0.12), C(0, 5.45, -23.4) * lean, rgb(40, 42, 41), M.SmoothPlastic)
	dials(panel, Vector2.new(560, 150))
	part(V(6, 0.1, 1), C(0, 6.2, -24.05), rgb(22, 23, 22), M.Fabric) -- keeps the sun off the glass
	part(V(1.05, 0.75, 2.5), C(0, 3.95, -21.9), FRAME, M.Metal) -- between the two of them
	part(V(0.95, 0.08, 2.3), C(0, 4.37, -21.9), DARK)
	for i = 0, 3 do -- radios, each with its row of knobs
		part(V(0.8, 0.05, 0.42), C(0, 4.43, -22.75 + i * 0.52), rgb(52, 55, 52), M.Metal)
		part(V(0.34, 0.02, 0.16), C(-0.18, 4.47, -22.75 + i * 0.52), rgb(64, 96, 66), M.Neon)
		for k = 0, 1 do
			part(V(0.1, 0.12, 0.12), C(0.14 + k * 0.18, 4.5, -22.75 + i * 0.52) * TUBE, rgb(18, 18, 18), M.SmoothPlastic, Enum.PartType.Cylinder)
		end
	end
	local top = 4.15
	for _, x in { -1.7, 1.7 } do
		seat(part, x, -20.2, top)
		rod(part, V(x, 3.55, -21.9), V(x, 5, -21.55), 0.12, METAL) -- the stick
		rod(part, V(x, 5, -21.55), V(x, 5.6, -21.4), 0.2, rgb(20, 20, 20))
		rod(part, V(x - 1.05, 3.6, -19.9), V(x - 1.05, 4.9, -21), 0.13, METAL) -- and the lever beside the seat
		rod(part, V(x - 1.05, 4.75, -20.85), V(x - 1.05, 5.15, -21.25), 0.22, rgb(20, 20, 20))
		for _, foot in { -0.38, 0.38 } do
			part(V(0.34, 0.5, 0.1), C(x + foot, 3.95, -23.2) * CFrame.Angles(0.5, 0, 0), METAL, M.DiamondPlate)
		end
	end
	move("DriverSeat", V(-1.7, top, -20.2))

	-- the cabin: a second bench, its back to the pilots, and a rail to hold on to
	part(V(6.5, 0.2, 1.5), C(0, 4.7, -15.7), rgb(84, 80, 62), M.Fabric)
	part(V(6.5, 2, 0.2), C(0, 5.9, -16.5), rgb(84, 80, 62), M.Fabric)
	for _, x in { -3, -1, 1, 3 } do
		for _, z in { -15.1, -5.9 } do
			rod(part, V(x, 3.5, z), V(x, 4.6, z), 0.12, METAL)
		end
		part(V(0.14, 2, 0.05), C(x - 0.4 * math.sign(x), 5.9, -16.37), WEB, M.Fabric)
		part(V(0.14, 2, 0.05), C(x - 0.4 * math.sign(x), 5.9, -4.62), WEB, M.Fabric)
	end
	for _, x in { -1.2, 1.2 } do
		rod(part, V(x, 8.02, -16.2), V(x, 8.02, -4.8), 0.12, METAL)
		for _, z in { -15, -10.5, -6 } do
			rod(part, V(x, 8, z), V(x, 8.3, z), 0.1, METAL)
		end
	end
	part(V(1.3, 0.8, 0.9), C(2.4, 3.95, -5.2), rgb(74, 80, 58), M.Metal) -- spare belts
	part(V(1.3, 0.8, 0.9), C(-2.4, 3.95, -5.2), rgb(74, 80, 58), M.Metal)
	part(V(0.9, 0.9, 0.35), C(0, 7.3, -4.45), rgb(206, 206, 196), M.SmoothPlastic) -- first aid
	part(V(0.5, 0.14, 0.02), C(0, 7.3, -4.64), rgb(168, 34, 30))
	part(V(0.14, 0.5, 0.02), C(0, 7.3, -4.64), rgb(168, 34, 30))

	-- the doors: a gun on an arm from the floor, and a seat that swings round with it
	local g = Cockpit.Gun
	for i, name in { "Right", "Left" } do
		local side = 3 - 2 * i
		local arm, sleeve = model:FindFirstChild(name .. "Mount"), model:FindFirstChild(name .. "Gun")
		if not (arm and sleeve and sleeve:IsA("Model")) then
			continue
		end
		arm:ClearAllChildren()
		sleeve:ClearAllChildren()
		local x = side * g.X
		part(V(1.5, 0.22, 0.5), C(side * (g.X - 0.6), 3.62, g.Z), METAL, M.Metal) -- bolted to the edge of the floor
		rod(part, V(side * (g.X - 1.2), 3.6, g.Z + 1.1), V(x, 3.75, g.Z), 0.16, METAL)
		rod(part, V(side * (g.X - 1.2), 3.6, g.Z - 1.1), V(x, 3.75, g.Z), 0.16, METAL)
		-- from here on everything goes round with the gun, and is laid out with the barrel to the front
		local turns = into(arm)
		local from, pad = V(x, 4.2, g.Z), V(x, g.Y, g.Z) + (Config.Heli.Mounts.Right.Seat :: Vector3)
		rod(turns, V(x, 3.6, g.Z), V(x, g.Y - 0.75, g.Z), 0.3, METAL)
		rod(turns, V(x, g.Y - 0.8, g.Z), V(x, g.Y - 0.3, g.Z), 0.42, DARK)
		rod(turns, from, V(x, 4.2, pad.Z), 0.18, METAL)
		rod(turns, V(x, 4.2, pad.Z), pad - V(0, 0.15, 0), 0.24, METAL)
		turns(V(1.5, 0.22, 1.3), C(pad - V(0, 0.16, 0)), CLOTH, M.Fabric)
		turns(V(1.4, 0.2, 0.12), C(pad + V(0, 1.1, 0.8)), WEB, M.Fabric) -- the strap behind his back
		for _, off in { -0.7, 0.7 } do
			rod(turns, pad + V(off, -0.1, 0.6), pad + V(off, 1.15, 0.8), 0.1, METAL)
		end
		gun(sleeve, floor * C(x, g.Y, g.Z))
		local carried = into(sleeve)
		carried(V(0.62, 0.8, 1), C(x - side * 0.62, g.Y - 0.4, g.Z + 0.2), rgb(74, 80, 58), M.Metal) -- its belt, on the inside
		carried(V(0.3, 0.3, 1.5), C(x, g.Y - 0.5, g.Z), DARK, M.Metal)
		move(name .. "Ring", V(x, 4.2, g.Z))
		move(name .. "Pivot", V(x, g.Y, g.Z))
		move(name .. "Muzzle", V(x, g.Y, g.Z - 2.4))
	end
end

return Cockpit
