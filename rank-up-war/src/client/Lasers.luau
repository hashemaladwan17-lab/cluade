--!strict
-- What gives a soldier away. Aiming lasers, yours and everyone else's: a red dot where the beam ends and a faint line in
-- the air. And by day, in fair weather, the sun in the glass of a telescopic sight that is pointed at you from far off.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.War.Config)
local Rules = require(ReplicatedStorage.War.Rules)
local Gun = require(script.Parent.Gun)
local World = require(script.Parent.World)

local field, fx = workspace:WaitForChild("Soldiers"), workspace:WaitForChild("Fx")
local RED, REACH, NEAR = Color3.fromRGB(255, 34, 24), 500, 450 -- how far a beam goes, and from how far off you see one

type Ray = { Dot: Part, From: Attachment, To: Attachment, Line: Beam }
local rays: { Ray } = {}
local function ray(i: number): Ray
	if not rays[i] then
		local dot = Instance.new("Part")
		dot.Shape, dot.Material, dot.Color = Enum.PartType.Ball, Enum.Material.Neon, RED
		dot.Anchored, dot.CanCollide, dot.CanQuery, dot.CanTouch, dot.CastShadow = true, false, false, false, false
		dot.Parent = fx
		local from, to, line = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
		from.Parent, to.Parent = workspace.Terrain, workspace.Terrain
		line.Attachment0, line.Attachment1, line.FaceCamera = from, to, true
		line.Color, line.LightEmission, line.LightInfluence = ColorSequence.new(RED), 1, 0
		line.Width0, line.Width1, line.Transparency = 0.02, 0.02, NumberSequence.new(0.75, 0.95)
		line.Parent = dot
		rays[i] = { Dot = dot, From = from, To = to, Line = line }
	end
	return rays[i]
end

local battle = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Battle")
local others: { Model } = {} -- soldiers near by who have one on
local glasses: { [Model]: BillboardGui } = {} -- enemies with a telescopic sight, far enough off for its flash to matter
local function glass(): BillboardGui
	local g = Instance.new("BillboardGui")
	g.LightInfluence, g.MaxDistance, g.Enabled, g.ResetOnSpawn = 0, 1600, false, false
	for i, size in { 1, 0.36 } do -- a wide faint shine and a bright middle
		local f = Instance.new("Frame")
		f.AnchorPoint, f.Position, f.Size = Vector2.one / 2, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(size, size)
		f.BackgroundColor3, f.BackgroundTransparency, f.BorderSizePixel = Color3.fromRGB(255, 250, 232), if i == 1 then 0.78 else 0, 0
		local round = Instance.new("UICorner")
		round.CornerRadius, round.Parent = UDim.new(0.5, 0), f
		f.Parent = g
	end
	g.Parent = fx
	return g
end
task.spawn(function()
	while true do
		table.clear(others)
		local sunny = Lighting.ClockTime > 6.3 and Lighting.ClockTime < 17.7 and Config.Weather[(battle:GetAttribute("Weather") :: string?) or "Clear"].Sun > 0.6
		for m, g in glasses do
			local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not (sunny and m:IsDescendantOf(field) and root and (root.Position - World.eye()).Magnitude > NEAR / 3) then
				g:Destroy()
				glasses[m] = nil
			end
		end
		for _, m in field:GetChildren() do
			local code = m:GetAttribute("Code")
			local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
			if m:IsA("Model") and m ~= Gun.body() and type(code) == "string" and code:find("Laser=Laser", 1, true) and m:GetAttribute("Laser") and root and (root.Position - World.eye()).Magnitude < NEAR then
				table.insert(others, m)
			end
			if sunny and m:IsA("Model") and type(code) == "string" and not glasses[m] and root and m:GetAttribute("Team") ~= World.side() and (root.Position - World.eye()).Magnitude > NEAR / 3 and Rules.weapon(Config, code).AimFov <= 22 then
				glasses[m] = glass()
			end
		end
		task.wait(0.5)
	end
end)

local params = RaycastParams.new()
params.IgnoreWater = true
RunService.RenderStepped:Connect(function()
	local n = 0
	local function shine(from: Vector3, dir: Vector3, owner: Instance?)
		n += 1
		local r = ray(n)
		params.FilterDescendantsInstances = { fx, workspace.CurrentCamera :: any, owner :: any }
		local hit = workspace:Raycast(from, dir * REACH, params)
		local at = if hit then hit.Position else from + dir * REACH
		r.Dot.Transparency = if hit then 0 else 1
		r.Dot.Size = Vector3.one * (0.05 + (at - World.eye()).Magnitude * 0.0016) -- a real one looks no smaller far away: it dazzles
		r.Dot.Position = at
		r.From.WorldPosition, r.To.WorldPosition = from, at
		r.Line.Enabled = true
	end
	if Gun.Beam then
		shine(Gun.Beam.From, Gun.Beam.Dir, Gun.body())
	end
	for _, m in others do
		local h = m:FindFirstChildOfClass("Humanoid")
		local gun = m:FindFirstChild("Gun")
		local lens = gun and gun:FindFirstChild("LaserPoint", true)
		if h and h.Health > 0 and lens and lens:IsA("Attachment") then
			shine(lens.WorldPosition, lens.WorldCFrame.LookVector, m)
		end
	end
	local eye = World.eye()
	for m, g in glasses do
		local h, root, head = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart") :: BasePart?, m:FindFirstChild("Head") :: BasePart?
		local shines = 0
		if h and h.Health > 0 and root and head and m:FindFirstChild("Gun") and not m:GetAttribute("Down") and root.AssemblyLinearVelocity.Magnitude < 6 then -- nobody looks through one while he walks
			local aim = (root.CFrame * CFrame.Angles((m:GetAttribute("Pitch") or 0) :: number, 0, 0)).LookVector
			shines = Rules.glint(aim, eye - head.Position)
			g.StudsOffsetWorldSpace, g.Adornee = aim * 1.6, head
		end
		g.Enabled = shines > 0.05
		if head and shines > 0.6 and os.clock() > World.Flashed + 1 then
			local _, seen = (workspace.CurrentCamera :: Camera):WorldToViewportPoint(head.Position)
			params.FilterDescendantsInstances = { fx, workspace.CurrentCamera :: any, Gun.body() :: any }
			local hit = if seen then workspace:Raycast(eye, head.Position - eye, params) else nil
			World.Flashed = if seen and (not hit or hit.Instance:IsDescendantOf(m)) then os.clock() else World.Flashed
		end
		g.Size = UDim2.fromOffset(6 + 20 * shines, 6 + 20 * shines)
	end
	for i = n + 1, #rays do
		if rays[i].Line.Enabled then
			rays[i].Line.Enabled, rays[i].Dot.Transparency = false, 1
		end
	end
end)

return nil
