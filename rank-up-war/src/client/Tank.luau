--!strict
-- In the tank: drive with the movement keys, look where you want the gun, wait for it to get there, fire.
-- Also turns every tank's turret on this machine.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.War.Config)
local Drive = require(ReplicatedStorage.War.Drive)
local Gun = require(script.Parent.Gun)
local Ui = require(script.Parent.Ui)

local me = Players.LocalPlayer
local combat = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Combat") :: RemoteEvent
local vehicles = workspace:WaitForChild("Vehicles")
local V, V2 = Vector3.new, Vector2.new

local driving: Model? = nil
local aimYaw, aimPitch = 0, 0

----------------------------------------------------------------------------------------------------
-- Turrets
----------------------------------------------------------------------------------------------------
type Turret = { Yaw: number, Pitch: number, Ring: Motor6D, Barrel: Motor6D, Ring0: CFrame, Barrel0: CFrame }
local turrets: { [Model]: Turret } = setmetatable({}, { __mode = "k" }) :: any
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
		if model == driving then
			t.Yaw, t.Pitch = aimYaw, aimPitch
		else
			t.Yaw = Drive.turnTo(t.Yaw, (model:GetAttribute("Yaw") or 0) :: number, Config.Tank.Swing * 1.5 * dt)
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
Ui.text(info, "Left mouse  fire      Right mouse  zoom      F  climb out", 14, { Position = UDim2.fromOffset(0, 26), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Ui.C.Sub })

local function drive(model: Model, h: Humanoid)
	local body, eye = model:WaitForChild("Body", 5) :: BasePart?, model:WaitForChild("Eye", 5) :: BasePart?
	local cam = workspace.CurrentCamera
	if not (body and eye and cam) or driving then
		return
	end
	driving = model
	aimYaw, aimPitch = (model:GetAttribute("Yaw") or 0) :: number, (model:GetAttribute("Pitch") or 0) :: number
	local pivot = model:GetAttribute("Aim") :: Vector3
	local jump = h.JumpHeight
	h.JumpHeight = 0
	Gun.fly("Tank")
	cam.CameraSubject = eye
	gui.Enabled = true
	local zoom, sentAt = false, 0
	local around = RaycastParams.new()
	around.CollisionGroup = "Tank" -- what it crushes does not lift it
	around.FilterDescendantsInstances = { vehicles, workspace:WaitForChild("Soldiers"), workspace:FindFirstChild("Fx") :: any }
	local sight = RaycastParams.new()
	sight.FilterDescendantsInstances = { model, me.Character :: any, workspace:FindFirstChild("Fx") :: any }
	local function bind(name: string, touch: UDim2, fn: (boolean) -> (), ...: any)
		ContextActionService:BindActionAtPriority("Tank" .. name, function(_, state)
			fn(state == Enum.UserInputState.Begin)
			return Enum.ContextActionResult.Sink
		end, true, 2100, ...)
		ContextActionService:SetTitle("Tank" .. name, name)
		ContextActionService:SetPosition("Tank" .. name, touch)
	end
	bind("Fire", UDim2.new(1, -150, 1, -190), function(down)
		if down then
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
		if body.Anchored then
			return
		end
		-- MoveDirection is relative to the camera, so take it back apart into stick forward and stick right
		local look, right = cam.CFrame.LookVector * V(1, 0, 1), cam.CFrame.RightVector
		local forward = if look.Magnitude > 0.01 then h.MoveDirection:Dot(look.Unit) else 0
		Drive.step(body, state, forward, h.MoveDirection:Dot(right), dt, around)
		if engine then
			engine.PlaybackSpeed = 0.8 + math.abs(state.Speed) / Config.Tank.Speed * 0.5
		end
	end)
	RunService:BindToRenderStep("WarTank", Enum.RenderPriority.Camera.Value + 2, function(dt)
		cam.FieldOfView += ((if zoom then 24 else 74) - cam.FieldOfView) * math.min(1, dt * 10)
		local ray = cam.CFrame.LookVector * 1500
		local hit = workspace:Raycast(cam.CFrame.Position, ray, sight)
		local yaw, pitch = Drive.aimAt(body, pivot, if hit then hit.Position else cam.CFrame.Position + ray)
		aimYaw = Drive.turnTo(aimYaw, yaw, Config.Tank.Swing * dt)
		aimPitch = Drive.turnTo(aimPitch, pitch, 0.5 * dt)
		if os.clock() - sentAt > 0.12 then
			sentAt = os.clock()
			combat:FireServer("TankAim", aimYaw, aimPitch)
		end
		-- where the barrel points now, as far out as whatever you are looking at
		local far = if hit then hit.Distance else 1500
		local at = body.CFrame * CFrame.new(pivot) * CFrame.Angles(0, aimYaw, 0) * CFrame.Angles(aimPitch, 0, 0) * V(0, 0, -far)
		local spot, on = cam:WorldToViewportPoint(at)
		ringMark.Visible = on
		ringMark.Position = UDim2.fromOffset(spot.X, spot.Y)
		local wait = ((model:GetAttribute("Loaded") or 0) :: number) - workspace:GetServerTimeNow()
		local armour = math.ceil(((model:GetAttribute("Health") or 1) :: number) * 100)
		line.Text = (if wait > 0 then ("LOADING %.1f"):format(wait) else "READY") .. ("     ARMOUR %d%%     %d KM/H"):format(armour, math.abs(state.Speed) * 0.28 * 3.6)
		line.TextColor3 = if armour < 35 then Ui.C.Bad elseif wait > 0 then Ui.C.Sub else Ui.C.Text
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
	driving = nil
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
				drive(model, h)
			end
		end)
	end
end
me.CharacterAdded:Connect(watch)
if me.Character then
	task.spawn(watch, me.Character)
end

return nil
