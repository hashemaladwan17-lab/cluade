--!strict
-- Puts a vehicle together: takes the model from Assets.Vehicles (or a plain stand-in), hangs its turret and guns on
-- motors, and adds the seats, the prompts to climb in, and what moves it. What it does then is up to Tanks.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)
local Drive = require(ReplicatedStorage.War.Drive)
local Guns = require(ReplicatedStorage.War.Guns)
local Cockpit = require(script.Parent.Cockpit)

export type Door = { Prompt: ProximityPrompt, Roles: { string } } -- to the first of these that is free
export type Rig = { Model: Model, Body: BasePart, Seats: { [string]: Seat }, Doors: { Door }, Repair: ProximityPrompt, Mounts: { [string]: Drive.Mounting } }

local V, rgb = Vector3.new, Color3.fromRGB
-- In, Out: how far below the rim of his hatch the commander's seat is, down in the tank and looking out.
-- Chest: the middle of what collides sits this much above the hull frame.
local Rig = { In = 4.9, Out = 1.5, Chest = 0.4 }

-- A stand-in for a missing model: right size and outline, front toward -Z, standing on y = 0.
type Group = (Vector3, CFrame, Color3, Enum.PartType?) -> ()
local function plain(spots: { [string]: Vector3 }, make: ((string) -> Group) -> ()): Model
	local model = Instance.new("Model")
	make(function(name)
		local g = Instance.new("Model")
		g.Name = name
		g.Parent = model
		return function(size: Vector3, at: CFrame, color: Color3, shape: Enum.PartType?)
			local p = Instance.new("Part")
			p.Shape = shape or Enum.PartType.Block
			p.Size, p.CFrame, p.Color, p.Material = size, at, color, Enum.Material.Metal
			p.Parent = g
		end
	end)
	for name, at in spots do
		local a = Instance.new("Attachment")
		a.Name = name
		local on = model:FindFirstChildWhichIsA("BasePart", true) :: BasePart
		a.CFrame = CFrame.new(on.CFrame:PointToObjectSpace(at) :: Vector3)
		a.Parent = on
	end
	return model
end
local C, TUBE, WEDGE = CFrame.new, Enum.PartType.Cylinder, Enum.PartType.Wedge
local ACROSS = CFrame.Angles(0, math.pi / 2, 0) -- a tube lies along X; this points it down the barrel
local function plainTank(cloth: Color3): Model
	return plain({ TurretRing = V(0, 4.8, 0.5), BarrelPivot = V(0, 6, -5.8), Muzzle = V(0, 6, -21.6), RoofRing = V(1.8, 7.2, 1), RoofPivot = V(1.8, 8.4, -0.4), RoofMuzzle = V(1.8, 8.4, -4.6) }, function(group)
		local hull, turret, barrel, roof, gun = group("Hull"), group("Turret"), group("Barrel"), group("Roof"), group("RoofGun")
		local dark = cloth:Lerp(Color3.new(), 0.45)
		hull(V(8, 2.4, 18), C(0, 3, 1), cloth)
		hull(V(8, 2.4, 4), C(0, 3, -10), cloth, Enum.PartType.Wedge)
		hull(V(12, 0.5, 20), C(0, 4.4, 1), cloth)
		for _, x in { -5, 5 } do
			hull(V(2, 2.6, 22), C(x, 1.7, 0), dark)
			hull(V(0.25, 1.9, 19), C(x * 1.22, 3.3, 0.5), cloth)
			for i = 0, 6 do
				hull(V(2.2, 2.4, 2.4), C(x, 1.25, -9 + i * 3), rgb(40, 40, 38), Enum.PartType.Cylinder)
			end
		end
		turret(V(8, 2.2, 8.5), C(0, 5.9, 0.5), cloth)
		turret(V(6.6, 1.9, 3), C(0, 5.8, -4.9), cloth)
		turret(V(7, 1.6, 2.6), C(0, 6, 5.8), dark)
		roof(V(0.5, 2.8, 2.8), C(1.8, 7.2, 1) * CFrame.Angles(0, 0, math.pi / 2), dark, TUBE)
		roof(V(0.3, 1.2, 0.3), C(1.8, 7.8, -0.4), dark)
		gun(V(0.45, 0.55, 2.2), C(1.8, 8.4, -0.4), rgb(34, 34, 33))
		gun(V(3.2, 0.2, 0.2), C(1.8, 8.42, -3) * ACROSS, rgb(34, 34, 33), TUBE)
		barrel(V(1.6, 1.3, 2.2), C(0, 6, -7), dark)
		barrel(V(15, 0.62, 0.62), C(0, 6, -14) * CFrame.Angles(0, math.pi / 2, 0), dark, Enum.PartType.Cylinder)
		barrel(V(2, 0.95, 0.95), C(0, 6, -14.5) * CFrame.Angles(0, math.pi / 2, 0), dark, Enum.PartType.Cylinder)
	end)
