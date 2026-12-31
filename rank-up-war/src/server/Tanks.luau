--!strict
-- One tank and one gun truck for each army. Any soldier of that army can climb in; left alone for a
-- while, a bot crew takes it to the front, and bots fill the seat a player leaves empty in a truck.
-- Rockets, drones, artillery and tanks destroy both; bullets only wear down a truck.
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.War.Config)
local Drive = require(ReplicatedStorage.War.Drive)
local Combat = require(script.Parent.Combat)
local Net = require(script.Parent.Net)
local Rules = require(ReplicatedStorage.War.Rules)
local Progress = require(script.Parent.Progress)
local Sky = require(script.Parent.Sky)
local Soldiers = require(script.Parent.Soldiers)
local Support = require(script.Parent.Support)

type Unit = Soldiers.Unit
type Tank = {
	Kind: string, -- "Tank" | "Truck"
	Spec: typeof(Config.Tank),
	Team: string,
	Model: Model,
	Body: BasePart,
	Seats: { [string]: Seat }, -- by role: Driver, and Gunner in a truck
	Prompts: { [string]: ProximityPrompt },
	Riders: { [string]: Unit },
	Dummies: { [string]: Model }, -- what you see of a bot crew
	Aimer: string, -- the role that has the gun
	Health: number,
	Crew: Unit?, -- the bot crew, a stand-in that gets the credit for its kills
	Empty: number, -- since when nobody has been in it
	Loaded: number, -- when the next shell is ready
	Belt: number, -- rounds left in a truck's gun
	Pivot: Vector3, -- of the barrel, in hull space
	Aim: Vector3, -- on the turret's axis at the barrel's height: aim from here and the barrel lines up
	Muzzle: number, -- from pivot to muzzle
}

local V, rgb = Vector3.new, Color3.fromRGB
local Tanks = {
	-- set by Match: where a new one stands, and whether the army can pay for it
	place = (function(): CFrame
		return CFrame.identity
	end) :: (string, string) -> CFrame,
	buy = (function(): boolean
		return true
	end) :: (string, string) -> boolean,
	objective = Vector3.zero,
}
local tanks: { [string]: Tank } = {} -- by team and kind, "RedTank"
local dueAt: { [string]: number } = {}

local folder = Instance.new("Folder")
folder.Name = "Vehicles"
folder.Parent = workspace

local ground = RaycastParams.new()
ground.FilterDescendantsInstances = { folder, workspace:WaitForChild("Soldiers") }
ground.IgnoreWater = true

-- A tank goes straight through sandbags, road barriers, fences, burnt cars and poles, and leaves them pressed into the ground.
PhysicsService:RegisterCollisionGroup("Tank")
PhysicsService:RegisterCollisionGroup("Crushable")
PhysicsService:CollisionGroupSetCollidable("Tank", "Crushable", false)
ground.CollisionGroup = "Tank"
local crushable: { [Instance]: PVInstance } = {} -- part -> the thing it belongs to
local crushed: { [PVInstance]: { At: CFrame, Until: number } } = {} -- where it stood, and when it is put up again
local inReach = OverlapParams.new()
inReach.FilterType = Enum.RaycastFilterType.Include
local function findCrushable()
	local map, parts = workspace:FindFirstChild("Map"), {}
	for _, thing in if map and not next(crushable) then map:GetChildren() else {} do
		if thing:IsA("PVInstance") and (thing.Name:match("^Sandbag") or thing.Name:match("^Barrier") or thing.Name:match("^Fence") or thing.Name:match("^BurntCar") or thing.Name:match("^PowerPole")) then
			local own = thing:GetDescendants()
			table.insert(own, thing)
			for _, p in own do
				if p:IsA("BasePart") then
					p.CollisionGroup = "Crushable"
					crushable[p] = thing
					table.insert(parts, p)
				end
			end
		end
	end
	if #parts > 0 then
		inReach.FilterDescendantsInstances = parts
	end
end
local function crush(tank: Tank)
	for _, p in workspace:GetPartBoundsInBox(tank.Body.CFrame, tank.Body.Size + V(0.6, 2.6, 4), inReach) do
		local thing = crushable[p]
		if thing and not crushed[thing] then
			local at = thing:GetPivot()
			local tall = if thing:IsA("Model") then thing:GetExtentsSize().Y else (thing :: BasePart).Size.Y
			crushed[thing] = { At = at, Until = os.clock() + 300 }
			thing:PivotTo(at - V(0, tall * 0.75, 0))
		end
	end
