--!strict
-- First-person gun, aiming, movement and input for mouse, touch and gamepad. The shot is decided on
-- this screen so it feels instant; the server checks it (see Combat).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.War.Config)
local GunModel = require(ReplicatedStorage.War.GunModel)
local World = require(script.Parent.World)

local me = Players.LocalPlayer
local net = ReplicatedStorage:WaitForChild("WarNet")
local combat = net:WaitForChild("Combat") :: RemoteEvent
local battle = net:WaitForChild("Battle")

local Gun = {
	Slot = "Primary",
	WeaponId = "Ranger",
	Ammo = {} :: { [string]: number },
	Reloading = false,
	Aiming = false,
	Scoped = false,
	Spread = 2,
	Ready = {} :: { [string]: number }, -- ability -> os.clock() when ready
	Alive = false,
	Menu = false, -- a menu is open: hands off the trigger
	Changed = Instance.new("BindableEvent"),
}

local held = { Fire = false, Aim = false, Sprint = false }
local clicked = false
local lastShot, reloadEnds, swapEnds = 0, 0, 0
local reloadToken = 0
local kick, recover, bob = 0, 0, 0
local slideEnds, slideReady, slideDir = 0, 0, Vector3.zAxis
local view: Model? = nil
local muzzle: Attachment? = nil
local flash: PointLight? = nil
local char: Model? = nil
local hum: Humanoid? = nil
local root: BasePart? = nil
local aimBlend = 0
local rng = Random.new()

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function camera(): Camera
	return workspace.CurrentCamera :: Camera
end
local function weapon(): Config.Weapon
	return Config.Weapons[Gun.WeaponId]
end
local function rank(): number
	return (me:GetAttribute("Rank") or 1) :: number
end
local function canAct(): boolean
	return Gun.Alive and not Gun.Menu and battle:GetAttribute("Phase") == "Battle"
end

----------------------------------------------------------------------------------------------------
-- View model
----------------------------------------------------------------------------------------------------
local function buildView()
	if view then
		view:Destroy()
	end
	local model = GunModel.build(Gun.WeaponId, (me:GetAttribute("Skin") or "Standard") :: string)
	local handle = model.PrimaryPart :: BasePart
	local skinTone = Color3.fromRGB(244, 204, 150)
	local arm = char and char:FindFirstChild("RightLowerArm")
	if arm and arm:IsA("BasePart") then
		skinTone = arm.Color
	end
	local team = Config.Teams[World.side()].Color
	local reach = if Gun.WeaponId == "Sidekick" then -0.1 else -1.3
	for _, a in { { CFrame.new(0.12, -0.75, 0.9) * CFrame.Angles(-0.5, 0.05, 0), 0.62 }, { CFrame.new(-0.55, -0.72, reach + 0.55) * CFrame.Angles(-0.55, -0.6, 0), 0.6 } } do
		local cf, w = a[1] :: CFrame, a[2] :: number
		for i, seg in { { 0, 1.3, skinTone }, { 1.15, 1.4, team } } do
			local p = Instance.new("Part")
			p.Name = "Arm"
			p.Size = Vector3.new(w + (i - 1) * 0.08, w + (i - 1) * 0.08, seg[2] :: number)
			p.Color = seg[3] :: Color3
			p.Material = Enum.Material.SmoothPlastic
			p.CFrame = handle.CFrame * cf * CFrame.new(0, 0, seg[1] :: number)
			p.Parent = model
		end
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		elseif p:IsA("WeldConstraint") then
			p:Destroy()
		end
	end
	muzzle = handle:FindFirstChild("Muzzle") :: Attachment
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Enabled = Color3.fromRGB(255, 200, 110), 14, 5, false
	light.Parent = handle
	flash = light
	model.Name = "ViewModel"
	model.Parent = camera()
	view = model
end

local function changed()
	Gun.Changed:Fire()
end

----------------------------------------------------------------------------------------------------
-- Actions
----------------------------------------------------------------------------------------------------
function Gun.swap(slot: string)
	if not Gun.Alive or slot == Gun.Slot and view then
		return
	end
	if slot == "Rocket" and rank() < Config.RankIndex.Rocket then
		return
	end
	Gun.Slot = slot
	Gun.WeaponId = if slot == "Primary" then (me:GetAttribute("SpawnPrimary") or "Ranger") :: string elseif slot == "Rocket" then "Thumper" else "Sidekick"
	Gun.Reloading = false
	reloadToken += 1
	swapEnds = os.clock() + 0.25
	combat:FireServer("Swap", slot)
	World.sound("Reload", nil, 1.4, 0.6)
	buildView()
	changed()
end
function Gun.toggle()
	Gun.swap(if Gun.Slot == "Primary" then "Sidekick" else "Primary")
end

