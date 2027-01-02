--!strict
-- The vehicles of both armies, one of each kind (see Config.Vehicles). Any soldier of that army can climb in and change
-- places inside; left alone for a while, a bot crew takes it to the front, and bots drive and shoot where no player does.
-- Rockets, drones, artillery, grenades and tank shells wear them down, and what they hit can break: see Rules.struck.
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.War.Config)
local Drive = require(ReplicatedStorage.War.Drive)
local Fly = require(ReplicatedStorage.War.Fly)
local Wing = require(ReplicatedStorage.War.Wing)
local Models = require(ReplicatedStorage.War.Models)
local Rules = require(ReplicatedStorage.War.Rules)
local Calendar = require(script.Parent.Calendar)
local Campaign = require(script.Parent.Campaign)
local Combat = require(script.Parent.Combat)
local Net = require(script.Parent.Net)
local Posts = require(script.Parent.Posts)
local Progress = require(script.Parent.Progress)
local Rig = require(script.Parent.Rig)
local Sky = require(script.Parent.Sky)
local Soldiers = require(script.Parent.Soldiers)
local Support = require(script.Parent.Support)
local Watch = require(script.Parent.Watch)

type Unit = Soldiers.Unit
type Mount = { Name: string, At: Drive.Mounting, Spec: Config.Mount, Ready: number, Belt: number } -- its machine gun: when it can fire again, and rounds left in the belt
export type Tank = {
	Key: string, -- into tanks
	Kind: string, -- into Config.Vehicles
	Spec: Config.Vehicle,
	Team: string,
	Model: Model,
	Body: BasePart,
	Seats: { [string]: Seat }, -- by role, see Config.Crew
	Doors: { Rig.Door },
	Repair: ProximityPrompt,
	Mounts: { [string]: Mount },
	Riders: { [string]: Unit },
	Dummies: { [string]: Model }, -- what you see of a bot crew
	Health: number,
	Parts: { [string]: number }, -- what is left of each, see Spec.Parts
	Shells: { [string]: number },
	Round: string, -- the one in the breech
	Loaded: number, -- when it is ready
	Smoke: number,
	Fixing: boolean,
	Held: boolean, -- a track is off: nothing moves it
	Fed: number, -- when it last got something from a depot
	Checked: number, -- when it was last looked over, see Tanks.overhaul
	Order: { At: Vector3, Until: number }?, -- what a player in it marked, for the bots of the crew
	Nerve: number, -- what the bot at a gun in the open still takes
	Crew: Unit?, -- the bot crew, a stand-in that gets the credit for its kills
	Empty: number, -- since when nobody has been in it
	Boarded: number, -- when a passenger last got in
	Home: CFrame, -- where it stood at first
	Away: boolean, -- an aircraft that a bot has to bring home
	Was: Vector3, -- its speed a moment ago, to notice when it hits something
	Spot: Vector3, -- where it was a moment ago
	Good: Vector3, -- where it was when it last moved no faster than it can
	Ahead: number, -- how many studs too far it has come since
	Last: { By: Unit, At: number }?, -- who hit it last, and when
	Eyes: RaycastParams, -- what the crew can't see through
	Hush: number, -- until then the bots at the guns don't notice it
	Sent: ((Tank) -> Wing.Ask?)?, -- where it goes, when headquarters flies it; see Tanks.send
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
	rear = (function(): Vector3 -- where reinforcements are needed: a while behind the front
		return Vector3.zero
	end) :: (string) -> Vector3,
	objective = Vector3.zero,
	All = {} :: { [string]: Tank },
	Radar = { Red = true, Blue = true } :: { [string]: boolean }, -- whose works: it tells the flak guns where to look, see Command
}
local tanks: { [string]: Tank } = Tanks.All -- by team and kind, "RedTank", and which one for the machine guns: "RedNest3"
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
PhysicsService:RegisterCollisionGroup("Border") -- the invisible walls around the valley and the airfields: planes go through
PhysicsService:RegisterCollisionGroup("Plane")
PhysicsService:CollisionGroupSetCollidable("Plane", "Border", false)
PhysicsService:CollisionGroupSetCollidable("Plane", "Crushable", false)
ground.CollisionGroup = "Tank"
local crushable: { [Instance]: PVInstance } = {} -- part -> the thing it belongs to
local crushed: { [PVInstance]: { At: CFrame, Until: number } } = {} -- where it stood, and when it is put up again
local inReach = OverlapParams.new()
inReach.FilterType = Enum.RaycastFilterType.Include
local function findCrushable()
	local map, parts = workspace:FindFirstChild("Map"), {}
	for _, thing in if map and not next(crushable) then map:GetChildren() else {} do
		if thing.Name == "Border" and thing:IsA("BasePart") then
			thing.CollisionGroup = "Border"
		end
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
		if thing and not crushed[thing] and not thing:GetAttribute("Open") then -- a gate that is up
			local at = thing:GetPivot()
			local tall = if thing:IsA("Model") then thing:GetExtentsSize().Y else (thing :: BasePart).Size.Y
			crushed[thing] = { At = at, Until = os.clock() + 300 }
			thing:PivotTo(at - V(0, tall * 0.75, 0))
		end
	end
end

-- The war goes on for hours: what was run over is put up again, when nobody is there to see it.
local function straighten()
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
-- Getting in and out
----------------------------------------------------------------------------------------------------
local crew: (Tank) -> ()
local drop: (Tank) -> ()

local function aloft(tank: Tank): boolean
	return tank.Spec.Air ~= nil and Fly.over(tank.Body, ground) > 1.5
end

local function toast(tank: Tank, text: string, good: boolean) -- for everybody in it
	for _, unit in tank.Riders do
		if unit.Player then
			Net.Fx:FireClient(unit.Player, "Toast", { Text = text, Good = good })
		end
	end
end
Tanks.toast = toast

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

local function rides(role: string): boolean -- a passenger's place, which no bot takes
	return Config.Crew[role].Rides == true
end

local function free(tank: Tank, door: Rig.Door): string?
	for _, role in door.Roles do
		if not tank.Riders[role] then
			return role
		end
	end
	return nil
end

-- After anyone gets in or out: who moves it, who fills the empty seats, and what can be entered.
local function settle(tank: Tank)
	if tank.Health <= 0 then
		return
	end
	local manned, full = next(tank.Riders) ~= nil, next(tank.Seats) ~= nil
	for role in tank.Seats do
		full = full and (rides(role) or tank.Riders[role] ~= nil)
	end
	if full then
		tank.Crew = nil
	elseif manned and not tank.Crew and Combat.Live then
		task.spawn(crew, tank)
	end
	for _, door in tank.Doors do
		door.Prompt.Enabled = free(tank, door) ~= nil
	end
	for role in tank.Seats do
		local rider, shown = tank.Riders[role], tank.Dummies[role]
		tank.Model:SetAttribute(role .. "Is", if rider then rider.Name elseif tank.Crew and not rides(role) then "Bot" else "")
		if tank.Crew and not rider and not rides(role) and tank.Spec.Open then
			tank.Dummies[role] = shown or dummy(tank, role)
		elseif shown then
			shown:Destroy()
			tank.Dummies[role] = nil
		end
	end
	local motor = tank.Body:FindFirstChild("Motor") :: Sound?
	local driver, flies = tank.Riders.Driver, tank.Spec.Air ~= nil
	if flies and (driver or tank.Crew) then
		if not tank.Model:GetAttribute("Started") then
			tank.Model:SetAttribute("Started", workspace:GetServerTimeNow())
		end
	elseif flies and not aloft(tank) then
		tank.Model:SetAttribute("Started", nil)
	end
	if manned or tank.Crew then
		if tank.Held or tank.Spec.Fixed then
			tank.Body.Anchored = true
		else
			if flies and not driver then -- it goes on the way it went, until a bot takes over
				local move, turn = tank.Body:FindFirstChild("Move") :: LinearVelocity, tank.Body:FindFirstChild("Turn") :: AlignOrientation
				move.VectorVelocity, turn.CFrame = tank.Body.AssemblyLinearVelocity, tank.Body.CFrame.Rotation
			end
			tank.Body.Anchored = false
			tank.Body:SetNetworkOwner(if driver then driver.Player else nil)
			tank.Was, tank.Spot, tank.Good, tank.Ahead = Vector3.zero, tank.Body.Position, tank.Body.Position, 0
		end
		if motor and not motor.Playing then
			motor:Play()
		end
	elseif flies and aloft(tank) then
		task.spawn(drop, tank)
	else
		tank.Body.Anchored = true
		tank.Empty = os.clock()
		if motor then
			motor:Stop()
		end
	end
end

-- The commander stands up in his hatch: he sees more, can use the gun on the roof, and can be shot.
local function hatch(tank: Tank, out: boolean)
	local unit, seat = tank.Riders.Commander, tank.Seats.Commander
	local hold = seat and seat:FindFirstChild("Hold") :: Weld?
	if not hold or out == (tank.Model:GetAttribute("HatchOut") == true) then
		return
	end
	hold.C0 += V(0, if out then Rig.In - Rig.Out else Rig.Out - Rig.In, 0)
	tank.Model:SetAttribute("HatchOut", out)
	if unit then
		unit.Out = out
	end
