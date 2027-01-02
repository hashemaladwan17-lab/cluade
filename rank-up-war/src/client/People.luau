--!strict
-- Who works at headquarters: the armourer, the radio operator, mechanics, soldiers off duty round a fire. They are there to
-- be looked at, so each player's own machine has them, and only near by, on his own side, while no enemy has come that far.
-- WorldBuilder marks their places (Map.Spots), Pose.Work has what they do, client World moves them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.War.Config)
local Dress = require(ReplicatedStorage.War.Dress)
local Pose = require(ReplicatedStorage.War.Pose)
local Rules = require(ReplicatedStorage.War.Rules)
local Models = require(ReplicatedStorage.War.Models)
local World = require(script.Parent.World)

local me = Players.LocalPlayer
local battle = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Battle")
local V, CF = Vector3.new, CFrame.new
local NEAR, FAR = 230, 270

-- Holds: what is in a hand, as size, place in the hand, colour and whether it is round. A hand's fingers are -Y, its thumb -Z.
type Thing = { Hand: string, Size: Vector3, At: CFrame, Color: Color3, Round: boolean? }
type Job = { Work: string, Fighter: string, Wears: { [string]: string }, Sits: boolean?, Holds: { Thing } }
local STEEL, PAPER = Color3.fromRGB(122, 124, 126), Color3.fromRGB(214, 208, 188)
local DARK = Color3.fromRGB(34, 35, 34)
local JOBS: { [string]: { Job } } = { -- by the name of the mark; where there are several marks they are taken in turn
	Armourer = { { Work = "Armourer", Fighter = "Shotgun", Wears = { Head = "NoHat", Back = "NoPack" }, Holds = { { Hand = "RightHand", Size = V(0.12, 0.5, 0.5), At = CF(-0.2, -0.2, 0), Color = Color3.fromRGB(150, 138, 110) } } } },
	Operator = { { Work = "Operator", Fighter = "Dmr", Wears = { Head = "NoHat", Back = "NoPack" }, Sits = true, Holds = { { Hand = "LeftHand", Size = V(0.2, 0.95, 0.3), At = CF(0.2, -0.1, 0), Color = DARK } } } },
	Mechanic = {
		{ Work = "Mechanic", Fighter = "Shotgun", Wears = { Head = "Boonie", Back = "NoPack" }, Holds = { { Hand = "LeftHand", Size = V(0.05, 1.2, 0.9), At = CF(0.22, -0.3, 0), Color = PAPER }, { Hand = "RightHand", Size = V(0.07, 0.07, 0.6), At = CF(-0.15, -0.3, -0.1), Color = DARK } } },
		{ Work = "Bench", Fighter = "Shotgun", Wears = { Head = "NoHat", Back = "NoPack" }, Holds = { { Hand = "RightHand", Size = V(0.1, 0.2, 1.3), At = CF(-0.15, -0.25, -0.3), Color = STEEL } } },
	},
	Rest = {
		{ Work = "Warm", Fighter = "Rifle", Wears = { Back = "NoPack" }, Sits = true, Holds = {} },
		{ Work = "Drink", Fighter = "Lmg", Wears = { Head = "Boonie", Back = "NoPack" }, Sits = true, Holds = { { Hand = "RightHand", Size = V(0.45, 0.4, 0.4), At = CF(-0.28, -0.2, 0) * CFrame.Angles(0, math.pi / 2, 0), Color = Color3.fromRGB(70, 84, 66), Round = true } } },
	},
}

type Man = { Model: Model, Root: BasePart, Job: Job, Home: CFrame, Since: number, Look: number, To: CFrame?, Kneels: boolean }
local men: { [BasePart]: Man } = {}

local function joint(m: Model, name: string): Motor6D
	return m:FindFirstChild(name, true) :: Motor6D
end

local function build(mark: BasePart, job: Job, team: string): Man?
	local wears = Rules.look(Config, team, job.Fighter, job.Wears, math.huge, Models.hasWear)
	local model = Dress.figure(team, job.Fighter, wears)
	local root = model and model:FindFirstChild("HumanoidRootPart")
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	if not (model and root and root:IsA("BasePart") and humanoid) then
		return nil
	end
	model.Name = "Staff"
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = p == root, false, false, false
		end
	end
	for _, h in job.Holds do
		local hand = model:FindFirstChild(h.Hand) :: BasePart
		local p = Instance.new("Part")
		p.Size, p.Color, p.Material = h.Size, h.Color, Enum.Material.SmoothPlastic
		p.Shape = if h.Round then Enum.PartType.Cylinder else Enum.PartType.Block
		p.CanCollide, p.CanTouch, p.CanQuery, p.Massless, p.CastShadow = false, false, false, true, false
		local w = Instance.new("Weld")
		w.Part0, w.Part1, w.C0, w.Parent = hand, p, h.At, p
		p.Parent = model
	end
	humanoid.EvaluateStateMachine, humanoid.BreakJointsOnDeath = false, false
	humanoid.DisplayDistanceType, humanoid.HealthDisplayType = Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff
	local up = humanoid.HipHeight + root.Size.Y / 2
	if job.Sits then -- the mark is on what he sits on: that is where the underside of his thighs goes
		local hips, leg = joint(model, "Root"), joint(model, "RightHip")
		up = hips.C1.Position.Y - hips.C0.Position.Y - leg.C0.Position.Y + (leg.Part1 :: BasePart).Size.Z / 2
		humanoid.Sit = true
	end
	root.CFrame = mark.CFrame * CF(0, up, 0)
	World.Busy[model] = { Does = nil, Walk = Vector3.zero }
	model.Parent = workspace:WaitForChild("Soldiers")
	return { Model = model, Root = root, Job = job, Home = root.CFrame, Since = os.clock() - math.random() * 60, Look = 0, To = nil, Kneels = false }
