--!strict
-- Every fighter on the field, human or bot, is a Unit with a uniformed body. Bodies come from
-- Assets.Soldiers; avatars are not used, so nobody turns up to the war in a party hat.
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)
local Dress = require(ReplicatedStorage.War.Dress)
local Guns = require(ReplicatedStorage.War.Guns)
local Models = require(ReplicatedStorage.War.Models)
local Pose = require(ReplicatedStorage.War.Pose)
local Rules = require(ReplicatedStorage.War.Rules)

export type Weapon = { Id: string, Code: string, Mag: number, Spare: number } -- Code: with what is fitted, see Rules.weapon
export type Unit = {
	Name: string,
	Team: string,
	Squad: number, -- into Config.Squads
	Fire: number, -- his fireteam in it, 1 or 2
	Player: Player?,
	Fighter: string,
	Setup: Config.Setup,
	Look: Dress.Look,
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Head: BasePart,
	Alive: boolean,
	SafeUntil: number,
	Pose: string, -- into Pose.Kinds
	Lean: number, -- -1 left, 1 right
	Pressed: number, -- by fire, as of PressedAt; see Rules.pressure
	PressedAt: number,
	Loud: number, -- when he last fired
	Heard: number, -- and how far that carried, 1 as usual
	Slots: { Weapon },
	Slot: number,
	BusyUntil: number,
	Frags: number,
	Bandages: number,
	Gadget: number, -- how many of it are left
	Seen: { By: Unit, Until: number }?, -- on the enemy army's maps, and thanks to whom
	Riding: Model?, -- the vehicle this soldier is in
	Post: CFrame?, -- a guard stands there and looks that way, see server Base
	Signs: number, -- until when his sign is seen
	Chute: boolean, -- coming down from an aircraft, on a rope or a parachute
	Out: boolean, -- and looking out of its hatch
	DownUntil: number, -- fallen, but can still be revived until then
	Hurt: { [any]: number }, -- damage taken per attacker, for assists
	Stats: { Kills: number, Deaths: number },
}

local Soldiers = { Units = {} :: { [Model]: Unit } }

PhysicsService:RegisterCollisionGroup("Soldiers")
PhysicsService:RegisterCollisionGroup("Fallen")
PhysicsService:CollisionGroupSetCollidable("Soldiers", "Soldiers", false)
PhysicsService:CollisionGroupSetCollidable("Fallen", "Soldiers", false)
PhysicsService:CollisionGroupSetCollidable("Fallen", "Fallen", false)
PhysicsService:RegisterCollisionGroup("Lying") -- head and chest of a soldier on his belly: the ground must not push him up
PhysicsService:CollisionGroupSetCollidable("Lying", "Default", false)
PhysicsService:CollisionGroupSetCollidable("Lying", "Soldiers", false)
PhysicsService:CollisionGroupSetCollidable("Lying", "Fallen", false)

local field = Instance.new("Folder")
field.Name = "Soldiers"
field.Parent = workspace

