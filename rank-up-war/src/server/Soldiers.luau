--!strict
-- Every fighter on the field, human or bot, is a Unit with a uniformed body. Bodies come from
-- Assets.Soldiers; avatars are not used, so nobody turns up to the war in a party hat.
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)
local Models = require(ReplicatedStorage.War.Models)

export type Weapon = { Id: string, Mag: number, Spare: number }
export type Unit = {
	Name: string,
	Team: string,
	Squad: number, -- into Config.Squads
	Player: Player?,
	Fighter: string,
	Setup: Config.Setup,
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Head: BasePart,
	Alive: boolean,
	SafeUntil: number,
	Slots: { Weapon },
	Slot: number,
	BusyUntil: number,
	Frags: number,
	Bandages: number,
	Gadget: number, -- drones or artillery calls left
	Riding: Model?, -- the tank or truck this soldier is in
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

local field = Instance.new("Folder")
field.Name = "Soldiers"
field.Parent = workspace

local plain: { [string]: Model } = {}
local function rig(team: string, fighter: string): Model
	local made = Models.soldier(team, fighter) or plain[team]
	if made then
		return made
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
	return model
end

-- A soldier's looks with nobody inside.
function Soldiers.figure(team: string): Model
	return rig(team, "Rifle"):Clone()
end

local function holdGun(unit: Unit)
	local old = unit.Model:FindFirstChild("Gun")
	if old then
		old:Destroy()
	end
	local id = unit.Slots[unit.Slot].Id
	unit.Model:SetAttribute("Weapon", id)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local guns = assets and assets:FindFirstChild("Guns")
	local source = guns and guns:FindFirstChild(id) :: Model?
	local torso = unit.Model:FindFirstChild("UpperTorso") :: BasePart?
	if not (source and source.PrimaryPart and torso) then
		return
	end
	local gun = source:Clone()
	gun.Name = "Gun"
	local handle = gun.PrimaryPart :: BasePart
	local skin = Config.Skins[if unit.Player then unit.Player:GetAttribute("Skin") :: string else "Standard"]
	for _, p in gun:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, false, true
			if skin and skin.Price ~= 0 then
				p.Color = p.Color:Lerp(skin.Tint, 0.55)
			end
			if p ~= handle and not p:FindFirstChildWhichIsA("JointInstance") and not p:FindFirstChildWhichIsA("WeldConstraint") then
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1, w.Parent = handle, p, p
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
	mount.C0 = CFrame.new(middle + (if id == "Pistol" then Vector3.new(0, -0.05, -1.2) else Vector3.new(0.3, -0.05, -0.68)))
	mount.C1 = CFrame.new(gripAt) * handle.CFrame:ToObjectSpace(gun:GetPivot()).Rotation
	mount.Parent = handle
	gun.Parent = unit.Model
end
Soldiers.holdGun = holdGun

-- A full load of everything this fighter carries.
function Soldiers.fill(unit: Unit)
	for _, s in unit.Slots do
		local w = Config.Weapons[s.Id]
		s.Mag, s.Spare = w.Mag, w.Mag * w.Spare
	end
	local kit = Config.Fighters[unit.Fighter]
	local gadget = Config.Gadgets[unit.Setup.Gadget]
	unit.Frags, unit.Bandages = kit.Frags + (gadget.Frags or 0), kit.Bandages
	unit.Gadget = gadget.Count
end

function Soldiers.spawn(name: string, team: string, player: Player?, fighter: string, at: CFrame, squad: number, setup: Config.Setup?): Unit
	local kit: Config.Setup = setup or { Gun = fighter, Gadget = Config.Fighters[fighter].Gadget, Vest = "Standard" }
	local model = rig(team, fighter):Clone()
	model.Name = name
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	humanoid.MaxHealth, humanoid.Health = Config.Health.Max, Config.Health.Max
	humanoid.BreakJointsOnDeath, humanoid.RequiresNeck = false, false
	humanoid.WalkSpeed = Config.Move.Walk
	humanoid.UseJumpPower, humanoid.JumpHeight = false, 4.6
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	if not humanoid:FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = humanoid
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.CollisionGroup = "Soldiers"
		end
	end
	local unit: Unit = {
		Name = name,
		Team = team,
		Squad = squad,
		Player = player,
		Fighter = fighter,
		Setup = kit,
		Model = model,
		Humanoid = humanoid,
		Root = root,
		Head = model:FindFirstChild("Head") :: BasePart,
		Alive = true,
		SafeUntil = os.clock() + Config.Match.SpawnProtection,
		Slots = { { Id = kit.Gun, Mag = 0, Spare = 0 }, { Id = "Pistol", Mag = 0, Spare = 0 } },
		Slot = 1,
		BusyUntil = 0,
		Frags = 0,
		Bandages = 0,
		Gadget = 0,
		DownUntil = 0,
		Riding = nil,
		Hurt = {},
		Stats = { Kills = 0, Deaths = 0 },
	}
	Soldiers.fill(unit)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("SafeUntil", workspace:GetServerTimeNow() + Config.Match.SpawnProtection)
	model:SetAttribute("Team", team)
	model:SetAttribute("Fighter", fighter)
	model:SetAttribute("Main", kit.Gun)
	model:SetAttribute("Kit", kit.Gadget)
	model:SetAttribute("Vest", kit.Vest)
	model:SetAttribute("Squad", squad)
	model:SetAttribute("Bot", player == nil)
	model:PivotTo(at)
	Soldiers.Units[model] = unit
	holdGun(unit)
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
	for _, joint in model:GetDescendants() do
		if joint:IsA("Motor6D") and joint.Part0 and joint.Part1 then
			if joint.Name == "GunMount" then
				joint:Destroy()
			elseif joint.Part0 ~= unit.Root and joint.Part1 ~= unit.Root then
				local a, b = Instance.new("Attachment"), Instance.new("Attachment")
				a.CFrame, b.CFrame = joint.C0, joint.C1
				a.Parent, b.Parent = joint.Part0, joint.Part1
				local elbow, knee = joint.Name:find("Elbow"), joint.Name:find("Knee")
				if elbow or knee then -- elbows and knees only fold one way
					local hinge = Instance.new("HingeConstraint")
					hinge.Attachment0, hinge.Attachment1 = a, b
					hinge.LimitsEnabled = true
					hinge.LowerAngle, hinge.UpperAngle = if knee then -125 else -5, if knee then 5 else 125
					hinge.Parent = joint.Part0
				else
					local socket = Instance.new("BallSocketConstraint")
					socket.Attachment0, socket.Attachment1 = a, b
					socket.LimitsEnabled, socket.TwistLimitsEnabled = true, true
					socket.UpperAngle = if joint.Name == "Waist" then 20 elseif joint.Name == "Neck" then 35 else 65
					socket.TwistLowerAngle, socket.TwistUpperAngle = -25, 25
					socket.MaxFrictionTorque = 1.5
					socket.Parent = joint.Part0
				end
				joint:Destroy()
			end
		elseif joint:IsA("BasePart") then
			joint.CollisionGroup = "Fallen"
			joint.CanCollide = joint.Parent == model and joint ~= unit.Root
		end
	end
	local gun = model:FindFirstChild("Gun") :: Model?
	if gun and gun.PrimaryPart then
		gun.PrimaryPart.CanCollide = true
		gun.PrimaryPart.Massless = false
	end
	unit.Root:SetNetworkOwner(nil)
	unit.Humanoid.Health = 0
	local torso = model:FindFirstChild("UpperTorso") :: BasePart?
	if torso and push.Magnitude > 0 then
		torso:ApplyImpulse(push * torso.AssemblyMass)
	end
	task.delay(if unit.Player then Config.Revive.Window + 2 else Config.Revive.Bodies, Soldiers.remove, unit)
end

function Soldiers.remove(unit: Unit)
	unit.Alive = false
	Soldiers.Units[unit.Model] = nil
	unit.Model:Destroy()
end

return Soldiers