end

local function sit(tank: Tank, unit: Unit, role: string)
	tank.Riders[role] = unit
	local shown = tank.Dummies[role]
	if shown then
		shown:Destroy()
		tank.Dummies[role] = nil
	end
	local seat = tank.Seats[role]
	unit.Model:PivotTo(seat.CFrame * CFrame.new(0, 2, 0)) -- there already, or the seat pulls the vehicle to him
	seat:Sit(unit.Humanoid)
	task.wait(0.3)
	if tank.Riders[role] == unit and unit.Alive and not seat.Occupant and tank.Health > 0 then
		seat:Sit(unit.Humanoid)
	end
	settle(tank)
end
local function stand(tank: Tank, unit: Unit, role: string)
	if role == "Commander" then
		hatch(tank, false)
	end
	tank.Riders[role] = nil
	unit.Out = false
	local hold = tank.Seats[role]:FindFirstChild("SeatWeld")
	if hold then
		hold:Destroy() -- or moving the soldier takes the vehicle along
	end
end

local function enter(tank: Tank, unit: Unit, by: Rig.Door)
	local role = free(tank, by)
	if not role or tank.Health <= 0 or not unit.Alive or unit.Riding or not unit.Player then
		return
	end
	Soldiers.pose(unit, "Stand", 0)
	unit.Riding = tank.Model
	unit.SafeUntil = 0
	for _, door in tank.Doors do
		door.Prompt.Enabled = false
	end
	local gun = unit.Model:FindFirstChild("Gun")
	if gun then
		gun:Destroy()
	end
	if not aloft(tank) then
		tank.Body.Anchored = true
	end
	tank.Boarded = if rides(role) then os.clock() else tank.Boarded
	sit(tank, unit, role)
	if rides(role) and not tank.Riders.Driver and unit.Player and unit.Riding == tank.Model then
		Net.Fx:FireClient(unit.Player, "Toast", { Text = ("The %s leaves for the front in %d seconds"):format(string.lower(tank.Spec.Pilot or "driver"), Config.Ride.Wait), Good = true })
	end
end

local function leave(tank: Tank, role: string)
	local unit = tank.Riders[role]
	if not unit then
		return
	end
	stand(tank, unit, role)
	unit.Riding = nil
	if unit.Humanoid.Parent then
		unit.Humanoid.Sit = false
	end
	settle(tank)
	if unit.Alive then
		Soldiers.holdGun(unit)
		local half = tank.Body.Size / 2
		if aloft(tank) then -- out of the door, on the side he sat
			local side = if tank.Body.CFrame:PointToObjectSpace(unit.Root.Position).X < 0 then -1 else 1
			local slow = (tank.Body.AssemblyLinearVelocity * V(1, 0, 1)).Magnitude < Config.Air.Still
			local over = Fly.over(tank.Body, ground)
			task.wait()
			-- a plane is left over the ramp at the back, or upward with the seat
			local way = if not tank.Spec.Wing then V(side * (half.X + 3), -1, 0) elseif rides(role) then V(0, -3, half.Z + 5) else V(0, 16, 6)
			unit.Model:PivotTo(CFrame.Angles(0, Fly.heading(tank.Body.CFrame), 0) + tank.Body.CFrame * way)
			Soldiers.down(unit, if slow and over < Config.Air.Rope then tank.Body else nil)
			return
		end
		-- out through the side with room for it, passengers through the back, else over the top
		local back = tank.Spec.Fixed or rides(role) and not (tank.Spec.Hold and tank.Spec.Hold.Sides)
		local out = tank.Body.CFrame * V(0, 7, 0)
		for _, way in { if back then V(0, 0, half.Z) else V(-half.X, 0, 0), V(half.X, 0, 0), V(-half.X, 0, 0) } do
			local side = tank.Body.CFrame * (way + way.Unit * 3.3 + V(0, 3, 0))
			if Combat.clear(tank.Body.CFrame * (way + way.Unit * 0.6 + V(0, 3, 0)), side) then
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

----------------------------------------------------------------------------------------------------
-- Damage and repairs
----------------------------------------------------------------------------------------------------
local ORDER = { "TrackL", "TrackR", "Gun", "Engine", "Turret" } -- what a crew sees to first

-- Everything the others can see of its state.
local function show(tank: Tank)
	local hurt = tank.Health < tank.Spec.Health
	tank.Model:SetAttribute("Health", math.max(0, tank.Health / tank.Spec.Health))
	for part, full in tank.Spec.Parts do
		tank.Model:SetAttribute(part, tank.Parts[part] / full)
		hurt = hurt or tank.Parts[part] < full
	end
	tank.Repair.Enabled = hurt and tank.Health > 0
	local fumes = tank.Body:FindFirstChild("Fumes")
	if tank.Parts.Engine == 0 and not fumes then
		local smoke = Instance.new("Smoke")
		smoke.Name = "Fumes"
		smoke.Color, smoke.Opacity, smoke.Size, smoke.RiseVelocity = rgb(56, 52, 48), 0.18, 5, 7
		local back = Instance.new("Attachment")
		back.Name, back.Position = "Fumes", V(0, tank.Body.Size.Y / 2, tank.Body.Size.Z * 0.4)
		smoke.Parent = back
		back.Parent = tank.Body
	elseif fumes and tank.Parts.Engine ~= 0 then
		fumes:Destroy()
	end
	local held = tank.Parts.TrackL == 0 or tank.Parts.TrackR == 0
	if tank.Held and not held then
		tank.Held = false
		settle(tank)
	end
end

-- The part that needs work most; nil when all of them are better than `than`.
local function worst(tank: Tank, than: number): string?
	local best, least = nil, than
	for _, part in ORDER do
		local left = if tank.Spec.Parts[part] then tank.Parts[part] / tank.Spec.Parts[part] else 1
		if left < least then
			best, least = part, left
		end
	end
	return best
end

-- The crew gets a part going again, as long as the vehicle stands still.
local function fix(tank: Tank)
	local part = worst(tank, Config.Repair.Patch)
	if tank.Fixing or not part or tank.Health <= 0 then
		return
	end
	tank.Fixing = true
	local began = os.clock()
	local ready = began + Config.Repair.Inside
	tank.Model:SetAttribute("FixAt", workspace:GetServerTimeNow() + Config.Repair.Inside)
	tank.Model:SetAttribute("Fix", part)
	while tank.Health > 0 and (next(tank.Riders) or tank.Crew) and os.clock() < ready do
		task.wait(0.2)
		if os.clock() - began > 2.5 and tank.Body.AssemblyLinearVelocity.Magnitude > 4 then -- it may roll to a stop first
			break
		end
	end
	tank.Fixing = false
	tank.Model:SetAttribute("Fix", nil)
	if os.clock() >= ready and tank.Health > 0 then
		tank.Parts[part] = math.max(tank.Parts[part], tank.Spec.Parts[part] * Config.Repair.Patch)
		show(tank)
		toast(tank, Config.Breaks[part] .. " repaired", true)
	end
end

-- A soldier beside it does more: the whole part, and some of the armour.
function Tanks.mend(tank: Tank, unit: Unit)
	if tank.Team ~= unit.Team or not unit.Alive or unit.Riding or tank.Health <= 0 or not tank.Repair.Enabled then
		return
	end
	local part = worst(tank, 1)
	if part then
		tank.Parts[part] = tank.Spec.Parts[part]
	end
	local engineer = unit.Fighter == "Shotgun"
	tank.Health = math.min(tank.Spec.Health, tank.Health + tank.Spec.Health * Config.Repair.Health * (if engineer then Config.Repair.Engineer else 1))
	show(tank)
	toast(tank, unit.Name .. " repaired " .. (if part then "the " .. string.lower(Config.Breaks[part]) else "the armour"), true)
	if unit.Player then
		Progress.count(unit.Player, "Repairs")
		local paid = Progress.pay(unit.Player, Config.Coins.Repair)
		Progress.addXp(unit.Player, Config.Xp.Repair)
		Net.Fx:FireClient(unit.Player, "Pay", { Text = "VEHICLE REPAIRED", Coins = paid })
	end
end

-- The mechanics at headquarters have been over it: nothing is broken, part of the armour is back, everything is filled up,
-- and its parts stand more for a while. Paid from the army's supplies.
function Tanks.overhaul(tank: Tank)
	tank.Checked = os.clock()
	tank.Model:SetAttribute("Checked", workspace:GetServerTimeNow() + Config.Inspect.Lasts)
	local got = 0
	for shell, full in tank.Spec.Shells do
		got += full - tank.Shells[shell]
		tank.Shells[shell] = full
		tank.Model:SetAttribute(shell, full)
	end
	got += tank.Spec.Smoke - tank.Smoke
	tank.Smoke = tank.Spec.Smoke
	tank.Model:SetAttribute("Smoke", tank.Smoke)
	for part, full in tank.Spec.Parts do
		got += if tank.Parts[part] < full then 1 else 0
		tank.Parts[part] = full
	end
	tank.Health = math.min(tank.Spec.Health, tank.Health + tank.Spec.Health * Config.Inspect.Health)
	show(tank)
	Campaign.Stock[tank.Team] = math.max(0, Campaign.Stock[tank.Team] - got * 0.5)
