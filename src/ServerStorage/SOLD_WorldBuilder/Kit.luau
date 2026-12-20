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
	t.TextWrapped = props.wrap == true -- must precede TextScaled: writing TextWrapped=false clears it
	if props.scaled then
		t.TextScaled = true
	else
		t.TextSize = props.textSize or 24
	end
	t.TextXAlignment = props.align or Enum.TextXAlignment.Center
	t.TextYAlignment = props.valign or Enum.TextYAlignment.Center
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

-- Deterministic randomness so rebuilds look the same.
Kit.rng = Random.new(7)

-- Cartoon tree standing on ground y = pos.Y. s = scale (1 = ~13 studs tall).
function Kit.tree(parent: Instance, pos: Vector3, s: number?): Model
	local k = s or 1
	local m = Kit.model(parent, "Tree")
	local r = Kit.rng
	Kit.cylY(m, "Trunk", 7 * k, 1.4 * k, pos + Vector3.new(0, 3.5 * k, 0), Kit.C.Bark, Enum.Material.Wood)
	local greens = { Kit.C.Leaf, Kit.C.LeafLight, Kit.C.GrassDark }
	local base = greens[r:NextInteger(1, 3)]
	Kit.ball(m, "Leaves", 8 * k, pos + Vector3.new(0, 8.5 * k, 0), base, Enum.Material.Grass, { decor = true, shadow = true })
	for i = 1, 2 do
		local a = r:NextNumber(0, math.pi * 2)
		local off = Vector3.new(math.cos(a) * 2.6 * k, (5.5 + r:NextNumber(0, 2.5)) * k, math.sin(a) * 2.6 * k)
		Kit.ball(m, "Leaves", (5 + r:NextNumber(0, 1.5)) * k, pos + off + Vector3.new(0, i * 1.2 * k, 0), greens[r:NextInteger(1, 3)], Enum.Material.Grass, { decor = true, shadow = true })
	end
	return m
end

function Kit.bush(parent: Instance, pos: Vector3, d: number?): BasePart
	local dd = d or 3
	local greens = { Kit.C.Leaf, Kit.C.LeafLight, Kit.C.GrassDark }
	return Kit.ball(parent, "Bush", dd, pos + Vector3.new(0, dd * 0.35, 0), greens[Kit.rng:NextInteger(1, 3)], Enum.Material.Grass, { decor = true, shadow = true })
end

