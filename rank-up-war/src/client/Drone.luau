--!strict
-- Flying a drone: the camera moves into it and the movement keys push it. Whatever the FPV drone touches sets it off;
-- the recon drone has no charge, and the server puts what it sees on the maps. Your body stays where you left it.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.War.Config)
local Gun = require(script.Parent.Gun)
local Touch = require(script.Parent.Touch)
local Ui = require(script.Parent.Ui)

local me = Players.LocalPlayer
local field = workspace:WaitForChild("Soldiers")
local combat = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Combat") :: RemoteEvent
local V, V2 = Vector3.new, Vector2.new

local gui = Ui.new("ScreenGui", { Name = "WarDrone", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.None, DisplayOrder = 4, Enabled = false, Parent = me:WaitForChild("PlayerGui") })
local snow = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(190, 196, 196), BackgroundTransparency = 1, Parent = gui })
for _, s in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do -- corner brackets
	for _, size in { UDim2.fromOffset(46, 2), UDim2.fromOffset(2, 46) } do
		Ui.new("Frame", { AnchorPoint = V2(s[1], s[2]), Position = UDim2.new(s[1], if s[1] == 0 then 60 else -60, s[2], if s[2] == 0 then 50 else -50), Size = size, BackgroundColor3 = Ui.C.Text, BackgroundTransparency = 0.3, Parent = gui })
	end
end
for _, size in { UDim2.fromOffset(22, 1), UDim2.fromOffset(1, 22) } do
	Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = size, BackgroundColor3 = Ui.C.Text, Parent = gui })
end
local info = Ui.cluster(gui, V2(0.5, 1), UDim2.new(0.5, 0, 1, -56), V2(700, 48))
local numbers = Ui.text(info, "", 20, { TextXAlignment = Enum.TextXAlignment.Center, FontFace = Ui.Head })
local keys = Ui.text(info, "", 14, { Position = UDim2.fromOffset(0, 26), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Ui.C.Sub })

