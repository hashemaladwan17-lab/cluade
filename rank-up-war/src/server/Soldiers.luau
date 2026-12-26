--!strict
-- Every fighter on the field, human or bot, is a Unit with a uniformed body. Bodies come from
-- Assets.Soldiers; avatars are not used, so nobody turns up to the war in a party hat.
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)

export type Weapon = { Id: string, Mag: number, Spare: number }
export type Unit = {
	Name: string,
	Team: string,
	Player: Player?,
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

local rigs: { [string]: Model } = {}
local function rig(team: string): Model
	local made = rigs[team]
	if made then
		return made
	end
	local side = Config.Teams[team]
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local soldiers = assets and assets:FindFirstChild("Soldiers")
	local model = soldiers and soldiers:FindFirstChild(side.Gear) :: Model?
	if not model then
		warn("Assets.Soldiers." .. side.Gear .. " is missing; using a plain body")
		local d = Instance.new("HumanoidDescription")
		d.BodyTypeScale, d.ProportionScale, d.HeadScale = 1, 0, 0.95
		for _, limb in { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" } do
			(d :: any)[limb .. "Color"] = if limb == "Head" then Color3.fromRGB(176, 138, 112) else side.Cloth
		end
		model = Players:CreateHumanoidModelFromDescriptionAsync(d, Enum.HumanoidRigType.R15)
		local animate = (model :: Model):FindFirstChild("Animate")
		if animate then
			animate:Destroy()
		end
	end
	rigs[team] = model :: Model
	return model :: Model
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
	-- clients pitch this joint with the soldier's aim and put both hands on the gun
	local mount = Instance.new("Motor6D")
	mount.Name = "GunMount"
	mount.Part0, mount.Part1 = torso, handle
	local grip = gun:FindFirstChild("Grip", true)
	local gripAt = if grip and grip:IsA("Attachment") then handle.CFrame:ToObjectSpace(grip.WorldCFrame).Position else Vector3.zero
	mount.C0 = CFrame.new(if id == "Pistol" then Vector3.new(0.25, 0.55, -1.75) else Vector3.new(0.45, 0.35, -1.05))
	mount.C1 = CFrame.new(gripAt) * handle.CFrame:ToObjectSpace(gun:GetPivot()).Rotation
	mount.Parent = handle
	gun.Parent = unit.Model
	for _, side in { "Right", "Left" } do
		local hold = gun:FindFirstChild(if side == "Right" then "Grip" else "Foregrip", true) or grip
		local upper, hand = unit.Model:FindFirstChild(side .. "UpperArm"), unit.Model:FindFirstChild(side .. "Hand")
		local ik = unit.Humanoid:FindFirstChild(side .. "Hold") :: IKControl?
		if hold and upper and hand then
			if not ik then
				ik = Instance.new("IKControl")
				ik.Name = side .. "Hold"
				ik.Type = Enum.IKControlType.Position
				ik.ChainRoot, ik.EndEffector = upper, hand
				ik.SmoothTime = 0
				ik.Parent = unit.Humanoid
			end
			(ik :: IKControl).Target = hold
		end
	end
end
Soldiers.holdGun = holdGun

function Soldiers.spawn(name: string, team: string, player: Player?, primary: string, at: CFrame): Unit
	local model = rig(team):Clone()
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
	local function slot(id: string): Weapon
		local w = Config.Weapons[id]
		return { Id = id, Mag = w.Mag, Spare = w.Mag * w.Spare }
	end
	local unit: Unit = {
		Name = name,
		Team = team,
		Player = player,
		Model = model,
		Humanoid = humanoid,
		Root = root,
		Head = model:FindFirstChild("Head") :: BasePart,
		Alive = true,
		SafeUntil = os.clock() + Config.Match.SpawnProtection,
		Slots = { slot(primary), slot("Pistol") },
		Slot = 1,
		BusyUntil = 0,
		Frags = Config.Frag.Count,
		Bandages = Config.Health.Bandages,
		Hurt = {},
		Stats = { Kills = 0, Deaths = 0 },
	}
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("Team", team)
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
	for _, ik in unit.Humanoid:GetChildren() do
		if ik:IsA("IKControl") then
			ik:Destroy()
		end
	end
	for _, joint in model:GetDescendants() do
		if joint:IsA("Motor6D") and joint.Part0 and joint.Part1 then
			if joint.Name == "GunMount" then
				joint:Destroy()
			elseif joint.Part0 ~= unit.Root and joint.Part1 ~= unit.Root then
				local a, b = Instance.new("Attachment"), Instance.new("Attachment")
				a.CFrame, b.CFrame = joint.C0, joint.C1
				a.Parent, b.Parent = joint.Part0, joint.Part1
				local socket = Instance.new("BallSocketConstraint")
				socket.Attachment0, socket.Attachment1 = a, b
				socket.LimitsEnabled, socket.TwistLimitsEnabled = true, true
				local hinge = joint.Name:find("Elbow") or joint.Name:find("Knee")
				socket.UpperAngle = if joint.Name == "Neck" then 35 elseif hinge then 80 else 60
				socket.TwistLowerAngle, socket.TwistUpperAngle = -25, 25
				socket.MaxFrictionTorque = 12
				socket.Parent = joint.Part0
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
	task.delay(18, Soldiers.remove, unit)
end

function Soldiers.remove(unit: Unit)
	unit.Alive = false
	Soldiers.Units[unit.Model] = nil
	unit.Model:Destroy()
end

return Soldiers
