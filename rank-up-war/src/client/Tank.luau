--!strict
-- In a tank or a gun truck: drive with the movement keys, look where you want the gun, wait for it to get there, fire.
-- Also turns every tank's turret on this machine.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.War.Config)
local Drive = require(ReplicatedStorage.War.Drive)
local Rules = require(ReplicatedStorage.War.Rules)
local Gun = require(script.Parent.Gun)
local Ui = require(script.Parent.Ui)
local World = require(script.Parent.World)

local me = Players.LocalPlayer
local combat = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Combat") :: RemoteEvent
local vehicles = workspace:WaitForChild("Vehicles")
local V, V2 = Vector3.new, Vector2.new

local driving: Model? = nil -- the one you are in
local aiming: Model? = nil -- the one whose gun is yours
local aimYaw, aimPitch = 0, 0

----------------------------------------------------------------------------------------------------
-- Turrets
----------------------------------------------------------------------------------------------------
type Turret = { Yaw: number, Pitch: number, Ring: Motor6D, Barrel: Motor6D, Ring0: CFrame, Barrel0: CFrame }
local turrets: { [Instance]: Turret } = {} -- not weak keys: a dropped entry would be read back mid-turn as the rest pose
vehicles.ChildRemoved:Connect(function(m)
	turrets[m] = nil
end)
RunService.PreSimulation:Connect(function(dt)
	for _, m in vehicles:GetChildren() do
		local model = m :: Model
		local t = turrets[model]
		if not t then
			local body = model:FindFirstChild("Body")
			local ring, barrel = body and body:FindFirstChild("TurretMotor"), body and body:FindFirstChild("BarrelMotor")
			if not (ring and barrel and ring:IsA("Motor6D") and barrel:IsA("Motor6D")) then
				continue
			end
			t = { Yaw = 0, Pitch = 0, Ring = ring, Barrel = barrel, Ring0 = ring.C0, Barrel0 = barrel.C0 }
			turrets[model] = t
		end
		if model == aiming then
			t.Yaw, t.Pitch = aimYaw, aimPitch
		else
			t.Yaw = Drive.turnTo(t.Yaw, (model:GetAttribute("Yaw") or 0) :: number, Config.Vehicles[(model:GetAttribute("Kind") :: string?) or "Tank"].Swing * 1.5 * dt)
			t.Pitch = Drive.turnTo(t.Pitch, (model:GetAttribute("Pitch") or 0) :: number, dt)
		end
		t.Ring.C0 = t.Ring0 * CFrame.Angles(0, t.Yaw, 0)
		t.Barrel.C0 = t.Barrel0 * CFrame.Angles(t.Pitch, 0, 0)
	end
end)

----------------------------------------------------------------------------------------------------
-- Sight picture
----------------------------------------------------------------------------------------------------
local gui = Ui.new("ScreenGui", { Name = "WarTank", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 4, Enabled = false, Parent = me:WaitForChild("PlayerGui") })
Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = Ui.C.Text, Parent = gui })
local ringMark = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(26, 26), BackgroundTransparency = 1, Parent = gui }, { Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }), Ui.stroke(Ui.C.Accent, 1.5) })
local info = Ui.cluster(gui, V2(0.5, 1), UDim2.new(0.5, 0, 1, -40), V2(700, 48))
local line = Ui.text(info, "", 20, { TextXAlignment = Enum.TextXAlignment.Center, FontFace = Ui.Head })
local hint = Ui.text(info, "Left mouse  fire      Right mouse  zoom      F  climb out", 14, { Position = UDim2.fromOffset(0, 26), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Ui.C.Sub })

