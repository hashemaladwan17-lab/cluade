--!strict
-- One tank for each army. Any soldier of that army can climb in; left alone for a while, a bot crew
-- takes it to the front. Rockets, drones, artillery and the other tank can destroy it, bullets can't.
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.War.Config)
local Drive = require(ReplicatedStorage.War.Drive)
local Combat = require(script.Parent.Combat)
local Net = require(script.Parent.Net)
local Rules = require(ReplicatedStorage.War.Rules)
local Progress = require(script.Parent.Progress)
local Soldiers = require(script.Parent.Soldiers)
local Support = require(script.Parent.Support)

type Unit = Soldiers.Unit
type Tank = {
	Team: string,
	Model: Model,
	Body: BasePart,
	Seat: Seat,
	Prompt: ProximityPrompt,
	Health: number,
	Driver: Unit?,
	Crew: Unit?, -- the bot crew, a stand-in that gets the credit for its kills
	Empty: number, -- since when nobody has been in it
	Loaded: number, -- when the next shell is ready
	Pivot: Vector3, -- of the barrel, in hull space
	Aim: Vector3, -- on the turret's axis at the barrel's height: aim from here and the barrel lines up
	Muzzle: number, -- from pivot to muzzle
}

local V, rgb = Vector3.new, Color3.fromRGB
local Tanks = {
	place = (function(): CFrame
		return CFrame.identity
	end) :: (string) -> CFrame, -- set by Match
	objective = Vector3.zero,
}
local tanks: { [string]: Tank } = {}
local dueAt: { [string]: number } = {}

local folder = Instance.new("Folder")
folder.Name = "Vehicles"
folder.Parent = workspace

local ground = RaycastParams.new()
ground.FilterDescendantsInstances = { folder, workspace:WaitForChild("Soldiers") }

-- A tank goes straight through sandbags, road barriers and fences, and leaves them pressed into the ground.
PhysicsService:RegisterCollisionGroup("Tank")
PhysicsService:RegisterCollisionGroup("Crushable")
PhysicsService:CollisionGroupSetCollidable("Tank", "Crushable", false)
ground.CollisionGroup = "Tank"
local crushable: { [Instance]: PVInstance } = {} -- part -> the thing it belongs to
local crushed: { [PVInstance]: CFrame } = {} -- where it stood
local inReach = OverlapParams.new()
inReach.FilterType = Enum.RaycastFilterType.Include
local function findCrushable()
	local map, parts = workspace:FindFirstChild("Map"), {}
	for _, thing in if map and not next(crushable) then map:GetChildren() else {} do
		if thing:IsA("PVInstance") and (thing.Name:match("^Sandbag") or thing.Name:match("^Barrier") or thing.Name:match("^Fence")) then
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
	for _, p in workspace:GetPartBoundsInBox(tank.Body.CFrame, V(12, 7, 27), inReach) do
		local thing = crushable[p]
		if thing and not crushed[thing] then
			local at = thing:GetPivot()
			local tall = if thing:IsA("Model") then thing:GetExtentsSize().Y else (thing :: BasePart).Size.Y
			crushed[thing] = at
			thing:PivotTo(at - V(0, tall * 0.75, 0))
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Building one
----------------------------------------------------------------------------------------------------
-- A stand-in for a missing model: right size and outline, front toward -Z, standing on y = 0.
local function plainTank(cloth: Color3): Model
	local model = Instance.new("Model")
	local dark = cloth:Lerp(Color3.new(), 0.45)
	local function group(name: string): (Vector3, CFrame, Color3, Enum.PartType?) -> ()
		local g = Instance.new("Model")
		g.Name = name
		g.Parent = model
		return function(size, at, color, shape)
			local p = Instance.new("Part")
			p.Shape = shape or Enum.PartType.Block
			p.Size, p.CFrame, p.Color, p.Material = size, at, color, Enum.Material.Metal
			p.Parent = g
		end
	end
	local hull, turret, barrel = group("Hull"), group("Turret"), group("Barrel")
	local C = CFrame.new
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
	for name, at in ({ TurretRing = V(0, 4.8, 0.5), BarrelPivot = V(0, 6, -5.8), Muzzle = V(0, 6, -21.6) } :: { [string]: Vector3 }) do
		local a = Instance.new("Attachment")
		a.Name = name
		a.Parent = model:FindFirstChildWhichIsA("BasePart", true)
		a.WorldPosition = at
	end
	return model
end