end
-- An open pickup with a heavy machine gun on its bed.
local function plainTruck(cloth: Color3): Model
	return plain({ TurretRing = V(0, 3.9, 3.6), BarrelPivot = V(0, 8.2, 3.2), Muzzle = V(0, 8.2, -2.4), DriverSeat = V(-1.5, 2.9, -1.2), GunSeat = V(0, 5.5, 5.8) }, function(group)
		local hull, turret, barrel = group("Hull"), group("Turret"), group("Barrel")
		local dark, black = cloth:Lerp(Color3.new(), 0.45), rgb(34, 34, 33)
		hull(V(6.4, 0.6, 16.4), C(0, 2.1, 0), dark) -- frame
		hull(V(6.6, 1.7, 4), C(0, 3.1, -6.1), cloth) -- bonnet
		hull(V(6.2, 0.5, 1.2), C(0, 4.1, -4.6), cloth, WEDGE)
		hull(V(6, 1.1, 0.3), C(0, 3.1, -8.2), black) -- grille
		hull(V(7, 0.6, 0.6), C(0, 2.1, -8.5), dark) -- bumpers
		hull(V(7, 0.6, 0.5), C(0, 2.1, 8.4), dark)
		hull(V(6.4, 0.4, 5), C(0, 2.5, -1.6), dark) -- cab floor
		hull(V(6.4, 0.35, 4), C(0, 7.2, -1.2), cloth) -- roof
		hull(V(6.4, 2.2, 0.3), C(0, 3.7, 0.9), cloth) -- cab back
		for _, x in { -3.2, 3.2 } do
			hull(V(0.25, 1.9, 4.2), C(x, 3.4, -1.4), cloth) -- doors
			hull(V(0.25, 3, 0.25), C(x * 0.97, 5.7, -3.3) * CFrame.Angles(-0.25, 0, 0), cloth) -- pillars
			hull(V(0.25, 2.8, 0.3), C(x * 0.97, 5.8, 0.75), cloth)
			hull(V(0.3, 1.5, 7), C(x, 3.7, 4.7), cloth) -- bed sides
			hull(V(0.6, 0.5, 0.2), C(x * 0.75, 3.2, -8.3), rgb(226, 220, 196)) -- lamps
			for _, z in { -5.6, 5.2 } do
				hull(V(1.2, 2.9, 2.9), C(x * 0.98, 1.45, z), black, TUBE)
				hull(V(1.25, 1.4, 1.4), C(x * 0.98, 1.45, z), rgb(96, 94, 86), TUBE)
				hull(V(1.5, 0.3, 3.6), C(x, 3.05, z), dark) -- arches
			end
		end
		hull(V(6.4, 0.3, 7), C(0, 3, 4.7), dark) -- bed
		hull(V(6.4, 1.5, 0.3), C(0, 3.7, 8.2), cloth) -- tailgate
		turret(V(4.4, 0.5, 0.5), C(0, 5.7, 3.6) * CFrame.Angles(0, 0, math.pi / 2), dark, TUBE) -- post
		turret(V(0.4, 2.2, 2.2), C(0, 3.5, 3.6) * CFrame.Angles(0, 0, math.pi / 2), dark, TUBE)
		turret(V(0.35, 0.35, 2.4), C(0, 5.2, 4.8), dark) -- the gunner's saddle
		barrel(V(0.6, 0.75, 2.8), C(0, 8.2, 3.2), black)
		barrel(V(4.2, 0.24, 0.24), C(0, 8.25, -0.2) * ACROSS, black, TUBE)
		barrel(V(0.6, 0.4, 0.4), C(0, 8.25, -2.1) * ACROSS, black, TUBE)
		barrel(V(0.9, 0.8, 1.1), C(-0.75, 8.1, 3.2), rgb(82, 86, 58)) -- ammunition
		for _, x in { -1.05, 1.05 } do -- shield, open in the middle
			barrel(V(1.3, 1.9, 0.15), C(x, 8.3, 1.7), cloth)
		end
	end)
