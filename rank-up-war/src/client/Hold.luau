--!strict
-- The room for the passengers of a closed vehicle, as those who sit in it see it: two benches under the ports they can
-- look out of, a lamp, the doors at the back. It is drawn on their machine only, in place of the hull around it.
local Config = require(game:GetService("ReplicatedStorage").War.Config)

local V, C, M, rgb = Vector3.new, CFrame.new, Enum.Material, Color3.fromRGB
local PAINT, PADS, STEEL, DARK = rgb(158, 168, 152), rgb(58, 64, 50), rgb(92, 95, 92), rgb(40, 42, 41)
local PORT = { Low = 3.55, High = 4.45, Wide = 1.7 } -- at the height of a seated man's eyes
local UP = CFrame.Angles(0, 0, math.pi / 2) -- a tube lies along X
local ALONG = CFrame.Angles(0, math.pi / 2, 0)

local Hold = {}
export type Hold = { Show: (boolean, CFrame) -> (), Gone: () -> () } -- on or off, and where the vehicle is now

local function build(room: Vector3, rows: number): Model
	local model = Instance.new("Model")
	model.Name = "Hold"
	local function part(size: Vector3, at: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.Shape = shape or Enum.PartType.Block
		p.Size, p.CFrame, p.Color, p.Material = size, at, color, material
		p.Parent = model
		return p
	end
	local function glass(size: Vector3, at: CFrame)
		local p = part(size, at, rgb(150, 176, 160), M.Glass)
		p.Transparency, p.CastShadow = 0.82, false
	end
	local w, h, l = room.X, room.Y, room.Z
	local middle, tall = (PORT.Low + PORT.High) / 2, PORT.High - PORT.Low
	part(V(w + 0.6, 0.3, l + 0.6), C(0, -0.15, 0), STEEL, M.DiamondPlate)
	part(V(w + 0.6, 0.3, l + 0.6), C(0, h + 0.15, 0), PAINT, M.Metal)
	for _, side in { -1, 1 } do
		local x = side * (w / 2 + 0.15)
		part(V(0.3, PORT.Low, l), C(x, PORT.Low / 2, 0), PAINT, M.Metal)
		part(V(0.3, h - PORT.High, l), C(x, (h + PORT.High) / 2, 0), PAINT, M.Metal)
		local step = l / rows
		for i = 0, rows do -- what is left between the ports
			local from, to = math.max(-l / 2, (i - 0.5) * step - l / 2 + PORT.Wide / 2), math.min(l / 2, (i + 0.5) * step - l / 2 - PORT.Wide / 2)
			part(V(0.3, tall, to - from), C(x, middle, (from + to) / 2), PAINT, M.Metal)
		end
		glass(V(0.1, tall, l), C(x, middle, 0))
		part(V(1.7, 0.45, l - 0.3), C(side * (w / 2 - 1), 1.15, 0), PADS, M.Fabric)
		part(V(0.12, 0.9, l - 0.3), C(side * (w / 2 - 1.75), 0.45, 0), STEEL, M.Metal)
		part(V(l - 0.2, 0.22, 0.22), C(side * (w / 2 - 0.5), h - 0.3, 0) * ALONG, STEEL, M.Metal, Enum.PartType.Cylinder) -- rail
		for i = 1, rows do
			local z = (i - 0.5) * step - l / 2
			part(V(0.25, 1.7, math.min(1.7, step - 0.3)), C(side * (w / 2 - 0.12), 2.4, z), PADS, M.Fabric)
			for _, off in { -0.55, 0.55 } do -- belts
				part(V(0.06, 1.9, 0.18), C(side * (w / 2 - 0.28), 2.5, z + off), DARK, M.Fabric)
			end
			part(V(0.1, 0.12, PORT.Wide), C(side * (w / 2 - 0.04), PORT.Low - 0.06, z), DARK, M.Rubber) -- seal
		end
	end
	local front, rear = -l / 2 - 0.15, l / 2 + 0.15
	part(V(w, h, 0.3), C(0, h / 2, front), PAINT, M.Metal)
	part(V(2.6, h - 1, 0.12), C(0, h / 2, front + 0.18), STEEL, M.Metal) -- to the turret and the driver
	part(V(1.3, 0.4, 0.4), C(w / 2 - 0.7, 2.4, front + 0.4) * UP, rgb(168, 40, 32), M.Metal, Enum.PartType.Cylinder) -- extinguisher
	part(V(1.1, 0.8, 0.5), C(-w / 2 + 1, 3, front + 0.4), rgb(74, 82, 62), M.Metal) -- radio
	for _, side in { -1, 1 } do
		local x = side * w / 4
		part(V(w / 2 - 0.06, PORT.Low, 0.3), C(x, PORT.Low / 2, rear), PAINT, M.Metal)
		part(V(w / 2 - 0.06, h - PORT.High, 0.3), C(x, (h + PORT.High) / 2, rear), PAINT, M.Metal)
		for _, edge in { -1, 1 } do
			part(V(w / 4 - 0.5, tall, 0.3), C(x + edge * (w / 8 + 0.25), middle, rear), PAINT, M.Metal)
		end
		glass(V(1.1, tall, 0.1), C(x, middle, rear))
		part(V(1.5, 0.16, 0.16), C(side * 0.5, 2.6, rear - 0.3) * UP, DARK, M.Metal, Enum.PartType.Cylinder)
		part(V(1.5, 0.7, 0.9), C(side * (w / 2 - 1), 0.4, front + 1.2), rgb(74, 82, 62), M.Metal) -- ammunition under the benches
	end
	local lamp = part(V(0.5, 0.14, 1.2), C(0, h - 0.07, 0), rgb(255, 236, 200), M.Neon)
	lamp.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = rgb(255, 232, 196), 11, 0.7
	light.Parent = lamp
	return model
end

function Hold.new(vehicle: Model, spec: Config.Vehicle): Hold
	local at, room = vehicle:GetAttribute("Hold"), spec.Hold
	local benches = 0
	for _, role in spec.Crew do
		benches += if Config.Crew[role].Rides then 1 else 0
	end
	local model = build(if room then room.Size else V(7, 5, 8), math.max(1, math.ceil(benches / 2)))
	local parts: { BasePart }, places: { CFrame }, now: { CFrame }, hull: { BasePart } = {}, {}, {}, {}
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			table.insert(parts, p)
			table.insert(places, C(if typeof(at) == "Vector3" then at else Vector3.zero) * p.CFrame)
		end
	end
	local shown = false
	local function hide(on: boolean)
		for _, p in if on then vehicle:GetDescendants() else hull do
			if p:IsA("BasePart") then
				p.LocalTransparencyModifier = if on then 1 else 0
				if on then
					table.insert(hull, p)
				end
			end
		end
		if not on then
			table.clear(hull)
		end
	end
	return {
		Show = function(on, cf)
			if on ~= shown then
				shown = on
				hide(on)
				model.Parent = if on then workspace.CurrentCamera else nil
			end
			if on then
				for i, place in places do
					now[i] = cf * place
				end
				workspace:BulkMoveTo(parts, now, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end,
		Gone = function()
			if shown then
				hide(false)
			end
			model:Destroy()
		end,
	}
end

return Hold