local function build(team: string, at: CFrame): Tank
	local side = Config.Teams[team]
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local vehicles = assets and assets:FindFirstChild("Vehicles")
	local source = vehicles and vehicles:FindFirstChild("Tank_" .. side.Gear)
	local model = if source and source:IsA("Model") then source:Clone() else plainTank(side.Cloth)
	model.Name = "Tank"
	local box, size = model:GetBoundingBox()
	-- work in a frame that sits on the ground under the hull, facing the way the model faces
	local base = CFrame.new(box.Position - V(0, size.Y / 2, 0)) * (if source then (source :: Model):GetPivot().Rotation else CFrame.identity)
	local function point(name: string, fallback: Vector3): Vector3
		local a = model:FindFirstChild(name, true)
		return if a and a:IsA("Attachment") then base:PointToObjectSpace(a.WorldPosition) else fallback
	end
	local t = Config.Tank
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
	local body = root("Body", V(11.4, 4.4, 23), V(0, 0.4, 0))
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
	local eye = root("Eye", Vector3.one * 0.2, V(0, size.Y - t.Ride + 1.2, 1))
	local seat = Instance.new("Seat")
	seat.Size, seat.Transparency, seat.CanCollide, seat.CanTouch, seat.CanQuery = V(2, 0.4, 2), 1, false, false, false
	seat.CFrame = base * CFrame.new(lift + V(0, -1.4, 0))
	seat.Parent = model
	for _, p in { eye, seat :: BasePart } do
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1, w.Parent = body, p, p
	end
	for _, p in { turretRoot, barrelRoot, eye, seat :: BasePart } do
		p.Massless = true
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
	local p = Instance.new("ProximityPrompt")
	p.ActionText, p.ObjectText, p.HoldDuration = "Drive", "Tank", 0.8
	p.MaxActivationDistance, p.RequiresLineOfSight = 19, false
	p.KeyboardKeyCode, p.GamepadKeyCode = Enum.KeyCode.E, Enum.KeyCode.DPadDown
	p.Parent = body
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
	return { Team = team, Model = model, Body = body, Seat = seat, Prompt = p, Health = t.Health, Driver = nil, Crew = nil, Empty = os.clock(), Loaded = 0, Pivot = pivotInBody, Aim = aimFrom, Muzzle = (muzzle - pivot).Magnitude }
end

----------------------------------------------------------------------------------------------------
-- Getting in and out
----------------------------------------------------------------------------------------------------
local function park(tank: Tank)
	tank.Body.Anchored = true
	tank.Empty = os.clock()
	tank.Prompt.Enabled = true
	local engine = tank.Body:FindFirstChild("Engine")
	if engine and engine:IsA("Sound") then
		engine:Stop()
	end
end

local function wake(tank: Tank, owner: Player?)
	tank.Body.Anchored = false
	tank.Body:SetNetworkOwner(owner)
	local engine = tank.Body:FindFirstChild("Engine")
	if engine and engine:IsA("Sound") then
		engine:Play()
	end
end

local function enter(tank: Tank, unit: Unit)
	if tank.Driver or tank.Health <= 0 or not unit.Alive or unit.Riding or not unit.Player then
		return
	end
	tank.Crew = nil -- a bot crew makes way
	tank.Driver = unit
	unit.Riding = tank.Model
	unit.SafeUntil = 0
	tank.Prompt.Enabled = false
	tank.Seat:Sit(unit.Humanoid)
	wake(tank, unit.Player)
end

local function leave(tank: Tank)
	local unit = tank.Driver
	if not unit then
		return
	end
	tank.Driver = nil
	unit.Riding = nil
	if unit.Humanoid.Parent then
		unit.Humanoid.Sit = false
	end
	if tank.Health > 0 then
		park(tank)
	end
	if unit.Alive then
		-- out through the side with room for it, else over the top
		local out = tank.Body.CFrame * V(0, 7, 0)
		for _, x in { -9, 9 } do
			local side = tank.Body.CFrame * V(x, 3, 0)
			if Combat.clear(tank.Body.CFrame * V(x * 0.7, 3, 0), side) then
				out = side
				break
			end
		end
		task.wait() -- let the seat let go first
		unit.Model:PivotTo(CFrame.new(out))
	end
end

function Tanks.spawn(team: string)
	local tank = build(team, Tanks.place(team) + V(0, Config.Tank.Ride + 1, 0))
	tanks[team] = tank
	tank.Prompt.Triggered:Connect(function(player: Player)
		local unit = Soldiers.forPlayer(player)
		if not unit then
			return
		end
		if unit.Team ~= team then
			Net.Fx:FireClient(player, "Toast", { Text = "That is an enemy tank. Destroy it with a rocket, a drone or artillery" })
			return
		end
		enter(tank, unit)
	end)
	tank.Seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		if tank.Driver and not tank.Seat.Occupant then
			leave(tank)
		end
	end)
end