end

-- The war goes on for hours: what was run over is put up again, when nobody is there to see it.
local function mend()
	for thing, was in crushed do
		if os.clock() > was.Until then
			local seen = false
			for _, u in Soldiers.Units do
				seen = seen or (u.Root.Position - was.At.Position).Magnitude < 90
			end
			for _, tank in tanks do
				seen = seen or (tank.Body.Position - was.At.Position).Magnitude < 90
			end
			if not seen then
				thing:PivotTo(was.At)
				crushed[thing] = nil
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Building one
----------------------------------------------------------------------------------------------------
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
		a.Parent = model:FindFirstChildWhichIsA("BasePart", true)
		a.WorldPosition = at
	end
	return model
end
local C, TUBE, WEDGE = CFrame.new, Enum.PartType.Cylinder, Enum.PartType.Wedge
local ACROSS = CFrame.Angles(0, math.pi / 2, 0) -- a tube lies along X; this points it down the barrel
local function plainTank(cloth: Color3): Model
	return plain({ TurretRing = V(0, 4.8, 0.5), BarrelPivot = V(0, 6, -5.8), Muzzle = V(0, 6, -21.6) }, function(group)
		local hull, turret, barrel = group("Hull"), group("Turret"), group("Barrel")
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
		turret(V(0.7, 2, 2), C(1.8, 7.3, 1) * CFrame.Angles(0, 0, math.pi / 2), dark, Enum.PartType.Cylinder)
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

local function build(team: string, kind: string, at: CFrame): Tank
	local side = Config.Teams[team]
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local vehicles = assets and assets:FindFirstChild("Vehicles")
	local source = vehicles and vehicles:FindFirstChild(kind .. "_" .. side.Gear)
	local model = if source and source:IsA("Model") then source:Clone() elseif kind == "Tank" then plainTank(side.Cloth) else plainTruck(side.Cloth)
	model.Name = kind
	local box, size = model:GetBoundingBox()
	-- work in a frame that sits on the ground under the hull, facing the way the model faces
	local hull = model:FindFirstChild("Hull")
	local mid = (if hull and hull:IsA("Model") then hull:GetBoundingBox() else box).Position -- the barrel must not pull the frame forward
	local base = CFrame.new(mid.X, box.Position.Y - size.Y / 2, mid.Z) * (if source then (source :: Model):GetPivot().Rotation else CFrame.identity)
	local function point(name: string, fallback: Vector3): Vector3
		local a = model:FindFirstChild(name, true)
		return if a and a:IsA("Attachment") then base:PointToObjectSpace(a.WorldPosition) else fallback
	end
	local t = Config.Vehicles[kind]
	local lift = V(0, t.Ride, 0)
	local ring, pivot, muzzle = point("TurretRing", V(0, 4.8, 0)) - lift, point("BarrelPivot", V(0, 6, -5)) - lift, point("Muzzle", V(0, 6, -20)) - lift
	local function root(name: string, s: Vector3, offset: Vector3): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size, p.Transparency, p.CanCollide, p.CanQuery, p.CanTouch = s, 1, false, false, false
		p.CFrame = base * CFrame.new(lift + offset)
		p.Parent = model
		return p
	end
	local groups = { Hull = model:FindFirstChild("Hull"), Turret = model:FindFirstChild("Turret"), Barrel = model:FindFirstChild("Barrel") }
	local parts: { BasePart } = {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(parts, p)
		elseif p:IsA("JointInstance") or p:IsA("Constraint") or p:IsA("WeldConstraint") then
			p:Destroy()
		end
	end
	local body = root("Body", t.Body, V(0, 0.4, 0))
	body.CollisionGroup = "Tank"
	body.CanCollide, body.CustomPhysicalProperties = true, PhysicalProperties.new(1.2, 0, 0, 100, 1)
	model.PrimaryPart = body
	local turretRoot, barrelRoot = root("TurretRoot", Vector3.one, ring), root("BarrelRoot", Vector3.one, pivot)
	for _, p in parts do
		local to = if groups.Barrel and p:IsDescendantOf(groups.Barrel) then barrelRoot elseif groups.Turret and p:IsDescendantOf(groups.Turret) then turretRoot else body
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, true, true
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1, w.Parent = to, p, p
	end
	local function motor(name: string, a: BasePart, b: BasePart)
		local m = Instance.new("Motor6D")
		m.Name, m.Part0, m.Part1 = name, a, b
		m.C0 = a.CFrame:ToObjectSpace(b.CFrame)
		m.Parent = body
	end
	motor("TurretMotor", body, turretRoot)
	motor("BarrelMotor", turretRoot, barrelRoot)
	local seats: { [string]: Seat }, prompts: { [string]: ProximityPrompt } = {}, {}
	local function weld(to: BasePart, p: BasePart)
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1, w.Parent = to, p, p
		p.Massless = true
	end
	local function seat(role: string, name: string, offset: Vector3, to: BasePart, door: Vector3?)
		local s = Instance.new("Seat")
		s.Name = name
		s.Size, s.Transparency, s.CanCollide, s.CanTouch, s.CanQuery = V(2, 0.4, 2), 1, false, false, false
		s.CFrame = base * CFrame.new(lift + offset)
		s.Parent = model
		weld(to, s)
		seats[role] = s
		local at: Instance = body
		if door then
			local a = Instance.new("Attachment")
			a.Parent = body
			a.WorldPosition = base * (lift + door)
			at = a
		end
		local p = Instance.new("ProximityPrompt")
		p.ActionText, p.ObjectText, p.HoldDuration = if role == "Driver" then "Drive" else "Man the gun", if kind == "Tank" then "Tank" else "Gun truck", if kind == "Tank" then 0.8 else 0.4
		p.MaxActivationDistance, p.RequiresLineOfSight = if door then 9 else 19, false
		p.KeyboardKeyCode, p.GamepadKeyCode = Enum.KeyCode.F, Enum.KeyCode.DPadDown
		p.Parent = at
		prompts[role] = p
	end
	turretRoot.Massless, barrelRoot.Massless = true, true
	if kind == "Tank" then
		weld(body, root("Eye", Vector3.one * 0.2, V(0, size.Y - t.Ride + 1.2, 1)))
		seat("Driver", "Seat", V(0, -1.4, 0), body)
	else
		local wheel, stool = point("DriverSeat", V(-1.5, 2.9, -1.2)) - lift, point("GunSeat", V(0, 5.5, 5.8)) - lift
		seat("Driver", "Seat", wheel, body, V(wheel.X * 2.4, wheel.Y, wheel.Z))
		seat("Gunner", "GunSeat", stool, turretRoot, V(0, stool.Y, stool.Z + 3))
		weld(body, root("DriverEye", Vector3.one * 0.2, wheel + V(0, 3, -0.7)))
		weld(turretRoot, root("GunEye", Vector3.one * 0.2, V(pivot.X, pivot.Y + 0.95, stool.Z - 0.9)))
		model:SetAttribute("Open", true)
		model:SetAttribute("Team", team) -- bullets count, so clients report them
	end
	local hold = Instance.new("Attachment")
	hold.Parent = body
	local move = Instance.new("LinearVelocity")
	move.Name = "Move"
	move.Attachment0, move.MaxForce, move.VectorVelocity = hold, body:GetMass() * 500, Vector3.zero
	move.Parent = body
	local turn = Instance.new("AlignOrientation")
	turn.Name = "Turn"
	turn.Mode, turn.Attachment0 = Enum.OrientationAlignmentMode.OneAttachment, hold
	turn.MaxTorque, turn.Responsiveness = 1e9, 12
	turn.Parent = body
	local engine = Instance.new("Sound")
	engine.Name = "Engine"
	engine.SoundId, engine.Volume, engine.Looped = Config.Sounds.TankEngine.Id, Config.Sounds.TankEngine.Volume, true
	engine.RollOffMinDistance, engine.RollOffMaxDistance = 25, 600
	engine.Parent = body
	model:SetAttribute("Kind", kind)
	model:SetAttribute("Side", team)
	model:SetAttribute("Health", 1)
	model:SetAttribute("Yaw", 0)
	model:SetAttribute("Pitch", 0)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model:PivotTo(at)
	body.Anchored = true
	model.Parent = folder
	local pivotInBody = pivot - V(0, 0.4, 0)
	local aimFrom = V(ring.X, pivotInBody.Y, ring.Z)
	model:SetAttribute("Aim", aimFrom)
	model:SetAttribute("Ring", ring - V(0, 0.4, 0))
	local long = (muzzle - pivot).Magnitude
	model:SetAttribute("Reach", long + ring.Z - pivot.Z) -- from Aim to the muzzle
	return { Kind = kind, Spec = t, Team = team, Model = model, Body = body, Seats = seats, Prompts = prompts, Riders = {}, Dummies = {}, Aimer = if seats.Gunner then "Gunner" else "Driver", Health = t.Health, Crew = nil, Empty = os.clock(), Loaded = 0, Belt = Config.Weapons.Heavy.Mag, Pivot = pivotInBody, Aim = aimFrom, Muzzle = long }
end

----------------------------------------------------------------------------------------------------
-- Getting in and out
----------------------------------------------------------------------------------------------------
local crew: (Tank) -> ()

-- A bot crew you can see and hit. It is part of the truck, not a soldier.
local function dummy(tank: Tank, role: string): Model
	local model, seat = Soldiers.figure(tank.Team), tank.Seats[role]
	model.Name = "Crew"
	local h = model:FindFirstChildOfClass("Humanoid")
	if h then
		h.EvaluateStateMachine, h.BreakJointsOnDeath = false, false
		h.DisplayDistanceType, h.HealthDisplayType = Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanTouch, p.Massless = false, false, false, true
		elseif p:IsA("Motor6D") then
			local bend = if p.Name:find("Hip") then 90 elseif p.Name:find("Knee") then -90 elseif p.Name:find("Shoulder") then 62 else 0
			p.C0 *= CFrame.Angles(math.rad(bend), 0, 0)
		end
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	model.PrimaryPart = root
	model:PivotTo(seat.CFrame * CFrame.new(0, 0.56 + root.Size.Y / 2, 0) * root.PivotOffset)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = seat, root, root
	model.Parent = tank.Model
	return model
end

-- After anyone gets in or out: who moves it, who fills the empty seats, and what can be entered.
local function settle(tank: Tank)
	if tank.Health <= 0 then
		return
	end
	local manned, full = next(tank.Riders) ~= nil, true
	for role in tank.Seats do
		full = full and tank.Riders[role] ~= nil
	end
	if full then
		tank.Crew = nil
	elseif manned and not tank.Crew and Combat.Live then
		task.spawn(crew, tank)
	end
	for role, prompt in tank.Prompts do
		prompt.Enabled = tank.Riders[role] == nil
		local shown = tank.Dummies[role]
		if tank.Crew and not tank.Riders[role] and tank.Kind == "Truck" then
			tank.Dummies[role] = shown or dummy(tank, role)
		elseif shown then
			shown:Destroy()
			tank.Dummies[role] = nil
		end
	end
	local engine = tank.Body:FindFirstChild("Engine") :: Sound?
	if manned or tank.Crew then
		tank.Body.Anchored = false
		local driver = tank.Riders.Driver
		tank.Body:SetNetworkOwner(if driver then driver.Player else nil)
		if engine and not engine.Playing then
			engine:Play()
		end
	else
		tank.Body.Anchored = true
		tank.Empty = os.clock()
		if engine then
			engine:Stop()
		end
	end
end

local function enter(tank: Tank, unit: Unit, role: string)
	if tank.Riders[role] or tank.Health <= 0 or not unit.Alive or unit.Riding or not unit.Player then
		return
	end
	Soldiers.pose(unit, "Stand", 0)
	tank.Riders[role] = unit
	unit.Riding = tank.Model
	unit.SafeUntil = 0
	tank.Prompts[role].Enabled = false
	local shown = tank.Dummies[role]
	if shown then
		shown:Destroy()
		tank.Dummies[role] = nil
	end
	local gun = unit.Model:FindFirstChild("Gun")
	if gun then
		gun:Destroy()
	end
	tank.Body.Anchored = true -- or the seat drags the vehicle to the soldier
	tank.Seats[role]:Sit(unit.Humanoid)
	task.wait(0.3)
	settle(tank)
end

local function leave(tank: Tank, role: string)
	local unit = tank.Riders[role]
	if not unit then
		return
	end
	tank.Riders[role] = nil
	unit.Riding = nil
	if unit.Humanoid.Parent then
		unit.Humanoid.Sit = false
	end
	local hold = tank.Seats[role]:FindFirstChild("SeatWeld")
	if hold then
		hold:Destroy() -- or moving the soldier takes the vehicle along
	end
	settle(tank)
	if unit.Alive then
		Soldiers.holdGun(unit)
		-- out through the side with room for it, else over the top
		local half = tank.Body.Size.X / 2
		local out = tank.Body.CFrame * V(0, 7, 0)
		for _, x in { -1, 1 } do
			local side = tank.Body.CFrame * V(x * (half + 3.3), 3, 0)
			if Combat.clear(tank.Body.CFrame * V(x * (half + 0.6), 3, 0), side) then
				out = side
				break
			end
		end
		task.wait() -- let the seat let go first
		unit.Model:PivotTo(CFrame.new(out))
	end
end
local function empty(tank: Tank)
	for role in table.clone(tank.Riders) :: { [string]: Unit } do
		leave(tank, role)
	end
end

function Tanks.spawn(team: string, kind: string)
	local tank = build(team, kind, Tanks.place(team, kind) + V(0, Config.Vehicles[kind].Ride + 1, 0))
	tanks[team .. kind] = tank
	for role, prompt in tank.Prompts do
		prompt.Triggered:Connect(function(player: Player)
			local unit = Soldiers.forPlayer(player)
			if not unit then
				return
			end
			if unit.Team ~= team then
				Net.Fx:FireClient(player, "Toast", { Text = if kind == "Tank" then "That is an enemy tank. Destroy it with a rocket, a drone or artillery" else "That is an enemy gun truck. Shoot it, or use a rocket" })
				return
			end
			enter(tank, unit, role)
		end)
		tank.Seats[role]:GetPropertyChangedSignal("Occupant"):Connect(function()
			if tank.Riders[role] and not tank.Seats[role].Occupant then
				leave(tank, role)
			end
		end)
	end
end

----------------------------------------------------------------------------------------------------
-- Damage
----------------------------------------------------------------------------------------------------
local function destroy(tank: Tank, by: Unit, weapon: string)
	tank.Health = 0
	tank.Model:SetAttribute("Health", 0)
	for _, prompt in tank.Prompts do
		prompt.Enabled = false
	end
	local riders = table.clone(tank.Riders) :: { [string]: Unit }
	empty(tank)
	tank.Crew = nil
	tank.Body.Anchored = true
	local engine = tank.Body:FindFirstChild("Engine")
	if engine then
		engine:Destroy()
	end
	Net.Fx:FireAllClients("Blast", { At = tank.Body.Position + V(0, 2, 0), Size = 2.2 })
	for _, p in tank.Model:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 then
			p.Color, p.Material = p.Color:Lerp(rgb(22, 20, 18), 0.85), Enum.Material.CorrodedMetal
			if p:IsA("MeshPart") then
				p.TextureID = ""
			end
			local skin = p:FindFirstChildOfClass("SurfaceAppearance")
			if skin then
				skin:Destroy()
			end
		end
	end
	local smoke = Instance.new("Smoke")
	smoke.Color, smoke.Opacity, smoke.Size, smoke.RiseVelocity = rgb(30, 28, 26), 0.35, 14, 12
	smoke.Parent = tank.Body
	for _, unit in riders do
		Combat.hurt(unit, 999, by, weapon, false, 0, V(0, 1, 0))
	end
	if by.Player then
		local paid = Progress.pay(by.Player, if tank.Kind == "Tank" then Config.Coins.Tank else Config.Coins.Truck)
		Progress.addXp(by.Player, if tank.Kind == "Tank" then Config.Xp.Tank else Config.Xp.Truck)
		Net.Fx:FireClient(by.Player, "Pay", { Text = if tank.Kind == "Tank" then "TANK DESTROYED" else "GUN TRUCK DESTROYED", Coins = paid })
	end
	dueAt[tank.Team .. tank.Kind] = os.clock() + tank.Spec.Respawn
	task.delay(25, function()
		tank.Model:Destroy()
	end)
	tanks[tank.Team .. tank.Kind] = nil
end

local function wound(tank: Tank, power: number, by: Unit, weapon: string)
	tank.Health -= power
	if by.Player then
		Net.Fx:FireClient(by.Player, "Struck", { Kill = tank.Health <= 0 })
	end
	if tank.Health <= 0 then
		destroy(tank, by, weapon)
		return
	end
	tank.Model:SetAttribute("Health", tank.Health / tank.Spec.Health)
	for _, unit in tank.Riders do
		if unit.Player and power > 30 then
			Net.Fx:FireClient(unit.Player, "Hurt", { From = by.Root.Position, Amount = 40 })
		end
	end
end

Combat.onBlast = function(at: Vector3, by: Unit, weapon: string)
	for _, tank in table.clone(tanks) :: { [string]: Tank } do
		local power = tank.Spec.Hurt[weapon]
		local p = tank.Body.CFrame:PointToObjectSpace(at)
		local half = tank.Body.Size / 2 + V(2.5, 4, 2.5)
		if power and tank.Team ~= by.Team and math.abs(p.X) < half.X and math.abs(p.Y) < half.Y and math.abs(p.Z) < half.Z then
			-- thin armour at the back
			wound(tank, power * (if p.Z > tank.Body.Size.Z * 0.4 then 1.5 else 1), by, weapon)
		end
	end
end
Combat.onBullet = function(part: Instance, by: Unit, damage: number)
	for _, tank in tanks do
		if tank.Team ~= by.Team and tank.Spec.Bullet > 0 and part:IsDescendantOf(tank.Model) then
			wound(tank, damage * tank.Spec.Bullet, by, "Bullet")
			return
		end
	end
end

----------------------------------------------------------------------------------------------------
-- The gun
----------------------------------------------------------------------------------------------------
local function point(tank: Tank, yaw: number, pitch: number)
	tank.Model:SetAttribute("Yaw", yaw)
	tank.Model:SetAttribute("Pitch", pitch)
end
local function barrel(tank: Tank, yaw: number, pitch: number): CFrame -- at the muzzle, looking down it
	local ring = tank.Model:GetAttribute("Ring") :: Vector3 -- the pivot itself swings with the turret
	return tank.Body.CFrame * CFrame.new(ring) * CFrame.Angles(0, yaw, 0) * CFrame.new(tank.Pivot - ring) * CFrame.Angles(pitch, 0, 0) * CFrame.new(0, 0, -tank.Muzzle)
end
-- Is the gun ready? If so, it now isn't.
local function load(tank: Tank): boolean
	local now = os.clock()
	if tank.Health <= 0 or now < tank.Loaded - 0.05 then -- a little early, or a late packet costs a round
		return false
	end
	local wait = tank.Spec.Reload
	if tank.Kind == "Truck" then
		tank.Belt -= 1
		if tank.Belt > 0 then
			wait = 60 / Config.Weapons.Heavy.Rpm
		else
			tank.Belt = Config.Weapons.Heavy.Mag
		end
		tank.Model:SetAttribute("Belt", tank.Belt)
	end
	tank.Loaded = math.max(tank.Loaded, now - 0.1) + wait
	if wait > 1 then
		tank.Model:SetAttribute("Loaded", workspace:GetServerTimeNow() + wait)
	end
	return true
end
local function fire(tank: Tank, by: Unit, yaw: number, pitch: number)
	if not load(tank) then
		return
	end
	point(tank, yaw, pitch)
	local at = barrel(tank, yaw, pitch)
	if tank.Kind == "Tank" then
		Support.shoot(by, "Cannon", at.Position, at.LookVector, Config.Cannon, { tank.Model })
	else
		Combat.botRound(by, "Heavy", at.Position, at.LookVector)
	end
end

local function mine(unit: Unit): (Tank?, string)
	for _, tank in tanks do
		for role, rider in tank.Riders do
			if rider == unit then
				return tank, role
			end
		end
	end
	return nil, ""
end
local function angles(tank: Tank?, role: string, yaw: any, pitch: any): (number?, number)
	if not tank or role ~= tank.Aimer or type(yaw) ~= "number" or type(pitch) ~= "number" or yaw ~= yaw or pitch ~= pitch or math.abs(yaw) > 100 then
		return nil, 0
	end
	return yaw, math.clamp(pitch, tank.Spec.Low, tank.Spec.High)
end

function Combat.requests.TankAim(unit, _, yaw, pitch)
	local tank, role = mine(unit)
	local y, p = angles(tank, role, yaw, pitch)
	if tank and y then
		point(tank, y, p)
	end
end
function Combat.requests.TankFire(unit, _, yaw, pitch)
	local tank, role = mine(unit)
	local y, p = angles(tank, role, yaw, pitch)
	if tank and y and tank.Kind == "Tank" then
		fire(tank, unit, y, p)
	end
end
-- The truck's gun works like a soldier's: his machine flies the round, this checks it.
function Combat.requests.TankShot(unit, player, shotId, origin, dir)
	local tank, role = mine(unit)
	if not tank or tank.Kind ~= "Truck" or role ~= "Gunner" or type(shotId) ~= "number" or shotId ~= shotId or not (Rules.finite(origin) and Rules.finite(dir)) then
		return
	end
	local at = barrel(tank, (tank.Model:GetAttribute("Yaw") or 0) :: number, (tank.Model:GetAttribute("Pitch") or 0) :: number)
	if (origin - at.Position).Magnitude > 16 or math.abs(dir.Magnitude - 1) > 0.01 or dir:Dot(at.LookVector) < 0.85 or not load(tank) then
		return
	end
	Combat.track(unit, player, "Heavy", Config.Weapons.Heavy, shotId, origin, { dir }, tank.Model)
end
function Combat.requests.TankLeave(unit)
	local tank, role = mine(unit)
	if tank then
		leave(tank, role)
	end
end

-- An enemy vehicle this soldier could put a rocket into.
function Tanks.target(unit: Unit): BasePart?
	for _, tank in tanks do
		local d = (tank.Body.Position - unit.Head.Position).Magnitude
		if tank.Team ~= unit.Team and d > 45 and d < 260 then
			local hit = workspace:Raycast(unit.Head.Position, tank.Body.Position - unit.Head.Position, Combat.Cover)
			if hit and hit.Instance:IsDescendantOf(tank.Model) then
				return tank.Body
			end
		end
	end
	return nil
end

----------------------------------------------------------------------------------------------------
-- Bot crews
----------------------------------------------------------------------------------------------------
-- Does what the players in it don't: everything, or just the driving or the gun.
crew = function(tank: Tank)
	local unit = ({ Name = if tank.Kind == "Tank" then "[BOT] Tank crew" else "[BOT] Truck crew", Team = tank.Team, Model = tank.Model, Root = tank.Body, Head = tank.Body, Alive = true, Stats = { Kills = 0, Deaths = 0 }, Hurt = {} } :: any) :: Unit
	tank.Crew = unit
	settle(tank)
	local spec = tank.Spec
	local state: Drive.State = { Speed = 0, Yaw = nil }
	local yaw, pitch = (tank.Model:GetAttribute("Yaw") or 0) :: number, (tank.Model:GetAttribute("Pitch") or 0) :: number
	local stuck, backing, thought, burst = 0, 0, 0, 0
	local waiting = false -- behind another vehicle of ours
	local target: Unit? = nil
	local swing = 1
	while tank.Crew == unit and tank.Health > 0 and Combat.Live do
		local dt = RunService.Heartbeat:Wait()
		local body = tank.Body
		-- by road: across country there are trenches, walls and woods
		local goal = Tanks.objective
		local x, z = Rules.byRoad(Config.Road, body.Position.X, body.Position.Z, goal.X, goal.Z, 32)
		local to = body.CFrame:PointToObjectSpace(Vector3.new(x, body.Position.Y, z))
		local away = ((goal - body.Position) * V(1, 0, 1)).Magnitude
		if V(to.X, 0, to.Z).Magnitude < 14 then
			away = 0 -- as near as the road goes; it covers the rest from here
		end
		local bend = math.atan2(to.X, -to.Z)
		local throttle, steer = 0, 0
		if os.clock() < backing then
			throttle, steer = -1, swing
		elseif away > spec.BotStop and not waiting then
			steer = math.clamp(bend * 2, -1, 1)
			throttle = if math.abs(bend) < 0.7 then 0.75 else 0.15
			stuck = if (body.AssemblyLinearVelocity * V(1, 0, 1)).Magnitude < 2 then stuck + dt else 0
			if stuck > 2.5 then
				stuck, backing, swing = 0, os.clock() + 2.4, if math.random() < 0.5 then 1 else -1
			end
		end
		if not tank.Riders.Driver then
			Drive.step(body, state, throttle, steer, dt, ground)
		else
			state.Speed, state.Yaw, stuck = 0, nil, 0
		end

		if os.clock() > thought then
			thought = os.clock() + 0.5
			waiting = false
			for _, o in tanks do
				local p = body.CFrame:PointToObjectSpace(o.Body.Position)
				waiting = waiting or (o ~= tank and o.Team == tank.Team and p.Z < 0 and p.Z > -36 and math.abs(p.X) < 10)
			end
			target = nil
			local best = spec.BotSight * Sky.Sight
			local eye = body.Position + V(0, 6, 0)
			for _, u in Soldiers.Units do
				local d = (u.Head.Position - eye).Magnitude
				if u.Alive and u.Team ~= tank.Team and (not u.Riding or u.Riding:GetAttribute("Open")) and d > (if tank.Kind == "Tank" then 25 else 8) and d < best then
					local hit = workspace:Raycast(eye, u.Head.Position - eye, Combat.Cover)
					if not hit or hit.Instance:IsDescendantOf(tank.Model) or (hit.Position - u.Head.Position).Magnitude < 2 then
						target, best = u, d
					end
				end
			end
		end
		if tank.Riders[tank.Aimer] then
			continue
		end
		local aim: Vector3? = if target and target.Alive then target.Root.Position - V(0, if tank.Kind == "Tank" then 1.5 else 0, 0) else nil
		for _, o in if aim then {} else tanks do
			local there = o.Body.Position
			if o.Team ~= tank.Team and (tank.Kind == "Tank" or o.Kind == "Truck") and (there - body.Position).Magnitude < spec.BotSight * Sky.Sight and Combat.clear(body.Position + V(0, 8, 0), there + V(0, 8, 0)) then
				aim = there
			end
		end
		local wantYaw, wantPitch = 0, 0
		if aim then
			wantYaw, wantPitch = Drive.aimAt(body, tank.Aim, aim, spec)
		end
		yaw = Drive.turnTo(yaw, wantYaw, spec.Swing * 0.6 * dt)
		pitch = Drive.turnTo(pitch, wantPitch, 0.3 * dt)
		if math.abs(((tank.Model:GetAttribute("Yaw") or 0) :: number) - yaw) > 0.02 then
			point(tank, yaw, pitch)
		end
		if aim and math.abs(yaw - wantYaw) < 0.02 and math.abs(pitch - wantPitch) < 0.02 and os.clock() > tank.Loaded + (if tank.Kind == "Tank" then 2.5 else 0) and os.clock() > burst then
			if tank.Kind == "Truck" and tank.Belt % 9 == 0 then
				burst = os.clock() + 0.8 + math.random() -- short bursts
			end
			local err = if tank.Kind == "Tank" then 0.012 else 0.03 -- tank: about 3 studs off at 250
			fire(tank, unit, yaw + (math.random() - 0.5) * 2 * err, pitch + (math.random() - 0.5) * err)
		end
	end
	if tank.Crew == unit then
		tank.Crew = nil
	end
	settle(tank)
end

-- Runs for as long as the server does.
function Tanks.run()
	findCrushable()
	for _, team in { "Red", "Blue" } do
		for kind, spec in Config.Vehicles do
			dueAt[team .. kind] = os.clock() + spec.First
		end
	end
	local mended = os.clock()
	while Combat.Live do
		task.wait(0.25)
		if os.clock() > mended + 10 then
			mended = os.clock()
			mend()
		end
		for _, team in { "Red", "Blue" } do
			for kind in Config.Vehicles do
				if not tanks[team .. kind] and os.clock() > dueAt[team .. kind] and Tanks.buy(team, kind) then
					Tanks.spawn(team, kind)
				end
			end
		end
		for _, tank in table.clone(tanks) :: { [string]: Tank } do
			for role, unit in table.clone(tank.Riders) :: { [string]: Unit } do
				if not unit.Alive then
					leave(tank, role)
				end
			end
			if not next(tank.Riders) and not tank.Crew and os.clock() - tank.Empty > tank.Spec.BotAfter then
				task.spawn(crew, tank)
			end
			-- anyone in front of it when it moves should have moved
			local speed = tank.Body.AssemblyLinearVelocity
			local by = tank.Riders.Driver or tank.Crew
			if by and speed.Magnitude > 1.5 and next(crushable) then
				crush(tank)
			end
			if by and speed.Magnitude > 7 then
				local half = tank.Body.Size / 2 + V(0.9, 2.8, 1.5)
				for _, u in Soldiers.Units do
					if u.Alive and u.Team ~= tank.Team and not u.Riding then
						local p = tank.Body.CFrame:PointToObjectSpace(u.Root.Position)
						if math.abs(p.X) < half.X and math.abs(p.Z) < half.Z and math.abs(p.Y) < half.Y then
							Combat.hurt(u, 999, by, tank.Kind, false, 0, speed.Unit)
						end
					end
				end
			end
		end
	end
end

return Tanks