function Gun.reload()
	local w, slot = weapon(), Gun.Slot
	if not canAct() or Gun.Reloading or slot == "Rocket" or (Gun.Ammo[slot] or 0) >= w.Mag then
		return
	end
	local time = w.Reload * (if rank() >= Config.RankIndex.FastReload then 0.7 else 1)
	Gun.Reloading = true
	reloadEnds = os.clock() + time
	reloadToken += 1
	local token = reloadToken
	combat:FireServer("Reload", slot)
	World.sound("Reload", nil, 0.8)
	changed()
	task.delay(time, function()
		if reloadToken == token and Gun.Alive then
			Gun.Reloading = false
			Gun.Ammo[slot] = w.Mag
			World.sound("Reload", nil, 1.2)
			changed()
		end
	end)
end

local function refilter()
	local list: { Instance } = { World.Folder, camera() }
	local projectiles = workspace:FindFirstChild("Projectiles")
	if projectiles then
		table.insert(list, projectiles)
	end
	if char then
		table.insert(list, char)
	end
	for _, m in game:GetService("CollectionService"):GetTagged("Soldier") do
		if m:GetAttribute("Team") == World.side() then
			table.insert(list, m) -- shots pass through teammates
		end
	end
	rayParams.FilterDescendantsInstances = list
end

local function soldierOf(part: Instance?): Model?
	local m = part and part:FindFirstAncestorOfClass("Model")
	while m and not m:HasTag("Soldier") do
		m = m:FindFirstAncestorOfClass("Model")
	end
	return m
end

-- Touch and gamepad get a gentle pull towards a visible enemy near the crosshair.
local function assisted(): (Vector3?, Model?)
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		return nil, nil
	end
	local cf = camera().CFrame
	local best, bestDot, bestModel = nil, math.cos(math.rad(5)), nil
	for _, m in World.enemies() do
		local r = m:FindFirstChild("HumanoidRootPart")
		if r and r:IsA("BasePart") then
			local to = r.Position + Vector3.new(0, 0.6, 0) - cf.Position
			local dot = to.Unit:Dot(cf.LookVector)
			if dot > bestDot and to.Magnitude < weapon().MaxRange then
				local hit = workspace:Raycast(cf.Position, to, rayParams)
				if hit and soldierOf(hit.Instance) == m then
					best, bestDot, bestModel = to.Unit, dot, m
				end
			end
		end
	end
	return best, bestModel
end

function Gun.target(): Vector3
	local cf = camera().CFrame
	local hit = workspace:Raycast(cf.Position, cf.LookVector * 320, rayParams)
	return if hit then hit.Position else cf.Position + cf.LookVector * 320
end

function Gun.ability(name: string)
	if not canAct() or rank() < Config.RankIndex[name] or os.clock() < (Gun.Ready[name] or 0) then
		return
	end
	refilter()
	combat:FireServer("Ability", name, Gun.target())
end

local function shoot(bent: Vector3?)
	local w, slot = weapon(), Gun.Slot
	local cam = camera().CFrame
	local base = if bent then CFrame.lookAt(cam.Position, cam.Position + bent) else cam
	local ends, hits = {}, {}
	local from = if view and muzzle and not Gun.Scoped then muzzle.WorldPosition else cam.Position - cam.UpVector * 0.6
	local color = Config.Teams[World.side()].Color:Lerp(Color3.new(1, 1, 0.8), 0.55)
	for i = 1, w.Pellets do
		local spread = math.rad(Gun.Spread) * math.sqrt(rng:NextNumber()) / 2
		local dir = (base * CFrame.Angles(0, 0, rng:NextNumber(0, math.pi * 2)) * CFrame.Angles(spread, 0, 0)).LookVector
		local hit = workspace:Raycast(cam.Position, dir * w.MaxRange, rayParams)
		local at = if hit then hit.Position else cam.Position + dir * w.MaxRange
		ends[i] = at
		hits[i] = false :: any
		if hit then
			local m = soldierOf(hit.Instance)
			if m then
				hits[i] = { Model = m, Head = hit.Instance.Name == "Head", At = at }
			else
				World.spark(at, Color3.fromRGB(255, 220, 150))
			end
		end
		World.tracer(from, at, color)
	end
	combat:FireServer("Fire", slot, cam.Position, ends, hits)
	Gun.Ammo[slot] -= 1
	World.sound("Shot", nil, w.Pitch)
	local r = w.Recoil * (if Gun.Aiming then 0.7 else 1)
	kick = math.min(kick + 0.35 + r * 0.12, 1.2)
	recover += r * 0.45
	camera().CFrame *= CFrame.Angles(math.rad(r), math.rad((rng:NextNumber() - 0.5) * r * 0.7), 0)
	if flash then
		flash.Enabled = true
		task.delay(0.04, function()
			if flash then
				flash.Enabled = false
			end
		end)
	end
	changed()
