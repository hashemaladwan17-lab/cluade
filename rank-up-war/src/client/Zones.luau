--!strict
-- The edge of every sector being fought over: a ring of faint, see-through walls in its owner's colour,
-- so you always know whether you are standing in it. And which prompt a command post shows you.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.War.Config)
local Ui = require(script.Parent.Ui)
local World = require(script.Parent.World)

local battle = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Battle")
local SIDES, HIGH = 24, 26

local folder = Instance.new("Folder")
folder.Name = "Zones"
folder.Parent = workspace

local rings: { { Decal: Frame, Pane: Part } } = {}
local radius = Config.Match.CaptureRadius
for i in Config.Sectors do
	for n = 1, SIDES do
		local a = n / SIDES * math.pi * 2
		local pane = Instance.new("Part")
		pane.Name = tostring(i)
		pane.Anchored, pane.CanCollide, pane.CanQuery, pane.CanTouch, pane.CastShadow = true, false, false, false, false
		pane.Transparency = 1
		pane.Size = Vector3.new(2 * radius * math.tan(math.pi / SIDES), HIGH, 0.05)
		pane.CFrame = CFrame.Angles(0, -a, 0) * CFrame.new(0, 0, -radius)
		pane.Parent = folder
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			local gui = Ui.new("SurfaceGui", { Face = face, LightInfluence = 0, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 4, MaxDistance = 700, Parent = pane })
			local tint = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), Parent = gui }, { Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.72) }) })
			table.insert(rings, { Decal = tint, Pane = pane })
		end
	end
end

local wait = 0
RunService.Heartbeat:Connect(function(dt)
	wait -= dt
	if wait > 0 then
		return
	end
	wait = 0.25
	for _, r in rings do
		local i = tonumber(r.Pane.Name) :: number
		local s, y = Config.Sectors[i], battle:GetAttribute("Y" .. i)
		if y then -- known once the ground is built; the wall reaches well below it, because the ground is not level
			r.Pane.Position = Vector3.new(s.X, (y :: number) + HIGH / 2 - 10, s.Z) + r.Pane.CFrame.LookVector * radius
		end
		(r.Decal.Parent :: SurfaceGui).Enabled = battle:GetAttribute("Live" .. i) == true
		r.Decal.BackgroundColor3 = Ui.team(battle:GetAttribute("Owner" .. i))
	end
	local map = workspace:FindFirstChild("Map")
	for i in Config.Sectors do
		local post = map and map:FindFirstChild("Post" .. i)
		local radio = post and post:FindFirstChild("Radio")
		local owner, up = battle:GetAttribute("Owner" .. i), battle:GetAttribute("Post" .. i) == true
		for _, p in if radio then radio:GetChildren() else {} do
			if p:IsA("ProximityPrompt") then -- blow up theirs, repair your own
				p.Enabled = if p.Name == "Blow" then up and owner ~= "" and owner ~= World.side() else not up and owner == World.side()
			end
		end
	end
end)

return nil