-- Everything a body needs, done once to the model it is copied from. The joints of a limp body are in place
-- from the start and switched off, so falling and standing up builds and removes nothing.
local function prepare(model: Model): Model
	if model:GetAttribute("Ready") then
		return model
	end
	model:SetAttribute("Ready", true)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- a body that comes and goes with the distance is built anew each time
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.MaxHealth, humanoid.Health = Config.Health.Max, Config.Health.Max
	humanoid.BreakJointsOnDeath, humanoid.RequiresNeck = false, false
	humanoid.UseJumpPower, humanoid.JumpHeight = false, 4.6
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Swimming, false) -- nobody swims in knee-deep water
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false) -- nor trips over
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	if not humanoid:FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = humanoid
	end
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and (d.Name == "Root" or d.Name == "Waist") then
			d:SetAttribute("Rest", d.C0) -- upright: Soldiers.pose moves these two
		end
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CollisionGroup = "Soldiers"
		elseif d:IsA("Motor6D") and d.Name ~= "Root" and d.Part0 and d.Part1 then
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			a.CFrame, b.CFrame = d.C0, d.C1
			a.Parent, b.Parent = d.Part0, d.Part1
			local limp: Constraint
			local elbow, knee = d.Name:find("Elbow"), d.Name:find("Knee")
			if elbow or knee then -- elbows and knees only fold one way
				local hinge = Instance.new("HingeConstraint")
				hinge.LimitsEnabled = true
				hinge.LowerAngle, hinge.UpperAngle = if knee then -125 else -5, if knee then 5 else 125
				limp = hinge
			else
				local socket = Instance.new("BallSocketConstraint")
				socket.LimitsEnabled, socket.TwistLimitsEnabled = true, true
				socket.UpperAngle = if d.Name == "Waist" then 20 elseif d.Name == "Neck" then 35 else 65
				socket.TwistLowerAngle, socket.TwistUpperAngle = -25, 25
				socket.MaxFrictionTorque = 1.5
				limp = socket
			end
			limp.Name, limp.Enabled = "Limp", false
			limp.Attachment0, limp.Attachment1 = a, b
			limp.Parent = d.Part0
		end
	end
	return model
end