end

local function drop(mark: BasePart)
	local man = men[mark]
	if man then
		(World.Busy :: any)[man.Model] = nil
		man.Model:Destroy();
		(men :: any)[mark] = nil
	end
end

-- While a vehicle is inspected, the man with the clipboard goes up to it and has a look.
local vehicles = workspace:WaitForChild("Vehicles")
local sight = RaycastParams.new()
sight.FilterType = Enum.RaycastFilterType.Include
sight.FilterDescendantsInstances = { vehicles }
local function sent(man: Man): CFrame?
	local hit = workspace:Raycast(man.Home * V(0, -1.4, 0), man.Home.LookVector * 14, sight)
	local vehicle: Instance? = if hit then hit.Instance else nil
	while vehicle and vehicle.Parent ~= vehicles do
		vehicle = vehicle.Parent
	end
	return if hit and vehicle and vehicle:GetAttribute("Work") == "INSPECTION" and hit.Distance > 2 then man.Home * CF(0, 0, 1.7 - hit.Distance) else nil
end

RunService.Heartbeat:Connect(function(dt)
	local who = me.Character
	local mine = who and who:FindFirstChild("Head") :: BasePart?
	for _, man in men do
		local busy = World.Busy[man.Model]
		if (man.Root.Position - World.eye()).Magnitude > 130 then
			continue -- too far to see a hand move
		end
		local to = (man.To or man.Home).Position - man.Root.Position
		local goes = to.Magnitude > 0.1
		local back = goes and not man.To
		if goes then
			local step = to.Unit * math.min(to.Magnitude, 6 * dt)
			man.Root.CFrame = CFrame.lookAlong(man.Root.Position + step, if back then to.Unit else man.Home.LookVector)
			busy.Walk = to.Unit * 6
		elseif busy.Walk.Magnitude > 0 then
			busy.Walk = Vector3.zero
			man.Root.CFrame = (man.To or man.Home)
		end
		local kneels = man.To ~= nil and not goes
		if kneels ~= man.Kneels then
			man.Kneels = kneels
			man.Model:SetAttribute("Pose", if kneels then "Crouch" else nil)
			local humanoid = man.Model:FindFirstChildOfClass("Humanoid") :: Humanoid
			local hips, waist = joint(man.Model, "Root"), joint(man.Model, "Waist")
			local stood = hips:GetAttribute("Stood") :: CFrame? or hips.C0
			hips:SetAttribute("Stood", stood)
			hips.C0 = (Pose.joints(if kneels then "Crouch" else "Stand", 0, stood, hips.C1, waist.C0, humanoid.HipHeight + man.Root.Size.Y / 2, 0, 0))
		end
		-- his eyes go to you when you stand in front of him
		local away = if mine then man.Root.CFrame:PointToObjectSpace(mine.Position) else Vector3.zero
		local met = mine ~= nil and away.Magnitude < 13 and away.Z < -1
		local does = Pose.Work[if kneels then "Inspect" else man.Job.Work](os.clock() - man.Since, met)
		man.Look += ((if met and not kneels then math.clamp(math.atan2(-away.X, -away.Z), -1, 1) else 0) - man.Look) * math.min(1, dt * 4)
		busy.Does = { Right = does.Right, Left = does.Left, Look = CFrame.Angles(0, man.Look, 0) * does.Look }
	end
end)

task.spawn(function()
	local spots = workspace:WaitForChild("Map"):WaitForChild("Spots")
	while true do
		task.wait(1)
		local side = World.side()
		local home = if side == "Red" then 1 else #Config.Sectors
		local ours = battle:GetAttribute("Owner" .. home) == side and battle:GetAttribute("Hot" .. home) ~= true
		local eye = World.eye()
		for mark in men do
			if not mark.Parent or not ours or (mark.Position.X < 0) ~= (side == "Red") or (mark.Position - eye).Magnitude > FAR then
				drop(mark)
			end
		end
		local turn: { [string]: number }, built = {}, false
		for _, mark in spots:GetChildren() do
			local jobs = JOBS[mark.Name]
			if not (jobs and mark:IsA("BasePart") and ours and (mark.Position.X < 0) == (side == "Red")) then
				continue
			end
			local n = turn[mark.Name] or 0
			turn[mark.Name] = n + 1
			if not built and not men[mark] and (mark.Position - eye).Magnitude < NEAR then
				built = true -- one a second: a body is a lot of parts at once
				local man = build(mark, jobs[n % #jobs + 1], side)
				if man then
					men[mark] = man
				end
			end
		end
		for mark, man in men do
			if man.Job.Work == "Mechanic" then
				man.To = sent(man)
			end
		end
	end
end)

return nil