end

-- The machine gun of a tripod or a door, so that it tips on `pivot`. Its muzzle is 2.4 in front of that.
local function machineGun(sleeve: Model, pivot: CFrame)
	local gun = Guns.plain("Lmg")
	if gun then
		gun = gun:Clone()
		gun.Name = "Gun"
		gun:ScaleTo(gun:GetScale() * 1.25)
		gun:PivotTo(pivot * C(0, -0.54, 0.7))
		for _, d in gun:GetDescendants() do
			if d:IsA("Attachment") and d.Name ~= "Grip" and d.Name ~= "Foregrip" then
				d:Destroy() -- or the gun's own would be taken for those of the vehicle
			end
		end
		gun.Parent = sleeve
	else
		local p = Instance.new("Part")
		p.Size, p.CFrame, p.Color, p.Material = V(0.4, 0.55, 3), pivot * C(0, -0.09, -0.4), rgb(34, 34, 33), Enum.Material.Metal
		p.Parent = sleeve
	end
end

-- A machine gun on a tripod, a crate to sit on behind it and its ammunition.
local function plainNest(cloth: Color3): Model
	local model = plain({ TurretRing = V(0, 1.6, 0), BarrelPivot = V(0, 4.14, -0.2), Muzzle = V(0, 4.14, -2.6), GunSeat = V(0, 1.9, 2.3) }, function(group)
		local hull, turret, barrel = group("Hull"), group("Turret"), group("Barrel")
		local black, wood = rgb(42, 43, 41), rgb(104, 88, 62)
		for _, foot in { V(0, 0.05, -2), V(-1.5, 0.05, 1.1), V(1.5, 0.05, 1.1) } do
			local top = V(0, 2.7, 0)
			hull(V((top - foot).Magnitude, 0.2, 0.2), CFrame.lookAt((top + foot) / 2, top) * ACROSS, black, TUBE)
			hull(V(0.5, 0.1, 0.5), C(foot), black)
		end
		hull(V(1.9, 1.7, 1.5), C(0, 0.85, 2.5), wood)
		hull(V(2, 0.12, 1.6), C(0, 1.72, 2.5), wood:Lerp(Color3.new(), 0.2))
		for i, x in { 1.5, 2.3 } do
			hull(V(0.6, 1, 1.5), C(x, 0.5, 2.3 + i * 0.2), cloth:Lerp(rgb(74, 80, 58), 0.7))
		end
		turret(V(1.3, 0.34, 0.34), C(0, 3, 0) * CFrame.Angles(0, 0, math.pi / 2), black, TUBE)
		barrel(V(0.36, 0.22, 1.5), C(0, 3.62, -0.1), black)
		barrel(V(0.7, 0.75, 1), C(-0.62, 3.75, 0), rgb(74, 80, 58))
	end)
	machineGun(model:FindFirstChild("Barrel") :: Model, C(0, 4.14, -0.2))
	return model
end