local plain: { [string]: Model } = {}
local function rig(team: string, fighter: string): Model
	local made = Models.soldier(team, fighter) or plain[team]
	if made then
		return prepare(made)
	end
	local side = Config.Teams[team]
	warn("Assets.Soldiers." .. side.Gear .. " is missing; using a plain body")
	local d = Instance.new("HumanoidDescription")
	d.BodyTypeScale, d.ProportionScale, d.HeadScale = 1, 0, 0.95
	for _, limb in { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" } do
		(d :: any)[limb .. "Color"] = if limb == "Head" then Color3.fromRGB(176, 138, 112) else side.Cloth
	end
	local model = Players:CreateHumanoidModelFromDescriptionAsync(d, Enum.HumanoidRigType.R15)
	local animate = model:FindFirstChild("Animate")
	if animate then
		animate:Destroy()
	end
	plain[team] = model
	return prepare(model)
end

-- A soldier's looks with nobody inside.
function Soldiers.figure(team: string): Model
	return rig(team, "Rifle"):Clone()
end

-- A gun made ready to be copied into a soldier's hands, so that putting it there builds nothing. What is drawn for every
-- soldier adds up: only a gun's three largest parts cast a shadow, and on a bot's the screws and levers are left out,
-- which nobody sees on somebody else.
local armed: { [string]: Model } = {}
local function ready(code: string, bot: boolean): Model?
	local key = if bot then "Bot " .. code else code
	local source = if armed[key] then nil elseif bot then Guns.plain(code) else Guns.model(code)
	if source and source.PrimaryPart then
		local gun = source:Clone()
		gun.Name = "Gun"
		local handle, parts = gun.PrimaryPart :: BasePart, {} :: { BasePart }
		for _, p in gun:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless, p.CastShadow = false, false, false, false, true, false
				if p ~= handle then
					table.insert(parts, p)
				end
			end
		end
		local function face(p: BasePart): number -- the largest side of it
			local a, b, c = p.Size.X, p.Size.Y, p.Size.Z
			return math.max(a * b, b * c, a * c)
		end
		table.sort(parts, function(a, b)
			return face(a) > face(b)
		end)
		for i, p in parts do
			if bot and i > 3 and p.Size.X * p.Size.Y * p.Size.Z < 0.0025 and not p.Name:find("Sight") and not p.Name:find("Muzzle") and not p:FindFirstChildWhichIsA("Attachment") then
				p:Destroy()
				continue
			end
			p.CastShadow = i <= 3
			if p.Name == "Mag" then -- clients take it out of the gun when he reloads (client World)
				local joint = Instance.new("Motor6D")
				joint.Name, joint.Part0, joint.Part1, joint.C0 = "MagJoint", handle, p, handle.CFrame:ToObjectSpace(p.CFrame)
				joint.Parent = p
			elseif not p:FindFirstChildWhichIsA("JointInstance") and not p:FindFirstChildWhichIsA("WeldConstraint") then
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1, w.Parent = handle, p, p
			end
		end
		armed[key] = gun
	end
	return armed[key]
end

function Soldiers.holdGun(unit: Unit)
	local old = unit.Model:FindFirstChild("Gun")
	if old then
		old:Destroy()
	end
	local slot = unit.Slots[unit.Slot]
	unit.Model:SetAttribute("Weapon", slot.Id)
	unit.Model:SetAttribute("Code", slot.Code)
	local source = ready(if unit.Player then slot.Code else slot.Id, unit.Player == nil) -- a bot's stays as it came: fewer parts
	local torso = unit.Model:FindFirstChild("UpperTorso") :: BasePart?
	if not (source and source.PrimaryPart and torso) then
		return
	end
	local gun = source:Clone()
	local handle = gun.PrimaryPart :: BasePart
	local finish = if unit.Player then unit.Player:GetAttribute("Skin") :: string else "Standard"
	local skin = Config.Skins[finish]
	unit.Model:SetAttribute("Finish", finish)
	if skin and skin.Price ~= 0 then
		for _, p in gun:GetDescendants() do
			if p:IsA("BasePart") then
				p.Color = p.Color:Lerp(skin.Tint, 0.55)
			end
		end
	end
	-- clients pitch this joint with the soldier's aim and bend both arms to the gun (client World)
	local mount = Instance.new("Motor6D")
	mount.Name = "GunMount"
	mount.Part0, mount.Part1 = torso, handle
	local grip = gun:FindFirstChild("Grip", true)
	local gripAt = if grip and grip:IsA("Attachment") then handle.CFrame:ToObjectSpace(grip.WorldCFrame).Position else Vector3.zero
	-- measured from between the shoulders, because a body's torso mesh is not always centred on it
	local middle, count = Vector3.zero, 0
	for _, j in unit.Model:GetDescendants() do
		if j:IsA("Motor6D") and (j.Name == "RightShoulder" or j.Name == "LeftShoulder") then
			middle += j.C0.Position
			count += 1
		end
	end
	middle /= math.max(count, 1)
	mount.C0 = CFrame.new(middle + (if Config.Weapons[slot.Id].Class == "Sidearm" then Vector3.new(0, -0.05, -1.2) else Vector3.new(0.3, -0.05, -0.68)))
	mount.C1 = CFrame.new(gripAt) * handle.CFrame:ToObjectSpace(gun:GetPivot()).Rotation
	mount.Parent = handle
	gun.Parent = unit.Model
	Soldiers.shine(unit)
end
-- Is his laser or his light on? Then others can see where he is.
local function rail(unit: Unit, what: string): boolean
	return unit.Model:GetAttribute(what) == true and Rules.weapon(Config, unit.Slots[unit.Slot].Code).Parts[what] == what
end
function Soldiers.lit(unit: Unit): boolean
	return rail(unit, "Laser") or rail(unit, "Light")
end
function Soldiers.shine(unit: Unit)
	local gun = unit.Model:FindFirstChild("Gun")
	local lamp = gun and gun:FindFirstChild("Lamp", true) :: Light?
	if lamp then
		lamp.Enabled = unit.Model:GetAttribute("Light") == true
	end
end

-- A full load of everything this fighter carries.
-- Behind armour: he can't be seen or hit until the vehicle is destroyed.
function Soldiers.inside(unit: Unit): boolean
	return unit.Riding ~= nil and not unit.Out and not unit.Riding:GetAttribute("Open")
end
function Soldiers.fill(unit: Unit, keep: boolean?) -- keep: all but the gadget
	for _, s in unit.Slots do
		local w = Rules.weapon(Config, s.Code)
		s.Mag, s.Spare = w.Mag, w.Mag * w.Spare
	end
	local kit = Config.Fighters[unit.Fighter]
	local gadget = Config.Gadgets[unit.Setup.Gadget]
	unit.Frags, unit.Bandages = kit.Frags + (gadget.Frags or 0), kit.Bandages
	unit.Gadget = if keep then unit.Gadget else Rules.carries(Config, unit.Fighter, unit.Setup.Gadget)
end

-- For so many seconds the army of `by` sees him on its maps.
function Soldiers.spot(unit: Unit, by: Unit, seconds: number)
	local seen, ends = unit.Seen, os.clock() + seconds
	if not seen or seen.Until < ends then
		unit.Seen = { By = by, Until = ends }
	end
end

local ground = RaycastParams.new()
ground.FilterDescendantsInstances = { field }
ground.IgnoreWater = true

-- Hips and chest where the posture has them. Lying down follows the ground, so this is done again as he crawls.
local function settle(unit: Unit)
	local hips, waist = unit.Model:FindFirstChild("Root", true) :: Motor6D?, unit.Model:FindFirstChild("Waist", true) :: Motor6D?
	local up, chest = hips and hips:GetAttribute("Rest"), waist and waist:GetAttribute("Rest")
	if not (hips and waist and up and chest) then
		return
	end
	local stand, rise, slope = unit.Humanoid.HipHeight + unit.Root.Size.Y / 2, 0, 0
	if unit.Pose == "Prone" then
		local here = unit.Root.CFrame
		local function height(back: number): number -- of the ground that far behind, over the ground he stood on
			local hit = workspace:Raycast(here * Vector3.new(0, 0, back), Vector3.new(0, -stand - 4, 0), ground)
			return if hit then hit.Position.Y - here.Y + stand else 0
		end
		rise = math.clamp(height(Pose.Back), -1.5, 1.5)
		slope = math.clamp(math.atan((height(0) - height(Pose.Back + 3)) / (Pose.Back + 3)), -0.5, 0.5)
	end
	local root, body = Pose.joints(unit.Pose, unit.Lean, up :: CFrame, hips.C1, chest :: CFrame, stand, rise, slope)
	if not hips.C0:FuzzyEq(root, 0.03) then
		hips.C0 = root
	end
	if not waist.C0:FuzzyEq(body, 0.03) then
		waist.C0 = body
	end
end

function Soldiers.pose(unit: Unit, kind: string, lean: number)
	lean = if kind == "Prone" then 0 else lean
	if unit.Alive and (unit.Pose ~= kind or unit.Lean ~= lean) then
		unit.Pose, unit.Lean = kind, lean
		unit.Model:SetAttribute("Pose", if kind == "Stand" then nil else kind)
		for _, name in { "Head", "UpperTorso", "LowerTorso" } do
			local p = unit.Model:FindFirstChild(name) :: BasePart?
			if p then
				p.CollisionGroup = if kind == "Prone" then "Lying" else "Soldiers"
			end
		end
		settle(unit)
	end
end
task.spawn(function()
	while true do
		task.wait(0.25)
		for _, unit in Soldiers.Units do
			if unit.Pose == "Prone" and unit.Alive then
				settle(unit)
			end
		end
	end
end)

-- A sign with one arm that everybody sees for a moment, see Pose.Signs.
function Soldiers.sign(unit: Unit, kind: string): boolean
	local now = os.clock()
	if not unit.Alive or unit.Riding or unit.Pose == "Prone" or now < unit.Signs then
		return false
	end
	unit.Signs = now + Pose.Signs[kind].Lasts
	unit.Model:SetAttribute("Sign", kind)
	task.delay(Pose.Signs[kind].Lasts, function()
		if os.clock() >= unit.Signs then -- a bot's body may already be on its next life, and saying something else
			unit.Model:SetAttribute("Sign", nil)
		end
	end)
	return true
end

-- Can this fallen bot's body be used again? Not once a part of it has dropped out of the world.
local function whole(body: Unit): boolean
	if body.Alive or body.Player or body.Model.Parent ~= field then
		return false
	end
	for _, p in rig(body.Team, body.Fighter):GetChildren() do
		if p:IsA("BasePart") and not body.Model:FindFirstChild(p.Name) then
			return false
		end
	end
	local gun = body.Model:FindFirstChild("Gun") :: Model?
	return gun ~= nil and gun.PrimaryPart ~= nil
end

-- Put a fallen bot's body back together and on its feet.
local function raise(model: Model, at: CFrame)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local joints: { Motor6D } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			d.C0 = (d:GetAttribute("Rest") :: CFrame?) or d.C0
			table.insert(joints, d)
		elseif d:IsA("Constraint") and d.Name == "Limp" then
			d.Enabled = false
		elseif d:IsA("ProximityPrompt") then
			d:Destroy()
		elseif d:IsA("BasePart") and d.CollisionGroup == "Fallen" then
			d.CollisionGroup = "Soldiers"
			d.CanCollide = d == root or d.Name == "Head" or d.Name == "UpperTorso" or d.Name == "LowerTorso"
			d.Massless = d.Parent ~= model -- the gun
			d.AssemblyLinearVelocity, d.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
		end
	end
	root.CFrame = at * root.PivotOffset:Inverse()
	local placed: { [any]: boolean } = { [root] = true }
	repeat -- from the hips outward, each part back to where its joint holds it
		local found = false
		for i = #joints, 1, -1 do
			local j = joints[i]
			if placed[j.Part0] and j.Part1 then
				(j.Part1 :: BasePart).CFrame = (j.Part0 :: BasePart).CFrame * j.C0 * j.C1:Inverse()
				j.Enabled = true
				placed[j.Part1], found = true, true
				table.remove(joints, i)
			end
		end
	until not found
	for _, name in { "Down", "Pitch", "Pose", "Reloading", "Sign" } do
		model:SetAttribute(name, nil)
	end
end

-- `body` is the last life of the same bot. Its body is used again when it can be: building a new one for every
-- life is what made the game stutter.
function Soldiers.spawn(name: string, team: string, player: Player?, fighter: string, at: CFrame, squad: number, setup: Config.Setup?, look: Dress.Look?, body: Unit?): Unit
	local kit: Config.Setup = setup or { Gun = fighter, Side = "Pistol", Gadget = Config.Fighters[fighter].Gadgets[1], Vest = "Standard", Builds = {} }
	local function slot(id: string): Weapon
		return { Id = id, Code = Rules.code(Config, id, kit.Builds[id], math.huge), Mag = 0, Spare = 0 } -- levels were checked when it was saved
	end
	local again = body ~= nil and not player and body.Fighter == fighter and whole(body)
	local worn: Dress.Look = if again and body then body.Look elseif look then look elseif player then {} else Dress.any(team, fighter)
	local model = if again and body then body.Model else rig(team, Dress.base(team, fighter, worn)):Clone()
	if not again then
		Dress.put(model, team, fighter, worn, kit.Vest)
	end
	model.Name = name
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	if again then
		raise(model, at)
		humanoid.Health = humanoid.MaxHealth
		humanoid.EvaluateStateMachine = true
		humanoid:Move(Vector3.zero)
	else
		model:PivotTo(at)
	end
	humanoid.WalkSpeed = Config.Move.Walk
	local unit: Unit = {
		Name = name,
		Team = team,
		Squad = squad,
		Fire = 1,
		Player = player,
		Fighter = fighter,
		Setup = kit,
		Look = worn,
		Model = model,
		Humanoid = humanoid,
		Root = root,
		Head = model:FindFirstChild("Head") :: BasePart,
		Alive = true,
		SafeUntil = os.clock() + Config.Match.SpawnProtection,
		Pose = "Stand",
		Lean = 0,
		Pressed = 0,
		PressedAt = 0,
		Loud = 0,
		Heard = 1,
		Slots = { slot(kit.Gun), slot(kit.Side) },
		Slot = 1,
		BusyUntil = 0,
		Frags = 0,
		Bandages = 0,
		Gadget = 0,
		Seen = nil,
		DownUntil = 0,
		Riding = nil,
		Post = nil,
		Signs = 0,
		Chute = false,
		Out = false,
		Hurt = {},
		Stats = { Kills = 0, Deaths = 0 },
	}
	Soldiers.fill(unit)
	model:SetAttribute("SafeUntil", workspace:GetServerTimeNow() + Config.Match.SpawnProtection)
	model:SetAttribute("Team", team)
	model:SetAttribute("Fighter", fighter)
	model:SetAttribute("Main", unit.Slots[1].Code)
	model:SetAttribute("Side", unit.Slots[2].Code)
	model:SetAttribute("Laser", true) -- on, where there is one
	model:SetAttribute("Light", false)
	model:SetAttribute("Kit", kit.Gadget)
	model:SetAttribute("Vest", kit.Vest)
	model:SetAttribute("Squad", squad)
	model:SetAttribute("Bot", player == nil)
	Soldiers.Units[model] = unit
	if not again then
		Soldiers.holdGun(unit)
	end
	if player then
		player.Character = model
	end
	model.Parent = field
	root:SetNetworkOwner(player)
	return unit
end

-- Which soldier does this part belong to?
function Soldiers.of(part: Instance?): Unit?
	local node = part
	while node and node ~= field do
		local unit = Soldiers.Units[node :: any]
		if unit then
			return unit
		end
		node = node.Parent
	end
	return nil
end

function Soldiers.forPlayer(player: Player): Unit?
	local character = player.Character
	return if character then Soldiers.Units[character] else nil
end

-- The body goes limp and stays on the field for a while.
function Soldiers.fall(unit: Unit, push: Vector3)
	unit.Alive = false
	local model = unit.Model
	local gun = model:FindFirstChild("Gun") :: Model?
	local handle = gun and gun.PrimaryPart
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			d.Enabled = d.Name == "Root" or d.Name == "MagJoint" -- the magazine stays in his gun
		elseif d:IsA("Constraint") then
			d.Enabled = d.Name == "Limp" -- and not what turns a bot, or it would hold the hips upright
		elseif d:IsA("BasePart") and (d.Parent == model or d == handle) then
			d.CollisionGroup = "Fallen"
			d.CanCollide = d ~= unit.Root
			d.Massless = false
		end
	end
	unit.Root.Anchored = false -- a cheater held in place can still be shot
	if unit.Root:IsDescendantOf(workspace) then -- not when he fell out of the world
		unit.Root:SetNetworkOwner(nil)
	end
	if not unit.Player then -- a humanoid that has died stays dead, so a bot's never gets to notice
		unit.Humanoid.EvaluateStateMachine = false
	end
	unit.Humanoid.Health = 0
	local torso = model:FindFirstChild("UpperTorso") :: BasePart?
	if torso and push.Magnitude > 0 then
		torso:ApplyImpulse(push * torso.AssemblyMass)
	end
	task.delay(if unit.Player then Config.Revive.Window + 2 else Config.Revive.Bodies, Soldiers.remove, unit)
end

-- A parachute: twelve gores in two rings, and the lines to his shoulders.
function Soldiers.canopy(cloth: Color3): Model
	local model = Instance.new("Model")
	model.Name = "Chute"
	local knot = Instance.new("Part")
	knot.Name, knot.Size, knot.Transparency = "Knot", Vector3.one * 0.2, 1
	knot.Parent = model
	model.PrimaryPart = knot
	for i = 1, 12 do
		local way = CFrame.Angles(0, i / 12 * math.pi * 2, 0)
		for _, ring in { { Out = 3.1, High = 18.6, Tilt = 0.2, Long = 5.2, Wide = 3.2 }, { Out = 7.2, High = 16.8, Tilt = 0.72, Long = 4.4, Wide = 4.3 } } do
			local p = Instance.new("Part")
			p.Size, p.Material = Vector3.new(ring.Wide, 0.1, ring.Long), Enum.Material.Fabric
			p.Color = cloth:Lerp(Color3.new(), if i % 2 == 0 then 0.12 else 0)
			p.CFrame = way * CFrame.new(0, ring.High, ring.Out) * CFrame.Angles(ring.Tilt, 0, 0)
			p.Parent = model
		end
		local top, low, line = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
		top.Position, low.Position = (way * CFrame.new(0, 15.3, 8.8)).Position, Vector3.new(if i <= 6 then 0.7 else -0.7, 1.4, 0)
		top.Parent, low.Parent = knot, knot
		line.Attachment0, line.Attachment1, line.Width0, line.Width1, line.FaceCamera = top, low, 0.06, 0.06, true
		line.Color, line.LightInfluence = ColorSequence.new(Color3.fromRGB(196, 190, 170)), 1
		line.Parent = knot
	end
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, false, true
		end
	end
	return model
end

-- Out of an aircraft: down a rope that hangs from it, or under a parachute. His own machine moves him, this only
-- brakes the fall until he stands.
function Soldiers.down(unit: Unit, from: BasePart?)
	local root = unit.Root
	local things: { Instance } = {}
	local function new(class: string, parent: Instance): any
		local i = Instance.new(class)
		i.Parent = parent
		table.insert(things, i)
		return i
	end
	unit.Chute = true
	local brake = new("LinearVelocity", root)
	brake.Attachment0 = new("Attachment", root)
	brake.VelocityConstraintMode, brake.LineDirection = Enum.VelocityConstraintMode.Line, Vector3.yAxis
	brake.LineVelocity, brake.MaxForce = -(if from then Config.Air.RopeSink else Config.Air.Sink), root.AssemblyMass * 600
	if from then
		local off = from.CFrame:PointToObjectSpace(root.Position)
		local top, low, rope = new("Attachment", from), new("Attachment", from), new("Beam", from)
		top.Position, low.Position = off * Vector3.new(0.8, 0, 1) + Vector3.new(0, 3, 0), off * Vector3.new(0.8, 0, 1) - Vector3.new(0, Config.Air.Rope, 0)
		rope.Attachment0, rope.Attachment1, rope.Width0, rope.Width1, rope.FaceCamera = top, low, 0.2, 0.2, true
		rope.Color, rope.LightInfluence = ColorSequence.new(Color3.fromRGB(52, 48, 40)), 1
	else
		local chute = Soldiers.canopy(Config.Teams[unit.Team].Cloth)
		chute:PivotTo(root.CFrame)
		for _, p in chute:GetChildren() do
			if p:IsA("BasePart") then
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1, w.Parent = root, p, p
			end
		end
		chute.Parent = unit.Model
		table.insert(things, chute)
	end
	local floor = RaycastParams.new()
	floor.FilterDescendantsInstances, floor.RespectCanCollide = { field }, true
	local ends = os.clock() + 75
	repeat
		task.wait(0.1)
	until not unit.Alive or unit.Riding or not root:IsDescendantOf(workspace) or os.clock() > ends or workspace:Spherecast(root.Position, 0.9, Vector3.new(0, -unit.Humanoid.HipHeight - root.Size.Y / 2 - 0.5, 0), floor)
	unit.Chute = false
	for _, thing in things do
		thing:Destroy()
	end
end

function Soldiers.remove(unit: Unit)
	unit.Alive = false
	if Soldiers.Units[unit.Model] == unit then -- not when the body is already on its next life
		Soldiers.Units[unit.Model] = nil
		unit.Model:Destroy()
	end
end

return Soldiers
