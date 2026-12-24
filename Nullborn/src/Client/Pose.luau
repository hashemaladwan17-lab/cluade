--!strict
-- Procedural body poses: carrying and swinging the greatsword, casting, the demon's attacks, walking
-- for characters without an Animate script, and cloaks. Cosmetic only.
-- Joint offsets go into Transform during PreSimulation, after the Animator has written its own pose.

local RunService = game:GetService("RunService")

local Pose = {}

-- Degrees. Shoulder x raises the arm forward; elbow and wrist x bend the same way. The blade points out
-- of the fist, so its direction is shoulder + elbow + wrist: 0 is straight ahead, 90 straight up.
type Key = { t: number, waist: { number }, arm: { number }, elbow: number, wrist: number, roll: number, left: { number }? }
type Move = { keys: { Key }, length: number, edge: { number }? } -- edge: when the blade leaves a trail

local CARRY: Key = { t = 0, waist = { 0, 0 }, arm = { 42, 4 }, elbow = 112, wrist = -4, roll = 0 }

local function key(t: number, waist: { number }, arm: { number }, elbow: number, wrist: number, roll: number, left: { number }?): Key
	return { t = t, waist = waist, arm = arm, elbow = elbow, wrist = wrist, roll = roll, left = left }
end

local MOVES: { [string]: Move } = {
	Swing1 = { length = 0.46, edge = { 0.06, 0.24 }, keys = {
		key(0.06, { 0, -58 }, { 112, -38 }, 40, -50, 80, { 70, -30 }),
		key(0.17, { -10, 62 }, { 78, 46 }, 0, -78, 80, { 40, 30 }),
		key(0.28, { -8, 70 }, { 68, 58 }, 6, -74, 80, { 30, 30 }),
	} },
	Swing2 = { length = 0.46, edge = { 0.04, 0.22 }, keys = {
		key(0.05, { -4, 66 }, { 90, 62 }, 40, -70, -80, { 40, 20 }),
		key(0.16, { -10, -62 }, { 84, -52 }, 0, -84, -80, { 60, -10 }),
		key(0.28, { -6, -70 }, { 80, -64 }, 8, -80, -80, { 50, -10 }),
	} },
	Swing3 = { length = 0.5, edge = { 0.06, 0.26 }, keys = {
		key(0.07, { -26, -42 }, { 6, -24 }, 4, -50, 20, { 20, 0 }),
		key(0.19, { 14, 30 }, { 166, 12 }, 4, -34, 20, { 110, 0 }),
		key(0.31, { 16, 34 }, { 178, 12 }, 10, -20, 20, { 120, 0 }),
	} },
	Swing4 = { length = 0.78, edge = { 0.12, 0.34 }, keys = {
		key(0.12, { 20, 0 }, { 184, 8 }, 34, 0, 0, { 178, -14 }),
		key(0.25, { -46, 0 }, { 52, 10 }, 0, -62, 0, { 56, -20 }),
		key(0.5, { -44, 0 }, { 46, 10 }, 0, -58, 0, { 50, -20 }),
	} },
	Swing5 = { length = 1, edge = { 0.2, 0.46 }, keys = {
		key(0.24, { 28, -20 }, { 190, 10 }, 44, 10, 0, { 186, -14 }),
		key(0.36, { -58, 0 }, { 44, 10 }, 0, -66, 0, { 50, -20 }),
		key(0.72, { -56, 0 }, { 40, 10 }, 0, -62, 0, { 46, -20 }),
	} },
	Release = { length = 0.75, keys = {
		key(0.12, { 4, -40 }, { 30, -20 }, 60, -30, 0, { 60, 20 }),
		key(0.24, { -6, 34 }, { 20, -30 }, 40, -30, 0, { 96, -6 }),
		key(0.5, { -4, 30 }, { 20, -30 }, 40, -30, 0, { 96, -6 }),
	} },
	Form = { length = 1.1, keys = {
		key(0.25, { -40, 0 }, { 40, 20 }, 80, -20, 0, { 50, -20 }),
		key(0.5, { 26, 0 }, { 30, -70 }, 20, -40, 0, { 30, 70 }),
		key(0.9, { 22, 0 }, { 30, -70 }, 20, -40, 0, { 30, 70 }),
	} },
	Cast = { length = 1, keys = {
		key(0.3, { 2, -30 }, { 40, -20 }, 90, 0, 0, { 20, 0 }),
		key(0.55, { -8, 26 }, { 98, 0 }, 0, 0, 0, { 10, 20 }),
		key(0.8, { -6, 22 }, { 94, 0 }, 4, 0, 0, { 10, 20 }),
	} },
	Leap = { length = 1.4, keys = {
		key(0.35, { 30, 0 }, { 178, -10 }, 30, 0, 0, { 178, 10 }),
		key(0.8, { 34, 0 }, { 186, -10 }, 40, 0, 0, { 186, 10 }),
		key(0.96, { -56, 0 }, { 30, 0 }, 0, 0, 0, { 30, 0 }),
		key(1.2, { -52, 0 }, { 30, 0 }, 0, 0, 0, { 30, 0 }),
	} },
	Roar = { length = 1.5, keys = {
		key(0.4, { -42, 0 }, { 60, 40 }, 90, 0, 0, { 60, -40 }),
		key(1, { 30, 0 }, { 50, -80 }, 20, 0, 0, { 50, 80 }),
		key(1.3, { 26, 0 }, { 50, -80 }, 20, 0, 0, { 50, 80 }),
	} },
}
local IDLE: Key = key(0, { -4, 0 }, { 6, -8 }, 14, 0, 0, { 6, 8 })

