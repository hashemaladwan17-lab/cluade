--!strict
-- Spell effects, drawn entirely from parts, particles and GUI shapes (no uploaded assets).
-- Purely cosmetic: nothing here decides damage.
--
-- Each element has its own impact. A fusion plays both elements' impacts, braided projectiles and a
-- two-colour magic circle, so all 15 pairs look different without 15 hand-written effects.

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Elements = require(script.Parent.Elements)

local VFX = {}

local MAX_CASTS = 12 -- casts on screen at once; more are skipped to protect phones
local activeCasts = 0
local rng = Random.new()

local OUT = Enum.EasingDirection.Out

local function folder(): Instance
	local found = workspace:FindFirstChild("SpellboundVFX")
	if found then
		return found
	end
	local f = Instance.new("Folder")
	f.Name = "SpellboundVFX"
	f.Parent = workspace
	return f
end

local function part(shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.Neon
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = folder()
	return p
end

local function tween(inst: Instance, seconds: number, style: Enum.EasingStyle, goal: { [string]: any })
	TweenService:Create(inst, TweenInfo.new(seconds, style, OUT), goal):Play()
end

-- Tweens a part to its goal, then removes it.
local function fade(p: BasePart, seconds: number, goal: { [string]: any })
	goal.Transparency = 1
	tween(p, seconds, Enum.EasingStyle.Quad, goal)
	Debris:AddItem(p, seconds + 0.1)
end

local function sparks(at: Vector3, color: Color3, count: number, speed: number)
	local holder = part(Enum.PartType.Ball, Vector3.one * 0.2, CFrame.new(at), color)
	holder.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.Lifetime = NumberRange.new(0.3, 0.8)
	e.Speed = NumberRange.new(speed * 0.4, speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 3
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	e.Parent = holder
	e:Emit(count)
	Debris:AddItem(holder, 1)
end

-- A flat disc drawn with GUI strokes: two rings, two rotated squares, and a spin.
local function magicCircle(cf: CFrame, size: number, colorA: Color3, colorB: Color3, seconds: number)
	local plate = part(Enum.PartType.Block, Vector3.new(size, size, 0.05), cf, colorA)
	plate.Transparency = 1
	local spinners: { Frame } = {}
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.CanvasSize = Vector2.new(400, 400)
		gui.LightInfluence = 0
		gui.Brightness = 3
		gui.Parent = plate
		local spin = Instance.new("Frame")
		spin.Size = UDim2.fromScale(1, 1)
		spin.BackgroundTransparency = 1
		spin.Parent = gui
		table.insert(spinners, spin)
		local function outline(scale: number, round: boolean, rotation: number, color: Color3, width: number)
			local f = Instance.new("Frame")
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromScale(0.5, 0.5)
			f.Size = UDim2.fromScale(scale, scale)
			f.Rotation = rotation
			f.BackgroundTransparency = 1
			local stroke = Instance.new("UIStroke")
			stroke.Color = color
			stroke.Thickness = width
			stroke.Parent = f
			if round then
				local corner = Instance.new("UICorner")
				corner.CornerRadius = UDim.new(0.5, 0)
				corner.Parent = f
			end
			f.Parent = spin
		end
		outline(0.94, true, 0, colorA, 9)
		outline(0.84, true, 0, colorB, 4)
		outline(0.58, false, 0, colorA, 5)
		outline(0.58, false, 45, colorB, 5)
		outline(0.3, true, 0, colorA, 7)
	end
	plate.Size = Vector3.new(0.5, 0.5, 0.05)
	tween(plate, 0.25, Enum.EasingStyle.Back, { Size = Vector3.new(size, size, 0.05) })
	for i, spin in spinners do
		tween(spin, seconds, Enum.EasingStyle.Quad, { Rotation = if i == 1 then 200 else -200 })
	end
	task.delay(seconds - 0.2, function()
		tween(plate, 0.2, Enum.EasingStyle.Quad, { Size = Vector3.new(0.1, 0.1, 0.05) })
	end)
	Debris:AddItem(plate, seconds + 0.1)
end

local function shockwave(at: Vector3, color: Color3, width: number, seconds: number)
	local flat = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
	local p = part(Enum.PartType.Cylinder, Vector3.new(0.4, 1, 1), flat, color)
	p.Transparency = 0.35
	fade(p, seconds, { Size = Vector3.new(0.05, width, width) })
end

local IMPACT: { [string]: (at: Vector3, el: Elements.Element, scale: number) -> () } = {
	-- Pillars of fire that erupt upward.
	Ember = function(at, el, scale)
		for i = 1, 5 do
			local a = i / 5 * math.pi * 2
			local base = at + Vector3.new(math.cos(a), 0, math.sin(a)) * 3 * scale
			local p = part(Enum.PartType.Block, Vector3.new(1.4, 1, 1.4) * scale, CFrame.new(base), if i % 2 == 0 then el.light else el.main)
			fade(p, 0.45 + i * 0.05, {
				Size = Vector3.new(0.2, 13 * scale, 0.2),
				CFrame = CFrame.new(base + Vector3.new(0, 6 * scale, 0)) * CFrame.Angles(0, 2, 0),
			})
		end
	end,
	-- Three widening ripples.
	Tide = function(at, el, scale)
		for i = 0, 2 do
			task.delay(i * 0.1, shockwave, at + Vector3.new(0, i * 1.2, 0), if i == 1 then el.light else el.main, (22 - i * 5) * scale, 0.5)
		end
	end,
	-- Crossing blade slashes.
	Gale = function(at, el, scale)
		for i = 1, 6 do
			task.delay(i * 0.04, function()
				local cf = CFrame.new(at) * CFrame.Angles(rng:NextNumber(-0.6, 0.6), rng:NextNumber(0, 6.28), rng:NextNumber(-1.2, 1.2))
				local p = part(Enum.PartType.Block, Vector3.new(2, 0.3, 0.3) * scale, cf, if i % 2 == 0 then el.light else el.main)
				fade(p, 0.3, { Size = Vector3.new(20 * scale, 0.05, 0.05) })
			end)
		end
	end,
	-- Spikes punching out of the ground.
	Stone = function(at, el, scale)
		for i = 1, 7 do
			local a = i / 7 * math.pi * 2
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			local cf = CFrame.lookAt(at + out * 2 * scale, at + out * 5 * scale + Vector3.new(0, 5 * scale, 0))
			local p = part(Enum.PartType.Block, Vector3.new(1.6, 1.6, 1) * scale, cf, if i % 2 == 0 then el.dark else el.main)
			p.Material = Enum.Material.Slate
			tween(p, 0.12, Enum.EasingStyle.Back, { Size = Vector3.new(1.2, 1.2, 8) * scale, CFrame = cf * CFrame.new(0, 0, -3 * scale) })
			task.delay(0.35, fade, p, 0.3, {})
		end
	end,
	-- A beam falling from the sky.
	Radiance = function(at, el, scale)
		local upright = CFrame.new(at + Vector3.new(0, 30, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		for i, color in { el.main, el.light } do
			local w = (if i == 1 then 5 else 2.4) * scale
			local p = part(Enum.PartType.Cylinder, Vector3.new(64, w, w), upright, color)
			p.Transparency = if i == 1 then 0.45 else 0
			fade(p, 0.55, { Size = Vector3.new(64, 0.1, 0.1) })
		end
		shockwave(at, el.light, 14 * scale, 0.4)
	end,
	-- A dark sphere that swells, then collapses.
	Void = function(at, el, scale)
		local core = part(Enum.PartType.Ball, Vector3.one, CFrame.new(at), Color3.new(0, 0, 0))
		core.Material = Enum.Material.SmoothPlastic
		local shell = part(Enum.PartType.Ball, Vector3.one, CFrame.new(at), el.main)
		shell.Transparency = 0.6
		tween(core, 0.25, Enum.EasingStyle.Back, { Size = Vector3.one * 7 * scale })
		tween(shell, 0.25, Enum.EasingStyle.Back, { Size = Vector3.one * 8.5 * scale })
		task.delay(0.35, function()
			fade(core, 0.2, { Size = Vector3.one * 0.1 })
			fade(shell, 0.2, { Size = Vector3.one * 0.1 })
			shockwave(at, el.light, 18 * scale, 0.35)
		end)
	end,
}

local function impact(at: Vector3, element: string, scale: number)
	local el = Elements.get(element)
	local flash = part(Enum.PartType.Ball, Vector3.one * 2 * scale, CFrame.new(at), Color3.new(1, 1, 1))
	fade(flash, 0.18, { Size = Vector3.one * 8 * scale });
	(IMPACT[element] or IMPACT.Void)(at, el, scale)
	sparks(at, el.main, math.floor(18 * scale), 34)
end

local function addTrail(p: BasePart, color: Color3)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(0, 0.6, 0), Vector3.new(0, -0.6, 0)
	a.Parent, b.Parent = p, p
	local t = Instance.new("Trail")
	t.Attachment0, t.Attachment1 = a, b
	t.Color = ColorSequence.new(color)
	t.Transparency = NumberSequence.new(0.1, 1)
	t.WidthScale = NumberSequence.new(1, 0)
	t.Lifetime = 0.3
	t.LightEmission = 1
	t.Parent = p
end

function VFX.cast(element: string, element2: string?, from: Vector3, to: Vector3)
	local span = to - from
	if activeCasts >= MAX_CASTS or span.Magnitude < 0.5 then
		return
	end
	activeCasts += 1
	local ids = if element2 then { element, element2 } else { element }
	local scale = if element2 then 1.4 else 1
	local a, b = Elements.get(element), Elements.get(element2 or element)
	-- lookAt breaks down when aiming straight up or down, so pick another up vector there.
	local up = if math.abs(span.Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	local aim = CFrame.lookAt(from, to, up)
	magicCircle(aim * CFrame.new(0, 0, -2), 8 * scale, a.main, b.light, 0.7)

	local orbs: { Part } = {}
	for _, id in ids do
		local orb = part(Enum.PartType.Ball, Vector3.one * 1.6, aim, Elements.get(id).light)
		addTrail(orb, Elements.get(id).main)
		table.insert(orbs, orb)
	end

	local flight = math.clamp(span.Magnitude / 130, 0.15, 0.7)
	local t = 0
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function(dt)
		t += dt
		local k = math.min(t / flight, 1)
		for i, orb in orbs do
			-- Fused orbs braid around the line and meet at the target.
			local angle = k * 14 + i * math.pi
			local radius = if #orbs > 1 then 2.4 * math.sin(k * math.pi) else 0
			orb.CFrame = aim * CFrame.new(math.cos(angle) * radius, math.sin(angle) * radius, -span.Magnitude * k)
		end
		if k < 1 then
			return
		end
		connection:Disconnect()
		activeCasts -= 1
		for _, orb in orbs do
			orb.Transparency = 1
			Debris:AddItem(orb, 0.4) -- lets the trail finish
		end
		for i, id in ids do
			task.delay((i - 1) * 0.16, impact, to, id, scale)
		end
	end)
end

function VFX.train(position: Vector3, element: string?)
	local violet = Elements.get(element or "Void") -- a crystal lends its colour
	sparks(position, violet.light, 10, 16)
	shockwave(position - Vector3.new(0, 2.5, 0), violet.main, 9, 0.35)
end

function VFX.ascend(position: Vector3)
	for i, id in Elements.ORDER do
		task.delay(i * 0.12, function()
			local el = Elements.get(id)
			local at = position + Vector3.new(0, i * 2.2 - 3, 0)
			magicCircle(CFrame.new(at) * CFrame.Angles(math.pi / 2, 0, 0), 22 - i * 2.4, el.main, el.light, 1.5)
			sparks(at, el.main, 16, 30)
		end)
	end
	task.delay(0.95, function()
		IMPACT.Radiance(position, Elements.get("Radiance"), 2.4)
	end)
end

-- Floating text at a point in the world.
local function popup(position: Vector3, value: string, color: Color3, edge: Color3, size: number)
	local anchor = part(Enum.PartType.Ball, Vector3.one * 0.2, CFrame.new(position), Color3.new(1, 1, 1))
	anchor.Transparency = 1
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(size * 4, size)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 220
	gui.StudsOffset = Vector3.new(rng:NextNumber(-2, 2), 2, 0)
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Font.fromEnum(Enum.Font.Bangers)
	label.TextScaled = true
	label.Text = value
	label.TextColor3 = color
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = edge
	stroke.Parent = label
	label.Parent = gui
	gui.Parent = anchor
	tween(gui, 0.8, Enum.EasingStyle.Quad, { StudsOffset = gui.StudsOffset + Vector3.new(0, 5, 0) })
	tween(label, 0.8, Enum.EasingStyle.Quint, { TextTransparency = 0.2 })
	Debris:AddItem(anchor, 0.85)
end

VFX.circle = magicCircle

function VFX.word(position: Vector3, value: string, color: Color3, size: number)
	popup(position, value, color, Color3.fromRGB(14, 12, 18), size)
end

function VFX.hit(position: Vector3, damage: number, element: string, weak: boolean?)
	local el = Elements.get(element)
	popup(position, VFX.compact(damage) .. (if weak then "!" else ""), if weak then Color3.fromRGB(255, 226, 84) else el.light, el.dark, if weak then 58 else 40)
end

function VFX.reward(position: Vector3, mana: number)
	popup(position + Vector3.new(0, 4, 0), `+{VFX.compact(mana)} mana`, Color3.fromRGB(226, 190, 255), Color3.fromRGB(48, 16, 92), 38)
end

-- Ground warning before an enemy attack: the filled part reaches the edge when the hit lands.
function VFX.telegraph(position: Vector3, radius: number, seconds: number, element: string)
	local flat = CFrame.new(position + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	local red = Color3.fromRGB(255, 52, 72)
	local area = part(Enum.PartType.Cylinder, Vector3.new(0.12, radius * 2, radius * 2), flat, red)
	area.Transparency = 0.72
	local fill = part(Enum.PartType.Cylinder, Vector3.new(0.2, 0.5, 0.5), flat, red)
	fill.Transparency = 0.45
	tween(fill, seconds, Enum.EasingStyle.Linear, { Size = Vector3.new(0.2, radius * 2, radius * 2) })
	task.delay(seconds, function()
		area:Destroy()
		fill:Destroy()
		local el = Elements.get(element)
		shockwave(position + Vector3.new(0, 1, 0), el.light, radius * 2.4, 0.35)
		IMPACT[if IMPACT[element] then element else "Void"](position + Vector3.new(0, 1, 0), el, radius / 11)
	end)
end

function VFX.death(position: Vector3, element: string, boss: boolean)
	local el = Elements.get(element)
	local at = position + Vector3.new(0, if boss then 12 else 4, 0)
	local size = if boss then 3.5 else 1
	for i = 1, if boss then 26 else 9 do
		local out = rng:NextUnitVector()
		local shard = part(Enum.PartType.Block, Vector3.new(0.5, 1.6, 0.5) * size, CFrame.lookAt(at, at + out), if i % 2 == 0 then el.main else el.light)
		fade(shard, rng:NextNumber(0.4, 0.8), { CFrame = CFrame.new(at + out * 11 * size) * CFrame.Angles(i, i * 2, 0), Size = Vector3.one * 0.1 })
	end
	shockwave(at, el.light, 14 * size, 0.45)
	sparks(at, el.main, if boss then 60 else 20, 40)
	if boss then
		VFX.ascend(at)
	end
end

-- Camera shake. Small and short, and it fades out by itself.
local shakeStrength = 0
local shaking = false
function VFX.shake(strength: number)
	shakeStrength = math.min(1.2, math.max(shakeStrength, strength))
	if shaking then
		return
	end
	shaking = true
	RunService:BindToRenderStep("SpellboundShake", Enum.RenderPriority.Camera.Value + 1, function(dt)
		shakeStrength *= math.exp(-9 * dt)
		if shakeStrength < 0.01 then
			shaking = false
			RunService:UnbindFromRenderStep("SpellboundShake")
			return
		end
		local camera = workspace.CurrentCamera
		if camera then
			local t = os.clock() * 28
			camera.CFrame *= CFrame.new(math.noise(t, 0) * shakeStrength, math.noise(0, t) * shakeStrength, 0)
		end
	end)
end

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

-- 1234567 becomes "1.23M". Past the last suffix it switches to 1.23e45.
function VFX.compact(n: number): string
	if n ~= n or n == math.huge then
		return "MAX"
	elseif n < 0 then
		return "-" .. VFX.compact(-n)
	elseif n < 1000 then
		return tostring(math.floor(n * 100 + 0.5) / 100)
	end
	local tier = 1
	while n >= 1000 and tier < #SUFFIXES do
		n /= 1000
		tier += 1
	end
	if n >= 1000 then
		return string.format("%.2e", n * 1000 ^ (tier - 1))
	end
	-- Round down, so 999,999 shows 999.99K and never 1000.00K.
	return string.format("%.2f%s", math.floor(n * 100) / 100, SUFFIXES[tier])
end

return VFX
