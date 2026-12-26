--!strict
-- Everything you see and hear in the 3D world that isn't the map: tracers, blasts, name tags, flags.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage.War.Config)
local Ui = require(script.Parent.Ui)

local me = Players.LocalPlayer
local net = ReplicatedStorage:WaitForChild("WarNet")
local battle = net:WaitForChild("Battle")

local World = { Shake = 0 }

local folder = Instance.new("Folder")
folder.Name = "Effects"
folder.Parent = workspace
World.Folder = folder

function World.side(): string
	return (me:GetAttribute("Side") or "Red") :: string
end

-- where = nil plays it flat in the ears; otherwise at that spot in the world.
function World.sound(name: string, where: Vector3?, pitch: number?, volume: number?)
	local def = Config.Sounds[name]
	if not def then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = def.Id
	s.Volume = def.Volume * (volume or 1)
	s.PlaybackSpeed = (pitch or 1) * (0.96 + math.random() * 0.08)
	if where then
		local a = Instance.new("Attachment")
		a.WorldPosition = where
		a.Parent = workspace.Terrain
		s.RollOffMaxDistance = 320
		s.RollOffMinDistance = 14
		s.Parent = a
		Debris:AddItem(a, 5)
	else
		s.Parent = SoundService
		Debris:AddItem(s, 8)
	end
	s:Play()
end

local function part(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, material
	p.Parent = folder
	return p
end

-- Tracers are recycled: a busy fight is ~100 shots a second.
local pool: { Part } = {}
local nextTracer = 0
function World.tracer(from: Vector3, to: Vector3, color: Color3)
	local length = (to - from).Magnitude
	if length < 2 then
		return
	end
	nextTracer = nextTracer % 40 + 1
	local p = pool[nextTracer]
	if not p then
		p = part(Vector3.one, CFrame.identity, color, Enum.Material.Neon)
		pool[nextTracer] = p
	end
	p.Size = Vector3.new(0.09, 0.09, length)
	p.CFrame = CFrame.lookAt(from:Lerp(to, 0.5), to)
	p.Color = color
	p.Transparency = 0.25
	Ui.tween(p, 0.12, { Transparency = 1 })
end

function World.spark(at: Vector3, color: Color3)
	for _ = 1, 3 do
		local dir = Vector3.new(math.random() - 0.5, math.random(), math.random() - 0.5)
		local p = part(Vector3.new(0.18, 0.18, 0.18), CFrame.new(at), color, Enum.Material.Neon)
		Ui.tween(p, 0.25, { CFrame = CFrame.new(at + dir * 2.4), Transparency = 1 })
		Debris:AddItem(p, 0.3)
	end
end

function World.boom(at: Vector3, radius: number)
	World.sound("Boom", at, 0.55)
	local ball = part(Vector3.one, CFrame.new(at), Color3.fromRGB(255, 190, 70), Enum.Material.Neon)
	ball.Shape = Enum.PartType.Ball
	Ui.tween(ball, 0.35, { Size = Vector3.one * radius * 1.5, Transparency = 1, Color = Color3.fromRGB(255, 90, 40) })
	Debris:AddItem(ball, 0.4)
	for i = 1, 9 do
		local a = i / 9 * math.pi * 2
		local puff = part(Vector3.one * math.random(2, 4), CFrame.new(at), if i % 3 == 0 then Color3.fromRGB(255, 150, 50) else Color3.fromRGB(92, 88, 86), Enum.Material.SmoothPlastic)
		puff.Shape = Enum.PartType.Ball
		local to = at + Vector3.new(math.cos(a), 0.5 + math.random() * 0.7, math.sin(a)) * radius * 0.6
		Ui.tween(puff, 0.7, { CFrame = CFrame.new(to), Size = Vector3.one * 0.3, Transparency = 0.4 })
		Debris:AddItem(puff, 0.7)
	end
	local cam = workspace.CurrentCamera
	if cam then
		World.Shake = math.max(World.Shake, math.clamp(1.6 - (cam.CFrame.Position - at).Magnitude / 70, 0, 1.4))
	end
end

function World.strike(info: any)
	local color = if info.Team == World.side() then Ui.C.Blue else Ui.C.Red
	World.sound("Siren", info.At, 0.7)
	for i = -2, 2 do
		local at = info.At + info.Along * i * 16
		local disc = part(Vector3.new(0.3, 26, 26), CFrame.new(at + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.pi / 2), color, Enum.Material.Neon)
		disc.Shape = Enum.PartType.Cylinder
		disc.Transparency = 0.6
		Ui.tween(disc, info.Delay + 1.2, { Transparency = 0.9 })
		Debris:AddItem(disc, info.Delay + 1.4)
	end
	-- a plane passes over along the bombing line
	local start = info.At - info.Along * 320 + Vector3.new(0, 90, 0)
	local plane = part(Vector3.new(5, 4, 34), CFrame.lookAt(start, start + info.Along), Color3.fromRGB(96, 106, 118), Enum.Material.Metal)
	local wing = part(Vector3.new(44, 1.4, 8), plane.CFrame, Color3.fromRGB(78, 88, 100), Enum.Material.Metal)
	for _, p in { plane, wing } do
		Ui.tween(p, info.Delay + 2.4, { CFrame = p.CFrame + info.Along * 640 }, Enum.EasingStyle.Linear)
		Debris:AddItem(p, info.Delay + 2.4)
	end
end

----------------------------------------------------------------------------------------------------
-- Name tags. Teammates show through walls; enemies only when you can actually see them.
----------------------------------------------------------------------------------------------------
local function tag(model: Instance)
	if not model:IsA("Model") or model == me.Character then
		return
	end
	local head = model:WaitForChild("Head", 5)
	if not (head and head:IsA("BasePart")) then
		return
	end
	local gui = Ui.new("BillboardGui", { Name = "Tag", Size = UDim2.fromOffset(200, 40), StudsOffsetWorldSpace = Vector3.new(0, 2.1, 0), Adornee = head, LightInfluence = 0, Parent = head })
	local name = Ui.text(gui, "", 15, { Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 20) })
	local rank = Ui.text(gui, "", 13, { Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 4), FontFace = Ui.Head })
	Ui.stroke(Ui.C.Ink, 1.5, true).Parent = name
	Ui.stroke(Ui.C.Ink, 1.5, true).Parent = rank
	local function refresh()
		local friendly = model:GetAttribute("Team") == World.side()
		local r = Config.Ranks[(model:GetAttribute("Rank") or 1) :: number]
		gui.AlwaysOnTop = friendly
		gui.MaxDistance = if friendly then 220 else 90
		name.Text = (model:GetAttribute("SoldierName") or model.Name) :: string
		name.TextColor3 = if model:GetAttribute("Vip") then Ui.C.Gold elseif friendly then Color3.fromRGB(150, 230, 255) else Color3.fromRGB(255, 130, 120)
		rank.Text = r.Name
		rank.TextColor3 = r.Color
	end
	refresh()
	local a = model.AttributeChanged:Connect(refresh)
	local b = me:GetAttributeChangedSignal("Side"):Connect(refresh)
	model.Destroying:Once(function()
		a:Disconnect()
		b:Disconnect()
	end)