end

local function smoke(tank: Tank)
	if tank.Smoke <= 0 or tank.Health <= 0 then
		return
	end
	tank.Smoke -= 1
	tank.Model:SetAttribute("Smoke", tank.Smoke)
	local yaw = (tank.Model:GetAttribute("TurretYaw") or 0) :: number
	for i = -2, 2 do -- a half circle in front of the turret
		local spot = (tank.Body.CFrame * CFrame.Angles(0, yaw + i * 0.55, 0) * CFrame.new(0, 0, -Config.Screen.Spread)).Position
		local floor = workspace:Raycast(spot + V(0, 30, 0), V(0, -80, 0), Combat.Cover)
		Combat.smoke((if floor then floor.Position else spot) + V(0, Config.Screen.Radius * 0.4, 0), Config.Screen.Radius, Config.Screen.Lasts)
	end
end

local function destroy(tank: Tank, by: Unit?, weapon: string) -- by: nobody, when it flew into something
	tank.Health = 0
	show(tank)
	for _, door in tank.Doors do
		door.Prompt.Enabled = false
	end
	local riders, falls = table.clone(tank.Riders) :: { [string]: Unit }, aloft(tank)
	empty(tank)
	tank.Crew = nil
	tank.Model:SetAttribute("Started", nil)
	if falls then
		task.spawn(drop, tank)
	else
		tank.Body.Anchored = true
	end
	local motor = tank.Body:FindFirstChild("Motor")
	if motor then
		motor:Destroy()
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
	local fire = Instance.new("Smoke")
	fire.Color, fire.Opacity, fire.Size, fire.RiseVelocity = rgb(30, 28, 26), 0.35, 14, 12
	fire.Parent = tank.Body
	local flames = Instance.new("Fire")
	flames.Color, flames.SecondaryColor, flames.Size, flames.Heat = rgb(255, 150, 60), rgb(120, 50, 20), 11, 14
	flames.Parent = tank.Body
	local lit = Instance.new("PointLight")
	lit.Color, lit.Range, lit.Brightness, lit.Shadows = rgb(255, 150, 80), 32, 2.5, false
	lit.Parent = tank.Body
	for _, unit in riders do
		Combat.hurt(unit, 999, by, weapon, false, 0, V(0, 1, 0))
	end
	if by and by.Player then
		Progress.count(by.Player, "Vehicles")
		local paid = Progress.pay(by.Player, (Config.Coins :: any)[tank.Kind])
		Progress.addXp(by.Player, (Config.Xp :: any)[tank.Kind])
		Net.Fx:FireClient(by.Player, "Pay", { Text = string.upper(tank.Spec.Name) .. " DESTROYED", Coins = paid })
	end
	dueAt[tank.Key] = os.clock() + Calendar.back(tank.Kind, tank.Spec.Respawn)
	task.delay(25, function()
		tank.Model:Destroy()
	end)
	tanks[tank.Key] = nil
end

-- spot: where it was hit, seen from the middle of the body; nil for bullets, which only wear it down
local function wound(tank: Tank, power: number, by: Unit?, weapon: string, spot: Vector3?)
	if tank.Health <= 0 then
		return
	end
	local part: string? = nil
	if spot then
		local through
		if tank.Spec.Air then
			through, part = Rules.holed(spot, tank.Body.Size / 2)
		else
			through, part = Rules.struck(spot, tank.Body.Size / 2, (tank.Model:GetAttribute("TurretYaw") or 0) :: number)
		end
		power *= through
	end
	if power <= 0 then
		return
	end
	tank.Health -= power
	tank.Last = if by then { By = by, At = os.clock() } else tank.Last
	if by and by.Player then
		Net.Fx:FireClient(by.Player, "Struck", { Kill = tank.Health <= 0 })
	end
	if tank.Health <= 0 then
		destroy(tank, by, weapon)
		return
	end
	local left = part and tank.Parts[part]
	if part and left and left > 0 then
		power *= if os.clock() < tank.Checked + Config.Inspect.Lasts then Config.Inspect.Spared else 1
		tank.Parts[part] = math.max(0, left - power)
		if left <= power then
			local name = Config.Breaks[part]
			toast(tank, name .. (if part == "TrackL" or part == "TrackR" then " off, you can't move" else " broken") .. (if tank.Spec.Air then ". Set it down and press <Fix> to repair it" else ". Stand still and press <Fix> to repair it"), false)
			if by and by.Player then
				Net.Fx:FireClient(by.Player, "Toast", { Text = "Enemy " .. string.lower(tank.Spec.Name) .. ": " .. string.lower(name) .. " knocked out", Good = true })
			end
		end
	end
	show(tank)
	for _, unit in tank.Riders do
		if unit.Player and power > 30 then
			Net.Fx:FireClient(unit.Player, "Hurt", { From = if by then by.Root.Position else tank.Body.Position, Amount = 40 })
		end
	end
	if tank.Crew and not next(tank.Riders) and tank.Health < tank.Spec.Health / 2 then
		smoke(tank)
	end
end

-- With nobody at the controls, or shot to pieces, an aircraft comes down, and that is the end of it.
local dropping: { [Tank]: boolean } = {}
drop = function(tank: Tank)
	if dropping[tank] then
		return
	end
	dropping[tank] = true
	local body = tank.Body
	local move, turn = body:FindFirstChild("Move") :: LinearVelocity, body:FindFirstChild("Turn") :: AlignOrientation
	body.Anchored = false
	body:SetNetworkOwner(nil)
	local v, cf, spin, ends = body.AssemblyLinearVelocity, body.CFrame.Rotation, 0, os.clock() + 25
	local saved = false
	while not saved and tank.Model.Parent and os.clock() < ends and Fly.over(body, ground) > 0.8 do
		local dt = RunService.Heartbeat:Wait()
		v = V(v.X, math.max(v.Y - Config.Gravity * dt, -70), v.Z)
		spin = math.min(spin + dt * 1.2, 2.5)
		if tank.Spec.Wing then -- nose first, rolling over
			cf = cf:Lerp(CFrame.lookAlong(Vector3.zero, v), dt) * CFrame.Angles(0, 0, spin * 0.3 * dt)
		else
			cf *= CFrame.Angles(-0.1 * dt, spin * dt, 0.08 * dt)
		end
		move.VectorVelocity, turn.CFrame = v, cf
		saved = tank.Health > 0 and (next(tank.Riders) ~= nil or tank.Crew ~= nil)
	end
	dropping[tank] = nil
	if saved or not tank.Model.Parent then
		return
	end
	body.Anchored = true
	local last = tank.Last
	if tank.Health > 0 then
		destroy(tank, if last and os.clock() < last.At + 20 then last.By else nil, "Crash")
	else
		Net.Fx:FireAllClients("Blast", { At = body.Position, Size = 2.2 })
	end
end

Combat.onBlast = function(at: Vector3, by: Unit, weapon: string)
	for _, tank in table.clone(tanks) :: { [string]: Tank } do
		local power = tank.Spec.Hurt[weapon]
		local p = tank.Body.CFrame:PointToObjectSpace(at)
		local half = tank.Body.Size / 2 + V(2.5, 4, 2.5)
		if power and tank.Team ~= by.Team and math.abs(p.X) < half.X and math.abs(p.Y) < half.Y and math.abs(p.Z) < half.Z then
			wound(tank, power, by, weapon, p)
		end
	end
end
Combat.onBullet = function(part: Instance, by: Unit, damage: number, weapon: string, at: Vector3)
	for _, tank in tanks do
		if tank.Team ~= by.Team and part:IsDescendantOf(tank.Model) then
			if tank.Spec.Fixed and tank.Crew and part:FindFirstAncestor("Crew") then -- the bot behind the gun, not the gun
				tank.Nerve -= damage
				if tank.Nerve <= 0 then
					tank.Crew = nil
					settle(tank)
					if by.Player then
						Net.Fx:FireClient(by.Player, "Struck", { Kill = true })
						Net.Fx:FireClient(by.Player, "Pay", { Text = "MACHINE GUNNER DOWN", Coins = Progress.pay(by.Player, Config.Coins.Kill) })
						Progress.addXp(by.Player, Config.Xp.Kill)
					end
				elseif by.Player then
					Net.Fx:FireClient(by.Player, "Struck", { Kill = false })
				end
				return
			end
			local bite = tank.Spec.Hurt[weapon] -- the guns of vehicles go through armour that stops a rifle
			wound(tank, bite or damage * tank.Spec.Bullet, by, if bite then weapon else "Bullet", if bite then tank.Body.CFrame:PointToObjectSpace(at) else nil)
			return
		end
	end
end