-- Two long barrels side by side on a low carriage, for what flies.
local function plainFlak(cloth: Color3): Model
	return plain({ TurretRing = V(0, 1.5, 0), BarrelPivot = V(0, 4.2, -0.2), Muzzle = V(0, 4.2, -8.6), GunSeat = V(0, 1.7, 2.6) }, function(group)
		local hull, turret, barrel = group("Hull"), group("Turret"), group("Barrel")
		local dark, black, paint = cloth:Lerp(rgb(70, 76, 56), 0.75):Lerp(Color3.new(), 0.3), rgb(38, 39, 38), cloth:Lerp(rgb(70, 76, 56), 0.75)
		hull(V(1, 3.6, 3.6), C(0, 0.9, 0) * CFrame.Angles(0, 0, math.pi / 2), dark, TUBE)
		for i = 0, 3 do -- its legs and the plates they stand on
			local turn = CFrame.Angles(0, math.pi / 4 + i * math.pi / 2, 0)
			hull(V(0.5, 0.45, 4.2), turn * C(0, 0.6, -2.6), dark)
			hull(V(1.1, 0.2, 1.1), turn * C(0, 0.1, -4.5), black)
			hull(V(0.9, 0.24, 0.24), turn * C(0, 0.5, -4.5) * CFrame.Angles(0, 0, math.pi / 2), black, TUBE)
		end
		for _, x in { -2.5, 2.5 } do -- wheels, folded up
			hull(V(0.7, 2.1, 2.1), C(x, 1.5, 1.6) * CFrame.Angles(0, 0, 0.5 * math.sign(x)), black, TUBE)
			hull(V(0.74, 1, 1), C(x, 1.5, 1.6) * CFrame.Angles(0, 0, 0.5 * math.sign(x)), paint, TUBE)
		end
		turret(V(0.3, 3.2, 3.2), C(0, 1.55, 0) * CFrame.Angles(0, 0, math.pi / 2), paint, TUBE)
		for _, x in { -1.05, 1.05 } do
			turret(V(0.3, 2.9, 1.2), C(x, 3, -0.1), paint)
		end
		turret(V(0.3, 0.3, 3), C(0, 1.75, 1.6), dark)
		turret(V(1.5, 0.25, 1.3), C(0, 1.95, 2.9), black) -- the gunner's seat
		turret(V(1.5, 1.3, 0.2), C(0, 2.7, 3.55) * CFrame.Angles(0.15, 0, 0), black)
		barrel(V(1.5, 0.3, 0.3), C(0, 4.2, -0.2), dark, TUBE)
		for _, x in { -0.42, 0.42 } do
			barrel(V(0.5, 0.7, 3.2), C(x, 4.2, 0.1), black)
			barrel(V(6.2, 0.24, 0.24), C(x, 4.2, -4.4) * ACROSS, black, TUBE)
			barrel(V(1, 0.42, 0.42), C(x, 4.2, -7.9) * ACROSS, black, TUBE) -- hides the flash
			barrel(V(0.9, 1.1, 1.7), C(x * 3.6, 4.1, -0.1), paint) -- its belts
			barrel(V(0.16, 0.9, 0.16), C(x * 0.75, 4.2, 1.9), black) -- grips
		end
		barrel(V(0.1, 1, 0.1), C(0, 4.9, -0.6), black) -- the sight
		barrel(V(0.06, 1.1, 1.1), C(0, 5.4, -0.6) * CFrame.Angles(0, math.pi / 2, 0), black, TUBE)
	end)
end

-- Small, slim and grey: long wings, two booms to a tail like a roof, a propeller that pushes, and the camera under its nose.
local function plainUav(cloth: Color3): Model
	return plain({ Prop1Hub = V(0, 3.3, 5.5) }, function(group)
		local hull, prop, gear = group("Hull"), group("Prop1"), group("Gear")
		local grey, dark = rgb(168, 172, 174):Lerp(cloth, 0.18), rgb(52, 54, 56)
		hull(V(9.5, 2, 2), C(0, 3.3, -1.2) * ACROSS, grey, TUBE)
		hull(V(2, 2, 2), C(0, 3.3, -5.95), grey, Enum.PartType.Ball)
		hull(V(2.3, 1.5, 1.5), C(0, 3.3, 4.2) * ACROSS, dark, TUBE) -- its engine
		hull(V(1.9, 1.9, 1.9), C(0, 3.9, -4.3), grey, Enum.PartType.Ball) -- the dish that talks to headquarters
		hull(V(0.9, 0.7, 2.4), C(0, 4.5, 1.6), grey) -- its air
		hull(V(1, 1, 1), C(0, 2.2, -4.9) * ACROSS, dark, TUBE)
		hull(V(1.5, 1.5, 1.5), C(0, 1.65, -4.9), dark, Enum.PartType.Ball) -- the camera
		hull(V(0.1, 0.62, 0.62), C(0, 1.55, -5.62) * ACROSS, rgb(30, 44, 62), TUBE)
		for _, s in { -1, 1 } do
			local tip = CFrame.Angles(0, 0, s * 0.045)
			hull(V(9, 0.36, 3), C(s * 5, 4.05, -0.3), grey)
			hull(V(7, 0.28, 2.4), C(s * 12.9, 4.2, -0.15) * tip, grey)
			hull(V(6, 0.2, 1.8), C(s * 19.2, 4.49, 0) * tip, grey)
			hull(V(6.6, 0.1, 0.5), C(s * 12.9, 4.22, 1.2) * tip, dark) -- ailerons
			hull(V(0.2, 1.1, 1.5), C(s * 22.2, 5, 0.1), grey)
			hull(V(13, 0.55, 0.55), C(s * 3.4, 3.95, 5.9) * ACROSS, grey, TUBE)
			hull(V(0.24, 4.7, 2.2), C(s * 1.75, 5.55, 11.6) * CFrame.Angles(0, 0, s * 0.82), grey)
			hull(V(0.12, 4.5, 0.5), C(s * 1.75, 5.55, 12.9) * CFrame.Angles(0, 0, s * 0.82), dark)
			gear(V(0.22, 2.6, 0.22), C(s * 2.2, 1.9, 0.6) * CFrame.Angles(0, 0, s * 0.45), dark)
			gear(V(0.4, 1.2, 1.2), C(s * 2.75, 0.6, 0.6), dark, TUBE)
		end
		gear(V(0.2, 2, 0.2), C(0, 1.4, -6.5), dark)
		gear(V(0.35, 1, 1), C(0, 0.5, -6.5), dark, TUBE)
		prop(V(0.5, 0.7, 0.7), C(0, 3.3, 5.6) * ACROSS, dark, TUBE)
		for i = 0, 2 do
			prop(V(0.34, 2.5, 0.1), C(0, 3.3, 5.6) * CFrame.Angles(0, 0, i * math.pi * 2 / 3) * C(0, 1.4, 0) * CFrame.Angles(0, 0.4, 0), dark)
		end
	end)