----------------------------------------------------------------------------------------------------
-- Damage
----------------------------------------------------------------------------------------------------
local function destroy(tank: Tank, by: Unit, weapon: string)
	tank.Health = 0
	tank.Model:SetAttribute("Health", 0)
	tank.Prompt.Enabled = false
	local driver = tank.Driver
	leave(tank)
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
	if driver then
		Combat.hurt(driver, 999, by, weapon, false, 0, V(0, 1, 0))
	end
	if by.Player then
		local paid = Progress.pay(by.Player, Config.Coins.Tank)
		Progress.addXp(by.Player, Config.Xp.Tank)
		Net.Fx:FireClient(by.Player, "Pay", { Text = "TANK DESTROYED", Coins = paid })
	end
	dueAt[tank.Team] = os.clock() + Config.Tank.Respawn
	task.delay(25, function()
		tank.Model:Destroy()
	end)
	tanks[tank.Team] = nil
end

Combat.onBlast = function(at: Vector3, by: Unit, weapon: string)
	local power = Config.Tank.Hurt[weapon]
	if not power then
		return
	end
	for _, tank in table.clone(tanks) :: { [string]: Tank } do
		local p = tank.Body.CFrame:PointToObjectSpace(at)
		local half = tank.Body.Size / 2 + V(2.5, 4, 2.5)
		if tank.Team ~= by.Team and math.abs(p.X) < half.X and math.abs(p.Y) < half.Y and math.abs(p.Z) < half.Z then
			if p.Z > tank.Body.Size.Z * 0.4 then
				power *= 1.5 -- thin armour at the back
			end
			tank.Health -= power
			if by.Player then
				Net.Fx:FireClient(by.Player, "Struck", { Kill = tank.Health <= 0 })
			end
			if tank.Health <= 0 then
				destroy(tank, by, weapon)
			else
				tank.Model:SetAttribute("Health", tank.Health / Config.Tank.Health)
				if tank.Driver and tank.Driver.Player then
					Net.Fx:FireClient(tank.Driver.Player, "Hurt", { From = by.Root.Position, Amount = 40 })
				end
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- The gun
----------------------------------------------------------------------------------------------------
local function fire(tank: Tank, by: Unit, yaw: number, pitch: number)
	if os.clock() < tank.Loaded or tank.Health <= 0 then
		return
	end
	tank.Loaded = os.clock() + Config.Tank.Reload
	tank.Model:SetAttribute("Loaded", workspace:GetServerTimeNow() + Config.Tank.Reload)
	tank.Model:SetAttribute("Yaw", yaw)
	tank.Model:SetAttribute("Pitch", pitch)
	-- the pivot itself swings with the turret
	local ring = tank.Model:GetAttribute("Ring") :: Vector3
	local aim = tank.Body.CFrame * CFrame.new(ring) * CFrame.Angles(0, yaw, 0) * CFrame.new(tank.Pivot - ring) * CFrame.Angles(pitch, 0, 0)
	Support.shoot(by, "Cannon", aim * V(0, 0, -tank.Muzzle), aim.LookVector, Config.Cannon, { tank.Model })
end

local function mine(unit: Unit): Tank?
	local tank = tanks[unit.Team]
	return if tank and tank.Driver == unit then tank else nil
end
local function angles(yaw: any, pitch: any): (number?, number)
	if type(yaw) ~= "number" or type(pitch) ~= "number" or yaw ~= yaw or pitch ~= pitch or math.abs(yaw) > 100 then
		return nil, 0
	end
	return yaw, math.clamp(pitch, Config.Tank.Low, Config.Tank.High)
end

function Combat.requests.TankAim(unit, _, yaw, pitch)
	local tank, y, p = mine(unit), angles(yaw, pitch)
	if tank and y then
		tank.Model:SetAttribute("Yaw", y)
		tank.Model:SetAttribute("Pitch", p)
	end
end
function Combat.requests.TankFire(unit, _, yaw, pitch)
	local tank, y, p = mine(unit), angles(yaw, pitch)
	if tank and y then
		fire(tank, unit, y, p)
	end
end
function Combat.requests.TankLeave(unit)
	local tank = mine(unit)
	if tank then
		leave(tank)
	end
end