-- Standing at its own depot or a working command post it gets shells and smoke, and at the depot new armour too.
local function feed(tank: Tank)
	if os.clock() < tank.Fed + Config.Repair.Every or tank.Body.AssemblyLinearVelocity.Magnitude > 2 or Campaign.Stock[tank.Team] < 1 then
		return
	end
	tank.Fed = os.clock()
	local at, d, sign = tank.Body.Position, Config.Base.Depot, if tank.Team == "Red" then 1 else -1
	local home = if tank.Spec.Wing then math.abs(at.X - Config.Field.X * sign) < Config.Field.HalfX else (V(d.X * sign, at.Y, d.Z * sign) - at).Magnitude < Config.Repair.Supply
	local near, free = home, false -- free: paid for already
	for _, crate in Support.Crates do
		free = free or (crate - at).Magnitude < Config.Crate.Near
	end
	near = near or free
	for i, owner in Campaign.Owner do
		local post = Net.Battle:GetAttribute("PostAt" .. i)
		near = near or (owner == tank.Team and Posts.Up[i] and typeof(post) == "Vector3" and (post - at).Magnitude < Config.Repair.Supply)
	end
	if not near then
		return
	end
	local got = 0
	for shell, full in tank.Spec.Shells do
		if tank.Shells[shell] < full then
			tank.Shells[shell] += 1
			tank.Model:SetAttribute(shell, tank.Shells[shell])
			got += 1
		end
	end
	if got == 0 and tank.Smoke < tank.Spec.Smoke then
		tank.Smoke += 1
		tank.Model:SetAttribute("Smoke", tank.Smoke)
		got = 1
	end
	if home and (tank.Health < tank.Spec.Health or worst(tank, 1)) then
		tank.Health = math.min(tank.Spec.Health, tank.Health + tank.Spec.Health * 0.05)
		for part, full in tank.Spec.Parts do
			tank.Parts[part] = math.min(full, tank.Parts[part] + full * 0.1)
		end
		show(tank)
		got += 1
	end
	Campaign.Stock[tank.Team] = math.max(0, Campaign.Stock[tank.Team] - (if free then 0 else got * 0.5))
end

function Tanks.spawn(team: string, kind: string, key: string, at: CFrame)
	local spec = Config.Vehicles[kind]
	local rig = Rig.build(team, kind, at)
	rig.Model.Parent = folder
	local mounts: { [string]: Mount } = {}
	for name, at in rig.Mounts do
		mounts[name] = { Name = name, At = at, Spec = spec.Mounts[name], Ready = 0, Belt = Config.Weapons[spec.Mounts[name].Gun].Mag }
	end
	local eyes = RaycastParams.new()
	eyes.FilterDescendantsInstances, eyes.IgnoreWater = { workspace:WaitForChild("Soldiers"), rig.Model }, true
	local tank: Tank = {
		Key = key, Nerve = 0, Kind = kind, Spec = spec, Team = team, Model = rig.Model, Body = rig.Body, Seats = rig.Seats, Doors = rig.Doors, Repair = rig.Repair, Mounts = mounts,
		Riders = {}, Dummies = {}, Health = spec.Health, Parts = table.clone(spec.Parts), Shells = table.clone(spec.Shells), Round = "HE", Loaded = 0, Smoke = spec.Smoke,
		Fixing = false, Held = false, Fed = 0, Checked = -math.huge, Order = nil, Crew = nil, Empty = os.clock(), Boarded = 0, Home = rig.Body.CFrame, Eyes = eyes,
		Away = false, Was = Vector3.zero, Spot = rig.Body.Position, Good = rig.Body.Position, Ahead = 0, Last = nil,
		Hush = os.clock() + (spec.Quiet or 0), Sent = nil,
	}
	rig.Model:SetAttribute("Round", tank.Round)
	tanks[key] = tank
	for _, door in rig.Doors do
		door.Prompt.Triggered:Connect(function(player: Player)
			local unit = Soldiers.forPlayer(player)
			if unit and unit.Team == team then
				enter(tank, unit, door)
			end
		end)
	end
	rig.Repair.Triggered:Connect(function(player: Player)
		local unit = Soldiers.forPlayer(player)
		if unit then
			Tanks.mend(tank, unit)
		end
	end)
	for role, seat in rig.Seats do
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			if tank.Riders[role] and not seat.Occupant then
				leave(tank, role)
			end
		end)
	end
end

----------------------------------------------------------------------------------------------------
-- The guns
----------------------------------------------------------------------------------------------------
local function point(tank: Tank, m: Mount, yaw: number, pitch: number)
	tank.Model:SetAttribute(m.Name .. "Yaw", yaw)
	tank.Model:SetAttribute(m.Name .. "Pitch", pitch)
end
local function pointed(tank: Tank, m: Mount): (number, number)
	return (tank.Model:GetAttribute(m.Name .. "Yaw") or 0) :: number, (tank.Model:GetAttribute(m.Name .. "Pitch") or 0) :: number
end
local function under(tank: Tank): number -- the yaw of the turret, which carries the gun on the roof
	return (tank.Model:GetAttribute("TurretYaw") or 0) :: number
end
local function muzzle(tank: Tank, m: Mount, small: boolean, yaw: number, pitch: number): CFrame -- small: of the machine gun
	return Drive.gun(tank.Body.CFrame, m.At, yaw, pitch, under(tank)) * (if small then Drive.mouth(m.At, m.Spec) else CFrame.new(0, 0, -m.At.Reach))
end

-- One round of the machine gun, if it is ready.
local function feedBelt(tank: Tank, m: Mount): boolean
	local now, w = os.clock(), Config.Weapons[m.Spec.Gun]
	if tank.Health <= 0 or now < m.Ready - 0.05 or (m.Name == "Turret" and not m.Spec.Coax and tank.Parts.Gun == 0) then -- a little early, or a late packet costs a round
		return false
	end
	local wait = 60 / w.Rpm
	m.Belt -= 1
	if m.Belt <= 0 then
		m.Belt, wait = w.Mag, w.Reload
		tank.Model:SetAttribute(m.Name .. "Ready", workspace:GetServerTimeNow() + wait)
	end
	tank.Model:SetAttribute(m.Name .. "Belt", m.Belt)
	m.Ready = math.max(m.Ready, now - 0.1) + wait
	return true
end

local function reload(tank: Tank, round: string)
	tank.Round, tank.Loaded = round, os.clock() + tank.Spec.Reload
	tank.Model:SetAttribute("Round", round)
	tank.Model:SetAttribute("Loaded", workspace:GetServerTimeNow() + tank.Spec.Reload)
end
local function choose(tank: Tank, round: string)
	if tank.Round ~= round and tank.Shells[round] and tank.Shells[round] > 0 then
		reload(tank, round) -- the one in the breech has to come out first
	end
end
local function cannon(tank: Tank, by: Unit, yaw: number, pitch: number)
	local m, round = tank.Mounts.Turret, tank.Round
	if tank.Health <= 0 or os.clock() < tank.Loaded - 0.05 or (tank.Shells[round] or 0) <= 0 or tank.Parts.Gun == 0 then
		return
	end
	point(tank, m, yaw, pitch)
	local at = muzzle(tank, m, false, yaw, pitch)
	Support.shoot(by, round, at.Position, at.LookVector, Config.Shells[round], { tank.Model })
	tank.Shells[round] -= 1
	tank.Model:SetAttribute(round, tank.Shells[round])
	tank.Model:SetAttribute("Fired", workspace:GetServerTimeNow())
	if tank.Shells[round] == 0 then
		for other, n in tank.Shells do
			round = if n > 0 then other else round
		end
	end
	reload(tank, round)
end

local function mine(unit: Unit): (Tank?, string, Mount?)
	for _, tank in tanks do
		for role, rider in tank.Riders do
			if rider == unit then
				for _, m in tank.Mounts do
					if m.Spec.By == role then
						return tank, role, m
					end
				end
				return tank, role, nil
			end
		end
	end
	return nil, "", nil
end
local function angles(m: Mount?, yaw: any, pitch: any): (number?, number)
	if not m or type(yaw) ~= "number" or type(pitch) ~= "number" or yaw ~= yaw or pitch ~= pitch or math.abs(yaw) > 100 then
		return nil, 0
	end
	return Drive.within(yaw, m.Spec), math.clamp(pitch, m.Spec.Low, m.Spec.High)
end

local requests = Combat.requests
function requests.TankAim(unit, _, yaw, pitch)
	local tank, _, m = mine(unit)
	local y, p = angles(m, yaw, pitch)
	if tank and m and y then
		point(tank, m, y, p)
	end
end
function requests.TankFire(unit, _, yaw, pitch)
	local tank, _, m = mine(unit)
	local y, p = angles(m, yaw, pitch)
	if tank and m and y and m.Name == "Turret" and next(tank.Spec.Shells) then
		cannon(tank, unit, y, p)
	end
end
function requests.TankRound(unit, _, round)
	local tank, role = mine(unit)
	if tank and role == "Gunner" and type(round) == "string" then
		choose(tank, round)
	end
