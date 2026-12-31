--!strict
-- Aiming lasers, yours and everyone else's: a red dot where the beam ends and a faint line in the air. That is the
-- price of one: the enemy sees it too.
local RunService = game:GetService("RunService")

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

local others: { Model } = {} -- soldiers near by who have one on
task.spawn(function()
	while true do
		table.clear(others)
		for _, m in field:GetChildren() do
			local code = m:GetAttribute("Code")
			local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
			if m:IsA("Model") and m ~= Gun.body() and type(code) == "string" and code:find("Laser=Laser", 1, true) and m:GetAttribute("Laser") and root and (root.Position - World.eye()).Magnitude < NEAR then
				table.insert(others, m)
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
	for i = n + 1, #rays do
		if rays[i].Line.Enabled then
			rays[i].Line.Enabled, rays[i].Dot.Transparency = false, 1
		end
	end
end)

return nil