-- An enemy tank this soldier could put a rocket into.
function Tanks.target(unit: Unit): BasePart?
	for team, tank in tanks do
		local d = (tank.Body.Position - unit.Head.Position).Magnitude
		if team ~= unit.Team and d > 45 and d < 260 then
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
local function crew(tank: Tank)
	local unit = ({ Name = "[BOT] Tank crew", Team = tank.Team, Model = tank.Model, Root = tank.Body, Head = tank.Body, Alive = true, Stats = { Kills = 0, Deaths = 0 }, Hurt = {} } :: any) :: Unit
	tank.Crew = unit
	wake(tank, nil)
	local state: Drive.State = { Speed = 0, Yaw = nil }
	local yaw, pitch, stuck, backing, thought = 0, 0, 0, 0, 0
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
		local bend = math.atan2(to.X, -to.Z)
		local throttle, steer = 0, 0
		if os.clock() < backing then
			throttle, steer = -1, swing
		elseif away > Config.Tank.BotStop then
			steer = math.clamp(bend * 2, -1, 1)
			throttle = if math.abs(bend) < 0.7 then 0.75 else 0.15
			stuck = if (body.AssemblyLinearVelocity * V(1, 0, 1)).Magnitude < 2 then stuck + dt else 0
			if stuck > 2.5 then
				stuck, backing, swing = 0, os.clock() + 2.4, if math.random() < 0.5 then 1 else -1
			end
		end
		Drive.step(body, state, throttle, steer, dt, ground)

		if os.clock() > thought then
			thought = os.clock() + 0.5
			target = nil
			local best = Config.Tank.BotSight
			local eye = body.Position + V(0, 6, 0)
			for _, u in Soldiers.Units do
				local d = (u.Head.Position - eye).Magnitude
				if u.Alive and u.Team ~= tank.Team and not u.Riding and d > 25 and d < best then
					local hit = workspace:Raycast(eye, u.Head.Position - eye, Combat.Cover)
					if not hit or hit.Instance:IsDescendantOf(tank.Model) or (hit.Position - u.Head.Position).Magnitude < 2 then
						target, best = u, d
					end
				end
			end
		end
		local other = tanks[if tank.Team == "Red" then "Blue" else "Red"]
		local aim: Vector3? = if target and target.Alive then target.Root.Position - V(0, 1.5, 0) elseif other and (other.Body.Position - body.Position).Magnitude < Config.Tank.BotSight and Combat.clear(body.Position + V(0, 8, 0), other.Body.Position + V(0, 8, 0)) then other.Body.Position else nil
		local wantYaw, wantPitch = 0, 0
		if aim then
			wantYaw, wantPitch = Drive.aimAt(body, tank.Aim, aim)
		end
		yaw = Drive.turnTo(yaw, wantYaw, Config.Tank.Swing * 0.6 * dt)
		pitch = Drive.turnTo(pitch, wantPitch, 0.3 * dt)
		if math.abs(((tank.Model:GetAttribute("Yaw") or 0) :: number) - yaw) > 0.02 then
			tank.Model:SetAttribute("Yaw", yaw)
			tank.Model:SetAttribute("Pitch", pitch)
		end
		if aim and math.abs(yaw - wantYaw) < 0.02 and math.abs(pitch - wantPitch) < 0.02 and os.clock() > tank.Loaded + 2.5 then
			local err = 0.012 -- about 3 studs off at 250
			fire(tank, unit, yaw + (math.random() - 0.5) * 2 * err, pitch + (math.random() - 0.5) * err)
		end
	end
	if tank.Crew == unit then
		tank.Crew = nil
	end
	if tank.Health > 0 and not tank.Driver then
		park(tank)
	end
end

function Tanks.clear()
	for _, tank in tanks do
		tank.Crew = nil
		leave(tank)
		tank.Model:Destroy()
	end
	table.clear(tanks)
	for thing, at in crushed do
		thing:PivotTo(at)
	end
	table.clear(crushed)
	folder:ClearAllChildren()
end

-- Runs for as long as the battle does.
function Tanks.run()
	findCrushable()
	for _, team in { "Red", "Blue" } do
		dueAt[team] = os.clock() + Config.Tank.First
	end
	while Combat.Live do
		local dt = task.wait(0.25)
		for _, team in { "Red", "Blue" } do
			local tank = tanks[team]
			if not tank then
				if os.clock() > dueAt[team] then
					Tanks.spawn(team)
				end
				continue
			end
			if tank.Driver and not tank.Driver.Alive then
				leave(tank)
			end
			if not tank.Driver and not tank.Crew and os.clock() - tank.Empty > Config.Tank.BotAfter then
				task.spawn(crew, tank)
			end
			-- anyone in front of a moving tank should have moved
			local speed = tank.Body.AssemblyLinearVelocity
			local by = tank.Driver or tank.Crew
			if by and speed.Magnitude > 1.5 and next(crushable) then
				crush(tank)
			end
			if by and speed.Magnitude > 7 and dt > 0 then
				for _, u in Soldiers.Units do
					if u.Alive and u.Team ~= team and not u.Riding then
						local p = tank.Body.CFrame:PointToObjectSpace(u.Root.Position)
						if math.abs(p.X) < 6.6 and math.abs(p.Z) < 13 and math.abs(p.Y) < 5 then
							Combat.hurt(u, 999, by, "Tank", false, 0, speed.Unit)
						end
					end
				end
			end
		end
	end
end

return Tanks