type Rig = {
	model: Model, root: BasePart, npc: boolean, joints: { [string]: any }, sway: { Weld }, swayC0: { CFrame },
	move: Move?, started: number, hold: number, animator: Animator?, phase: number, speed: number, current: Key?, last: Key?,
}
local rigs: { [Model]: Rig } = {}

local function rad(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

local NAMES = { "Waist", "RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow", "RightHip", "LeftHip", "RightKnee", "LeftKnee" }

-- R15 joints are Motor6Ds or AnimationConstraints depending on the place; both have Transform.
local function gather(rig: Rig)
	for _, d in rig.model:GetDescendants() do
		if table.find(NAMES, d.Name) and (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) then
			rig.joints[d.Name] = d
		elseif d.Name == "Sway" and d:IsA("Weld") and not table.find(rig.sway, d) then
			table.insert(rig.sway, d)
			table.insert(rig.swayC0, d.C0)
		end
	end
	local humanoid = rig.model:FindFirstChildOfClass("Humanoid")
	rig.animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
end

function Pose.track(model: Model, npc: boolean)
	local root = model:WaitForChild("HumanoidRootPart", 10)
	if not root or not root:IsA("BasePart") or rigs[model] then
		return
	end
	local rig: Rig = { model = model, root = root, npc = npc, joints = {}, sway = {}, swayC0 = {}, move = nil, started = 0, hold = 0, animator = nil, phase = math.random() * 6, speed = 0, current = nil, last = nil }
	rigs[model] = rig
	gather(rig)
	model.DescendantAdded:Connect(function(d)
		if d.Name == "Sway" or table.find(NAMES, d.Name) then
			task.defer(gather, rig)
		end
	end)
end

local function edge(rig: Rig, on: boolean)
	local sword = rig.model:FindFirstChild("Greatsword")
	if sword then
		for _, d in sword:GetDescendants() do
			if d:IsA("Trail") then
				d.Enabled = on
			end
		end
	end
end

function Pose.play(model: Model?, name: string)
	local rig = model and rigs[model]
	if rig and MOVES[name] then
		edge(rig, false)
		rig.current = rig.last -- blend out of whatever the body is doing now
		rig.move, rig.started, rig.hold = MOVES[name], os.clock(), 0
	end
end

-- Hit-stop: freezes the current swing for a moment.
function Pose.freeze(model: Model?, seconds: number)
	local rig = model and rigs[model]
	if rig then
		rig.hold = seconds
	end
end

local function mixPair(a: { number }, b: { number }, k: number): { number }
	return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k }
