--!strict
-- Draws a Creature on each invisible enemy part the server moves, with smoothing, a hit flash and a
-- health bar. The server owns position and health; this only shows them.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Creatures = require(script.Parent.Creatures)
local Elements = require(script.Parent.Elements)

local EnemyView = {}

local DRAW_DISTANCE = 230

type View = {
	model: Model,
	outline: Highlight,
	bar: BillboardGui,
	fill: Frame,
	cf: CFrame,
	kind: string,
	phase: number,
	spawnedAt: number,
	squash: number,
}
local views: { [BasePart]: View } = {}
local holder: Folder

local function healthBar(part: BasePart, color: Color3): (BillboardGui, Frame)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(120, 34)
	gui.MaxDistance = 90
	gui.StudsOffset = Vector3.new(0, if part:GetAttribute("Kind") == "Golem" then 13 else 10, 0)
	gui.Adornee = part
	gui.Enabled = part:GetAttribute("Kind") ~= "Boss" -- the boss uses the big bar at the top of the screen
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.new(1, 0, 0, 18)
	name.Text = part.Name
	name.TextSize = 15
	name.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
	name.TextColor3 = Color3.new(1, 1, 1)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(22, 16, 40)
	stroke.Thickness = 2
	stroke.Parent = name
	name.Parent = gui
	local track = Instance.new("Frame")
	track.Position = UDim2.new(0, 10, 0, 21)
	track.Size = UDim2.new(1, -20, 0, 9)
	track.BackgroundColor3 = Color3.fromRGB(22, 16, 40)
	track.BorderSizePixel = 0
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	for _, f in { track, fill } do
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = f
	end
	fill.Parent = track
	track.Parent = gui
	return gui, fill
end

local function track(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local kind, element = part:GetAttribute("Kind") :: string, part:GetAttribute("Element") :: string
	local model = Creatures.make(kind :: any, element)
	local bar, fill = healthBar(part, Elements.get(element).main)
	bar.Parent = model
	local view: View = {
		model = model, outline = model:FindFirstChildOfClass("Highlight") :: Highlight, bar = bar, fill = fill,
		cf = part.CFrame, kind = kind, phase = math.random() * 6, spawnedAt = os.clock(), squash = 0,
	}
	views[part] = view
	part:GetAttributeChangedSignal("Hp"):Connect(function()
		local ratio = (part:GetAttribute("Hp") :: number) / (part:GetAttribute("MaxHp") :: number)
		TweenService:Create(fill, TweenInfo.new(0.15), { Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1) }):Play()
	end)
	part:GetAttributeChangedSignal("Alive"):Connect(function()
		if part:GetAttribute("Alive") then
			view.cf = part.CFrame
			view.spawnedAt = os.clock()
		end
	end)
end

-- White flash and a small recoil.
function EnemyView.flash(part: BasePart?)
	local view = part and views[part]
	if not view then
		return
	end
	view.squash = 1
	view.outline.FillColor = Color3.new(1, 1, 1)
	view.outline.FillTransparency = 0.25
	TweenService:Create(view.outline, TweenInfo.new(0.22), { FillTransparency = 1 }):Play()
end

function EnemyView.start(folder: Instance)
	holder = Instance.new("Folder")
	holder.Name = "SpellboundEnemyModels"
	holder.Parent = workspace
	folder.ChildAdded:Connect(track)
	for _, part in folder:GetChildren() do
		track(part)
	end
	RunService.Heartbeat:Connect(function(dt)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local eye, now = camera.CFrame.Position, os.clock()
		for part, view in views do
			local visible = part:GetAttribute("Alive") == true and (part.Position - eye).Magnitude < DRAW_DISTANCE
			if not visible then
				if view.model.Parent then
					view.model.Parent = nil
				end
				continue
			end
			local moving = (part.Position - view.cf.Position).Magnitude > 0.3
			view.cf = view.cf:Lerp(part.CFrame, 1 - math.exp(-9 * dt))
			view.squash = math.max(0, view.squash - dt * 5)
			local t = now + view.phase
			local pose: CFrame
			if view.kind == "Wisp" then
				pose = CFrame.new(0, math.sin(t * 2.4) * 0.6 + 0.4, 0) * CFrame.Angles(if moving then -0.2 else 0, 0, math.sin(t * 1.7) * 0.06)
			elseif view.kind == "Golem" then
				local step = if moving then t * 7 else t * 1.2
				pose = CFrame.new(0, if moving then math.abs(math.sin(step)) * 0.5 else 0, 0) * CFrame.Angles(0, 0, math.sin(step) * (if moving then 0.09 else 0.015))
			else
				pose = CFrame.new(0, math.sin(t * 1.3) * 0.7 + 1, 0)
			end
			-- Rises out of the ground when it spawns, and leans back when hit.
			local rise = math.clamp((now - view.spawnedAt) / 0.6, 0, 1)
			local sink = (1 - rise) ^ 2 * (if view.kind == "Boss" then 28 else 11)
			view.model:PivotTo(view.cf * CFrame.new(0, -sink, view.squash * 0.7) * pose * CFrame.Angles(view.squash * 0.16, 0, 0))
			if not view.model.Parent then
				view.model.Parent = holder
			end
		end
	end)
end

return EnemyView