end

local function slide()
	local now, hum = os.clock(), hum
	if not (canAct() and hum) or now < slideReady or hum.MoveDirection.Magnitude < 0.2 or hum.FloorMaterial == Enum.Material.Air then
		return
	end
	slideEnds, slideReady = now + Config.Move.SlideTime, now + Config.Move.SlideCooldown
	slideDir = hum.MoveDirection.Unit
end
Gun.slide = slide

----------------------------------------------------------------------------------------------------
-- Every frame
----------------------------------------------------------------------------------------------------
local filterAt = 0
local function step(dt: number)
	local cam = camera()
	local now = os.clock()
	local hum, root, view = hum, root, view
	if not (Gun.Alive and hum and root and view) then
		cam.FieldOfView = 80
		return
	end
	if now >= filterAt then
		filterAt = now + 0.4
		refilter()
	end
	local w = weapon()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local act = canAct()

	local bent, foe = nil, nil
	if act and (held.Fire or clicked or touch) then
		bent, foe = assisted()
	end
	local pull = held.Fire or clicked or (touch and foe ~= nil and Gun.Slot ~= "Rocket") -- phones auto-fire on target
	Gun.Aiming = act and held.Aim and not Gun.Reloading
	aimBlend += ((if Gun.Aiming then 1 else 0) - aimBlend) * math.min(1, dt * 14)
	Gun.Scoped = Gun.Aiming and w.AimFov < 25 and aimBlend > 0.8

	-- trigger
	if act and pull and not Gun.Reloading and now >= swapEnds then
		if Gun.Slot == "Rocket" then
			if clicked then
				Gun.ability("Rocket")
			end
		elseif (w.Auto or clicked or touch) and now - lastShot >= 60 / w.Rpm then
			if (Gun.Ammo[Gun.Slot] or 0) > 0 then
				lastShot = now
				shoot(bent)
			else
				Gun.reload()
			end
		end
	end
	if clicked and (Gun.Slot == "Rocket" or now - lastShot < 60 / w.Rpm + 0.02) then
		clicked = false
	elseif not held.Fire then
		clicked = false
	end

	-- legs
	local moving = hum.MoveDirection.Magnitude > 0.1
	local forward = moving and hum.MoveDirection:Dot(cam.CFrame.LookVector) > 0.3
	local busy = Gun.Aiming or now - lastShot < 0.25
	local sprint = act and forward and not busy and (held.Sprint or (touch and hum.MoveDirection.Magnitude > 0.85))
	hum.WalkSpeed = if battle:GetAttribute("Phase") == "Results" then 0 else (if sprint then Config.Move.Sprint else Config.Move.Walk) * w.Speed * (if Gun.Aiming then 0.65 else 1)
	local sliding = now < slideEnds
	if sliding then
		local speed = Config.Move.Slide * (0.45 + 0.55 * (slideEnds - now) / Config.Move.SlideTime)
		root.AssemblyLinearVelocity = Vector3.new(slideDir.X * speed, math.min(root.AssemblyLinearVelocity.Y, 4), slideDir.Z * speed)
	end
	hum.CameraOffset = hum.CameraOffset:Lerp(Vector3.new(0, if sliding then -1.7 else 0, 0), math.min(1, dt * 14))
	Gun.Spread = w.Spread + (w.AimSpread - w.Spread) * aimBlend + (if moving and not Gun.Aiming then 0.8 else 0) + (if hum.FloorMaterial == Enum.Material.Air then 2 else 0)

	-- camera
	local fov = if Gun.Aiming then w.AimFov elseif sprint or sliding then 88 else 80
	cam.FieldOfView += (fov - cam.FieldOfView) * math.min(1, dt * 14)
	UserInputService.MouseDeltaSensitivity = if Gun.Aiming then math.clamp(w.AimFov / 80, 0.25, 1) else 1
	local back = recover * math.min(1, dt * 7)
	recover -= back
	local shake = World.Shake
	World.Shake = math.max(0, shake - dt * 2.4)
	cam.CFrame *= CFrame.Angles(math.rad(-back + (rng:NextNumber() - 0.5) * shake), math.rad((rng:NextNumber() - 0.5) * shake), 0)

	-- gun
	kick = math.max(0, kick - dt * 7)
	bob += dt * (if moving then (if sprint then 13 else 9) else 1.6)
	local sway = (if moving then 0.05 else 0.012) * (1 - aimBlend * 0.85)
	local hip = CFrame.new(0.85, -1, -1.35)
	local aim = CFrame.new(0, -0.86, -1.15)
	local pose = hip:Lerp(aim, aimBlend) * CFrame.new(math.sin(bob) * sway, -math.abs(math.cos(bob)) * sway, kick * 0.28) * CFrame.Angles(kick * 0.07, 0, 0)
	if sprint then
		pose *= CFrame.new(-0.1, -0.15, 0.1) * CFrame.Angles(-0.25, 0.55, 0.1)
	end
	if Gun.Reloading then
		local t = 1 - math.clamp((reloadEnds - now) / math.max(0.1, w.Reload), 0, 1)
		pose *= CFrame.new(0, -math.sin(t * math.pi) * 0.5, 0) * CFrame.Angles(math.sin(t * math.pi) * 0.7, 0, math.sin(t * math.pi) * 0.4)
	elseif now < swapEnds then
		pose *= CFrame.new(0, -(swapEnds - now) * 4, 0)
	end
	view:PivotTo(if Gun.Scoped then CFrame.new(0, -500, 0) else cam.CFrame * pose)
	for _, t in (char :: Model):GetChildren() do -- our own third-person gun would block the view
		if t:IsA("Tool") then
			for _, p in t:GetChildren() do
				if p:IsA("BasePart") then
					p.LocalTransparencyModifier = 1
				end
			end
		end
	end