end
local function mix(a: Key, b: Key, k: number): Key
	return {
		t = 0, waist = mixPair(a.waist, b.waist, k), arm = mixPair(a.arm, b.arm, k), elbow = a.elbow + (b.elbow - a.elbow) * k,
		wrist = a.wrist + (b.wrist - a.wrist) * k, roll = a.roll + (b.roll - a.roll) * k,
		left = if b.left then mixPair(a.left or { 0, 0 }, b.left, k) elseif a.left and k < 1 then mixPair(a.left, { 0, 0 }, k) else nil,
	}
end

local function sample(rig: Rig, rest: Key, t: number): Key?
	local move = rig.move :: Move
	local from = rig.current or rest
	local last = 0
	for _, k in move.keys do
		if t <= k.t then
			local x = (t - last) / (k.t - last)
			return mix(from, k, 1 - (1 - x) ^ 3)
		end
		from, last = k, k.t
	end
	local x = math.clamp((t - last) / (move.length - last), 0, 1)
	return mix(from, rest, x * x * (3 - 2 * x))
end

local function set(rig: Rig, name: string, cf: CFrame)
	local joint = rig.joints[name]
	if joint and joint.Parent then
		joint.Transform = cf
	end
end

local function update(rig: Rig, dt: number)
	local rest = if rig.npc then IDLE else CARRY
	if rig.hold > 0 then
		rig.hold -= dt
		rig.started += dt
	end
	local t = os.clock() - rig.started
	local pose = rest
	if rig.move then
		if t >= rig.move.length then
			edge(rig, false)
			rig.move, rig.current = nil, nil
		else
			pose = sample(rig, rest, t) or rest
			local e = rig.move.edge
			if e then
				edge(rig, t >= e[1] and t <= e[2])
			end
		end
	end
	rig.last = pose
	local velocity = rig.root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	rig.speed += (velocity.Magnitude - rig.speed) * math.min(1, dt * 10)

	-- Cloak: trails behind with speed and never quite settles.
	for i, weld in rig.sway do
		if weld.Parent then
			local lift = math.clamp(rig.speed, 0, 40) * (if i % 3 == 1 then 1.25 else 0.35)
			weld.C0 = rig.swayC0[i] * rad(-lift + math.sin(os.clock() * 2.6 + rig.phase + i * 0.9) * (2.5 + rig.speed * 0.12), 0, math.sin(os.clock() * 1.7 + i) * 2)
		end
	end

	if not rig.npc then
		if rig.animator and rig.animator.EvaluationThrottled then
			return
		end
		if rig.move then
			set(rig, "Waist", rad(pose.waist[1], pose.waist[2], 0))
		end
	else -- no Animate script, so the whole body is posed here
		rig.phase += dt * math.clamp(rig.speed, 0, 26) * 0.5
		local stride = math.sin(rig.phase) * math.clamp(rig.speed * 3.2, 0, 42)
		set(rig, "RightHip", rad(stride, 0, 3))
		set(rig, "LeftHip", rad(-stride, 0, -3))
		set(rig, "RightKnee", rad(-math.max(0, -stride) * 1.1 - 6, 0, 0))
		set(rig, "LeftKnee", rad(-math.max(0, stride) * 1.1 - 6, 0, 0))
		set(rig, "Waist", rad(pose.waist[1] - rig.speed * 0.5 + math.sin(os.clock() * 1.8) * 1.5, pose.waist[2], 0))
		if not rig.move then
			pose = table.clone(pose)
			pose.arm = { pose.arm[1] - stride * 0.7, pose.arm[2] }
			pose.left = { 6 + stride * 0.7, 8 }
		end
		set(rig, "LeftElbow", rad(18, 0, 0))
	end
	set(rig, "RightShoulder", rad(0, pose.arm[2], 0) * rad(pose.arm[1], 0, 0))
	set(rig, "RightElbow", rad(pose.elbow, 0, 0))
	set(rig, "RightWrist", rad(pose.wrist, 0, 0) * rad(0, 0, pose.roll))
	if pose.left then
		set(rig, "LeftShoulder", rad(0, pose.left[2], 0) * rad(pose.left[1], 0, 0))
	end
end

function Pose.start()
	RunService.PreSimulation:Connect(function(dt)
		for model, rig in rigs do
			if model.Parent then
				update(rig, dt)
			elseif not model:IsDescendantOf(game) then
				rigs[model] = nil
			end
		end
	end)
end

return Pose
