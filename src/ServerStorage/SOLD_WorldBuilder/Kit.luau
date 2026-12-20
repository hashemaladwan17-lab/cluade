-- SOLD! world builder kit (edit-time only).
-- Small helpers so every section builds parts the same way: anchored, smooth,
-- decor never collides/queries/casts shadow unless asked, and work yields so Studio stays responsive.

local CollectionService = game:GetService("CollectionService")
local Palette = require(game:GetService("ReplicatedStorage").SOLD.Shared.Palette)

local Kit = {}
Kit.C = Palette.Colors
Kit.F = Palette.Fonts
Kit.M = Enum.Material

local made = 0
function Kit.tick()
	made += 1
	if made % 200 == 0 then
		task.wait()
	end
end
function Kit.count()
	return made
end

function Kit.model(parent: Instance?, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

function Kit.folder(parent: Instance?, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- opt: decor (bool), collide, shadow, transp, refl, shape, class, tag, name
function Kit.box(parent: Instance, name: string, size: Vector3, cf: CFrame | Vector3, color: Color3?, mat: Enum.Material?, opt: { [string]: any }?): BasePart
	opt = opt or {}
	local p: BasePart = Instance.new(opt.class or "Part") :: any
	if opt.shape and p:IsA("Part") then
		(p :: Part).Shape = opt.shape
	end
	p.Name = name
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = if typeof(cf) == "Vector3" then CFrame.new(cf) else cf
	p.Color = color or Kit.C.Graphite
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Transparency = opt.transp or 0
	p.Reflectance = opt.refl or 0
	local decor = opt.decor == true
	if opt.collide ~= nil then
		p.CanCollide = opt.collide
	else
		p.CanCollide = not decor
	end
	p.CanTouch = false
	p.CanQuery = if opt.query ~= nil then opt.query else not decor
	if opt.shadow ~= nil then
		p.CastShadow = opt.shadow
	else
		p.CastShadow = not decor
	end
	if opt.tag then
		CollectionService:AddTag(p, opt.tag)
	end
	p.Parent = parent
	Kit.tick()
	return p
end

function Kit.decor(parent: Instance, name: string, size: Vector3, cf: CFrame | Vector3, color: Color3?, mat: Enum.Material?, opt: { [string]: any }?): BasePart
	opt = opt or {}
	opt.decor = true
	return Kit.box(parent, name, size, cf, color, mat, opt)
end

-- Vertical cylinder (Roblox cylinders run along X, so rotate onto Y).
function Kit.cylY(parent: Instance, name: string, height: number, diameter: number, cf: CFrame | Vector3, color: Color3?, mat: Enum.Material?, opt: { [string]: any }?): BasePart
	opt = opt or {}
	opt.shape = Enum.PartType.Cylinder
	local base = if typeof(cf) == "Vector3" then CFrame.new(cf) else cf
	return Kit.box(parent, name, Vector3.new(height, diameter, diameter), base * CFrame.Angles(0, 0, math.rad(90)), color, mat, opt)
end

-- Cylinder along an arbitrary CFrame's X axis.
function Kit.cylX(parent: Instance, name: string, length: number, diameter: number, cf: CFrame, color: Color3?, mat: Enum.Material?, opt: { [string]: any }?): BasePart
	opt = opt or {}
	opt.shape = Enum.PartType.Cylinder
	return Kit.box(parent, name, Vector3.new(length, diameter, diameter), cf, color, mat, opt)
end

function Kit.ball(parent: Instance, name: string, d: number, pos: Vector3, color: Color3?, mat: Enum.Material?, opt: { [string]: any }?): BasePart
	opt = opt or {}
	opt.shape = Enum.PartType.Ball
	return Kit.box(parent, name, Vector3.new(d, d, d), pos, color, mat, opt)
end

function Kit.wedge(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3?, mat: Enum.Material?, opt: { [string]: any }?): BasePart
	opt = opt or {}
	opt.class = "WedgePart"
	return Kit.box(parent, name, size, cf, color, mat, opt)
end

function Kit.point(part: BasePart, color: Color3, brightness: number, range: number, shadows: boolean?): PointLight
	local l = Instance.new("PointLight")
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Shadows = shadows == true
	l.Parent = part
	return l
end

function Kit.spot(part: BasePart, face: Enum.NormalId, color: Color3, brightness: number, range: number, angle: number, shadows: boolean?): SpotLight
	local l = Instance.new("SpotLight")
	l.Face = face
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Angle = angle
	l.Shadows = shadows == true
	l.Parent = part
	return l
end

function Kit.surfaceLight(part: BasePart, face: Enum.NormalId, color: Color3, brightness: number, range: number, angle: number?, shadows: boolean?): SurfaceLight
	local l = Instance.new("SurfaceLight")
	l.Face = face
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Angle = angle or 90
	l.Shadows = shadows == true
	l.Parent = part
	return l
end

-- A SurfaceGui on one face. lit=true makes it a self-lit screen.
function Kit.gui(part: BasePart, face: Enum.NormalId, pps: number, lit: boolean?, name: string?): SurfaceGui
	local g = Instance.new("SurfaceGui")
	g.Name = name or "Screen"
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = pps
	g.LightInfluence = if lit then 0 else 1
	g.Brightness = if lit then 1.2 else 1
	g.MaxDistance = 260
	g.ResetOnSpawn = false
	g.ClipsDescendants = true
	g.Parent = part
	return g
end

-- TextLabel with SOLD! defaults. props: text, font, color, size (UDim2), pos (UDim2), anchor, textSize, scaled, align, name, track (letter spacing via spaces not supported; keep text as given)
function Kit.text(parent: Instance, props: { [string]: any }): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = props.name or "Label"
	t.BackgroundTransparency = 1
	t.Size = props.size or UDim2.fromScale(1, 1)
	t.Position = props.pos or UDim2.new()
	t.AnchorPoint = props.anchor or Vector2.zero
	t.FontFace = props.font or Kit.F.Sans
	t.Text = props.text or ""
	t.TextColor3 = props.color or Kit.C.Ivory
	t.TextTransparency = props.transp or 0
	t.RichText = props.rich == true
	if props.scaled then
		t.TextScaled = true
	else
		t.TextSize = props.textSize or 24
	end
	t.TextXAlignment = props.align or Enum.TextXAlignment.Center
	t.TextYAlignment = props.valign or Enum.TextYAlignment.Center
	t.TextWrapped = props.wrap == true
	t.ZIndex = props.z or 2
	t.Parent = parent
	return t
end

function Kit.frame(parent: Instance, props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.Name = props.name or "Frame"
	f.Size = props.size or UDim2.fromScale(1, 1)
	f.Position = props.pos or UDim2.new()
	f.AnchorPoint = props.anchor or Vector2.zero
	f.BackgroundColor3 = props.color or Kit.C.NearBlack
	f.BackgroundTransparency = props.transp or 0
	f.BorderSizePixel = 0
	f.ZIndex = props.z or 1
	if props.corner then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, props.corner)
		c.Parent = f
	end
	if props.stroke then
		local s = Instance.new("UIStroke")
		s.Color = props.stroke
		s.Thickness = props.strokeWidth or 2
		s.Transparency = props.strokeTransp or 0
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = f
	end
	f.Parent = parent
	return f
end

-- Wall along X (axis "X", at z = fixed) or along Z (axis "Z", at x = fixed),
-- from `from` to `to`, with openings {a, b, height} measured along the wall.
function Kit.wall(parent: Instance, name: string, axis: string, fixed: number, from: number, to: number, height: number, thick: number, color: Color3, mat: Enum.Material, openings: { { number } }?, baseY: number?)
	local y0 = baseY or 0
	local ops = table.clone(openings or {})
	table.sort(ops, function(a, b)
		return a[1] < b[1]
	end)
	local function seg(a: number, b: number, lo: number, hi: number)
		if b - a < 0.05 or hi - lo < 0.05 then
			return
		end
		local mid, len, h = (a + b) / 2, b - a, hi - lo
		if axis == "X" then
			Kit.box(parent, name, Vector3.new(len, h, thick), Vector3.new(mid, y0 + lo + h / 2, fixed), color, mat)
		else
			Kit.box(parent, name, Vector3.new(thick, h, len), Vector3.new(fixed, y0 + lo + h / 2, mid), color, mat)
		end
	end
	local cursor = from
	for _, o in ops do
		seg(cursor, o[1], 0, height)
		seg(o[1], o[2], o[3], height)
		cursor = o[2]
	end
	seg(cursor, to, 0, height)
end

-- Point on a horizontal circle around `center`, angle in degrees (0 = toward +Z).
function Kit.onArc(center: Vector3, radius: number, deg: number): (Vector3, CFrame)
	local a = math.rad(deg)
	local p = center + Vector3.new(math.sin(a) * radius, 0, math.cos(a) * radius)
	return p, CFrame.lookAt(p, Vector3.new(center.X, p.Y, center.Z))
end

function Kit.tag(inst: Instance, tag: string)
	CollectionService:AddTag(inst, tag)
end

return Kit