end
-- A machine gun works like a soldier's: his machine flies the round, this checks it.
function requests.TankShot(unit, player, shotId, origin, dir)
	local tank, role, m = mine(unit)
	if not tank or not m or (role == "Commander" and not unit.Out) or type(shotId) ~= "number" or shotId ~= shotId or not (Rules.finite(origin) and Rules.finite(dir)) then
		return
	end
	local at = muzzle(tank, m, true, pointed(tank, m))
	if (origin - at.Position).Magnitude > 16 or math.abs(dir.Magnitude - 1) > 0.01 or dir:Dot(at.LookVector) < 0.85 or not feedBelt(tank, m) then
		return
	end
	Combat.track(unit, player, m.Spec.Gun, Config.Weapons[m.Spec.Gun], shotId, origin, { dir }, tank.Model)
end
function requests.TankSeat(unit, _, role)
	local tank, from = mine(unit)
	if tank and type(role) == "string" and tank.Seats[role] and not tank.Riders[role] and tank.Health > 0 and tank.Seats[from].Occupant then
		stand(tank, unit, from)
		sit(tank, unit, role)
	end
end
function requests.TankHatch(unit, _, out)
	local tank, role = mine(unit)
	if tank and role == "Commander" then
		hatch(tank, out == true)
	end
end
function requests.TankSmoke(unit)
	local tank, role = mine(unit)
	if tank and not rides(role) then
		smoke(tank)
	end
end
function requests.TankFix(unit)
	local tank = mine(unit)
	if tank then
		fix(tank)
	end
end
function requests.TankLeave(unit)
	local tank, role = mine(unit)
	if tank and tank.Spec.Wing and aloft(tank) then -- there is nothing to come down on between the valley and the airfields
		local p, w, f = tank.Body.Position, Config.World, Config.Field
		if (math.abs(p.X) > w.HalfX - 30 or math.abs(p.Z) > w.HalfZ - 30) and (math.abs(math.abs(p.X) + f.X) > f.HalfX - 30 or math.abs(p.Z) > f.HalfZ - 30) then
			if unit.Player then
				Net.Fx:FireClient(unit.Player, "Toast", { Text = "Jump over the valley, there is nowhere to land out here" })
			end
			return
		end
	end
	if tank then
		leave(tank, role)
	end
end

-- Lets one go from under the wing, as fast as the plane is.
local function bomb(tank: Tank, by: Unit)
	local left, v = tank.Shells.Bomb or 0, tank.Body.AssemblyLinearVelocity
	if left <= 0 or tank.Health <= 0 or os.clock() < tank.Loaded or v.Magnitude < 40 or not aloft(tank) then
		return
	end
	tank.Loaded = os.clock() + tank.Spec.Reload
	tank.Shells.Bomb = left - 1
	tank.Model:SetAttribute("Bomb", left - 1)
	local b = Config.Shells.Bomb
	Support.shoot(by, "Bomb", tank.Body.CFrame * V(if left % 2 == 0 then 4 else -4, -tank.Body.Size.Y / 2 - 2, 0), v.Unit, { Velocity = v.Magnitude, Drop = b.Drop, Range = b.Range, Radius = b.Radius, Damage = b.Damage, Size = b.Size }, { tank.Model })
end
function requests.TankBomb(unit)
	local tank, role = mine(unit)
	if tank and role == "Driver" then
		bomb(tank, unit)
	end
end

-- What a player in a vehicle marks is an order to the bots of its crew: drive there, shoot there.
function Tanks.order(unit: Unit, at: Vector3)
	local tank = mine(unit)
	if tank then
		tank.Order = { At = at, Until = os.clock() + Config.Mark.Lasts }
	end
end

-- The bot at a machine gun of the enemy's that this soldier can see: his head.
function Tanks.nest(unit: Unit): BasePart?
	for _, tank in tanks do
		local man = tank.Dummies.Gunner
		local head = if tank.Spec.Fixed and tank.Team ~= unit.Team and man then man:FindFirstChild("Head") :: BasePart? else nil
		if head and (head.Position - unit.Head.Position).Magnitude < 260 * Sky.Sight and Combat.clear(unit.Head.Position, head.Position, tank.Model) and not Combat.smoked(unit.Head.Position, head.Position) then
			return head
		end
	end
	return nil
end

-- The nearest vehicle of his army within `reach` of a spot that stands still and needs work.
function Tanks.broken(unit: Unit, at: Vector3, reach: number): Tank?
	local best, bestAt = nil, reach
	for _, tank in tanks do
		local d = (tank.Body.Position - at).Magnitude
		if tank.Team == unit.Team and d < bestAt and tank.Health > 0 and tank.Repair.Enabled and not tank.Spec.Fixed and tank.Body.AssemblyLinearVelocity.Magnitude < 2 then
			best, bestAt = tank, d
		end
	end
	return best
end

-- Is a vehicle of the enemy's standing or driving over this spot on the ground?
function Tanks.over(at: Vector3, team: string): boolean
	for _, tank in tanks do
		local p = tank.Body.CFrame:PointToObjectSpace(at)
		if tank.Team ~= team and math.abs(p.X) < tank.Body.Size.X / 2 + 0.5 and math.abs(p.Z) < tank.Body.Size.Z / 2 and p.Y < 0 and p.Y > -tank.Spec.Ride - 2 and not tank.Spec.Fixed then
			return true
		end
	end
	return false
end

-- A place among the passengers of a vehicle that one of his squad is in, for somebody who comes back to the war.
function Tanks.seat(team: string, squad: number): (Vector3?, ((Unit) -> ())?)
	for _, tank in tanks do
		local with = false
		for _, rider in tank.Riders do
			with = with or rider.Squad == squad and rider.Alive
		end
		if tank.Team == team and with and tank.Health > 0 and not tank.Spec.Wing then
			for _, door in tank.Doors do
				local role = free(tank, door)
				if role and rides(role) then
					return tank.Body.Position, function(unit: Unit)
						enter(tank, unit, door)
					end
				end
			end
		end
	end
	return nil, nil
end

-- An enemy vehicle this soldier could put a rocket into.
function Tanks.target(unit: Unit): BasePart?
	for _, tank in tanks do
		local d = (tank.Body.Position - unit.Head.Position).Magnitude
		if tank.Team ~= unit.Team and d > 45 and d < 260 and tank.Body.AssemblyLinearVelocity.Magnitude < 50 and not Combat.smoked(unit.Head.Position, tank.Body.Position) then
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
local function sees(tank: Tank, spot: Vector3): boolean
	local eye = tank.Body.Position + V(0, 6, 0)
	local hit = workspace:Raycast(eye, spot - eye, tank.Eyes)
	return (not hit or (hit.Position - spot).Magnitude < 2) and not Combat.smoked(eye, spot)
end

local function bites(m: Mount, o: Tank): boolean -- is its machine gun any use against that one?
	return o.Spec.Bullet > 0 or (o.Spec.Hurt[m.Spec.Gun] or 0) >= 7
end

-- Where to aim to hit one that moves.
local function lead(m: Mount, from: Vector3, o: Tank): Vector3
	local at = o.Body.Position + V(0, if o.Spec.Air then 0 else 1, 0)
	return at + o.Body.AssemblyLinearVelocity * ((at - from).Magnitude / Config.Weapons[m.Spec.Gun].Velocity)
end
local function covers(tank: Tank, m: Mount, spot: Vector3): boolean -- can a gun in a door be turned there?
	local arc = m.Spec.Arc
	local d = tank.Body.CFrame:PointToObjectSpace(spot)
	return not arc or math.abs((math.atan2(-d.X, -d.Z) - arc[1] + math.pi) % (2 * math.pi) - math.pi) < arc[2]
end

