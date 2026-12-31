--!strict
-- The vehicles of both armies, one of each kind (see Config.Vehicles). Any soldier of that army can climb in and change
-- places inside; left alone for a while, a bot crew takes it to the front, and bots drive and shoot where no player does.
-- Rockets, drones, artillery, grenades and tank shells wear them down, and what they hit can break: see Rules.struck.
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.War.Config)
local Drive = require(ReplicatedStorage.War.Drive)
local Models = require(ReplicatedStorage.War.Models)
local Rules = require(ReplicatedStorage.War.Rules)
local Campaign = require(script.Parent.Campaign)
local Combat = require(script.Parent.Combat)
local Net = require(script.Parent.Net)
local Posts = require(script.Parent.Posts)
local Progress = require(script.Parent.Progress)
local Rig = require(script.Parent.Rig)
local Sky = require(script.Parent.Sky)
local Soldiers = require(script.Parent.Soldiers)
local Support = require(script.Parent.Support)

type Unit = Soldiers.Unit
type Mount = { Name: string, At: Drive.Mounting, Spec: Config.Mount, Ready: number, Belt: number } -- its machine gun: when it can fire again, and rounds left in the belt
type Tank = {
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
	Order: { At: Vector3, Until: number }?, -- what a player in it marked, for the bots of the crew
	Crew: Unit?, -- the bot crew, a stand-in that gets the credit for its kills
	Empty: number, -- since when nobody has been in it
	Boarded: number, -- when a passenger last got in
	Home: CFrame, -- where it stood at first
	Eyes: RaycastParams, -- what the crew can't see through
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

local function toast(tank: Tank, text: string, good: boolean) -- for everybody in it
	for _, unit in tank.Riders do
		if unit.Player then
			Net.Fx:FireClient(unit.Player, "Toast", { Text = text, Good = good })
		end
	end
end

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
	local manned, full = next(tank.Riders) ~= nil, true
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
	if manned or tank.Crew then
		if tank.Held then
			tank.Body.Anchored = true
		else
			tank.Body.Anchored = false
			local driver = tank.Riders.Driver
			tank.Body:SetNetworkOwner(if driver then driver.Player else nil)
		end
		if motor and not motor.Playing then
			motor:Play()
		end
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
	tank.Body.Anchored = true
	tank.Boarded = if rides(role) then os.clock() else tank.Boarded
	sit(tank, unit, role)
	if rides(role) and not tank.Riders.Driver and unit.Player and unit.Riding == tank.Model then
		Net.Fx:FireClient(unit.Player, "Toast", { Text = ("The driver leaves for the front in %d seconds"):format(Config.Ride.Wait), Good = true })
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
		-- out through the side with room for it, passengers through the back, else over the top
		local half = tank.Body.Size / 2
		local out = tank.Body.CFrame * V(0, 7, 0)
		for _, way in { if rides(role) then V(0, 0, half.Z) else V(-half.X, 0, 0), V(half.X, 0, 0), V(-half.X, 0, 0) } do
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
local function mend(tank: Tank, unit: Unit)
	if tank.Team ~= unit.Team or not unit.Alive or unit.Riding or tank.Health <= 0 or not tank.Repair.Enabled then
		return
	end
	local part = worst(tank, 1)
	if part then
		tank.Parts[part] = tank.Spec.Parts[part]
	end
	tank.Health = math.min(tank.Spec.Health, tank.Health + tank.Spec.Health * Config.Repair.Health)
	show(tank)
	toast(tank, unit.Name .. " repaired " .. (if part then "the " .. string.lower(Config.Breaks[part]) else "the armour"), true)
	if unit.Player then
		local paid = Progress.pay(unit.Player, Config.Coins.Repair)
		Progress.addXp(unit.Player, Config.Xp.Repair)
		Net.Fx:FireClient(unit.Player, "Pay", { Text = "VEHICLE REPAIRED", Coins = paid })
	end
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

local function destroy(tank: Tank, by: Unit, weapon: string)
	tank.Health = 0
	show(tank)
	for _, door in tank.Doors do
		door.Prompt.Enabled = false
	end
	local riders = table.clone(tank.Riders) :: { [string]: Unit }
	empty(tank)
	tank.Crew = nil
	tank.Body.Anchored = true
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
	for _, unit in riders do
		Combat.hurt(unit, 999, by, weapon, false, 0, V(0, 1, 0))
	end
	if by.Player then
		local paid = Progress.pay(by.Player, (Config.Coins :: any)[tank.Kind])
		Progress.addXp(by.Player, (Config.Xp :: any)[tank.Kind])
		Net.Fx:FireClient(by.Player, "Pay", { Text = string.upper(tank.Spec.Name) .. " DESTROYED", Coins = paid })
	end
	dueAt[tank.Team .. tank.Kind] = os.clock() + tank.Spec.Respawn
	task.delay(25, function()
		tank.Model:Destroy()
	end)
	tanks[tank.Team .. tank.Kind] = nil
end

-- spot: where it was hit, seen from the middle of the body; nil for bullets, which only wear it down
local function wound(tank: Tank, power: number, by: Unit, weapon: string, spot: Vector3?)
	if tank.Health <= 0 then
		return
	end
	local part: string? = nil
	if spot then
		local through
		through, part = Rules.struck(spot, tank.Body.Size / 2, (tank.Model:GetAttribute("TurretYaw") or 0) :: number)
		power *= through
	end
	if power <= 0 then
		return
	end
	tank.Health -= power
	if by.Player then
		Net.Fx:FireClient(by.Player, "Struck", { Kill = tank.Health <= 0 })
	end
	if tank.Health <= 0 then
		destroy(tank, by, weapon)
		return
	end
	local left = part and tank.Parts[part]
	if part and left and left > 0 then
		tank.Parts[part] = math.max(0, left - power)
		if left <= power then
			local name = Config.Breaks[part]
			toast(tank, name .. (if part == "TrackL" or part == "TrackR" then " off, you can't move" else " broken") .. ". Stand still and press R to repair it", false)
			if by.Player then
				Net.Fx:FireClient(by.Player, "Toast", { Text = "Enemy " .. string.lower(tank.Spec.Name) .. ": " .. string.lower(name) .. " knocked out", Good = true })
			end
		end
	end
	show(tank)
	for _, unit in tank.Riders do
		if unit.Player and power > 30 then
			Net.Fx:FireClient(unit.Player, "Hurt", { From = by.Root.Position, Amount = 40 })
		end
	end
	if tank.Crew and not next(tank.Riders) and tank.Health < tank.Spec.Health / 2 then
		smoke(tank)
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
	local home = (V(d.X * sign, at.Y, d.Z * sign) - at).Magnitude < Config.Repair.Supply
	local near = home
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
	Campaign.Stock[tank.Team] = math.max(0, Campaign.Stock[tank.Team] - got * 0.5)
end

function Tanks.spawn(team: string, kind: string)
	local spec = Config.Vehicles[kind]
	local rig = Rig.build(team, kind, Tanks.place(team, kind) + V(0, spec.Ride + 1, 0))
	rig.Model.Parent = folder
	local mounts: { [string]: Mount } = {}
	for name, at in rig.Mounts do
		mounts[name] = { Name = name, At = at, Spec = spec.Mounts[name], Ready = 0, Belt = Config.Weapons[spec.Mounts[name].Gun].Mag }
	end
	local eyes = RaycastParams.new()
	eyes.FilterDescendantsInstances, eyes.IgnoreWater = { workspace:WaitForChild("Soldiers"), rig.Model }, true
	local tank: Tank = {
		Kind = kind, Spec = spec, Team = team, Model = rig.Model, Body = rig.Body, Seats = rig.Seats, Doors = rig.Doors, Repair = rig.Repair, Mounts = mounts,
		Riders = {}, Dummies = {}, Health = spec.Health, Parts = table.clone(spec.Parts), Shells = table.clone(spec.Shells), Round = "HE", Loaded = 0, Smoke = spec.Smoke,
		Fixing = false, Held = false, Fed = 0, Order = nil, Crew = nil, Empty = os.clock(), Boarded = 0, Home = rig.Body.CFrame, Eyes = eyes,
	}
	rig.Model:SetAttribute("Round", tank.Round)
	tanks[team .. kind] = tank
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
			mend(tank, unit)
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
	return yaw, math.clamp(pitch, m.Spec.Low, m.Spec.High)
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
	if tank then
		leave(tank, role)
	end
end

-- What a player in a vehicle marks is an order to the bots of its crew: drive there, shoot there.
function Tanks.order(unit: Unit, at: Vector3)
	local tank = mine(unit)
	if tank then
		tank.Order = { At = at, Until = os.clock() + Config.Mark.Lasts }
	end
end

-- An enemy vehicle this soldier could put a rocket into.
function Tanks.target(unit: Unit): BasePart?
	for _, tank in tanks do
		local d = (tank.Body.Position - unit.Head.Position).Magnitude
		if tank.Team ~= unit.Team and d > 45 and d < 260 and not Combat.smoked(unit.Head.Position, tank.Body.Position) then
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

-- At the gun of the turret: finds somebody, turns it there and fires. Shells for vehicles and for men far off, the
-- machine gun for those close by. It leaves the gun on a tank's roof alone: that one is worth having a commander for.
local function gunner(tank: Tank, m: Mount, unit: Unit): (number) -> ()
	local spec, armed = tank.Spec, next(tank.Spec.Shells) ~= nil
	local yaw, pitch = pointed(tank, m)
	local thought, burst = 0, 0
	local target: Unit?, armour: Tank? = nil, nil
	return function(dt: number)
		local body, order = tank.Body, tank.Order
		if os.clock() > thought then
			thought, target, armour = os.clock() + 0.5, nil, nil
			local far = spec.BotSight * Sky.Sight
			for _, o in tanks do
				if o.Team ~= tank.Team and (armed or bites(m, o)) and (o.Body.Position - body.Position).Magnitude < far and sees(tank, o.Body.Position + V(0, 8, 0)) then
					armour = o
				end
			end
			local best = far
			for _, u in Soldiers.Units do
				local d = (u.Head.Position - body.Position).Magnitude
				local score = if order and (u.Root.Position - order.At).Magnitude < 40 then d * 0.2 else d
				if u.Alive and u.Team ~= tank.Team and not Soldiers.inside(u) and d < far and d > (if armed then 16 else 8) and score < best and sees(tank, u.Head.Position) then
					target, best = u, score
				end
			end
		end
		local aim: Vector3? = nil
		local shell = armed and tank.Shells[tank.Round] > 0 and tank.Parts.Gun > 0
		if armour and armour.Health > 0 and (shell or not target) then
			aim = armour.Body.Position + V(0, 1, 0)
			if armed then
				choose(tank, "AP")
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
		local wantYaw, wantPitch = 0, 0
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
			local at = muzzle(tank, m, true, yaw + (math.random() - 0.5) * 0.06, pitch + (math.random() - 0.5) * 0.03)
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
				waiting = waiting or (o ~= tank and o.Team == tank.Team and p.Z < 0 and p.Z > -36 and math.abs(p.X) < 10)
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
		local throttle, steer = 0, 0
		if tank.Fixing then
			stuck = 0
		elseif os.clock() < backing then
			throttle, steer = -1, swing
		elseif os.clock() < tank.Boarded + Config.Ride.Wait then
			stuck, told = 0, false -- there may be more who want to come along
		elseif away > (if order then 24 else tank.Spec.BotStop) and not waiting then
			steer = math.clamp(bend * 2, -1, 1)
			throttle = if math.abs(bend) < 0.7 then 0.75 else 0.15
			stuck = if (body.AssemblyLinearVelocity * V(1, 0, 1)).Magnitude < 2 then stuck + dt else 0
			if stuck > 2.5 then
				stuck, backing, swing = 0, os.clock() + 2.4, if math.random() < 0.5 then 1 else -1
			end
		elseif not told and not waiting then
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

-- Does what the players in it don't: everything, or just the driving or the gun.
crew = function(tank: Tank)
	local unit = ({ Name = "[BOT] " .. tank.Spec.Name .. " crew", Team = tank.Team, Model = tank.Model, Root = tank.Body, Head = tank.Body, Alive = true, Stats = { Kills = 0, Deaths = 0 }, Hurt = {} } :: any) :: Unit
	tank.Crew = unit
	settle(tank)
	local drives, turret = driver(tank), tank.Mounts.Turret
	local shoots = if turret then gunner(tank, turret, unit) else nil
	local manned = tank.Riders.Gunner ~= nil
	while tank.Crew == unit and tank.Health > 0 and Combat.Live and (next(tank.Riders) or tank.Spec.BotAfter < math.huge) do
		local dt = RunService.Heartbeat:Wait()
		if tank.Order and os.clock() > tank.Order.Until then
			tank.Order = nil
		end
		drives(dt)
		if tank.Riders.Gunner then
			manned = true
		elseif shoots then
			if manned then
				manned = false
				shoots = gunner(tank, turret, unit) -- starts from where the player left the gun
			end
			shoots(dt)
		end
	end
	if tank.Crew == unit then
		tank.Crew = nil
	end
	settle(tank)
end

-- One that only carries people is no use where they left it: back to the depot with it, when nobody is there to see that.
local function back(tank: Tank)
	if tank.Spec.BotAfter < math.huge or next(tank.Riders) or tank.Health <= 0 or os.clock() < tank.Empty + Config.Ride.Back or (tank.Body.Position - tank.Home.Position).Magnitude < 20 then
		return
	end
	for _, u in Soldiers.Units do
		if u.Player and math.min((u.Root.Position - tank.Body.Position).Magnitude, (u.Root.Position - tank.Home.Position).Magnitude) < Config.Ride.Unseen then
			return
		end
	end
	tank.Model:PivotTo(tank.Home)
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
			straighten()
		end
		for _, team in { "Red", "Blue" } do
			for kind in Config.Vehicles do
				if not tanks[team .. kind] and os.clock() > dueAt[team .. kind] and Models.hasVehicle(team, kind) and Tanks.buy(team, kind) then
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
			feed(tank)
			back(tank)
			if not tank.Held and (tank.Parts.TrackL == 0 or tank.Parts.TrackR == 0) and tank.Body.AssemblyLinearVelocity.Magnitude < 3 then
				tank.Held = true
				settle(tank)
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