end
RunService:BindToRenderStep("WarGun", Enum.RenderPriority.Camera.Value + 1, step)

----------------------------------------------------------------------------------------------------
-- Input
----------------------------------------------------------------------------------------------------
function Gun.press(action: string, down: boolean)
	if action == "Fire" then
		held.Fire = down
		clicked = clicked or down
	elseif action == "Aim" or action == "Sprint" then
		held[action] = down
	elseif down then
		if action == "Reload" then
			Gun.reload()
		elseif action == "Swap" then
			Gun.toggle()
		elseif action == "Slide" then
			slide()
		elseif action == "Primary" or action == "Sidekick" or action == "Rocket" then
			Gun.swap(action)
		else
			Gun.ability(action)
		end
	end
end

local K = Enum.KeyCode
local KEYS: { [any]: string } = {
	[Enum.UserInputType.MouseButton1] = "Fire",
	[Enum.UserInputType.MouseButton2] = "Aim",
	[K.R] = "Reload",
	[K.One] = "Primary",
	[K.Two] = "Sidekick",
	[K.Three] = "Rocket",
	[K.G] = "Grenade",
	[K.Q] = "Radar",
	[K.E] = "Airstrike",
	[K.C] = "Slide",
	[K.LeftControl] = "Slide",
	[K.LeftShift] = "Sprint",
	[K.ButtonR2] = "Fire",
	[K.ButtonL2] = "Aim",
	[K.ButtonX] = "Reload",
	[K.ButtonY] = "Swap",
	[K.ButtonB] = "Slide",
	[K.ButtonL3] = "Sprint",
	[K.ButtonL1] = "Grenade",
	[K.ButtonR1] = "Rocket",
	[K.DPadUp] = "Radar",
	[K.DPadRight] = "Airstrike",
}
UserInputService.InputBegan:Connect(function(input, processed)
	local action = KEYS[input.KeyCode] or KEYS[input.UserInputType]
	if action and not processed and not GuiService.MenuIsOpen then
		Gun.press(action, true)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	local action = KEYS[input.KeyCode] or KEYS[input.UserInputType]
	if action == "Fire" or action == "Aim" or action == "Sprint" then
		Gun.press(action, false)
	end
end)
UserInputService.InputChanged:Connect(function(input, processed)
	if input.UserInputType == Enum.UserInputType.MouseWheel and not processed then
		Gun.toggle()
	end
end)
UserInputService.WindowFocusReleased:Connect(function()
	held.Fire, held.Aim, held.Sprint = false, false, false
end)

----------------------------------------------------------------------------------------------------
-- Life and death
----------------------------------------------------------------------------------------------------
local function onCharacter(c: Model)
	char, Gun.Alive = c, false
	local h = c:WaitForChild("Humanoid", 10) :: Humanoid?
	local r = c:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not (h and r) or char ~= c then
		return
	end
	hum, root = h, r
	-- the gun picked in the menu is taken on the next spawn; the server says which one this life has
	local id = (me:GetAttribute("SpawnPrimary") or "Ranger") :: string
	local primary = Config.Weapons[id]
	Gun.Ammo = { Primary = primary.Mag, Sidekick = Config.Weapons.Sidekick.Mag }
	Gun.Alive, Gun.Reloading = true, false
	Gun.Slot, Gun.WeaponId = "Primary", id
	reloadToken += 1
	kick, recover, slideEnds = 0, 0, 0
	h:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	buildView()
	changed()
	h.Died:Once(function()
		if char == c then
			Gun.Alive = false
			held.Aim, clicked = false, false
			if view then
				view:Destroy()
				view = nil
			end
			changed()
		end
	end)
end
me.CharacterAdded:Connect(onCharacter)
if me.Character then
	task.spawn(onCharacter, me.Character)
end

return Gun