-- At the gun of the turret: finds somebody, turns it there and fires. Shells for vehicles and for men far off, the
-- machine gun for those close by.
local function gunner(tank: Tank, m: Mount, unit: Unit): (number) -> ()
	local spec, armed = tank.Spec, next(tank.Spec.Shells) ~= nil
	local flak = m.Spec.Gun == "Flak" -- only for what flies
	local yaw, pitch = pointed(tank, m)
	local thought, burst = 0, 0
	local target: Unit?, armour: Tank? = nil, nil
	return function(dt: number)
		local body, order = tank.Body, tank.Order
		if os.clock() > thought then
			thought, target, armour = os.clock() + 0.5, nil, nil
			local radar = Tanks.Radar[tank.Team]
			local far = spec.BotSight * (if not flak then Sky.Sight elseif radar then 1 else Sky.Sight * Config.Radar.Blind)
			local near = math.huge
			for _, o in tanks do
				local d = (o.Body.Position - body.Position).Magnitude
				local score = if o.Spec.Fixed then d * 3 else d -- a machine gun in its nest can wait
				if score < near and d < far and o.Team ~= tank.Team and (armed or bites(m, o)) and (not flak or aloft(o)) and os.clock() > o.Hush - (if flak and radar then o.Spec.Quiet or 0 else 0) * 0.3 and covers(tank, m, o.Body.Position) and sees(tank, o.Body.Position + V(0, 8, 0)) then
					armour, near = o, score
				end
			end
			local best = far
			for _, u in Soldiers.Units do
				local d = (u.Head.Position - body.Position).Magnitude
				local score = if order and (u.Root.Position - order.At).Magnitude < 40 then d * 0.2 else d
				if u.Alive and not flak and u.Team ~= tank.Team and not Soldiers.inside(u) and d < far and d > (if armed then 16 else 8) and score < best and covers(tank, m, u.Root.Position) and sees(tank, u.Head.Position) then
					target, best = u, score
				end
			end
		end
		local aim: Vector3? = nil
		local shell = armed and tank.Shells[tank.Round] > 0 and tank.Parts.Gun > 0
		if armour and armour.Health > 0 and (shell or not target) then
			shell = shell and not armour.Spec.Air -- nobody hits a helicopter with a shell
			aim = lead(m, body.Position, armour)
			if armed and not armour.Spec.Air then
				choose(tank, if armour.Spec.Fixed then "HE" else "AP")
			end
		elseif target and target.Alive then
			shell = shell and (target.Root.Position - body.Position).Magnitude > 150
			aim = target.Root.Position - V(0, if shell then 1.5 else 0, 0)
			if armed then
				choose(tank, "HE")
			end
		elseif order then
			aim, shell = order.At + V(0, 2, 0), false
		end
		local wantYaw, wantPitch = if m.Spec.Arc then m.Spec.Arc[1] else 0, 0
		if aim then
			wantYaw, wantPitch = Drive.aimAt(body, Drive.axis(m.At, 0), aim, m.Spec)
		end
		yaw = Drive.turnTo(yaw, wantYaw, m.Spec.Swing * Drive.nimble(tank.Model) * 0.6 * dt)
		pitch = Drive.turnTo(pitch, wantPitch, 0.3 * dt)
		local shownYaw, shownPitch = pointed(tank, m)
		if math.abs(shownYaw - yaw) > 0.02 or math.abs(shownPitch - pitch) > 0.02 then
			point(tank, m, yaw, pitch)
		end
		if not aim or not (armour or target) or math.abs(yaw - wantYaw) > 0.02 or math.abs(pitch - wantPitch) > 0.02 or os.clock() < burst then
			return
		end
		if shell then
			if os.clock() > tank.Loaded + 2.5 then
				local err = 0.012 -- about 3 studs off at 250
				cannon(tank, unit, yaw + (math.random() - 0.5) * 2 * err, pitch + (math.random() - 0.5) * err)
			end
		elseif (target or bites(m, armour :: Tank)) and feedBelt(tank, m) then
			if m.Belt % 9 == 0 then
				burst = os.clock() + (if armed then 1.4 else 0.8) + math.random() -- short bursts
			end
			local wide = if flak then 0.2 else 0.06 -- three of them bring down one transport plane in four over the front, and nearly all behind it
			local at = muzzle(tank, m, true, yaw + (math.random() - 0.5) * wide, pitch + (math.random() - 0.5) * (if flak then 0.12 else 0.03))
			Combat.botRound(unit, m.Spec.Gun, at.Position, at.LookVector)
		end
	end
end

-- At the wheel: by road, because across country there are trenches, walls and woods.
local function driver(tank: Tank): (number) -> ()
	local state: Drive.State = { Speed = 0, Yaw = nil }
	local stuck, backing, thought, swing = 0, 0, 0, 1
	local waiting = false -- behind another vehicle of ours
	local told = false -- the passengers, that this is it
	return function(dt: number)
		local body, order = tank.Body, tank.Order
		if tank.Riders.Driver then
			state.Speed, state.Yaw, stuck = 0, nil, 0
			return
		end
		if os.clock() > thought then
			thought, waiting = os.clock() + 0.5, false
			for _, o in tanks do
				local p = body.CFrame:PointToObjectSpace(o.Body.Position)
				local facing = body.CFrame.LookVector:Dot(o.Body.CFrame.LookVector) < -0.5 -- two that meet: one of them has to give way
				waiting = waiting or (o ~= tank and o.Team == tank.Team and not o.Spec.Fixed and not o.Spec.Air and p.Z < 0 and p.Z > -36 and math.abs(p.X) < 10 and not (facing and tank.Key < o.Key))
			end
			if worst(tank, 0.01) and not tank.Fixing then
				task.spawn(fix, tank)
			end
		end
		local goal = if order then order.At else Tanks.objective
		local x, z = Rules.byRoad(Config.Road, body.Position.X, body.Position.Z, goal.X, goal.Z, 32)
		local to = body.CFrame:PointToObjectSpace(V(x, body.Position.Y, z))
		local away = ((goal - body.Position) * V(1, 0, 1)).Magnitude
		if V(to.X, 0, to.Z).Magnitude < 14 then
			away = 0 -- as near as the road goes; it covers the rest from here
		end
		local bend = math.atan2(to.X, -to.Z)
		local behind = waiting and math.abs(bend) < 0.7 -- nobody waits for one that isn't in his way
		local throttle, steer = 0, 0
		if tank.Fixing then
			stuck = 0
		elseif os.clock() < backing then
			throttle, steer = -1, swing
		elseif os.clock() < tank.Boarded + Config.Ride.Wait then
			stuck, told = 0, false -- there may be more who want to come along
		elseif away > (if order then 24 else tank.Spec.BotStop) and not behind then
			steer = math.clamp(bend * 2, -1, 1)
			throttle = if math.abs(bend) < 0.7 then 0.75 else 0.15
			stuck = if (body.AssemblyLinearVelocity * V(1, 0, 1)).Magnitude < 2 then stuck + dt else 0
			if stuck > 2.5 then
				stuck, backing, swing = 0, os.clock() + 2.4, if math.random() < 0.5 then 1 else -1
			end
		elseif not told and not behind then
			told = true
			for role, unit in tank.Riders do
				if rides(role) and unit.Player then
					Net.Fx:FireClient(unit.Player, "Toast", { Text = "This is as far as we go", Good = true })
				end
			end
		end
		if not body.Anchored then
			Drive.step(body, state, throttle, steer, dt, ground)
		end
	end
end

-- Somewhere to set an aircraft down near a spot: level, and with nothing within reach of its rotor.
local function landing(near: Vector3, room: Vector3?): Vector3?
	local space = room or V(46, 20, 50)
	local over = OverlapParams.new()
	over.FilterDescendantsInstances, over.RespectCanCollide = { folder, workspace:WaitForChild("Soldiers"), workspace.Terrain }, true
	local function floor(x: number, z: number): RaycastResult?
		local hit = workspace:Raycast(V(x, 260, z), V(0, -400, 0), ground)
		return if hit and hit.Instance == workspace.Terrain then hit else nil
	end
	for ring = 0, 9 do
		local n = math.max(1, ring * 5)
		for i = 1, n do
			local x, z = near.X + math.cos(i / n * math.pi * 2) * ring * 14, near.Z + math.sin(i / n * math.pi * 2) * ring * 14
			local hit = math.abs(x) < Config.World.HalfX - 60 and math.abs(z) < Config.World.HalfZ - 60 and floor(x, z)
			local level = hit ~= nil
			for _, off in if hit then { { -12, 0 }, { 12, 0 }, { 0, -18 }, { 0, 18 } } else {} do
				local side = floor(x + off[1], z + off[2])
				level = level and side ~= nil and math.abs(side.Position.Y - (hit :: RaycastResult).Position.Y) < 2.5
			end
			if hit and level and #workspace:GetPartBoundsInBox(CFrame.new(hit.Position + V(0, 3 + space.Y / 2, 0)), space, over) == 0 then
				return hit.Position
			end
		end
	end
	return nil
end
Tanks.landing = landing

-- At the stick: up, over the front by the straight way, down where there is room, and home again when they are out.
local function flier(tank: Tank): (number) -> ()
	local state: Fly.State = { Speed = nil, Yaw = nil, Lean = Vector3.zero }
	local goal: Vector3?, heard: any, ends, high, looked = nil, nil, 0, 0, 0
	local body, t = tank.Body, tank.Spec
	local function tell(text: string)
		for role, unit in tank.Riders do
			if rides(role) and unit.Player then
				Net.Fx:FireClient(unit.Player, "Toast", { Text = text, Good = true })
			end
		end
	end
	return function(dt: number)
		if tank.Riders.Driver then
			state.Speed, state.Yaw, goal, tank.Away = nil, nil, nil, false
			return
		end
		local at, aboard = body.Position, false
		for role in tank.Riders do
			aboard = aboard or rides(role)
		end
		local over = Fly.over(body, ground)
		local home = ((tank.Home.Position - at) * V(1, 0, 1)).Magnitude < 12
		if tank.Order and tank.Order ~= heard then -- a passenger says where to
			heard = tank.Order
			goal = landing(tank.Order.At) or goal
		end
		local ask: Fly.Ask = { Way = Vector3.zero, Up = -1, Yaw = state.Yaw or Fly.heading(body.CFrame) }
		if not goal and over > 1 then -- he was handed it in the air
			goal = if aboard then landing(Tanks.rear(tank.Team)) or tank.Home.Position else tank.Home.Position
		elseif not goal and os.clock() > ends then
			if aboard and os.clock() > tank.Boarded + Config.Ride.Wait then
				goal = landing(Tanks.rear(tank.Team))
				ends = os.clock() + 5
				if goal then
					tell("Taking off")
				end
			elseif not aboard and not home then
				goal = tank.Home.Position
			end
		end
		tank.Away = goal ~= nil or not home
		if goal then
			local way = (goal - at) * V(1, 0, 1)
			local far = way.Magnitude
			if far > 5 or over > 1 then
				if os.clock() > looked then -- what stands in the way
					looked, high = os.clock() + 0.3, -999
					for _, ahead in { 0, 30, 60, 100 } do
						local p = at + (if far > 1 then way.Unit * math.min(ahead, far) else Vector3.zero)
						local hit = workspace:Raycast(V(p.X, 260, p.Z), V(0, -400, 0), ground)
						high = if hit then math.max(high, hit.Position.Y) else high
					end
				end
				ask = Fly.toward(t, at, goal, high, ask.Yaw)
			else
				goal = nil
				if aboard and not home then
					tell("This is as far as we go. Everybody out!")
					ends = os.clock() + 15
				end
			end
		end
		if not body.Anchored then
			Fly.step(body, state, ask, dt, ground)
		end
	end