end
CollectionService:GetInstanceAddedSignal("Soldier"):Connect(tag)
for _, m in CollectionService:GetTagged("Soldier") do
	task.spawn(tag, m)
end
CollectionService:GetInstanceRemovedSignal("Soldier"):Connect(function(model)
	local head = model:FindFirstChild("Head")
	local t = head and head:FindFirstChild("Tag")
	if t then
		t:Destroy()
	end
end)

function World.enemies(): { Model }
	local out = {}
	for _, m in CollectionService:GetTagged("Soldier") do
		if m:IsA("Model") and m:GetAttribute("Team") ~= World.side() then
			table.insert(out, m)
		end
	end
	return out
end

function World.radar(seconds: number)
	for _, m in World.enemies() do
		local h = Instance.new("Highlight")
		h.FillColor, h.OutlineColor = Ui.C.Red, Ui.C.White
		h.FillTransparency = 0.45
		h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		h.Adornee = m
		h.Parent = folder
		Debris:AddItem(h, seconds)
	end
end

----------------------------------------------------------------------------------------------------
-- Flag markers: always on screen, so a new player knows where to go in the first second.
----------------------------------------------------------------------------------------------------
for _, id in { "A", "B", "C" } do
	local anchor = Instance.new("Attachment")
	anchor.Parent = workspace.Terrain
	local gui = Ui.new("BillboardGui", { Size = UDim2.fromOffset(46, 62), AlwaysOnTop = true, Adornee = anchor, LightInfluence = 0, Parent = folder, ResetOnSpawn = false })
	local badge = Ui.new("Frame", { Size = UDim2.fromOffset(38, 38), Position = UDim2.fromOffset(4, 0), BackgroundTransparency = 0.15, Rotation = 45, Parent = gui }, { Ui.corner(6), Ui.stroke(Ui.C.White, 2) })
	Ui.title(gui, id, 22, { Size = UDim2.fromOffset(46, 38) })
	local dist = Ui.text(gui, "", 13, { Size = UDim2.fromOffset(46, 16), Position = UDim2.fromOffset(0, 46) })
	Ui.stroke(Ui.C.Ink, 1.5, true).Parent = dist
	local function refresh()
		local pos = battle:GetAttribute("Pos" .. id)
		if pos then
			anchor.WorldPosition = (pos :: Vector3) + Vector3.new(0, 25, 0)
		end
		local team = Config.Teams[(battle:GetAttribute("Owner" .. id) or "") :: string]
		badge.BackgroundColor3 = if team then team.Color else Color3.fromRGB(120, 128, 144)
	end
	refresh()
	battle:GetAttributeChangedSignal("Owner" .. id):Connect(refresh)
	battle:GetAttributeChangedSignal("Pos" .. id):Connect(refresh)
	task.spawn(function()
		while true do
			task.wait(0.3)
			local cam = workspace.CurrentCamera
			if cam then
				dist.Text = math.floor((cam.CFrame.Position - anchor.WorldPosition).Magnitude / 3) .. "m"
			end
		end
	end)
end

return World