local function fly(model: Model)
	local body = model:WaitForChild("Body", 5) :: BasePart?
	local move, turn = body and body:WaitForChild("Move", 5) :: LinearVelocity?, body and body:WaitForChild("Turn", 5) :: AlignOrientation?
	local cam = workspace.CurrentCamera
	local h = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
	if not (body and move and turn and cam and h and Gun.Alive) then
		return
	end
	local scouts = model:GetAttribute("Scout") == true
	local d: any = if scouts then Config.Scout else Config.Drone
	local function key(name: string, pad: Enum.KeyCode, button: string): string
		local with = Ui.input()
		return if with == "Pad" then Ui.pad(pad) elseif with == "Touch" then button else name
	end
	keys.Text = (if scouts then "Enemies it sees go on your army's maps.   " .. key("Left mouse or V", Enum.KeyCode.ButtonR2, "MARK") .. " marks the one you look at" else "Fly into the target, or " .. key("left mouse", Enum.KeyCode.ButtonR2, "SET OFF") .. " to set it off") .. (if Ui.input() == "Touch" then "" else (".   %s up   %s down   %s leave the drone"):format(key("Space", Enum.KeyCode.ButtonA, ""), key("C", Enum.KeyCode.ButtonB, ""), key("F", Enum.KeyCode.ButtonY, "")))
	local jump = h.JumpHeight
	h.WalkSpeed, h.JumpHeight = 0, 0
	Gun.fly("Drone")
	cam.CameraSubject = body
	gui.Enabled = true
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.LocalTransparencyModifier = 1
		end
	end
	local from, since, vel, sent = body.Position, os.clock(), Vector3.zero, false
	local lift = { Up = 0, Down = 0 }
	local seen = RaycastParams.new()
	seen.FilterDescendantsInstances = { model, me.Character :: any, workspace:FindFirstChild("Fx") :: any }
	local function detonate(at: Vector3)
		if not scouts and not sent and os.clock() - since > 0.6 then
			sent = true
			combat:FireServer("Detonate", at)
		end
	end
	local thumb: { Touch.Button } = {}
	local function bind(name: string, at: string, text: string, fn: (boolean) -> (), ...: any)
		ContextActionService:BindActionAtPriority("Drone" .. name, function(_, state)
			fn(state == Enum.UserInputState.Begin)
			return Enum.ContextActionResult.Sink
		end, false, 2100, ...)
		table.insert(thumb, { At = at, Text = text, Do = fn })
	end
	local K = Enum.KeyCode
	bind("Fire", "Fire", if scouts then "MARK" else "SET OFF", function(down)
		if Gun.Choosing then
			return
		elseif down and scouts then
			combat:FireServer("Call", "Mark", cam.CFrame.LookVector.Unit)
		elseif down then
			detonate(body.Position)
		end
	end, Enum.UserInputType.MouseButton1, K.ButtonR2, if scouts then K.V else nil)
	bind("Up", "Aim", "UP", function(down)
		lift.Up = if down then 1 else 0
	end, K.Space, K.ButtonA)
	bind("Down", "Jump", "DOWN", function(down)
		lift.Down = if down then 1 else 0
	end, K.C, K.LeftControl, K.ButtonB)
	bind("Leave", "Gadget", "LEAVE", function(down)
		if down then
			combat:FireServer("Recall")
		end
	end, K.F, K.ButtonY)
	Touch.set(thumb)

	RunService:BindToRenderStep("WarDrone", Enum.RenderPriority.Camera.Value + 2, function(dt)
		local look = cam.CFrame
		local flat = look.LookVector * V(1, 0, 1)
		if flat.Magnitude < 0.01 then
			return
		end
		flat = flat.Unit
		local f, s = h.MoveDirection:Dot(flat), h.MoveDirection:Dot(look.RightVector)
		local want = (look.LookVector * f + look.RightVector * s) * d.Speed + V(0, (lift.Up - lift.Down) * d.Speed * 0.5, 0)
		vel = vel:Lerp(want, math.min(1, dt * 2.2)) -- it drifts, like the real thing
		move.VectorVelocity = vel
		turn.CFrame = CFrame.lookAlong(Vector3.zero, flat) * CFrame.Angles(-f * 0.4, 0, -s * 0.4)
		cam.FieldOfView = 88
		cam.CFrame = look * CFrame.Angles(0, 0, -vel:Dot(look.RightVector) / d.Speed * 0.22)
		if vel.Magnitude > 4 then
			local hit = workspace:Raycast(body.Position, vel * dt * 2 + vel.Unit * 1.6, seen)
			if hit then
				detonate(hit.Position + hit.Normal * 0.4)
			end
		end
		local far = (body.Position - from).Magnitude
		local left = math.max(0, ((model:GetAttribute("Until") or 0) :: number) - workspace:GetServerTimeNow())
		numbers.Text = ("BATTERY %d s     RANGE %d m     HEIGHT %d m"):format(left, far * 0.28, (body.Position.Y - from.Y) * 0.28)
		numbers.TextColor3 = if left < 8 or far > d.Range * 0.85 then Ui.C.Bad else Ui.C.Text
		local weak = math.clamp((far / d.Range - 0.75) * 4, 0, 1) -- the picture breaks up near the edge
		snow.BackgroundTransparency = 1 - weak * (0.15 + math.random() * 0.4)
	end)

	while model.Parent and Gun.Alive do
		task.wait()
	end
	RunService:UnbindFromRenderStep("WarDrone")
	for _, name in { "Fire", "Up", "Down", "Leave" } do
		ContextActionService:UnbindAction("Drone" .. name)
	end
	Touch.clear()
	gui.Enabled = false
	h.JumpHeight = jump
	Gun.fly(nil)
	if Gun.Alive then
		cam.CameraSubject = h
	end
end

field.ChildAdded:Connect(function(m)
	if m.Name == "Drone" and m:IsA("Model") and m:GetAttribute("Pilot") == me.UserId then
		fly(m)
	end
end)

return nil