end

-- In a plane: off the runway, over the front, home, down and back to where it stood. One with room takes those who want to
-- jump over the fighting; a fighter goes for what flies there, then for vehicles, then for men.
local function aviator(tank: Tank): (number) -> ()
	local t, body, f = tank.Spec, tank.Body, Config.Field
	local sign = if tank.Team == "Red" then 1 else -1
	local way, side, floor = V(sign, 0, 0), V(0, 0, sign), f.Y + t.Ride
	local start = V((f.X - f.Long / 2 + 30) * sign, f.Y, (f.Z + f.Spots[tank.Kind][2]) * sign)
	local ahead = Wing.to(Vector3.zero, way, 0) -- the way the runway runs
	local nose, wing = tank.Mounts.Nose, t.Wing :: Config.Wing
	local s, phase, since, turns, leg = Wing.new(), "", 0, 0, 0
	local function go(to: string)
		phase, since, leg = to, os.clock(), 0
	end
	local function tell(text: string)
		for role, unit in tank.Riders do
			if rides(role) and unit.Player then
				Net.Fx:FireClient(unit.Player, "Toast", { Text = text, Good = true })
			end
		end
	end
	local function prey(): (Vector3?, Vector3, string) -- where, how it moves, and what it is
		local best, at, v, what = math.huge, nil :: Vector3?, Vector3.zero, ""
		for _, o in tanks do
			local d = (o.Body.Position - body.Position).Magnitude
			local worth = if o.Team == tank.Team or o.Health <= 0 then math.huge elseif o.Spec.Air and aloft(o) and os.clock() > o.Hush then d * 0.3 elseif o.Spec.Air then math.huge elseif o.Spec.Fixed then d * 2 else d
			if worth < best then
				best, at, v, what = worth, o.Body.Position, o.Body.AssemblyLinearVelocity, if o.Spec.Air then "Air" else "Vehicle"
			end
		end
		for _, u in if at then {} else Soldiers.Units do
			local d = (u.Root.Position - Tanks.objective).Magnitude
			if u.Alive and u.Team ~= tank.Team and not u.Riding and d < best then
				best, at, what = d, u.Root.Position, "Men"
			end
		end
		return at, v, what
	end
	return function(dt: number)
		if tank.Riders.Driver then
			s, phase, tank.Away = Wing.new(), "", false
			return
		end
		local at, now, aboard = body.Position, os.clock(), false
		for role in tank.Riders do
			aboard = aboard or rides(role)
		end
		local speed, high = s.Speed or 0, Fly.over(body, ground)
		if phase == "" then -- he takes over where a player left it, or begins
			go(if high > 1.5 then "Front" elseif (at - tank.Home.Position).Magnitude < 90 then "Stand" else "Taxi")
		end
		tank.Away = phase ~= "Stand"
		local yawTo, pitchTo, gas, brake = s.Yaw, 0, 0, true
		local flat = V(1, 0, 1)
		if phase == "Stand" then
			yawTo = ahead
			if if t.BotAfter == math.huge then aboard and now > tank.Boarded + Config.Ride.Wait else now > since + 20 then
				turns = 0
				go("Off")
				tell("Taking off. Press <Leave> over the target to jump, <Mark> shows the pilot where you want to")
			end
		elseif phase == "Off" then
			yawTo, pitchTo, gas, brake = ahead, if speed > wing.Stall * 1.15 then 0.22 else 0, 1, false
			if at.Y > floor + 150 then
				go("Front")
			end
		elseif phase == "Front" and nose then -- a run at somebody: closer, down at him, and away over him
			local goal, v, what = prey()
			local aim = (goal or Tanks.objective) + v * ((goal or at) - at).Magnitude / Config.Weapons[nose.Spec.Gun].Velocity
			local d, level = (aim - at).Magnitude, ((aim - at) * flat).Magnitude
			local yaw, pitch = Wing.to(at, aim, wing.Steep)
			if leg == 0 then -- getting into position
				yawTo, pitchTo, gas, brake = yaw, select(2, Wing.to(at, V(aim.X, if what == "Air" then aim.Y else 300, aim.Z), 0.5)), 0.8, false
				leg = if goal and level < (if what == "Air" then 1500 else 800) and math.abs(math.sin(yaw - s.Yaw)) < 0.3 and math.cos(yaw - s.Yaw) > 0 then 1 else 0
				if level < 500 and leg == 0 then
					leg = 2
				end
				since = if leg == 0 then since else now
			elseif leg == 1 then
				yawTo, pitchTo, gas, brake = yaw, pitch, 0.7, false
				local off = math.acos(math.clamp(body.CFrame.LookVector:Dot((aim - at).Unit), -1, 1))
				if d < 850 and off < 0.05 and tank.Crew and feedBelt(tank, nose) then
					local gun = muzzle(tank, nose, true, (math.random() - 0.5) * 0.04, (math.random() - 0.5) * 0.04)
					Combat.botRound(tank.Crew, nose.Spec.Gun, gun.Position, gun.LookVector)
				end
				if what == "Vehicle" and tank.Crew then
					if ((Wing.falls(at, body.AssemblyLinearVelocity, aim.Y) - aim) * flat).Magnitude < 16 then
						bomb(tank, tank.Crew)
					end
				end
				if d < (if what == "Air" then 160 else 300) or high < 75 and what ~= "Air" or not goal or now > since + 25 then
					leg, turns, since = 2, turns + 1, now
				end
			else -- pulls up and gets some way off before he turns
				yawTo, pitchTo, gas, brake = s.Yaw, if at.Y < 320 then 0.4 else 0, 1, false
				if now > since + 4.5 then
					go(if turns >= 4 or tank.Health < t.Health * 0.5 then "Home" else "Front")
				end
			end
		elseif phase == "Front" then -- across the target in a straight line, twice if there are still people in it
			local goal = (if tank.Order then tank.Order.At else Tanks.objective) * flat + V(0, 265, 0)
			local from = goal - way * 480
			local to = if leg == 0 then from else goal + way * 300
			local yaw, pitch = Wing.to(at, to, 0.3)
			yawTo, pitchTo, gas, brake = yaw, pitch, if speed > wing.Stall * 1.7 then 0.35 else 0.8, false
			local along = (at - goal):Dot(way)
			if leg == 0 and (((to - at) * flat).Magnitude < 160 or along > -480 and along < -250 and math.abs((at - goal):Dot(side)) < 60) then
				leg = 1
			elseif leg == 1 and along > -190 then
				leg = 2
				tell("Green light! Press <Leave> to jump")
			elseif leg == 2 and (along > 230 or not aboard) then
				turns += 1
				go(if aboard and turns < 3 then "Round" else "Home")
			end
		elseif phase == "Round" then
			local goal = Tanks.objective * flat + V(0, 265, 0) - way * 800 + side * 420
			local yaw, pitch = Wing.to(at, goal, 0.3)
			yawTo, pitchTo, gas, brake = yaw, pitch, 0.6, false
			if ((goal - at) * flat).Magnitude < 260 then
				go("Front")
			end
		elseif phase == "Home" then
			local to = if leg == 0 then start - way * 700 + side * 800 + V(0, 270, 0) else start - way * 1350 + V(0, 180, 0)
			local yaw, pitch = Wing.to(at, to, 0.35)
			yawTo, pitchTo, gas, brake = yaw, pitch, if leg == 0 then 0.75 elseif speed > wing.Stall * 1.6 then 0.1 else 0.6, false
			if ((to - at) * flat).Magnitude < 280 then
				if leg == 1 then
					go("Land")
				end
				leg += 1
			end
		elseif phase == "Land" then
			local ask = Wing.land(t, at, speed, start, way)
			yawTo, pitchTo, gas, brake = ask.Yaw, ask.Pitch, ask.Gas, ask.Brake
			if high < 1 and speed < 1 and now > since + 5 then
				go("Taxi")
				if aboard then
					tell("We are back at the airfield")
				end
			elseif high > 20 and (at - start):Dot(way) > 250 then
				go("Home") -- that one went wrong: round again
			end
		else -- back along the edge of the runway, and round to face it
			local home = tank.Home.Position
			local to = if leg == 0 then home + side * 24 + way * 26 else home + way * 70
			local yaw = Wing.to(at * flat, to * flat, 0)
			local want = if ((to - at) * flat).Magnitude > 90 and leg == 0 then 38 else 11
			yawTo, pitchTo, gas, brake = yaw, 0, math.clamp(0.1 + (want - speed) * 0.05, 0, 0.5), speed > want + 3
			if leg == 0 and ((to - at) * flat).Magnitude < 12 then
				leg = 1
			elseif leg == 1 and math.abs(math.sin(s.Yaw - ahead)) < 0.06 and math.cos(s.Yaw - ahead) > 0 or now > since + 120 then
				go("Stand")
			end
		end
		if not body.Anchored then
			Wing.step(body, s, { Yaw = yawTo, Pitch = pitchTo, Gas = gas, Brake = brake }, dt, ground)
		end
	end