end

-- The groups in a model that belong to a mount, and the attachments that say where it turns.
local GROUPS = {
	Turret = { Yaw = "Turret", Pitch = "Barrel", Ring = "TurretRing", Pivot = "BarrelPivot", Muzzle = "Muzzle" },
	Roof = { Yaw = "Roof", Pitch = "RoofGun", Ring = "RoofRing", Pivot = "RoofPivot", Muzzle = "RoofMuzzle" },
	-- in the doors of a helicopter; in the model they point to the front as well
	Left = { Yaw = "LeftMount", Pitch = "LeftGun", Ring = "LeftRing", Pivot = "LeftPivot", Muzzle = "LeftMuzzle" },
	Right = { Yaw = "RightMount", Pitch = "RightGun", Ring = "RightRing", Pivot = "RightPivot", Muzzle = "RightMuzzle" },
	Nose = { Yaw = "", Pitch = "", Ring = "", Pivot = "", Muzzle = "NoseMuzzle" }, -- built into a plane: only its muzzle counts
}

function Rig.build(team: string, kind: string, at: CFrame): Rig
	local side, t = Config.Teams[team], Config.Vehicles[kind]
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local vehicles = assets and assets:FindFirstChild("Vehicles")
	local source = vehicles and vehicles:FindFirstChild(kind .. "_" .. side.Gear)
	local model = if source and source:IsA("Model") then source:Clone() elseif kind == "Truck" then plainTruck(side.Cloth) elseif kind == "Nest" then plainNest(side.Cloth) elseif kind == "Flak" then plainFlak(side.Cloth) elseif kind == "Uav" then plainUav(side.Cloth) else plainTank(side.Cloth)
	model.Name = kind
	if source and t.Scale then
		model:ScaleTo(model:GetScale() * t.Scale)
	end
	local box, size = model:GetBoundingBox()
	-- work in a frame that sits on the ground under the hull, facing the way the model faces
	local hull = model:FindFirstChild("Hull")
	local mid = (if hull and hull:IsA("Model") then hull:GetBoundingBox() else box).Position -- the barrel must not pull the frame forward
	local floor = CFrame.new(mid.X, box.Position.Y - size.Y / 2, mid.Z) * (if source then (source :: Model):GetPivot().Rotation else CFrame.identity)
	local base = floor * CFrame.new(0, t.Ride + Rig.Chest, 0) -- from here on every spot is as seen from the middle of the body
	if kind == "Heli" then
		Cockpit.fit(model, floor, machineGun)
	end
	local function place(name: string): CFrame?
		local a = model:FindFirstChild(name, true)
		return if a and a:IsA("Attachment") then base:ToObjectSpace((a.Parent :: BasePart).CFrame * a.CFrame) else nil
	end
	local function find(name: string): Vector3?
		local at = place(name)
		return at and at.Position
	end
	local function above(x: number, y: number, z: number): Vector3 -- a spot given by its height over the ground
		return V(x, y - t.Ride - Rig.Chest, z)
	end
	local function root(name: string, s: Vector3, offset: Vector3): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size, p.Transparency, p.CanCollide, p.CanQuery, p.CanTouch = s, 1, false, false, false
		p.CFrame = base * CFrame.new(offset)
		p.Parent = model
		return p
	end
	local parts: { BasePart } = {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(parts, p)
			local long, thin = math.max(p.Size.X, p.Size.Y, p.Size.Z), math.min(p.Size.X, p.Size.Y, p.Size.Z)
			p.CastShadow = p.CastShadow and p.Transparency < 1 and long * (p.Size.X + p.Size.Y + p.Size.Z - long - thin) > 2 -- its largest side: bolts and hooks cast none
		elseif p:IsA("JointInstance") or p:IsA("Constraint") or p:IsA("WeldConstraint") then
			p:Destroy()
		end
	end
	local body = root("Body", t.Body, Vector3.zero)
	body.CollisionGroup = if t.Wing then "Plane" else "Tank"
	body.CanCollide, body.CustomPhysicalProperties = true, PhysicalProperties.new(1.2, 0, 0, 100, 1)
	model.PrimaryPart = body
	for name, spot in t.Hands or {} do -- on the wheel or the stick, for whoever drives it
		model:SetAttribute(name, above(spot.X, spot.Y, spot.Z))
	end
	local function weld(to: BasePart, p: BasePart)
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1, w.Parent = to, p, p
		p.Massless = true
	end
	local function motor(name: string, a: BasePart, b: BasePart)
		local m = Instance.new("Motor6D")
		m.Name, m.Part0, m.Part1 = name, a, b
		m.C0 = a.CFrame:ToObjectSpace(b.CFrame)
		m.Parent = body
		b.Massless = true
	end

	-- the mounts: one carried by another comes after it
	local mounts: { [string]: Drive.Mounting }, turns: { [string]: Part }, carries: { { Group: Instance, By: Part } } = {}, {}, {}
	for _, name in Drive.Order do
		local spec, g = t.Mounts[name], GROUPS[name]
		local muzzle, gun = find(g.Muzzle), model:FindFirstChild(g.Pitch)
		local ring, pivot = find(g.Ring), find(g.Pivot)
		if spec and spec.Stiff and muzzle then -- nothing on it moves
			ring, pivot, gun = muzzle + V(0, 0, 3), muzzle + V(0, 0, 3), Instance.new("Model")
		end
		if spec and ring and pivot and muzzle and gun then -- a model without that gun is a vehicle without that gun
			local yaw, pitch = root(name .. "Root", Vector3.one, ring), root(name .. "GunRoot", Vector3.one, pivot)
			motor(name .. "Yaw", if spec.On then turns[spec.On] else body, yaw)
			motor(name .. "Pitch", yaw, pitch)
			turns[name] = yaw
			local own = model:FindFirstChild(g.Yaw)
			if own then
				table.insert(carries, { Group = own, By = yaw })
			end
			table.insert(carries, { Group = gun, By = pitch })
			mounts[name] = { Ring = ring, Pivot = pivot, Reach = (muzzle - pivot).Magnitude, On = if spec.On then mounts[spec.On] else nil }
			model:SetAttribute(name .. "Ring", ring)
			model:SetAttribute(name .. "Pivot", pivot)
			model:SetAttribute(name .. "Reach", (muzzle - pivot).Magnitude)
			model:SetAttribute(name .. "Yaw", if spec.Arc then spec.Arc[1] else 0)
			model:SetAttribute(name .. "Pitch", 0)
			model:SetAttribute(name .. "Belt", Config.Weapons[spec.Gun].Mag)
			if t.Open and not spec.Stiff then -- where the man behind it has his hands, from the pivot: two grips at its back, unless the model says otherwise
				local axis: Vector3 = pivot
				local grip, fore, back = gun:FindFirstChild("Grip", true), gun:FindFirstChild("Foregrip", true), -math.huge
				for _, p in gun:GetDescendants() do
					if p:IsA("BasePart") then
						local c = base:ToObjectSpace(p.CFrame)
						back = math.max(back, c.Z - axis.Z + (math.abs(c.RightVector.Z) * p.Size.X + math.abs(c.UpVector.Z) * p.Size.Y + math.abs(c.LookVector.Z) * p.Size.Z) / 2)
					end
				end
				if grip and fore and grip:IsA("Attachment") and fore:IsA("Attachment") then
					local function spot(a: Attachment): Vector3
						return base:PointToObjectSpace(((a.Parent :: BasePart).CFrame * a.CFrame).Position) - axis
					end
					model:SetAttribute(name .. "Right", spot(grip))
					model:SetAttribute(name .. "Left", spot(fore))
				else
					model:SetAttribute(name .. "Right", V(0.28, 0, back))
					model:SetAttribute(name .. "Left", V(-0.28, 0, back))
				end
			end
		end
	end
	for _, r in { { "Rotor", "RotorHub" }, { "TailRotor", "TailHub" }, { "Prop1", "Prop1Hub" }, { "Prop2", "Prop2Hub" }, { "Prop3", "Prop3Hub" }, { "Prop4", "Prop4Hub" } } do -- each machine spins them for itself, see client Tank
		local name = r[1]
		local hub, group = find(r[2]), model:FindFirstChild(name)
		if hub and group then
			local axle = root(name .. "Root", Vector3.one, hub)
			motor(name .. "Spin", body, axle)
			table.insert(carries, { Group = group, By = axle })
		end
	end
	for _, p in parts do
		local to: BasePart = body
		for _, c in carries do
			to = if p:IsDescendantOf(c.Group) then c.By else to
		end
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = false, false, false, true
		weld(to, p)
	end

	local seats: { [string]: Seat }, doors: { Door } = {}, {}
	local function seat(role: string, at: CFrame, to: BasePart)
		local s = Instance.new("Seat")
		s.Name = role
		s.Size, s.Transparency, s.CanCollide, s.CanTouch, s.CanQuery, s.Massless = V(2, 0.4, 2), 1, false, false, false, true
		s.CFrame = base * at
		s.Parent = model
		local w = Instance.new("Weld") -- not a constraint: the commander's goes up and down
		w.Name, w.Part0, w.Part1, w.C0 = "Hold", to, s, to.CFrame:ToObjectSpace(s.CFrame)
		w.Parent = s
		seats[role] = s
	end
	local function eye(role: string, spot: Vector3, to: BasePart) -- his head
		weld(to, root(role .. "Eye", Vector3.one * 0.2, spot))
	end
	local function prompt(spot: Vector3?, text: string, hold: number, reach: number): ProximityPrompt
		local p = Instance.new("ProximityPrompt")
		p.ActionText, p.ObjectText, p.HoldDuration = text, t.Name, hold
		p.MaxActivationDistance, p.RequiresLineOfSight = reach, false
		p.KeyboardKeyCode, p.GamepadKeyCode = Enum.KeyCode.F, Enum.KeyCode.DPadDown
		p:SetAttribute("Reach", reach) -- each machine hides those of the enemy's vehicles
		if spot then
			local a = Instance.new("Attachment")
			a.CFrame = CFrame.new(spot)
			a.Parent = body
			p.Parent = a
		else
			p.Parent = body
		end
		return p
	end
	local function door(p: ProximityPrompt, roles: { string })
		table.insert(doors, { Prompt = p, Roles = roles })
	end
	local turret, long = turns.Turret or body, t.Body.Z / 2
	local benches: { string }, crew: { string } = {}, {}
	for _, role in t.Crew do
		if Config.Crew[role].Rides then
			local own = place(role .. "Seat")
			if own then -- beside the driver
				seat(role, own, body)
				eye(role, own * V(0, 3, -0.7), body)
				door(prompt(V(own.X * 2.4, own.Y, own.Z), Config.Crew[role].Verb, 0.4, 9), { role })
			else
				table.insert(benches, role)
			end
		else
			table.insert(crew, role)
		end
	end
	local hold = t.Hold
	if hold and #benches > 0 then
		local rows, room = math.ceil(#benches / 2), hold.Size
		local wide = hold.Across or 0
		for i, role in if wide > 0 then benches else {} do -- the first bench with its back to the pilot, the second against the rear wall
			local off, way = (i - 1) % wide - (wide - 1) / 2, if i > wide then 1 else -1
			local spot = above(hold.At.X + off * 2.2, hold.At.Y + 1.2, hold.At.Z + way * (room.Z / 2 - 1.2))
			seat(role, CFrame.lookAt(spot, spot - V(0, 0, way)), body)
			eye(role, spot + V(0, 2.8, -way * 0.5), body)
		end
		for i, role in if wide > 0 then {} else benches do -- left, right, left: across from each other
			local way = if i % 2 == 1 then -1 else 1
			local spot = above(hold.At.X + way * (room.X / 2 - 1), hold.At.Y + 1.2, hold.At.Z + room.Z * ((i + 1) // 2 - 0.5) / rows - room.Z / 2)
			seat(role, CFrame.lookAt(spot, spot - V(way, 0, 0)), body)
			eye(role, spot + V(-way * 0.5, 2.8, 0), body)
		end
		if hold.Sides then
			for _, x in { -0.6, 0.6 } do
				door(prompt(V(x * t.Body.X, -1, hold.At.Z + 2.5), "Get in", 0.4, 9), benches)
			end
		else
			door(prompt(V(0, 0, long + 1), "Get in the back", 0.4, 9), benches)
		end
		model:SetAttribute("Hold", above(hold.At.X, hold.At.Y, hold.At.Z)) -- what they see of it: see client Hold
	end
	if t.Open then
		for _, role in crew do
			local gun: string?, armed = nil, false
			for name, m in t.Mounts do
				armed = armed or m.By == role
				gun = if m.By == role and mounts[name] then name else gun
			end
			if gun and not t.Mounts[gun].Stiff then -- he goes round with it
				local pivot, arc = mounts[gun].Pivot, t.Mounts[gun].Arc
				local own = t.Mounts[gun].Seat
				local spot = if own then pivot + own else find("GunSeat") or above(0, 5.5, 5.8)
				seat(role, C(spot), turns[gun])
				eye(role, V(pivot.X, pivot.Y + 0.95, spot.Z - 0.9), turns[gun])
				door(prompt(if arc then V(math.sign(-arc[1]) * t.Body.X * 0.6, -1, pivot.Z - 2.5) else V(0, spot.Y, spot.Z + 3), Config.Crew[role].Verb, 0.4, 9), { role })
			elseif not armed or t.Wing then
				local spot = (find(role .. "Seat") or above(-1.5, 2.9, -1.2)) - V(0, t.Low or 0, 0)
				seat(role, C(spot), body)
				eye(role, spot + V(0, 3, -0.7), body)
				door(prompt(V(spot.X * 2.4, spot.Y, spot.Z), Config.Crew[role].Verb, 0.4, 9), { role })
			end
		end
		model:SetAttribute("Open", true)
	else
		seat("Driver", C(find("DriverSeat") or above(0, 0.4, -3)), body)
		seat("Gunner", C(find("GunSeat") or above(-1.5, 1.5, 0)), turret)
		if table.find(crew, "Commander") then
			local hatch = find("Hatch") or find("RoofRing") or above(1.8, 7, 1)
			model:SetAttribute("Hatch", hatch)
			seat("Commander", C(hatch - V(0, Rig.In, 0)), turns.Roof or turret)
		end
		weld(body, root("Eye", Vector3.one * 0.2, above(0, size.Y + 1.2, 1)))
		door(prompt(nil, "Climb in", 0.8, 19), crew)
	end
	model:SetAttribute("Team", team) -- what hits it counts, so clients report it
	local repair = prompt(V(0, 0, if t.Open or #benches > 0 then -long - 1 else long + 1), "Repair", Config.Repair.Outside, 8) -- a tank from behind, the others under the bonnet
	repair.Name, repair.Enabled = "Repair", false

	local middle = Instance.new("Attachment")
	middle.Parent = body
	local move = Instance.new("LinearVelocity")
	move.Name = "Move"
	move.Attachment0, move.MaxForce, move.VectorVelocity = middle, body:GetMass() * 500, Vector3.zero
	move.Parent = body
	local turn = Instance.new("AlignOrientation")
	turn.Name = "Turn"
	turn.Mode, turn.Attachment0 = Enum.OrientationAlignmentMode.OneAttachment, middle
	turn.MaxTorque, turn.Responsiveness = 1e9, 12
	turn.Parent = body
	if not t.Fixed then
		local engine, noise = Instance.new("Sound"), Config.Sounds[t.Sound or "TankEngine"]
		engine.Name = "Motor"
		engine.SoundId, engine.Volume, engine.Looped = noise.Id, noise.Volume, true
		engine.RollOffMinDistance, engine.RollOffMaxDistance = noise.Near or 25, noise.Far or 600
		if noise.Part then -- the steady stretch of a longer recording
			engine.PlaybackRegionsEnabled, engine.PlaybackRegion, engine.LoopRegion = true, noise.Part, noise.Part
		end
		engine.Parent = body
	end
	model:SetAttribute("Kind", kind)
	model:SetAttribute("Side", team)
	model:SetAttribute("Health", 1)
	model:SetAttribute("Smoke", t.Smoke)
	for part in t.Parts do
		model:SetAttribute(part, 1)
	end
	for shell, n in t.Shells do
		model:SetAttribute(shell, n)
	end
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model:PivotTo(at)
	body.Anchored = true
	return { Model = model, Body = body, Seats = seats, Doors = doors, Repair = repair, Mounts = mounts }
end

return Rig
