--!strict
-- Input, camera feel and effects. It asks the server for every action and draws what comes back.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Config")) :: any
local Spells = require(ReplicatedStorage:WaitForChild("SpellboundConfig")) :: any
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Elements = require(Shared:WaitForChild("Elements")) :: any
local Sounds = require(Shared:WaitForChild("Sounds")) :: any
local VFX = require(Shared:WaitForChild("VFX")) :: any
local Client = ReplicatedStorage:WaitForChild("Client")
local Hud = require(Client:WaitForChild("Hud")) :: any
local Pose = require(Client:WaitForChild("Pose")) :: any

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local action = remotes:WaitForChild("Action") :: RemoteEvent
local stateEvent = remotes:WaitForChild("State") :: RemoteEvent
local fx = remotes:WaitForChild("Fx") :: RemoteEvent
local foes = workspace:WaitForChild("Foes")

local player = Players.LocalPlayer
local BLOOD, WHITE = Color3.fromRGB(255, 34, 48), Color3.new(1, 1, 1)
local playing = false
local state: any = { power = 0, form = false, held = {}, renown = 0, rank = "Recruit", slam = 0 }
local readyAt: { [string]: number } = {}
local step, lastSlash = 0, 0

local function me(): (Model?, BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return character, root, humanoid
	end
	return nil, nil, nil
end
local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function nearestFoe(from: Vector3, range: number): BasePart?
	local found: BasePart?, best = nil, range
	for _, model in foes:GetChildren() do
		local root = model:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and model:GetAttribute("Alive") then
			local d = flat(root.Position - from).Magnitude
			if d < best then
				found, best = root, d
			end
		end
	end
	return found
end

----------------------------------------------------------------------------------------------------
-- Effects
----------------------------------------------------------------------------------------------------
local function neon(size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Shape = shape or Enum.PartType.Block
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, Enum.Material.Neon
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Parent = workspace
	return p
end
local function fade(p: BasePart, seconds: number, goal: { [string]: any })
	goal.Transparency = 1
	TweenService:Create(p, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
	Debris:AddItem(p, seconds + 0.05)
end

-- Two crossing cuts and a flash where the blade lands.
local function gash(at: Vector3, size: number, color: Color3)
	for i = 1, 2 do
		local cf = CFrame.lookAt(at, workspace.CurrentCamera.CFrame.Position) * CFrame.Angles(0, 0, math.rad(math.random(20, 60) + i * 80))
		local p = neon(Vector3.new(size * 0.4, 0.35, 0.1), cf, if i == 1 then WHITE else color)
		fade(p, 0.2, { Size = Vector3.new(size * 2.4, 0.04, 0.05) })
	end
	fade(neon(Vector3.one * size * 0.3, CFrame.new(at), WHITE, Enum.PartType.Ball), 0.12, { Size = Vector3.one * size * 0.8 })
end

local function ring(at: Vector3, radius: number, color: Color3, seconds: number)
	for i = 0, 17 do -- shards of light running outward along the ground
		local out = CFrame.new(at) * CFrame.Angles(0, i / 18 * math.pi * 2, 0)
		fade(neon(Vector3.new(0.5, 0.5, 2), out * CFrame.new(0, 0, -1), color), seconds, { CFrame = out * CFrame.new(0, 0, -radius), Size = Vector3.new(radius * 0.36, 0.1, 0.3) })
	end
end

local function rubble(at: Vector3, radius: number)
	for i = 1, 11 do
		local a = i / 11 * math.pi * 2
		local spot = at + Vector3.new(math.cos(a), 0, math.sin(a)) * radius * 0.62
		local s = math.random(12, 26) / 10
		local tilt = CFrame.lookAt(spot, at) * CFrame.Angles(math.rad(-38), 0, math.rad(math.random(-20, 20)))
		local p = neon(Vector3.new(s * 1.4, s * 0.3, s), tilt * CFrame.new(0, -2, 0), Color3.fromRGB(70, 66, 78))
		p.Material = Enum.Material.Slate
		TweenService:Create(p, TweenInfo.new(0.12, Enum.EasingStyle.Back), { CFrame = tilt, Size = Vector3.new(s * 1.6, s * 1.4, s) }):Play()
		task.delay(1.1, fade, p, 0.5, { CFrame = tilt * CFrame.new(0, -3, 0) })
	end
end

local flash = Instance.new("ColorCorrectionEffect")
flash.Parent = Lighting
local function pulse(brightness: number, saturation: number, tint: Color3, seconds: number)
	flash.Brightness, flash.Saturation, flash.TintColor = brightness, saturation, tint
	TweenService:Create(flash, TweenInfo.new(seconds), { Brightness = 0, Saturation = 0, TintColor = WHITE }):Play()
end
local function punch(amount: number)
	local camera = workspace.CurrentCamera
	camera.FieldOfView = 70 - amount
	TweenService:Create(camera, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { FieldOfView = 70 }):Play()
end

-- Bolts are drawn from where and how fast the server launched them.
local bolts: { [number]: { part: Part, velocity: Vector3, target: BasePart?, born: number } } = {}
local function addBolt(data: any)
	local el = Elements.get(data.element)
	local size = if data.returned then 1.9 else 2.4
	local p = neon(Vector3.one * size, CFrame.new(data.from), if data.returned then WHITE else el.light, Enum.PartType.Ball)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(0, size / 2, 0), Vector3.new(0, -size / 2, 0)
	a.Parent, b.Parent = p, p
	local t = Instance.new("Trail")
	t.Attachment0, t.Attachment1, t.Color, t.Lifetime, t.LightEmission = a, b, ColorSequence.new(el.main, el.dark), 0.35, 0.7
	t.WidthScale, t.Transparency, t.FaceCamera = NumberSequence.new(1, 0), NumberSequence.new(0, 1), true
	t.Parent = p
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = el.main, 14, 3
	light.Parent = p
	local halo = Instance.new("Highlight")
	halo.FillTransparency, halo.OutlineColor = 1, el.main
	halo.Parent = p
	bolts[data.id] = { part = p, velocity = data.velocity, target = data.target, born = os.clock() }
end
local function dropBolt(id: number): Vector3?
	local bolt = bolts[id]
	if not bolt then
		return nil
	end
	bolts[id] = nil
	local at = bolt.part.Position
	bolt.part.Transparency = 1
	Debris:AddItem(bolt.part, 0.35)
	return at
end
RunService.Heartbeat:Connect(function(dt)
	for id, bolt in bolts do
		local target = bolt.target
		if target and target.Parent then
			bolt.velocity = (target.Position - bolt.part.Position).Unit * bolt.velocity.Magnitude
		end
		bolt.part.Position += bolt.velocity * dt
		if os.clock() - bolt.born > 3.2 then
			dropBolt(id)
		end
	end
end)

----------------------------------------------------------------------------------------------------
-- Actions
----------------------------------------------------------------------------------------------------
local hud: any

local function swing(character: Model, n: number)
	Pose.play(character, `Swing{n}`)
	Sounds.play(if n >= 4 then "Heavy" else "Slash")
end

local function use(name: string)
	local character, root, humanoid = me()
	local now = os.clock()
	if not playing or not character or not root or not humanoid or now < (readyAt[name] or 0) then
		return
	end
	if name == "Slash" or name == "Slam" then
		if name == "Slash" then
			step = if now - lastSlash < Config.Slash.Reset then step % 4 + 1 else 1
			lastSlash = now
			readyAt.Slash = now + Config.Slash.Cooldown[step]
		else
			readyAt.Slam = now + Config.Slam.Cooldown
			readyAt.Slash = now + 0.7
			hud.cooldown("Slam", Config.Slam.Cooldown)
		end
		-- Turn to the nearest foe and close the gap, so a swing feels aimed. The server checks the reach itself.
		local foe = nearestFoe(root.Position, if name == "Slam" then 30 else 22)
		local ahead = flat(root.CFrame.LookVector)
		if foe then
			local toward = flat(foe.Position - root.Position)
			if toward.Magnitude > 0.5 then
				ahead = toward.Unit
				root.CFrame = CFrame.lookAlong(root.Position, ahead)
			end
			if toward.Magnitude > 7 then
				root.AssemblyLinearVelocity = ahead * math.min(toward.Magnitude * 4.5, 80) + Vector3.new(0, if name == "Slam" then 34 else 0, 0)
			end
		end
		swing(character, if name == "Slam" then 5 else step)
	elseif name == "Dash" then
		readyAt.Dash = now + Config.Dash.Cooldown
		hud.cooldown("Dash", Config.Dash.Cooldown)
		local direction = if humanoid.MoveDirection.Magnitude > 0.1 then humanoid.MoveDirection.Unit else flat(root.CFrame.LookVector).Unit
		local push = Instance.new("LinearVelocity")
		local a = Instance.new("Attachment")
		a.Parent = root
		push.Attachment0, push.MaxForce = a, 1e6
		push.ForceLimitsEnabled = true
		push.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
		push.PrimaryTangentAxis, push.SecondaryTangentAxis = Vector3.xAxis, Vector3.zAxis
		push.PlaneVelocity = Vector2.new(direction.X, direction.Z) * Config.Dash.Speed
		push.Parent = root
		Debris:AddItem(push, 0.18)
		Debris:AddItem(a, 0.2)
	elseif name == "Release" and #state.held < 2 then
		hud.say("Fuse", "Cut two different spells out of the air first.", 2)
		return
	elseif name == "Form" and (state.power < 100 or state.form) then
		return
	end
	action:FireServer(name)
end

hud = Hud.mount(player:WaitForChild("PlayerGui"), use)

local KEYS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.E] = "Slam", [Enum.KeyCode.Q] = "Dash", [Enum.KeyCode.R] = "Release", [Enum.KeyCode.G] = "Form",
	[Enum.KeyCode.ButtonX] = "Slash", [Enum.KeyCode.ButtonY] = "Slam", [Enum.KeyCode.ButtonB] = "Dash", [Enum.KeyCode.ButtonR1] = "Release", [Enum.KeyCode.ButtonL1] = "Form",
}
local holding = false
UserInputService.InputBegan:Connect(function(input, taken)
	if taken then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		holding = true
		use("Slash")
	elseif KEYS[input.KeyCode] then
		use(KEYS[input.KeyCode])
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		holding = false
	end
end)

----------------------------------------------------------------------------------------------------
-- What the server says happened
----------------------------------------------------------------------------------------------------
stateEvent.OnClientEvent:Connect(function(new)
	state = new
	local fusion: string? = nil
	if #new.held == 2 then
		local id = Spells.PairId(new.held[1], new.held[2])
		fusion = id and Spells.Fusions[id].Name
	end
	hud.state(new, fusion)
end)

local on: { [string]: (any) -> () } = {
	Say = function(d)
		hud.say(d.who, d.text, d.seconds)
	end,
	Swing = function(d)
		if d.player ~= player and d.player.Character then
			swing(d.player.Character, d.step)
		end
	end,
	Dash = function(d)
		local character = d.player.Character
		if not character then
			return
		end
		Sounds.play("Cast")
		for i = 0, 3 do -- afterimages
			task.delay(i * 0.045, function()
				for _, name in { "UpperTorso", "Head", "RightUpperLeg", "LeftUpperLeg", "RightLowerLeg", "LeftLowerLeg", "RightLowerArm", "LeftLowerArm" } do
					local limb = character:FindFirstChild(name)
					if limb and limb:IsA("BasePart") then
						local ghost = neon(limb.Size, limb.CFrame, if character:GetAttribute("Form") then BLOOD else Color3.fromRGB(150, 160, 200))
						ghost.Transparency = 0.5
						fade(ghost, 0.28, {})
					end
				end
			end)
		end
	end,
	Pose = function(d)
		Pose.play(d.model, d.name)
		local root = d.model and d.model:FindFirstChild("HumanoidRootPart")
		if d.element and root then
			local el = Elements.get(d.element)
			local size = if d.name == "Cast" and d.model:GetAttribute("Boss") then 16 else 8
			VFX.circle(root.CFrame * CFrame.new(0, 1, -size * 0.45), size, el.main, el.light, 0.9)
		end
	end,
	Cast = function(d)
		VFX.cast(d.element, nil, d.from, d.to)
	end,
	Bolt = function(d)
		addBolt(d)
		Sounds.play("Cast")
	end,
	BoltEnd = function(d)
		dropBolt(d.id)
		if d.position then
			local el = Elements.get(d.element)
			fade(neon(Vector3.one * 2, CFrame.new(d.position), el.light, Enum.PartType.Ball), 0.25, { Size = Vector3.one * 8 })
			gash(d.position, 6, el.main)
		end
	end,
	Cut = function(d)
		local at = dropBolt(d.id) or d.position
		local el = Elements.get(d.element)
		gash(at, 11, el.main)
		ring(at, 7, el.main, 0.3)
		Sounds.play("Cut")
		if d.by == player then
			VFX.shake(0.5)
			punch(7)
			pulse(0.12, -0.5, WHITE, 0.25)
			Pose.freeze(player.Character, 0.07)
			VFX.word(at, "CUT", el.light, 52)
		end
	end,
	Hit = function(d)
		if d.by == player then
			hud.hit()
			VFX.word(d.position + Vector3.new(0, 3, 0), tostring(d.damage), if d.form then BLOOD else WHITE, if d.big then 58 else 38)
			VFX.shake(if d.big then 0.7 else 0.28)
			Pose.freeze(player.Character, if d.big then 0.09 else 0.05)
			if d.big then
				punch(6)
			end
		end
		gash(d.position, if d.big then 10 else 6, if d.form then BLOOD else Color3.fromRGB(255, 150, 90))
		Sounds.play(if d.big then "Boom" else "Hit")
		local ink = d.model and d.model:FindFirstChild("Ink")
		if ink then
			ink.FillColor, ink.FillTransparency = WHITE, 0.15
			TweenService:Create(ink, TweenInfo.new(0.2), { FillTransparency = 1 }):Play()
		end
	end,
	Struck = function(d)
		if d.model == player.Character then
			VFX.shake(0.8)
			Sounds.play("Hurt")
		end
		gash(d.position, 6, BLOOD)
	end,
	Quake = function(d)
		ring(d.position, d.radius * 1.2, if d.form then BLOOD else Color3.fromRGB(230, 220, 210), 0.4)
		rubble(d.position, d.radius)
		Sounds.play("Boom")
		VFX.shake(0.9)
	end,
	Telegraph = function(d)
		VFX.telegraph(d.position, d.radius, d.seconds, d.element)
		task.delay(d.seconds, function()
			rubble(d.position, d.radius)
			VFX.shake(0.7)
			Sounds.play("Boom")
		end)
	end,
	Release = function(d)
		Pose.play(d.player.Character, "Release")
		VFX.cast(d.a, d.b, d.from, d.to)
		Sounds.play("CastFusion")
		hud.slam(d.name, d.a, d.b)
		pulse(-0.12, 0, WHITE, 0.5)
	end,
	Form = function(d)
		if not d.on then
			return
		end
		Pose.play(d.model, "Form")
		Sounds.play("Boom")
		Sounds.play("Roar")
		for i = 0, 2 do
			task.delay(i * 0.12, ring, d.position - Vector3.new(0, 2.4, 0), 16 + i * 9, if i == 1 then Color3.new(0, 0, 0) else BLOOD, 0.5)
		end
		local pillar = neon(Vector3.new(80, 9, 9), CFrame.new(d.position + Vector3.new(0, 36, 0)) * CFrame.Angles(0, 0, math.pi / 2), BLOOD, Enum.PartType.Cylinder)
		pillar.Transparency = 0.25
		fade(pillar, 0.8, { Size = Vector3.new(80, 0.2, 0.2) })
		rubble(d.position - Vector3.new(0, 2.4, 0), 13)
		VFX.shake(1.2)
		if d.model == player.Character then
			pulse(0.25, -1, Color3.fromRGB(255, 120, 120), 0.9)
			punch(18)
			hud.vignette(1, 1)
		end
	end,
	Slain = function(d)
		VFX.death(d.position - Vector3.new(0, 3, 0), d.element, false)
		Sounds.play("Death")
		if d.boss then
			pulse(0.6, -1, WHITE, 1.4)
			VFX.shake(1.2)
			ring(d.position, 50, BLOOD, 1)
			hud.boss(nil, 0)
			for i = 1, 5 do
				task.delay(i * 0.35, VFX.death, d.position + Vector3.new(math.random(-6, 6), math.random(-2, 8), math.random(-6, 6)), "Void", false)
			end
		end
	end,
	Summon = function(d)
		for i = 0, 2 do
			VFX.circle(CFrame.new(d.position + Vector3.new(0, i * 0.4, 0)) * CFrame.Angles(math.pi / 2, 0, 0), 46 - i * 13, BLOOD, Color3.fromRGB(90, 0, 14), d.seconds)
		end
		for i = 0, math.floor(d.seconds / 0.4) do
			task.delay(i * 0.4, function()
				VFX.shake(0.25 + i * 0.07)
				ring(d.position, 24, BLOOD, 0.5)
				Sounds.play("Hit")
			end)
		end
	end,
	Banner = function(d)
		hud.banner(d.title, d.subtitle)
		Sounds.play(if d.victory then "Victory" else "Boom")
	end,
}
fx.OnClientEvent:Connect(function(kind: string, data: any)
	if on[kind] then
		on[kind](data)
	end
end)

----------------------------------------------------------------------------------------------------
-- Bodies: poses for everyone, bars for foes
----------------------------------------------------------------------------------------------------
Pose.start()
local function watchCharacter(character: Model)
	Pose.track(character, false)
	if character == player.Character then
		local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
		if humanoid then
			local last = humanoid.Health
			hud.health(1, false)
			humanoid.HealthChanged:Connect(function(health)
				hud.health(math.clamp(health / humanoid.MaxHealth, 0, 1), health < last - 1)
				last = health
			end)
		end
	end
end
local function watchPlayer(p: Player)
	p.CharacterAdded:Connect(watchCharacter)
	if p.Character then
		task.spawn(watchCharacter, p.Character)
	end
end
Players.PlayerAdded:Connect(watchPlayer)
for _, p in Players:GetPlayers() do
	watchPlayer(p)
end

local function watchFoe(model: Instance)
	if not model:IsA("Model") then
		return
	end
	Pose.track(model, true)
	local head = model:WaitForChild("Head", 5) :: BasePart?
	if not head then
		return
	end
	local max = model:GetAttribute("MaxHp") :: number
	if model:GetAttribute("Boss") then
		local function show()
			hud.boss(model.Name, (model:GetAttribute("Hp") :: number) / max)
		end
		show()
		model:GetAttributeChangedSignal("Hp"):Connect(show)
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Size, gui.StudsOffset, gui.Adornee, gui.MaxDistance = UDim2.fromOffset(110, 7), Vector3.new(0, 2.6, 0), head, 90
	local back = Instance.new("Frame")
	back.Size, back.BackgroundColor3, back.BorderSizePixel = UDim2.fromScale(1, 1), Color3.fromRGB(12, 11, 16), 0
	back.Parent = gui
	local fill = Instance.new("Frame")
	fill.Size, fill.BackgroundColor3, fill.BorderSizePixel = UDim2.fromScale(1, 1), Elements.get(model:GetAttribute("Element")).main, 0
	fill.Parent = back
	gui.Parent = model
	model:GetAttributeChangedSignal("Hp"):Connect(function()
		TweenService:Create(fill, TweenInfo.new(0.12), { Size = UDim2.fromScale((model:GetAttribute("Hp") :: number) / max, 1) }):Play()
	end)
	model:GetAttributeChangedSignal("Alive"):Connect(function()
		gui.Enabled = model:GetAttribute("Alive") == true
	end)
end
foes.ChildAdded:Connect(watchFoe)
for _, model in foes:GetChildren() do
	task.spawn(watchFoe, model)
end
task.spawn(function()
	local rival = workspace:WaitForChild("Cassian Vale", 30)
	if rival and rival:IsA("Model") then
		Pose.track(rival, true)
	end
end)

workspace:GetAttributeChangedSignal("Objective"):Connect(function()
	hud.objective(workspace:GetAttribute("Objective"))
end)
hud.objective(workspace:GetAttribute("Objective") or "")

----------------------------------------------------------------------------------------------------
-- Title, then play
----------------------------------------------------------------------------------------------------
local function core(shown: boolean)
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, shown)
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Health, false)
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false)
end
core(false)
Sounds.music("Arena")

local orbit: RBXScriptConnection
orbit = RunService.RenderStepped:Connect(function()
	local camera = workspace.CurrentCamera
	local _, root = me()
	if root then -- low and close, looking past the hero's shoulder to the cathedral
		local t = os.clock() * 0.12
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = 55
		camera.CFrame = CFrame.lookAt((root.CFrame * CFrame.new(-4.5 + math.sin(t) * 0.8, 0.6, 9)).Position, (root.CFrame * CFrame.new(-5, 7, -40)).Position)
	end
end)
hud.title(Config.Title, function()
	orbit:Disconnect()
	local camera = workspace.CurrentCamera
	local _, root = me()
	if root then
		camera.CFrame = CFrame.lookAt((root.CFrame * CFrame.new(0, 5, 14)).Position, root.Position)
	end
	camera.FieldOfView = 70
	camera.CameraType = Enum.CameraType.Custom
	playing = true
	hud.banner("Valedorn", "The outer district, burning")
end)

while true do
	task.wait(0.05)
	if holding then
		use("Slash")
	end
	Sounds.music(if hud and foes:FindFirstChild(Config.Demon.Name) then "Boss" else "Arena")
end