end

-- One that headquarters sent: it does as it is told until it is out of sight, and is gone.
local function pilot(tank: Tank, sent: (Tank) -> Wing.Ask?): (number) -> ()
	local s, body, began = Wing.new(), tank.Body, os.clock()
	local speed = body.CFrame.LookVector * (tank.Model:GetAttribute("Sent") :: number)
	return function(dt: number)
		local ask = sent(tank)
		if not ask then
			tank.Health, tank.Crew, tanks[tank.Key] = 0, nil, nil
			tank.Model:Destroy()
			return
		end
		if os.clock() < began + 0.25 then -- it was on its way already when it appeared
			body.AssemblyLinearVelocity = speed
		end
		Wing.step(body, s, ask, dt, ground)
	end
end
-- at: where it comes from, in the air already. sent: asked all the time where it goes; nil when it is done.
function Tanks.send(team: string, kind: string, key: string, at: CFrame, speed: number, sent: (Tank) -> Wing.Ask?)
	if tanks[key] or not Combat.Live then
		return
	end
	Tanks.spawn(team, kind, key, at)
	local tank = tanks[key]
	tank.Sent, tank.Away = sent, true
	tank.Model:SetAttribute("Sent", speed)
	tank.Model:SetAttribute("Started", workspace:GetServerTimeNow() - 60) -- its engine has long been running
	task.spawn(crew, tank)
end

-- Does what the players in it don't: everything, or just the driving or the gun.
crew = function(tank: Tank)
	local unit = ({ Name = "[BOT] " .. tank.Spec.Name .. " crew", Team = tank.Team, Model = tank.Model, Root = tank.Body, Head = tank.Body, Alive = true, Stats = { Kills = 0, Deaths = 0 }, Hurt = {} } :: any) :: Unit
	tank.Crew, tank.Nerve = unit, Config.Health.Max
	settle(tank)
	local drives = if tank.Sent then pilot(tank, tank.Sent) elseif tank.Spec.Wing then aviator(tank) elseif tank.Spec.Air then flier(tank) elseif tank.Spec.Fixed then nil else driver(tank)
	local shoots: { [Mount]: (number) -> () } = {}
	while tank.Crew == unit and tank.Health > 0 and Combat.Live and (next(tank.Riders) or tank.Spec.BotAfter < math.huge or tank.Away) do
		local dt = RunService.Heartbeat:Wait()
		if tank.Order and os.clock() > tank.Order.Until then
			tank.Order = nil
		end
		if drives then
			drives(dt)
		end
		for name, m in tank.Mounts do
			if name == "Roof" or m.Spec.Stiff then
				continue -- that one is worth having a commander for; the other is the pilot's
			elseif tank.Riders[m.Spec.By] then
				shoots[m] = nil :: any
			else
				local shoot = shoots[m] or gunner(tank, m, unit) -- starts from where a player left the gun
				shoots[m] = shoot
				shoot(dt)
			end
		end
	end
	if tank.Crew == unit then
		tank.Crew = nil
	end
	settle(tank)
end

-- One that only carries people is no use where they left it: back to the depot with it, when nobody is there to see that.
local function back(tank: Tank)
	if tank.Spec.BotAfter < math.huge or next(tank.Riders) or tank.Crew or tank.Health <= 0 or os.clock() < tank.Empty + Config.Ride.Back or (tank.Body.Position - tank.Home.Position).Magnitude < (if tank.Spec.Wing then 90 else 20) then
		return
	end
	if tank.Spec.Air then
		tank.Away = true
		task.spawn(crew, tank)
		return
	end
	for _, u in Soldiers.Units do
		if u.Player and math.min((u.Root.Position - tank.Body.Position).Magnitude, (u.Root.Position - tank.Home.Position).Magnitude) < Config.Ride.Unseen then
			return
		end
	end
	tank.Model:PivotTo(tank.Home)
end

-- A player at the wheel moves it on his own machine: watch for what it can't do, and for what it flew into.
local function watch(tank: Tank, dt: number)
	local body, spec = tank.Body, tank.Spec
	local p, speed = body.Position, body.AssemblyLinearVelocity
	local hit = tank.Was.Magnitude - speed.Magnitude
	local was = tank.Was
	tank.Was = if body.Anchored then Vector3.zero else speed
	if spec.Air and not body.Anchored and hit > Config.Air.Crash and dt < 0.5 and was ~= Vector3.zero then
		wound(tank, (hit - Config.Air.Crash) * Config.Air.Hurt, nil, "Crash", nil)
	end
	if spec.Wing and not body.Anchored and dt < 0.5 and tank.Health > 0 then
		if was.Y < -20 and speed.Y > -4 and Fly.over(body, ground) < 2 then -- it came down too hard
			wound(tank, (-was.Y - 20) * Config.Air.Hurt * 2, nil, "Crash", nil)
		elseif (math.abs(math.abs(p.X) + Config.Field.X) > Config.Field.HalfX or math.abs(p.Z) > Config.Field.HalfZ) and speed.Magnitude > 30 and Fly.over(body, ground) < 1.5 then
			wound(tank, speed.Magnitude * dt * 2, nil, "Crash", nil) -- this is no runway
		end
	end
	local driver = tank.Riders.Driver
	if not driver or not driver.Player or body.Anchored then
		tank.Good, tank.Spot, tank.Ahead = p, p, 0
		return
	end
	local floats = not spec.Air and not workspace:Raycast(p, V(0, -25, 0), ground)
	tank.Ahead = math.max(0, tank.Ahead + (p - tank.Spot).Magnitude - spec.Speed * 1.3 * dt + (if floats then spec.Speed * 1.3 * dt + 12 * dt else 0))
	tank.Spot = p
	if tank.Ahead == 0 then
		tank.Good = p
	elseif tank.Ahead > 50 then -- back to where it was last in order, and not his for a moment
		tank.Ahead = 0
		Watch.note(driver.Player, "Moved")
		body.Anchored = true
		tank.Model:PivotTo(CFrame.new(tank.Good) * body.CFrame.Rotation)
		task.delay(2, settle, tank)
	end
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
		local dt = task.wait(0.25)
		if os.clock() > mended + 10 then
			mended = os.clock()
			straighten()
		end
		for _, team in { "Red", "Blue" } do
			for kind, spec in Config.Vehicles do
				if not (spec.Fixed or spec.Called) and not tanks[team .. kind] and os.clock() > dueAt[team .. kind] and Models.hasVehicle(team, kind) and Tanks.buy(team, kind) then
					Tanks.spawn(team, kind, team .. kind, Tanks.place(team, kind) + V(0, spec.Ride, 0)) -- as it stands once it has been driven
				end
			end
		end
		for i, nest in Posts.Nests do -- they come and go with the defences around them
			local key = nest.Team .. nest.Kind .. i
			local gun, stands = tanks[key], nest.Works.Parent ~= nil
			if stands and not gun and os.clock() > (dueAt[key] or 0) then
				Tanks.spawn(nest.Team, nest.Kind, key, nest.At * CFrame.new(0, Config.Vehicles[nest.Kind].Ride + Rig.Chest, 0))
			elseif gun and not stands then
				empty(gun)
				gun.Crew = nil
				gun.Model:Destroy()
				tanks[key] = nil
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
			watch(tank, dt)
			feed(tank)
			back(tank)
			if not tank.Held and (tank.Parts.TrackL == 0 or tank.Parts.TrackR == 0) and tank.Body.AssemblyLinearVelocity.Magnitude < 3 then
				tank.Held = true
				settle(tank)
			end
			-- anyone in front of it when it moves should have moved
			local speed = tank.Body.AssemblyLinearVelocity
			local by = tank.Riders.Driver or tank.Crew
			if by and speed.Magnitude > 1.5 and next(crushable) and not tank.Spec.Air then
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