local shotId = 1e6 -- well clear of the ids of your own gun
local function drive(model: Model, h: Humanoid, seat: Instance)
	local truck, steers = model:GetAttribute("Kind") == "Truck", seat.Name ~= "GunSeat"
	local aims, spec = not truck or not steers, if truck then Config.Truck else Config.Tank
	local body, eye = model:WaitForChild("Body", 5) :: BasePart?, model:WaitForChild(if not truck then "Eye" elseif steers then "DriverEye" else "GunEye", 5) :: BasePart?
	local cam = workspace.CurrentCamera
	if not (body and eye and cam) or driving then
		return
	end
	driving, aiming = model, if aims then model else nil
	aimYaw, aimPitch = (model:GetAttribute("Yaw") or 0) :: number, (model:GetAttribute("Pitch") or 0) :: number
	local pivot = model:GetAttribute("Aim") :: Vector3
	local jump = h.JumpHeight
	h.JumpHeight = 0
	Gun.fly(if truck then "Truck" else "Tank")
	hint.Text = (if steers then "W A S D  drive      " else "") .. (if aims then "Left mouse  fire      Right mouse  zoom      " else "") .. "F  climb out"
	cam.CameraSubject = eye
	gui.Enabled = true
	local zoom, sentAt, held, nextAt = false, 0, false, 0
	local reach = (model:GetAttribute("Reach") or 0) :: number
	local around = RaycastParams.new()
	around.CollisionGroup = "Tank" -- what it crushes does not lift it
	around.FilterDescendantsInstances = { vehicles, workspace:WaitForChild("Soldiers"), workspace:FindFirstChild("Fx") :: any }
	around.IgnoreWater = true
	local sight = RaycastParams.new()
	sight.FilterDescendantsInstances = { model, me.Character :: any, workspace:FindFirstChild("Fx") :: any }
	-- the truck's gun: your machine flies the round and reports what it hit, as with your own rifle
	local function shoot(at: CFrame)
		local w = Config.Weapons.Heavy
		shotId += 1
		local id = shotId
		local a, r = math.random() * math.pi * 2, math.rad(w.Spread / 2) * math.random()
		local dir = (at.Rotation * CFrame.Angles(r * math.sin(a), r * math.cos(a), 0)).LookVector.Unit
		combat:FireServer("TankShot", id, at.Position, dir)
		World.sound(w.Sound, nil, w.Pitch)
		World.flash(at.Position, dir, true)
		World.Shake = math.max(World.Shake, 0.12)
		World.round(at.Position, dir, "Heavy", model, at.Position, id % 3 == 0, function(hit)
			local m = hit.Instance:FindFirstAncestorOfClass("Model")
			while m and m:GetAttribute("Team") == nil do
				m = m:FindFirstAncestorOfClass("Model")
			end
			if m and m:GetAttribute("Team") ~= World.side() then
				combat:FireServer("TankHit", id, 1, { Part = hit.Instance, At = hit.Position })
			end
		end)
	end
	local function bind(name: string, touch: UDim2, fn: (boolean) -> (), ...: any)
		ContextActionService:BindActionAtPriority("Tank" .. name, function(_, state)
			fn(state == Enum.UserInputState.Begin)
			return Enum.ContextActionResult.Sink
		end, true, 2100, ...)
		ContextActionService:SetTitle("Tank" .. name, name)
		ContextActionService:SetPosition("Tank" .. name, touch)
	end
	bind("Fire", UDim2.new(1, -150, 1, -190), function(down)
		held = down
		if down and aims and not truck then
			combat:FireServer("TankFire", aimYaw, aimPitch)
		end
	end, Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonR2)
	bind("Zoom", UDim2.new(1, -230, 1, -130), function(down)
		zoom = down
	end, Enum.UserInputType.MouseButton2, Enum.KeyCode.ButtonL2)
	bind("Leave", UDim2.new(1, -80, 1, -250), function(down)
		if down then
			combat:FireServer("TankLeave")
		end
	end, Enum.KeyCode.F, Enum.KeyCode.ButtonY)

	local state: Drive.State = { Speed = 0, Yaw = nil }
	local engine = body:FindFirstChild("Engine") :: Sound?
	local step = RunService.PreSimulation:Connect(function(dt)
		if body.Anchored or not steers then
			return
		end
		-- MoveDirection is relative to the camera, so take it back apart into stick forward and stick right
		local look, right = cam.CFrame.LookVector * V(1, 0, 1), cam.CFrame.RightVector
		local forward = if look.Magnitude > 0.01 then h.MoveDirection:Dot(look.Unit) else 0
		Drive.step(body, state, forward, h.MoveDirection:Dot(right), dt, around)
		if engine then
			engine.PlaybackSpeed = 0.8 + math.abs(state.Speed) / spec.Speed * 0.5
		end
	end)
	RunService:BindToRenderStep("WarTank", Enum.RenderPriority.Camera.Value + 2, function(dt)
		local speed = (body.AssemblyLinearVelocity * V(1, 0, 1)).Magnitude
		cam.FieldOfView += ((if zoom and aims then 24 else Config.Aim.Fov) - cam.FieldOfView) * math.min(1, dt * 10)
		UserInputService.MouseDeltaSensitivity = Rules.lookSpeed(cam.FieldOfView, Config.Aim.Fov)
		local wait = ((model:GetAttribute("Loaded") or 0) :: number) - workspace:GetServerTimeNow()
		local armour = math.ceil(((model:GetAttribute("Health") or 1) :: number) * 100)
		local belt = if truck then ("%d ROUNDS"):format((model:GetAttribute("Belt") or Config.Weapons.Heavy.Mag) :: number) else "READY"
		line.Text = (if not aims then "" elseif wait > 0 then ("LOADING %.1f     "):format(wait) else belt .. "     ") .. ("%s %d%%     %d KM/H"):format(if truck then "TRUCK" else "ARMOUR", armour, speed * 0.28 * 3.6)
		line.TextColor3 = if armour < 35 then Ui.C.Bad elseif aims and wait > 0 then Ui.C.Sub else Ui.C.Text
		if not aims then
			ringMark.Visible = false
			return
		end
		local ray = cam.CFrame.LookVector * 1500
		local hit = workspace:Raycast(cam.CFrame.Position, ray, sight)
		local yaw, pitch = Drive.aimAt(body, pivot, if hit then hit.Position else cam.CFrame.Position + ray, spec)
		aimYaw = Drive.turnTo(aimYaw, yaw, spec.Swing * dt)
		aimPitch = Drive.turnTo(aimPitch, pitch, (if truck then 2 else 0.5) * dt)
		if os.clock() - sentAt > 0.12 then
			sentAt = os.clock()
			combat:FireServer("TankAim", aimYaw, aimPitch)
		end
		-- where the barrel points now, as far out as whatever you are looking at
		local far = if hit then hit.Distance else 1500
		local gun = body.CFrame * CFrame.new(pivot) * CFrame.Angles(0, aimYaw, 0) * CFrame.Angles(aimPitch, 0, 0)
		local spot, on = cam:WorldToViewportPoint(gun * V(0, 0, -far))
		ringMark.Visible = on
		ringMark.Position = UDim2.fromOffset(spot.X, spot.Y)
		if truck and held and wait <= 0 and os.clock() >= nextAt then
			nextAt = math.max(nextAt, os.clock() - 0.02) + 60 / Config.Weapons.Heavy.Rpm
			shoot(gun * CFrame.new(0, 0, -reach))
		end
	end)

	while model.Parent and Gun.Alive and h.SeatPart and h.SeatPart:IsDescendantOf(model) do
		task.wait()
	end
	step:Disconnect()
	RunService:UnbindFromRenderStep("WarTank")
	for _, name in { "Fire", "Zoom", "Leave" } do
		ContextActionService:UnbindAction("Tank" .. name)
	end
	gui.Enabled = false
	driving, aiming = nil, nil
	h.JumpHeight = jump
	Gun.fly(nil)
	if Gun.Alive then
		cam.CameraSubject = h
	end
end

local function watch(character: Model)
	local h = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if h then
		h.Seated:Connect(function(on, seat)
			local model = seat and seat.Parent
			if on and model and model:IsA("Model") and model.Parent == vehicles then
				drive(model, h, seat :: Instance)
			end
		end)
	end
end
me.CharacterAdded:Connect(watch)
if me.Character then
	task.spawn(watch, me.Character)
end

return nil