local FLOWERS = { "Tomato", "Sunflower", "Bubblegum", "Grape", "White", "Tangerine", "Lemon" }
-- Raised flower bed centred at cf (on ground), w x d footprint.
function Kit.flowerBed(parent: Instance, cf: CFrame, w: number, d: number, border: Color3?): Model
	local m = Kit.model(parent, "FlowerBed")
	Kit.box(m, "Border", Vector3.new(w, 1, d), cf * CFrame.new(0, 0.5, 0), border or Kit.C.White, Enum.Material.SmoothPlastic)
	Kit.decor(m, "Soil", Vector3.new(w - 0.8, 0.1, d - 0.8), cf * CFrame.new(0, 1.0, 0), Color3.fromRGB(110, 76, 52), Enum.Material.Ground)
	local r = Kit.rng
	local iw, id = w - 0.8, d - 0.8
	local nx, nz = math.max(1, math.floor(iw / 1.2)), math.max(1, math.floor(id / 1.2))
	for ix = 1, nx do
		for iz = 1, nz do
			local x = -iw / 2 + (ix - 0.5) * iw / nx + r:NextNumber(-0.15, 0.15)
			local z = -id / 2 + (iz - 0.5) * id / nz + r:NextNumber(-0.15, 0.15)
			if (ix * 2 + iz) % 3 == 0 then
				Kit.ball(m, "Leaf", 1.2, (cf * CFrame.new(x, 1.35, z)).Position, Kit.C.Leaf, Enum.Material.Grass, { decor = true })
			else
				Kit.ball(m, "Flower", 0.9, (cf * CFrame.new(x, 1.45, z)).Position, Kit.C[FLOWERS[r:NextInteger(1, #FLOWERS)]], Enum.Material.SmoothPlastic, { decor = true })
			end
		end
	end
	return m
end

-- Raised lawn island: concrete curb + grass top (top at 0.4).
function Kit.lawn(parent: Instance, name: string, cx: number, cz: number, w: number, d: number): BasePart
	Kit.box(parent, name .. "Curb", Vector3.new(w, 0.5, d), Vector3.new(cx, 0.1, cz), Kit.C.Sidewalk, Enum.Material.Concrete)
	return Kit.box(parent, name, Vector3.new(w - 1.2, 0.5, d - 1.2), Vector3.new(cx, 0.15, cz), Kit.C.Grass, Enum.Material.Grass)
end

-- Park bench; cf = ground point, LookVector = the way a sitter faces.
function Kit.bench(parent: Instance, cf: CFrame, color: Color3?): Model
	local m = Kit.model(parent, "Bench")
	local wood = color or Kit.C.Oak
	Kit.box(m, "Seat", Vector3.new(6, 0.4, 1.8), cf * CFrame.new(0, 1.7, 0), wood, Enum.Material.Wood)
	Kit.decor(m, "Back", Vector3.new(6, 1.5, 0.3), cf * CFrame.new(0, 2.9, 0.85) * CFrame.Angles(math.rad(-10), 0, 0), wood, Enum.Material.Wood, { shadow = true })
	for s = -1, 1, 2 do
		Kit.decor(m, "Leg", Vector3.new(0.3, 1.5, 1.6), cf * CFrame.new(s * 2.4, 0.75, 0), Kit.C.Navy, Enum.Material.Metal, { shadow = true })
		Kit.decor(m, "Arm", Vector3.new(0.3, 2.6, 0.3), cf * CFrame.new(s * 2.4, 2.4, 0.8), Kit.C.Navy, Enum.Material.Metal)
	end
	return m
end

-- Street lamp on ground point pos.
function Kit.lamp(parent: Instance, pos: Vector3, color: Color3?): Model
	local m = Kit.model(parent, "LampPost")
	local c = color or Kit.C.Navy
	Kit.cylY(m, "Base", 1, 1.6, pos + Vector3.new(0, 0.5, 0), c, Enum.Material.Metal)
	Kit.cylY(m, "Pole", 13, 0.6, pos + Vector3.new(0, 7, 0), c, Enum.Material.Metal)
	Kit.cylY(m, "Hat", 0.6, 2.4, pos + Vector3.new(0, 14.9, 0), c, Enum.Material.Metal, { decor = true, shadow = true })
	Kit.ball(m, "Globe", 1.8, pos + Vector3.new(0, 14, 0), Kit.C.Lemon, Enum.Material.Neon, { decor = true })
	return m
end

-- Picnic table with a parasol; pos = ground point.
function Kit.picnic(parent: Instance, pos: Vector3, canopy: Color3, rot: number?): Model
	local m = Kit.model(parent, "Picnic")
	local cf = CFrame.new(pos) * CFrame.Angles(0, rot or 0, 0)
	Kit.box(m, "Top", Vector3.new(6, 0.3, 3), cf * CFrame.new(0, 2.6, 0), Kit.C.White, Enum.Material.SmoothPlastic)
	for s = -1, 1, 2 do
		Kit.box(m, "Seat", Vector3.new(6, 0.3, 1.1), cf * CFrame.new(0, 1.5, s * 2.4), Kit.C.White, Enum.Material.SmoothPlastic)
		Kit.decor(m, "Leg", Vector3.new(0.3, 2.5, 5.2), cf * CFrame.new(s * 2.3, 1.25, 0), canopy, Enum.Material.SmoothPlastic, { shadow = true })
	end
	Kit.cylY(m, "Pole", 8, 0.3, cf * CFrame.new(0, 4.6, 0), Kit.C.White, Enum.Material.Metal, { decor = true })
	Kit.cylY(m, "Canopy", 0.5, 10, cf * CFrame.new(0, 8.4, 0), canopy, Enum.Material.SmoothPlastic, { decor = true, shadow = true })
	Kit.cylY(m, "Canopy2", 0.5, 6, cf * CFrame.new(0, 8.9, 0), canopy, Enum.Material.SmoothPlastic, { decor = true, shadow = true })
	Kit.ball(m, "Finial", 0.8, (cf * CFrame.new(0, 9.4, 0)).Position, Kit.C.White, Enum.Material.SmoothPlastic, { decor = true })
	return m
end

-- Square planter with a tree; pos = ground point.
function Kit.planter(parent: Instance, pos: Vector3, size: number, color: Color3?): Model
	local m = Kit.model(parent, "Planter")
	Kit.box(m, "Box", Vector3.new(size, 1.6, size), pos + Vector3.new(0, 0.8, 0), color or Kit.C.White, Enum.Material.SmoothPlastic)
	Kit.decor(m, "Grass", Vector3.new(size - 0.8, 0.1, size - 0.8), pos + Vector3.new(0, 1.6, 0), Kit.C.Grass, Enum.Material.Grass)
	Kit.tree(m, pos + Vector3.new(0, 1.6, 0), 0.9)
	return m
end

return Kit
