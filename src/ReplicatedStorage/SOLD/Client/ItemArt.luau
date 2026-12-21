-- Procedural models for every catalog item, built locally for the reveal (v1 antiques + v2
-- bright storage-unit finds).
-- Each builder gets a base CFrame (bottom centre, LookVector = the side facing the camera)
-- and returns the model plus its rough height. A few parts each: readable silhouettes,
-- real materials, no imported assets.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Palette = require(ReplicatedStorage.SOLD.Shared.Palette)
local C = Palette.Colors
local M = Enum.Material
local V = Vector3.new
local rgb = Color3.fromRGB
local A = CFrame.Angles
local rad = math.rad

local ItemArt = {}

local function P(m: Model, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, opt: { [string]: any }?): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	if opt then
		if opt.shape then
			p.Shape = opt.shape
		end
		p.Transparency = opt.transp or 0
		p.Reflectance = opt.refl or 0
		p.CastShadow = opt.shadow ~= false
	end
	p.Parent = m
	return p
end
local BALL, CYL = { shape = Enum.PartType.Ball }, { shape = Enum.PartType.Cylinder }
local function with(t: { [string]: any }, extra: { [string]: any }): { [string]: any }
	local o = table.clone(t)
	for k, v in extra do
		o[k] = v
	end
	return o
end

-- a cylinder standing up (Roblox cylinders run along X)
local function up(cf: CFrame): CFrame
	return cf * A(0, 0, rad(90))
end
-- a disc facing the camera (axis along Z)
local function facing(cf: CFrame): CFrame
	return cf * A(0, rad(90), 0)
end

-- a painted canvas on a SurfaceGui, composed from simple shapes
local function canvas(part: BasePart, paint: (Frame) -> ())
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 60
	g.LightInfluence = 1
	g.Parent = part
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BorderSizePixel = 0
	f.Parent = g
	paint(f)
end
local function blob(parent: Frame, color: Color3, x: number, y: number, w: number, h: number, round: boolean?)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(w, h)
	if round then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
	end
	f.Parent = parent
	return f
end
local function grad(f: Frame, a: Color3, b: Color3, rot: number)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(a, b)
	g.Rotation = rot
	g.Parent = f
end

local function painting(m: Model, b: CFrame, frameColor: Color3, frameMat: Enum.Material, thick: number, paint: (Frame) -> (), pw: number?, ph: number?): number
	-- leaning against the wall behind it, tilted back a touch
	local w, h = pw or 3.2, ph or 4.4
	local cf = b * CFrame.new(0, 0, -0.2) * A(rad(8), 0, 0) * CFrame.new(0, h / 2 + 0.05, 0)
	P(m, V(w - thick, h - thick, 0.06), cf, rgb(40, 36, 30), M.Fabric)
	local canvasPart = P(m, V(w - thick * 2, h - thick * 2, 0.04), cf * CFrame.new(0, 0, -0.04), C.Ivory, M.SmoothPlastic)
	canvas(canvasPart, paint)
	for _, s in { -1, 1 } do
		P(m, V(thick, h, 0.22), cf * CFrame.new(s * (w - thick) / 2, 0, -0.05), frameColor, frameMat)
		P(m, V(w, thick, 0.22), cf * CFrame.new(0, s * (h - thick) / 2, -0.05), frameColor, frameMat)
	end
	return h
end

local builders: { [string]: (Model, CFrame) -> number } = {}

---------------------------------------------------------------- tall pieces
builders.CrackedMirror = function(m, b)
	local wood = rgb(92, 70, 50)
	for _, x in { -1.45, 1.45 } do
		P(m, V(0.22, 6.4, 0.22), b * CFrame.new(x, 3.2, 0), wood, M.Wood)
		P(m, V(0.3, 0.2, 1.8), b * CFrame.new(x, 0.1, 0), wood, M.Wood)
	end
	local glassCf = b * CFrame.new(0, 3.6, 0) * A(rad(6), 0, 0)
	P(m, V(2.5, 5, 0.16), glassCf * CFrame.new(0, 0, 0.06), wood, M.Wood)
	P(m, V(2.3, 4.8, 0.06), glassCf * CFrame.new(0, 0, -0.04), rgb(160, 168, 170), M.Glass, { refl = 0.35, transp = 0.1 })
	for i, a in { 28, -52, 74 } do
		P(m, V(0.04, 1.6 + i * 0.4, 0.02), glassCf * CFrame.new(-0.3 + i * 0.2, 0.4 - i * 0.3, -0.09) * A(0, 0, rad(a)), rgb(40, 40, 42), M.SmoothPlastic, { shadow = false })
	end
	return 6.4
end

builders.Wardrobe = function(m, b)
	local walnut = rgb(84, 54, 34)
	P(m, V(3.8, 0.5, 2.1), b * CFrame.new(0, 0.25, 0), rgb(60, 38, 24), M.Wood)
	P(m, V(3.6, 7, 1.9), b * CFrame.new(0, 4, 0), walnut, M.Wood)
	P(m, V(4.1, 0.45, 2.25), b * CFrame.new(0, 7.7, 0), rgb(60, 38, 24), M.Wood)
	for _, x in { -0.88, 0.88 } do
		P(m, V(1.6, 6.2, 0.08), b * CFrame.new(x, 4, -0.97), rgb(98, 64, 40), M.Wood)
		P(m, V(1.2, 2.4, 0.06), b * CFrame.new(x, 5.2, -1.01), rgb(76, 48, 30), M.Wood)
		P(m, V(1.2, 2, 0.06), b * CFrame.new(x, 2.4, -1.01), rgb(76, 48, 30), M.Wood)
		P(m, V(0.16, 0.16, 0.16), b * CFrame.new(x * 0.18, 4.1, -1.06), C.Bronze, M.Metal, BALL)
	end
	return 7.9
end

builders.DecoMirror = function(m, b)
	local lacquer, chrome = rgb(20, 20, 22), rgb(196, 198, 202)
	P(m, V(3.6, 2.6, 1.5), b * CFrame.new(0, 1.5, 0), lacquer, M.SmoothPlastic, { refl = 0.12 })
	P(m, V(3.7, 0.1, 1.6), b * CFrame.new(0, 2.85, 0), chrome, M.Metal, { refl = 0.3 })
	for _, x in { -1.3, 1.3 } do
		P(m, V(0.5, 0.5, 0.2), b * CFrame.new(x, 1.5, -0.8), chrome, M.Metal, CYL)
	end
	P(m, V(3.7, 0.2, 1.6), b * CFrame.new(0, 0.1, 0), chrome, M.Metal, { refl = 0.3 })
	-- stepped mirror
	local mcf = b * CFrame.new(0, 2.9, 0.5)
	P(m, V(3, 4, 0.12), mcf * CFrame.new(0, 2, 0), rgb(200, 210, 214), M.Glass, { refl = 0.5, transp = 0.05 })
	P(m, V(2, 1, 0.12), mcf * CFrame.new(0, 4.5, 0), rgb(200, 210, 214), M.Glass, { refl = 0.5, transp = 0.05 })
	P(m, V(3.16, 0.1, 0.18), mcf * CFrame.new(0, 4, 0), chrome, M.Metal)
	P(m, V(2.16, 0.1, 0.18), mcf * CFrame.new(0, 5.05, 0), chrome, M.Metal)
	for _, x in { -1.55, 1.55 } do
		P(m, V(0.1, 4, 0.18), mcf * CFrame.new(x, 2, 0), chrome, M.Metal)
	end
	P(m, V(0.5, 0.5, 0.06), mcf * CFrame.new(0, 4.55, -0.08), C.Champagne, M.Metal, CYL)
	return 8
end

builders.GrandfatherClock = function(m, b)
	local wood, dark = rgb(98, 46, 30), rgb(66, 32, 22)
	P(m, V(2.2, 1.2, 1.5), b * CFrame.new(0, 0.6, 0), dark, M.Wood)
	P(m, V(1.7, 4.4, 1.2), b * CFrame.new(0, 3.4, 0), wood, M.Wood)
	P(m, V(2.3, 2.2, 1.5), b * CFrame.new(0, 6.7, 0), wood, M.Wood)
	P(m, V(2.5, 0.3, 1.7), b * CFrame.new(0, 7.95, 0), dark, M.Wood)
	P(m, V(1, 0.5, 0.2), b * CFrame.new(0, 8.3, 0), C.Champagne, M.Metal)
	-- face
	local face = b * CFrame.new(0, 6.7, -0.76)
	P(m, V(0.06, 1.55, 1.55), facing(face), C.Champagne, M.Metal, CYL)
	P(m, V(0.06, 1.35, 1.35), facing(face * CFrame.new(0, 0, -0.03)), C.Ivory, M.SmoothPlastic, CYL)
	P(m, V(0.06, 0.5, 0.04), face * CFrame.new(0.05, 0.18, -0.08) * A(0, 0, rad(-20)), C.NearBlack, M.Metal, { shadow = false })
	P(m, V(0.05, 0.6, 0.04), face * CFrame.new(-0.12, -0.06, -0.08) * A(0, 0, rad(-110)), C.NearBlack, M.Metal, { shadow = false })
	-- window with pendulum
	P(m, V(1.1, 3, 0.05), b * CFrame.new(0, 3.6, -0.62), rgb(170, 180, 180), M.Glass, { transp = 0.6, refl = 0.2 })
	P(m, V(0.06, 2.2, 0.06), b * CFrame.new(0, 4.1, -0.5), C.Champagne, M.Metal)
	P(m, V(0.08, 0.7, 0.7), facing(b * CFrame.new(0, 2.9, -0.5)), C.Champagne, M.Metal, CYL)
	return 8.5
end

---------------------------------------------------------------- chairs
local function chairFrame(m: Model, b: CFrame, seat: Color3, seatMat: Enum.Material, wood: Color3, backH: number)
	P(m, V(2.8, 0.7, 2.6), b * CFrame.new(0, 1.55, 0), seat, seatMat)
	P(m, V(2.8, backH, 0.5), b * CFrame.new(0, 1.9 + backH / 2, 1.1) * A(rad(8), 0, 0), seat, seatMat)
	for _, x in { -1.25, 1.25 } do
		for _, z in { -1.1, 1.1 } do
			P(m, V(0.25, 1.2, 0.25), b * CFrame.new(x, 0.6, z), wood, M.Wood)
		end
	end
end

builders.TatteredChair = function(m, b)
	local cloth = rgb(108, 104, 78)
	chairFrame(m, b, cloth, M.Fabric, rgb(70, 52, 38), 2.6)
	for _, x in { -1.45, 1.45 } do
		P(m, V(0.4, 0.9, 2.4), b * CFrame.new(x, 2.3, 0), cloth, M.Fabric)
	end
	for _, o in { V(-0.6, 1.95, -0.3), V(0.7, 3.2, 1.0), V(1.45, 2.8, -0.5) } do
		P(m, V(0.4, 0.4, 0.4), b * CFrame.new(o), rgb(220, 212, 190), M.Fabric, BALL)
	end
	return 4.6
end

builders.ClubChair = function(m, b)
	local leather = rgb(104, 42, 30)
	P(m, V(3.2, 1.4, 3), b * CFrame.new(0, 0.9, 0), leather, M.Leather)
	P(m, V(2.5, 0.5, 2.4), b * CFrame.new(0, 1.85, -0.2), rgb(118, 50, 36), M.Leather)
	P(m, V(3.2, 2.4, 0.8), b * CFrame.new(0, 2.1, 1.1), leather, M.Leather)
	for _, x in { -1.35, 1.35 } do
		P(m, V(0.7, 2, 3), b * CFrame.new(x, 1.2, 0), leather, M.Leather)
		for i = -3, 3 do
			P(m, V(0.09, 0.09, 0.09), b * CFrame.new(x + (if x < 0 then -0.36 else 0.36), 1.9, i * 0.4), C.Champagne, M.Metal, with(BALL, { shadow = false }))
		end
	end
	for _, x in { -1.4, 1.4 } do
		for _, z in { -1.3, 1.3 } do
			P(m, V(0.3, 0.2, 0.3), b * CFrame.new(x, 0.1, z), C.NearBlack, M.Wood)
		end
	end
	return 3.4
end

builders.Throne = function(m, b)
	local rose, gilt = rgb(86, 34, 26), C.Champagne
	chairFrame(m, b, rgb(34, 66, 52), M.Fabric, rose, 0.1)
	P(m, V(2.6, 4.6, 0.3), b * CFrame.new(0, 4.2, 1.2), rose, M.Wood)
	P(m, V(2, 3.4, 0.1), b * CFrame.new(0, 4, 1.03), rgb(34, 66, 52), M.Fabric)
	P(m, V(0.18, 1.6, 1.6), facing(b * CFrame.new(0, 6.6, 1.2)), gilt, M.Metal, CYL)
	for _, x in { -1.35, 1.35 } do
		P(m, V(0.3, 1.1, 2.3), b * CFrame.new(x, 2.4, -0.1), rose, M.Wood)
		P(m, V(0.36, 0.36, 0.36), b * CFrame.new(x, 2.95, -1.25), gilt, M.Metal, BALL)
		P(m, V(0.3, 0.3, 0.3), b * CFrame.new(x, 6.5, 1.2), gilt, M.Metal, BALL)
	end
	return 7
end

---------------------------------------------------------------- radios (base = top of the crate)
builders.ValveRadio = function(m, b)
	P(m, V(2, 1.5, 1.1), b * CFrame.new(0, 0.75, 0), rgb(96, 60, 36), M.Wood)
	P(m, V(1.1, 0.9, 0.05), b * CFrame.new(-0.3, 0.85, -0.56), rgb(170, 150, 110), M.Fabric)
	P(m, V(0.1, 0.45, 0.45), facing(b * CFrame.new(0.6, 0.85, -0.57)), C.Champagne, M.Metal, CYL)
	P(m, V(0.1, 0.25, 0.25), facing(b * CFrame.new(0.6, 0.35, -0.57)), C.NearBlack, M.Plastic, CYL)
	return 1.5
end

builders.CathedralRadio = function(m, b)
	local bake = rgb(58, 34, 22)
	P(m, V(1.6, 1.2, 1), b * CFrame.new(0, 0.6, 0), bake, M.SmoothPlastic, { refl = 0.15 })
	P(m, V(1, 1.6, 1.6), facing(b * CFrame.new(0, 1.2, 0)) * A(0, 0, 0), bake, M.SmoothPlastic, with(CYL, { refl = 0.15 }))
	P(m, V(1.6, 0.1, 1), b * CFrame.new(0, 0.05, 0), C.NearBlack, M.SmoothPlastic)
	P(m, V(1, 1, 0.04), b * CFrame.new(0, 1.15, -0.52), rgb(196, 176, 130), M.Fabric)
	for _, x in { -0.3, 0, 0.3 } do
		P(m, V(0.08, 1.05, 0.06), b * CFrame.new(x, 1.15, -0.55), C.Champagne, M.Metal, { shadow = false })
	end
	for _, x in { -0.45, 0, 0.45 } do
		P(m, V(0.12, 0.2, 0.2), facing(b * CFrame.new(x, 0.35, -0.55)), C.Ivory, M.SmoothPlastic, CYL)
	end
	return 2
end

builders.FieldRadio = function(m, b)
	local olive = rgb(78, 82, 56)
	P(m, V(2.2, 1.5, 1.2), b * CFrame.new(0, 0.75, 0), olive, M.Metal)
	P(m, V(2, 1.2, 0.05), b * CFrame.new(0, 0.8, -0.62), rgb(40, 42, 32), M.Metal)
	for i, x in { -0.65, 0, 0.65 } do
		P(m, V(0.1, 0.34, 0.34), facing(b * CFrame.new(x, 1.05, -0.66)), C.NearBlack, M.Plastic, CYL)
		P(m, V(0.06, 0.16, 0.16), facing(b * CFrame.new(x, 0.5, -0.66)), if i == 2 then C.Signal else C.Parchment, M.Neon, CYL)
	end
	P(m, V(1.2, 0.1, 0.12), b * CFrame.new(0, 1.6, 0), C.NearBlack, M.Metal)
	P(m, V(0.05, 2.6, 0.05), b * CFrame.new(0.9, 2.6, 0.4) * A(0, 0, rad(-8)), C.Steel, M.Metal)
	local plate = P(m, V(0.8, 0.22, 0.03), b * CFrame.new(-0.55, 0.28, -0.66), C.Parchment, M.SmoothPlastic)
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 100
	g.Parent = plate
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.FontFace = Palette.Fonts.Mono
	t.TextScaled = true
	t.Text = "WS No.19 MK III"
	t.TextColor3 = C.NearBlack
	t.Parent = g
	return 1.6
end

---------------------------------------------------------------- paintings
builders.PaintLandscape = function(m, b)
	return painting(m, b, rgb(176, 150, 96), M.SmoothPlastic, 0.18, function(f)
		grad(f, rgb(150, 170, 186), rgb(214, 206, 180), 90)
		blob(f, rgb(96, 122, 84), 0.3, 0.78, 1.2, 0.5, true)
		blob(f, rgb(78, 104, 70), 0.8, 0.85, 1.1, 0.45, true)
		blob(f, rgb(230, 220, 190), 0.75, 0.22, 0.14, 0.1, true)
	end)
end

builders.PaintHarbour = function(m, b)
	return painting(m, b, rgb(60, 44, 30), M.Wood, 0.3, function(f)
		grad(f, rgb(196, 188, 170), rgb(150, 156, 160), 90)
		blob(f, rgb(62, 86, 108), 0.5, 0.8, 1, 0.42)
		for i, x in { 0.22, 0.48, 0.74 } do
			blob(f, rgb(96, 64, 44), x, 0.6, 0.16, 0.05)
			blob(f, rgb(70, 50, 36), x, 0.46, 0.012, 0.24)
			blob(f, rgb(226, 216, 196), x + 0.04, 0.48, 0.08, 0.16 - i * 0.02)
		end
		blob(f, C.Ivory, 0.92, 0.94, 0.1, 0.02) -- signature
	end)
end

builders.PaintPortrait = function(m, b)
	return painting(m, b, C.Champagne, M.Metal, 0.38, function(f)
		grad(f, rgb(46, 40, 34), rgb(20, 18, 16), 90)
		blob(f, rgb(30, 30, 40), 0.5, 0.86, 0.75, 0.42, true)
		blob(f, rgb(220, 186, 156), 0.5, 0.45, 0.32, 0.3, true)
		blob(f, rgb(52, 36, 26), 0.5, 0.3, 0.38, 0.14, true)
		blob(f, rgb(236, 228, 212), 0.5, 0.67, 0.18, 0.04)
	end)
end

builders.PaintGarden = function(m, b)
	return painting(m, b, C.Champagne, M.Metal, 0.42, function(f)
		grad(f, rgb(150, 178, 196), rgb(98, 132, 92), 90)
		local r = Random.new(1874)
		local palette = { rgb(232, 168, 186), rgb(196, 120, 160), rgb(244, 220, 130), rgb(150, 190, 120), rgb(110, 150, 90), rgb(176, 160, 220), rgb(250, 246, 236) }
		for _ = 1, 90 do
			local y = r:NextNumber(0.3, 1)
			local s = r:NextNumber(0.03, 0.08)
			blob(f, palette[r:NextInteger(1, #palette)], r:NextNumber(0, 1), y, s, s * 0.75, true)
		end
		blob(f, rgb(250, 240, 210), 0.72, 0.16, 0.2, 0.12, true)
	end)
end

---------------------------------------------------------------- small finds (shown floating above the open container)
builders.Letters = function(m, b)
	for i = 0, 2 do
		P(m, V(1.1, 0.12, 0.75), b * CFrame.new(0, 0.06 + i * 0.13, 0) * A(0, rad(i * 9 - 9), 0), rgb(222 - i * 10, 208 - i * 10, 176), M.SmoothPlastic)
	end
	P(m, V(1.16, 0.06, 0.08), b * CFrame.new(0, 0.42, 0), rgb(150, 110, 70), M.Fabric)
	P(m, V(0.08, 0.06, 0.8), b * CFrame.new(0, 0.42, 0), rgb(150, 110, 70), M.Fabric)
	P(m, V(0.8, 0.04, 0.55), b * CFrame.new(0.5, 0.5, -0.3) * A(rad(-20), rad(25), 0), rgb(210, 190, 150), M.SmoothPlastic)
	return 0.7
end

builders.Cutlery = function(m, b)
	local wood = rgb(92, 58, 36)
	P(m, V(1.8, 0.45, 1.1), b * CFrame.new(0, 0.22, 0), wood, M.Wood)
	P(m, V(1.6, 0.06, 0.9), b * CFrame.new(0, 0.42, 0), rgb(110, 30, 34), M.Fabric)
	P(m, V(1.8, 1.1, 0.08), b * CFrame.new(0, 0.95, 0.55) * A(rad(15), 0, 0), wood, M.Wood)
	for i = -3, 3 do
		P(m, V(0.08, 0.05, 0.75), b * CFrame.new(i * 0.2, 0.48, 0), rgb(210, 212, 216), M.Metal, { refl = 0.35, shadow = false })
	end
	return 1.5
end

builders.PocketWatch = function(m, b)
	local gold = rgb(214, 172, 92)
	local cf = b * CFrame.new(0, 0.6, 0)
	P(m, V(0.18, 0.9, 0.9), facing(cf), gold, M.Metal, with(CYL, { refl = 0.25 }))
	P(m, V(0.04, 0.76, 0.76), facing(cf * CFrame.new(0, 0, -0.1)), C.Ivory, M.SmoothPlastic, CYL)
	P(m, V(0.02, 0.3, 0.02), cf * CFrame.new(0, 0.12, -0.13), C.NearBlack, M.Metal, { shadow = false })
	P(m, V(0.02, 0.22, 0.02), cf * CFrame.new(0.07, 0.03, -0.13) * A(0, 0, rad(-70)), C.NearBlack, M.Metal, { shadow = false })
	P(m, V(0.14, 0.14, 0.14), cf * CFrame.new(0, 0.52, 0), gold, M.Metal, CYL)
	for i = 1, 6 do
		local a = rad(i * 22)
		P(m, V(0.07, 0.07, 0.07), cf * CFrame.new(math.sin(a) * 0.5, 0.6 + math.cos(a) * 0.15 - i * 0.08, 0.1), gold, M.Metal, with(BALL, { shadow = false }))
	end
	return 1.1
end

builders.Brooch = function(m, b)
	local navy = rgb(26, 32, 62)
	P(m, V(1.1, 0.4, 0.8), b * CFrame.new(0, 0.2, 0), navy, M.Fabric)
	P(m, V(1.1, 0.7, 0.08), b * CFrame.new(0, 0.7, 0.4) * A(rad(20), 0, 0), navy, M.Fabric)
	local cf = b * CFrame.new(0, 0.47, -0.02) * A(rad(-60), 0, 0)
	P(m, V(0.06, 0.62, 0.62), up(cf), rgb(214, 172, 92), M.Metal, with(CYL, { refl = 0.3 }))
	P(m, V(0.34, 0.34, 0.34), cf * CFrame.new(0, 0.06, 0), rgb(30, 64, 170), M.Glass, with(BALL, { refl = 0.4, transp = 0.05 }))
	for i = 0, 7 do
		local a = rad(i * 45)
		P(m, V(0.08, 0.08, 0.08), cf * CFrame.new(math.sin(a) * 0.27, 0.04, math.cos(a) * 0.27), rgb(240, 244, 255), M.Glass, with(BALL, { refl = 0.5, shadow = false }))
	end
	return 1
end

builders.Receipt = function(m, b)
	P(m, V(0.6, 0.02, 0.8), b * CFrame.new(0, 0.05, 0) * A(0, rad(12), 0), rgb(222, 214, 190), M.SmoothPlastic)
	return 0.4
end

builders.CoinRoll = function(m, b)
	local silver = rgb(200, 202, 206)
	P(m, V(1.2, 0.42, 0.42), b * CFrame.new(0, 0.21, 0), rgb(120, 96, 64), M.SmoothPlastic, CYL)
	for i = 0, 4 do
		P(m, V(0.05, 0.4, 0.4), up(b * CFrame.new(-0.6 + i * 0.25, 0.03 + (i % 2) * 0.05, -0.5 + (i % 3) * 0.15)), silver, M.Metal, with(CYL, { refl = 0.3 }))
	end
	return 0.6
end

builders.Bonds = function(m, b)
	for i = 0, 5 do
		P(m, V(1.2, 0.05, 0.8), b * CFrame.new(0, 0.03 + i * 0.055, 0) * A(0, rad((i % 2) * 4), 0), rgb(196, 210, 180), M.SmoothPlastic)
	end
	P(m, V(1.24, 0.36, 0.1), b * CFrame.new(0, 0.18, 0), rgb(150, 34, 34), M.Fabric)
	P(m, V(0.3, 0.06, 0.3), b * CFrame.new(0.3, 0.36, -0.15), rgb(150, 34, 34), M.Plastic, CYL)
	return 0.6
end

builders.Diamond = function(m, b)
	P(m, V(0.9, 0.25, 0.9), b * CFrame.new(0, 0.12, 0), rgb(40, 24, 40), M.Fabric)
	local gem = P(m, V(0.55, 0.55, 0.55), b * CFrame.new(0, 0.7, 0) * A(rad(45), 0, rad(45)), rgb(220, 236, 255), M.Glass, { refl = 0.6, transp = 0.1 })
	local l = Instance.new("PointLight")
	l.Color = rgb(220, 236, 255)
	l.Brightness = 2
	l.Range = 6
	l.Parent = gem
	return 1.1
end

---------------------------------------------------------------- v2 storage-unit finds (bright, toy-like)
-- a straight tube between two points given in the base's local space
local function rod(m: Model, b: CFrame, a: Vector3, z: Vector3, thick: number, color: Color3, mat: Enum.Material): BasePart
	local dir = z - a
	local upv = if math.abs(dir.Unit.Y) > 0.99 then Vector3.zAxis else Vector3.yAxis
	local cf = CFrame.lookAt((a + z) / 2, z, upv)
	return P(m, V(thick, thick, dir.Magnitude), b * cf, color, mat)
end

builders.OldTV = function(m, b)
	local wood, bezel = rgb(214, 128, 64), rgb(70, 66, 80)
	P(m, V(2.8, 2.2, 2), b * CFrame.new(0, 1.3, 0), wood, M.Wood)
	for _, x in { -1.1, 1.1 } do
		P(m, V(0.2, 0.25, 0.2), b * CFrame.new(x, 0.12, -0.7), rgb(60, 50, 44), M.Wood)
		P(m, V(0.2, 0.25, 0.2), b * CFrame.new(x, 0.12, 0.7), rgb(60, 50, 44), M.Wood)
	end
	P(m, V(1.9, 1.6, 0.1), b * CFrame.new(-0.3, 1.3, -1.0), bezel, M.SmoothPlastic)
	P(m, V(1.6, 1.3, 0.08), b * CFrame.new(-0.3, 1.3, -1.06), rgb(110, 220, 235), M.SmoothPlastic, { refl = 0.25 })
	for i, y in { 1.7, 1.2 } do
		P(m, V(0.12, 0.3, 0.3), facing(b * CFrame.new(1.05, y, -1.04)), if i == 1 then C.Ivory else rgb(255, 196, 40), M.SmoothPlastic, CYL)
	end
	rod(m, b, V(0, 2.4, 0.2), V(-0.7, 3.5, 0.4), 0.06, rgb(200, 202, 210), M.Metal)
	rod(m, b, V(0, 2.4, 0.2), V(0.7, 3.5, 0.4), 0.06, rgb(200, 202, 210), M.Metal)
	P(m, V(0.5, 0.2, 0.4), b * CFrame.new(0, 2.5, 0.2), bezel, M.SmoothPlastic)
	return 3.5
end

builders.Toolbox = function(m, b)
	local red = rgb(232, 56, 48)
	P(m, V(2.4, 0.9, 1.1), b * CFrame.new(0, 0.45, 0), red, M.Metal)
	P(m, V(2.45, 0.2, 1.15), b * CFrame.new(0, 1.0, 0), rgb(250, 84, 70), M.Metal)
	for _, x in { -0.5, 0.5 } do
		P(m, V(0.12, 0.4, 0.12), b * CFrame.new(x, 1.3, 0), rgb(40, 40, 48), M.Plastic)
	end
	P(m, V(1.12, 0.14, 0.18), b * CFrame.new(0, 1.5, 0), rgb(40, 40, 48), M.Plastic)
	for _, x in { -0.9, 0.9 } do
		P(m, V(0.24, 0.24, 0.06), b * CFrame.new(x, 0.9, -0.58), rgb(220, 222, 228), M.Metal, { refl = 0.3 })
	end
	P(m, V(0.9, 0.12, 0.12), b * CFrame.new(0.4, 1.17, 0.2) * A(0, rad(20), 0), rgb(255, 200, 30), M.Plastic) -- screwdriver poking out
	return 1.6
end

builders.Bicycle = function(m, b)
	local teal, tyre, chrome = rgb(30, 200, 190), rgb(40, 40, 46), rgb(220, 222, 228)
	for _, x in { -1.6, 1.6 } do
		P(m, V(0.22, 2.3, 2.3), facing(b * CFrame.new(x, 1.15, 0)), tyre, M.Rubber, CYL)
		P(m, V(0.24, 1.8, 1.8), facing(b * CFrame.new(x, 1.15, 0)), rgb(245, 245, 250), M.SmoothPlastic, CYL)
		P(m, V(0.3, 0.3, 0.3), facing(b * CFrame.new(x, 1.15, 0)), chrome, M.Metal, CYL)
	end
	local hub, crank, seatT, head = V(-1.6, 1.15, 0), V(0, 1.1, 0), V(-0.55, 2.5, 0), V(1.15, 2.6, 0)
	rod(m, b, crank, seatT, 0.16, teal, M.SmoothPlastic)
	rod(m, b, seatT, head, 0.16, teal, M.SmoothPlastic)
	rod(m, b, crank, head, 0.16, teal, M.SmoothPlastic)
	rod(m, b, hub, seatT, 0.12, teal, M.SmoothPlastic)
	rod(m, b, hub, crank, 0.12, teal, M.SmoothPlastic)
	rod(m, b, head, V(1.6, 1.15, 0), 0.14, chrome, M.Metal)
	rod(m, b, seatT, V(-0.65, 2.9, 0), 0.1, chrome, M.Metal)
	P(m, V(0.9, 0.18, 0.4), b * CFrame.new(-0.7, 2.98, 0), rgb(255, 92, 140), M.Leather)
	rod(m, b, head, V(1.05, 3.1, 0), 0.1, chrome, M.Metal)
	P(m, V(0.12, 0.12, 1.3), b * CFrame.new(1.05, 3.1, 0), chrome, M.Metal)
	P(m, V(0.4, 0.4, 0.4), facing(b * CFrame.new(0, 1.1, -0.12)), rgb(80, 80, 90), M.Metal, CYL)
	return 3.2
end

builders.Guitar = function(m, b)
	local body, dark = rgb(244, 150, 40), rgb(110, 60, 30)
	local cf = b * CFrame.new(0, 0, 0.3) * A(rad(10), 0, 0)
	P(m, V(0.4, 1.7, 1.7), facing(cf * CFrame.new(0, 0.95, 0)), body, M.Wood, CYL)
	P(m, V(0.4, 1.3, 1.3), facing(cf * CFrame.new(0, 2.0, 0)), body, M.Wood, CYL)
	P(m, V(0.04, 0.5, 0.5), facing(cf * CFrame.new(0, 1.6, -0.21)), rgb(40, 30, 26), M.SmoothPlastic, CYL)
	P(m, V(0.6, 0.12, 0.06), cf * CFrame.new(0, 0.7, -0.22), dark, M.Wood)
	P(m, V(0.26, 2.2, 0.14), cf * CFrame.new(0, 3.6, -0.06), dark, M.Wood)
	P(m, V(0.4, 0.6, 0.16), cf * CFrame.new(0, 4.9, -0.06), rgb(60, 36, 24), M.Wood)
	for _, x in { -0.06, 0.06 } do
		P(m, V(0.02, 3.4, 0.02), cf * CFrame.new(x, 2.8, -0.16), rgb(230, 230, 230), M.Metal, { shadow = false })
	end
	return 5.2
end

builders.GameConsole = function(m, b)
	P(m, V(1.8, 0.45, 1.3), b * CFrame.new(0, 0.22, 0.2), rgb(220, 222, 234), M.SmoothPlastic)
	P(m, V(1.82, 0.08, 1.32), b * CFrame.new(0, 0.3, 0.2), rgb(130, 90, 255), M.SmoothPlastic)
	P(m, V(0.5, 0.06, 0.1), b * CFrame.new(-0.4, 0.3, -0.46), rgb(60, 60, 70), M.SmoothPlastic)
	-- controller in front
	local pad = b * CFrame.new(0, 0.12, -0.9) * A(0, rad(-12), 0)
	P(m, V(0.9, 0.22, 0.45), pad, rgb(70, 70, 86), M.SmoothPlastic)
	for _, x in { -0.45, 0.45 } do
		P(m, V(0.4, 0.4, 0.4), pad * CFrame.new(x, 0, 0.08), rgb(70, 70, 86), M.SmoothPlastic, BALL)
	end
	for i, c in { rgb(255, 70, 70), rgb(60, 160, 255), rgb(255, 210, 40), rgb(60, 210, 110) } do
		local a = rad(i * 90)
		P(m, V(0.1, 0.1, 0.1), pad * CFrame.new(0.4 + math.cos(a) * 0.1, 0.13, math.sin(a) * 0.1), c, M.SmoothPlastic, with(BALL, { shadow = false }))
	end
	P(m, V(0.2, 0.06, 0.2), pad * CFrame.new(-0.4, 0.12, 0), rgb(30, 30, 36), M.SmoothPlastic)
	return 0.6
end

builders.RecordPlayer = function(m, b)
	local teal = rgb(60, 190, 180)
	P(m, V(2.2, 0.6, 1.8), b * CFrame.new(0, 0.3, 0), teal, M.Leather)
	P(m, V(2.1, 0.05, 1.7), b * CFrame.new(0, 0.62, 0), rgb(245, 240, 228), M.SmoothPlastic)
	P(m, V(0.06, 1.4, 1.4), up(b * CFrame.new(-0.25, 0.68, 0)), rgb(28, 28, 32), M.SmoothPlastic, with(CYL, { refl = 0.15 }))
	P(m, V(0.08, 0.45, 0.45), up(b * CFrame.new(-0.25, 0.69, 0)), rgb(240, 70, 80), M.SmoothPlastic, CYL)
	rod(m, b, V(0.85, 0.75, 0.6), V(0.1, 0.75, -0.2), 0.06, rgb(220, 222, 228), M.Metal)
	P(m, V(0.2, 0.2, 0.2), b * CFrame.new(0.85, 0.72, 0.6), rgb(220, 222, 228), M.Metal, CYL)
	P(m, V(2.2, 1.7, 0.1), b * CFrame.new(0, 1.35, 0.9) * A(rad(-15), 0, 0), teal, M.Leather) -- open lid
	return 2.2
end

builders.Sneakers = function(m, b)
	for i, x in { -0.45, 0.45 } do
		local cf = b * CFrame.new(x, 0, 0) * A(0, rad(if i == 1 then 8 else -8), 0)
		local col = if i == 1 then rgb(255, 80, 150) else rgb(60, 170, 255)
		P(m, V(0.62, 0.18, 1.5), cf * CFrame.new(0, 0.09, 0), C.White, M.SmoothPlastic)
		P(m, V(0.56, 0.5, 1.0), cf * CFrame.new(0, 0.43, 0.2), col, M.Fabric)
		P(m, V(0.56, 0.32, 0.5), cf * CFrame.new(0, 0.34, -0.45), col, M.Fabric)
		P(m, V(0.3, 0.06, 0.5), cf * CFrame.new(0, 0.62, -0.15) * A(rad(-20), 0, 0), C.White, M.Fabric)
		P(m, V(0.58, 0.08, 0.2), cf * CFrame.new(0, 0.42, 0.55), rgb(255, 220, 40), M.SmoothPlastic)
	end
	return 0.8
end

builders.ComicBox = function(m, b)
	local box = rgb(250, 248, 240)
	P(m, V(1.4, 0.1, 2), b * CFrame.new(0, 0.05, 0), box, M.Cardboard)
	for _, x in { -0.66, 0.66 } do
		P(m, V(0.08, 1, 2), b * CFrame.new(x, 0.5, 0), box, M.Cardboard)
	end
	for _, z in { -0.96, 0.96 } do
		P(m, V(1.4, 1, 0.08), b * CFrame.new(0, 0.5, z), box, M.Cardboard)
	end
	local cols = { rgb(255, 70, 60), rgb(60, 150, 255), rgb(255, 200, 40), rgb(70, 200, 110), rgb(180, 90, 255) }
	for i = 1, 5 do
		P(m, V(1.16, 1.35, 0.05), b * CFrame.new(0, 0.75, -0.7 + i * 0.28) * A(rad(-6 + i * 2), 0, 0), cols[i], M.SmoothPlastic)
	end
	-- the star issue, held up front
	local cover = P(m, V(1.16, 1.5, 0.04), b * CFrame.new(0, 1.3, -1.1) * A(rad(12), 0, 0), C.White, M.SmoothPlastic)
	canvas(cover, function(f)
		grad(f, rgb(255, 230, 60), rgb(255, 160, 40), 90)
		blob(f, rgb(240, 60, 60), 0.5, 0.15, 0.9, 0.18)
		blob(f, rgb(60, 140, 255), 0.5, 0.62, 0.45, 0.5, true)
		blob(f, C.White, 0.72, 0.4, 0.22, 0.12, true)
	end)
	return 2
end

builders.Trophy = function(m, b)
	local gold = rgb(255, 196, 40)
	P(m, V(1.1, 0.45, 1.1), b * CFrame.new(0, 0.22, 0), rgb(110, 70, 40), M.Wood)
	P(m, V(0.9, 0.1, 0.06), b * CFrame.new(0, 0.25, -0.56), rgb(230, 230, 236), M.Metal)
	P(m, V(0.2, 0.7, 0.7), up(b * CFrame.new(0, 0.55, 0)), gold, M.Metal, with(CYL, { refl = 0.3 }))
	P(m, V(0.7, 0.22, 0.22), up(b * CFrame.new(0, 1.0, 0)), gold, M.Metal, with(CYL, { refl = 0.3 }))
	P(m, V(1.0, 1.2, 1.2), up(b * CFrame.new(0, 1.8, 0)), gold, M.Metal, with(CYL, { refl = 0.3 }))
	P(m, V(0.05, 1.1, 1.1), up(b * CFrame.new(0, 2.31, 0)), rgb(200, 140, 20), M.Metal, CYL)
	for _, x in { -0.75, 0.75 } do
		P(m, V(0.12, 0.6, 0.6), facing(b * CFrame.new(x, 1.9, 0)), gold, M.Metal, CYL)
		P(m, V(0.14, 0.42, 0.42), facing(b * CFrame.new(x, 1.9, 0)), rgb(255, 230, 150), M.Metal, CYL)
	end
	return 2.45
end

builders.GardenGnome = function(m, b)
	P(m, V(0.4, 0.3, 0.5), b * CFrame.new(-0.22, 0.15, -0.05), rgb(110, 70, 40), M.SmoothPlastic)
	P(m, V(0.4, 0.3, 0.5), b * CFrame.new(0.22, 0.15, -0.05), rgb(110, 70, 40), M.SmoothPlastic)
	P(m, V(1.0, 1.1, 1.1), up(b * CFrame.new(0, 0.85, 0)), rgb(60, 130, 255), M.SmoothPlastic, CYL)
	P(m, V(0.9, 0.9, 0.9), b * CFrame.new(0, 1.75, 0), rgb(255, 210, 180), M.SmoothPlastic, BALL)
	P(m, V(0.8, 0.8, 0.8), b * CFrame.new(0, 1.45, -0.25), C.White, M.SmoothPlastic, BALL)
	P(m, V(0.24, 0.24, 0.24), b * CFrame.new(0, 1.8, -0.45), rgb(255, 150, 140), M.SmoothPlastic, BALL)
	for i, s in { 1.0, 0.75, 0.5, 0.28 } do
		P(m, V(0.32, s, s), up(b * CFrame.new(0, 2.05 + i * 0.3, 0.05 * i)), rgb(240, 50, 50), M.SmoothPlastic, CYL)
	end
	P(m, V(0.2, 0.2, 0.2), b * CFrame.new(0, 3.35, 0.25), rgb(240, 50, 50), M.SmoothPlastic, BALL)
	return 3.4
end

builders.Lamp = function(m, b)
	P(m, V(0.15, 1.1, 1.1), up(b * CFrame.new(0, 0.08, 0)), rgb(70, 190, 170), M.SmoothPlastic, CYL)
	P(m, V(2.4, 0.12, 0.12), up(b * CFrame.new(0, 1.3, 0)), rgb(230, 230, 236), M.Metal, CYL)
	P(m, V(1.1, 1.6, 1.6), up(b * CFrame.new(0, 2.9, 0)), rgb(255, 226, 120), M.Fabric, CYL)
	P(m, V(0.12, 1.64, 1.64), up(b * CFrame.new(0, 2.4, 0)), rgb(255, 120, 90), M.Fabric, CYL)
	P(m, V(0.4, 0.4, 0.4), b * CFrame.new(0, 2.6, 0), rgb(255, 250, 220), M.Neon, BALL)
	return 3.5
end

builders.ArcadeCabinet = function(m, b)
	local purple, dark = rgb(130, 70, 230), rgb(60, 30, 120)
	for _, x in { -1.15, 1.15 } do
		P(m, V(0.2, 6, 2.2), b * CFrame.new(x, 3, 0), purple, M.SmoothPlastic)
	end
	P(m, V(2.1, 6, 0.2), b * CFrame.new(0, 3, 1), dark, M.SmoothPlastic)
	P(m, V(2.1, 3, 0.2), b * CFrame.new(0, 1.5, -1), purple, M.SmoothPlastic)
	P(m, V(2.1, 0.3, 1), b * CFrame.new(0, 3.2, -0.9) * A(rad(-12), 0, 0), rgb(40, 40, 52), M.SmoothPlastic) -- control deck
	P(m, V(0.1, 0.5, 0.1), b * CFrame.new(-0.5, 3.55, -0.95), rgb(30, 30, 30), M.Plastic)
	P(m, V(0.3, 0.3, 0.3), b * CFrame.new(-0.5, 3.8, -0.95), rgb(255, 60, 60), M.SmoothPlastic, BALL)
	for i, c in { rgb(255, 210, 40), rgb(60, 160, 255), rgb(60, 220, 120) } do
		P(m, V(0.08, 0.22, 0.22), up(b * CFrame.new(0.1 + i * 0.28, 3.42, -0.95)), c, M.SmoothPlastic, CYL)
	end
	local screen = P(m, V(1.8, 1.5, 0.1), b * CFrame.new(0, 4.4, -0.55) * A(rad(-10), 0, 0), C.NearBlack, M.SmoothPlastic)
	canvas(screen, function(f)
		f.BackgroundColor3 = rgb(16, 18, 40)
		blob(f, rgb(120, 255, 120), 0.3, 0.35, 0.14, 0.12)
		blob(f, rgb(120, 255, 120), 0.55, 0.35, 0.14, 0.12)
		blob(f, rgb(255, 90, 200), 0.75, 0.3, 0.12, 0.1)
		blob(f, rgb(80, 200, 255), 0.5, 0.85, 0.2, 0.08)
	end)
	P(m, V(2.1, 0.9, 0.3), b * CFrame.new(0, 5.65, -0.95), rgb(255, 90, 190), M.Neon)
	P(m, V(2.5, 0.2, 2.3), b * CFrame.new(0, 6.1, 0), purple, M.SmoothPlastic)
	return 6.2
end

builders.Jukebox = function(m, b)
	local red, chrome = rgb(240, 70, 60), rgb(225, 228, 234)
	P(m, V(2.6, 3.6, 1.6), b * CFrame.new(0, 1.8, 0), red, M.SmoothPlastic, { refl = 0.1 })
	P(m, V(1.6, 2.6, 2.6), facing(b * CFrame.new(0, 3.6, 0)) * A(0, 0, 0), red, M.SmoothPlastic, CYL)
	P(m, V(0.1, 2.0, 2.0), facing(b * CFrame.new(0, 3.6, -0.82)), rgb(255, 230, 140), M.Neon, CYL)
	P(m, V(0.1, 1.6, 1.6), facing(b * CFrame.new(0, 3.6, -0.86)), rgb(255, 120, 200), M.SmoothPlastic, CYL)
	for i, c in { rgb(255, 220, 60), rgb(80, 220, 255), rgb(255, 120, 200) } do
		P(m, V(0.18, 3.2, 0.1), b * CFrame.new(-1.0 + (i - 1) * 1.0, 1.8, -0.82), c, M.Neon)
	end
	P(m, V(1.8, 1.0, 0.08), b * CFrame.new(0, 0.9, -0.82), rgb(60, 40, 40), M.Fabric)
	P(m, V(2.7, 0.15, 1.7), b * CFrame.new(0, 0.07, 0), chrome, M.Metal, { refl = 0.3 })
	P(m, V(1.8, 0.4, 0.1), b * CFrame.new(0, 2.6, -0.84), chrome, M.Metal, { refl = 0.3 })
	return 4.9
end

builders.GoldWatch = function(m, b)
	local gold = rgb(255, 198, 60)
	P(m, V(0.9, 0.12, 0.9), b * CFrame.new(0, 0.06, 0), rgb(40, 40, 80), M.Fabric) -- velvet pad
	local cf = b * CFrame.new(0, 0.55, 0) * A(rad(-20), 0, 0)
	P(m, V(0.45, 1.3, 0.1), cf, gold, M.Metal, { refl = 0.35 })
	P(m, V(0.14, 0.72, 0.72), facing(cf * CFrame.new(0, 0, -0.04)), gold, M.Metal, with(CYL, { refl = 0.35 }))
	P(m, V(0.04, 0.58, 0.58), facing(cf * CFrame.new(0, 0, -0.12)), C.White, M.SmoothPlastic, CYL)
	P(m, V(0.03, 0.22, 0.02), cf * CFrame.new(0, 0.1, -0.15), rgb(30, 30, 40), M.Metal, { shadow = false })
	P(m, V(0.03, 0.16, 0.02), cf * CFrame.new(0.06, 0, -0.15) * A(0, 0, rad(-80)), rgb(30, 30, 40), M.Metal, { shadow = false })
	P(m, V(0.12, 0.12, 0.12), cf * CFrame.new(0.4, 0, 0), gold, M.Metal, CYL)
	return 1.2
end

builders.CashStack = function(m, b)
	local green, band = rgb(110, 200, 110), rgb(250, 250, 240)
	local spots = { V(-0.4, 0, 0), V(0.4, 0, 0.05), V(0, 0, -0.3), V(-0.35, 0.3, -0.05), V(0.35, 0.3, -0.1), V(0, 0.6, 0) }
	for i, o in spots do
		local cf = b * CFrame.new(o + V(0, 0.15, 0)) * A(0, rad((i * 37) % 30 - 15), 0)
		P(m, V(0.75, 0.3, 1.3), cf, green, M.SmoothPlastic)
		P(m, V(0.77, 0.32, 0.22), cf, band, M.SmoothPlastic)
	end
	P(m, V(0.72, 0.03, 1.26), b * CFrame.new(0.2, 0.95, -0.2) * A(rad(10), rad(30), rad(8)), rgb(140, 220, 140), M.SmoothPlastic)
	return 1
end

builders.GoldBars = function(m, b)
	local gold = rgb(255, 200, 50)
	local layers = { { -0.6, 0, 0.6 }, { -0.3, 0.3 }, { 0 } }
	for row, xs in layers do
		for _, x in xs do
			P(m, V(0.55, 0.32, 1.2), b * CFrame.new(x, 0.16 + (row - 1) * 0.32, 0), gold, M.Metal, { refl = 0.4 })
			P(m, V(0.4, 0.02, 0.7), b * CFrame.new(x, 0.33 + (row - 1) * 0.32, 0), rgb(255, 230, 140), M.Metal, { shadow = false })
		end
	end
	return 1
end

builders.SignedBaseball = function(m, b)
	P(m, V(1, 0.3, 1), b * CFrame.new(0, 0.15, 0), rgb(110, 70, 40), M.Wood)
	P(m, V(0.4, 0.12, 0.4), up(b * CFrame.new(0, 0.36, 0)), rgb(255, 200, 40), M.Metal, CYL)
	local ball = b * CFrame.new(0, 0.75, 0)
	P(m, V(0.66, 0.66, 0.66), ball, rgb(252, 250, 244), M.SmoothPlastic, BALL)
	for _, s in { -1, 1 } do
		for i = -2, 2 do
			P(m, V(0.06, 0.04, 0.06), ball * A(0, rad(s * 50), rad(i * 22)) * CFrame.new(0, 0.33, 0), rgb(230, 40, 40), M.SmoothPlastic, { shadow = false })
		end
	end
	P(m, V(0.3, 0.03, 0.02), ball * CFrame.new(0, 0.05, -0.33) * A(0, 0, rad(15)), rgb(40, 60, 160), M.SmoothPlastic, { shadow = false })
	P(m, V(1, 1, 1), b * CFrame.new(0, 0.8, 0), rgb(220, 240, 255), M.Glass, { transp = 0.8, shadow = false })
	return 1.3
end

builders.RetroComputer = function(m, b)
	local beige = rgb(236, 226, 196)
	P(m, V(2.2, 0.5, 1.6), b * CFrame.new(0, 0.25, 0.2), beige, M.SmoothPlastic)
	P(m, V(0.8, 0.06, 0.04), b * CFrame.new(0.5, 0.3, -0.62), rgb(60, 60, 70), M.SmoothPlastic)
	P(m, V(1.7, 1.5, 1.4), b * CFrame.new(0, 1.25, 0.3), beige, M.SmoothPlastic)
	P(m, V(1.3, 1.05, 0.06), b * CFrame.new(0, 1.3, -0.42), rgb(50, 54, 60), M.SmoothPlastic)
	local screen = P(m, V(1.15, 0.9, 0.04), b * CFrame.new(0, 1.3, -0.46), rgb(20, 60, 30), M.SmoothPlastic)
	canvas(screen, function(f)
		f.BackgroundColor3 = rgb(18, 50, 28)
		for i = 0, 3 do
			blob(f, rgb(90, 255, 120), 0.12 + (i % 2) * 0.15, 0.18 + i * 0.18, 0.06, 0.08)
			blob(f, rgb(90, 255, 120), 0.45, 0.18 + i * 0.18, 0.5 - i * 0.08, 0.06)
		end
	end)
	P(m, V(2, 0.14, 0.7), b * CFrame.new(0, 0.07, -1.05) * A(rad(4), 0, 0), beige, M.SmoothPlastic)
	for r = 0, 2 do
		P(m, V(1.8, 0.05, 0.16), b * CFrame.new(0, 0.16, -1.25 + r * 0.2), rgb(150, 140, 120), M.SmoothPlastic, { shadow = false })
	end
	P(m, V(0.2, 0.06, 0.08), b * CFrame.new(0.8, 1.9, -0.36), rgb(255, 70, 70), M.Neon)
	return 2
end

builders.Skateboard = function(m, b)
	local cf = b * CFrame.new(0, 0.55, 0) * A(rad(-28), 0, 0)
	local deck = rgb(255, 80, 160)
	P(m, V(2.6, 0.12, 0.9), cf, deck, M.Wood)
	for _, x in { -1.3, 1.3 } do
		P(m, V(0.12, 0.9, 0.9), up(cf * CFrame.new(x, 0, 0)), deck, M.Wood, CYL)
	end
	P(m, V(2.2, 0.02, 0.3), cf * CFrame.new(0, 0.07, 0), rgb(255, 220, 60), M.SmoothPlastic, { shadow = false })
	P(m, V(0.4, 0.02, 0.6), cf * CFrame.new(0, 0.07, 0), rgb(60, 190, 255), M.SmoothPlastic, { shadow = false })
	for _, x in { -0.95, 0.95 } do
		P(m, V(0.2, 0.14, 0.7), cf * CFrame.new(x, -0.13, 0), rgb(200, 204, 212), M.Metal)
		for _, z in { -0.36, 0.36 } do
			P(m, V(0.26, 0.3, 0.3), facing(cf * CFrame.new(x, -0.26, z)), rgb(255, 230, 60), M.SmoothPlastic, CYL)
		end
	end
	return 1.3
end

builders.TeddyBear = function(m, b)
	local fur, tan = rgb(196, 130, 70), rgb(240, 200, 150)
	P(m, V(1.4, 1.4, 1.4), b * CFrame.new(0, 0.85, 0.05), fur, M.Fabric, BALL)
	P(m, V(0.9, 0.9, 0.9), b * CFrame.new(0, 0.8, -0.4), tan, M.Fabric, BALL)
	P(m, V(1.1, 1.1, 1.1), b * CFrame.new(0, 2.0, 0), fur, M.Fabric, BALL)
	P(m, V(0.5, 0.5, 0.5), b * CFrame.new(0, 1.9, -0.45), tan, M.Fabric, BALL)
	P(m, V(0.16, 0.16, 0.16), b * CFrame.new(0, 2.0, -0.7), rgb(40, 30, 30), M.SmoothPlastic, BALL)
	for _, x in { -0.45, 0.45 } do
		P(m, V(0.42, 0.42, 0.42), b * CFrame.new(x, 2.5, 0.05), fur, M.Fabric, BALL)
		P(m, V(0.13, 0.13, 0.13), b * CFrame.new(x * 0.45, 2.2, -0.5), rgb(30, 30, 30), M.SmoothPlastic, BALL)
		P(m, V(0.55, 0.55, 0.55), b * CFrame.new(x * 1.45, 1.1, -0.15), fur, M.Fabric, BALL)
		P(m, V(0.6, 0.6, 0.6), b * CFrame.new(x * 1.1, 0.3, -0.35), fur, M.Fabric, BALL)
	end
	P(m, V(0.5, 0.3, 0.2), b * CFrame.new(0, 1.5, -0.5), rgb(240, 60, 90), M.Fabric) -- bow
	return 2.8
end

builders.Vase = function(m, b)
	local porcelain, blue = rgb(248, 248, 252), rgb(40, 90, 210)
	P(m, V(0.2, 0.8, 0.8), up(b * CFrame.new(0, 0.1, 0)), blue, M.SmoothPlastic, CYL)
	P(m, V(1.5, 1.5, 1.5), b * CFrame.new(0, 0.95, 0), porcelain, M.SmoothPlastic, with(BALL, { refl = 0.1 }))
	P(m, V(0.22, 1.54, 1.54), up(b * CFrame.new(0, 0.95, 0)), blue, M.SmoothPlastic, CYL)
	P(m, V(0.1, 1.4, 1.4), up(b * CFrame.new(0, 1.3, 0)), blue, M.SmoothPlastic, CYL)
	P(m, V(0.8, 0.6, 0.6), up(b * CFrame.new(0, 1.95, 0)), porcelain, M.SmoothPlastic, CYL)
	P(m, V(0.18, 0.85, 0.85), up(b * CFrame.new(0, 2.38, 0)), porcelain, M.SmoothPlastic, CYL)
	P(m, V(0.06, 0.88, 0.88), up(b * CFrame.new(0, 2.46, 0)), blue, M.SmoothPlastic, CYL)
	return 2.5
end

builders.Typewriter = function(m, b)
	local mint, cream = rgb(110, 200, 180), rgb(250, 244, 226)
	P(m, V(2, 0.5, 1.4), b * CFrame.new(0, 0.25, 0.1), mint, M.Metal)
	P(m, V(2, 0.3, 0.8), b * CFrame.new(0, 0.55, 0.35), mint, M.Metal)
	P(m, V(2.4, 0.35, 0.35), b * CFrame.new(0, 0.85, 0.5), rgb(40, 40, 46), M.Rubber, CYL)
	for _, x in { -1.25, 1.25 } do
		P(m, V(0.12, 0.45, 0.45), b * CFrame.new(x, 0.85, 0.5), cream, M.Metal, CYL)
	end
	P(m, V(1.4, 1.2, 0.03), b * CFrame.new(0, 1.45, 0.55) * A(rad(10), 0, 0), C.White, M.SmoothPlastic)
	rod(m, b, V(-1.25, 0.95, 0.5), V(-1.55, 1.25, 0.2), 0.08, rgb(220, 222, 228), M.Metal)
	for r = 0, 2 do
		for k = 0, 5 do
			P(m, V(0.08, 0.16, 0.16), up(b * CFrame.new(-0.75 + k * 0.3 + r * 0.08, 0.52 + r * 0.06, -0.45 + r * 0.2)), cream, M.SmoothPlastic, with(CYL, { shadow = false }))
		end
	end
	P(m, V(1.2, 0.1, 0.14), b * CFrame.new(0, 0.48, -0.62), cream, M.SmoothPlastic, { shadow = false })
	return 2.1
end

---------------------------------------------------------------- v4 collectibles (Collection Book)
local function glow(part: BasePart, color: Color3, range: number, bright: number?)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = bright or 2
	l.Parent = part
end

-- `count` parts round a circle in cf's XZ plane, each turned along the circle (tilt cf for an upright ring)
local function ring(m: Model, cf: CFrame, count: number, radius: number, size: Vector3, color: Color3, mat: Enum.Material, opt: { [string]: any }?)
	for i = 1, count do
		P(m, size, cf * A(0, rad(i * 360 / count), 0) * CFrame.new(0, 0, radius), color, mat, opt)
	end
end

local function label(part: BasePart, text: string, color: Color3, font: Font?)
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 100
	g.Parent = part
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.FontFace = font or Palette.Fonts.SansBold
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	t.Parent = g
end

local function duck(m: Model, b: CFrame, color: Color3, mat: Enum.Material, opt: { [string]: any }): number
	local ball = with(BALL, opt)
	P(m, V(1.1, 1.1, 1.1), b * CFrame.new(0, 0.55, 0.05), color, mat, ball)
	P(m, V(0.8, 0.8, 0.8), b * CFrame.new(0, 0.62, 0.42), color, mat, ball)
	P(m, V(0.3, 0.3, 0.3), b * CFrame.new(0, 0.98, 0.72), color, mat, ball)
	P(m, V(0.75, 0.75, 0.75), b * CFrame.new(0, 1.35, -0.25), color, mat, ball)
	P(m, V(0.4, 0.12, 0.36), b * CFrame.new(0, 1.28, -0.68), rgb(255, 140, 30), M.SmoothPlastic)
	P(m, V(0.36, 0.08, 0.3), b * CFrame.new(0, 1.19, -0.62), rgb(240, 110, 20), M.SmoothPlastic)
	for _, x in { -0.17, 0.17 } do
		P(m, V(0.12, 0.12, 0.12), b * CFrame.new(x, 1.47, -0.55), C.NearBlack, M.SmoothPlastic, BALL)
		P(m, V(0.12, 0.4, 0.6), b * CFrame.new(x * 3.4, 0.68, 0.08) * A(rad(-15), 0, 0), color, mat, opt)
	end
	return 1.75
end

-- a cardboard blister card with a clear bubble; returns the CFrame of the card's centre line
local function blister(m: Model, b: CFrame, h: number, a: Color3, z: Color3): CFrame
	local cf = b * CFrame.new(0, 0, 0.1) * A(rad(6), 0, 0)
	local card = P(m, V(1.3, h, 0.06), cf * CFrame.new(0, h / 2, 0), C.White, M.SmoothPlastic)
	canvas(card, function(f)
		grad(f, a, z, 90)
		blob(f, rgb(255, 230, 60), 0.5, 0.08, 0.86, 0.1)
		blob(f, C.White, 0.5, 0.55, 0.85, 0.72, true)
	end)
	P(m, V(0.3, 0.1, 0.07), cf * CFrame.new(0, h - 0.12, 0), C.NearBlack, M.SmoothPlastic) -- hang hole
	P(m, V(1.0, h - 0.45, 0.4), cf * CFrame.new(0, h / 2 - 0.08, -0.23), rgb(230, 240, 255), M.Glass, { transp = 0.7, refl = 0.3, shadow = false })
	return cf * CFrame.new(0, 0, -0.2)
end

---------------------------------------------------------------- v4 Common
builders.RubberDuck = function(m, b)
	return duck(m, b, rgb(255, 214, 40), M.SmoothPlastic, { refl = 0.1 })
end

builders.TrafficCone = function(m, b)
	local orange = rgb(255, 110, 20)
	P(m, V(1.4, 0.14, 1.4), b * CFrame.new(0, 0.07, 0), orange, M.Plastic)
	for i = 0, 7 do
		local d = 1.0 - i * 0.1
		local stripe = i == 3 or i == 5
		P(m, V(0.26, d, d), up(b * CFrame.new(0, 0.27 + i * 0.25, 0)), if stripe then C.White else orange, if stripe then M.SmoothPlastic else M.Plastic, with(CYL, { refl = if stripe then 0.3 else 0 }))
	end
	return 2.2
end

builders.LawnFlamingo = function(m, b)
	local pink, dark = rgb(255, 110, 170), rgb(30, 30, 34)
	rod(m, b, V(0, 0, 0), V(0, 1.65, 0.1), 0.07, dark, M.Metal)
	rod(m, b, V(0.05, 1.6, 0.1), V(0.12, 1.15, 0.4), 0.06, dark, M.Metal)
	P(m, V(1, 1, 1), b * CFrame.new(0, 1.95, 0.15), pink, M.SmoothPlastic, BALL)
	P(m, V(0.75, 0.75, 0.75), b * CFrame.new(0, 2.0, 0.6), pink, M.SmoothPlastic, BALL)
	P(m, V(0.3, 0.25, 0.5), b * CFrame.new(0, 2.15, 0.95) * A(rad(-30), 0, 0), rgb(240, 80, 150), M.SmoothPlastic)
	for _, x in { -0.45, 0.45 } do
		P(m, V(0.12, 0.5, 0.8), b * CFrame.new(x, 2.0, 0.35) * A(rad(-15), 0, 0), rgb(240, 90, 155), M.SmoothPlastic)
	end
	rod(m, b, V(0, 2.2, -0.2), V(0, 2.95, -0.12), 0.18, pink, M.SmoothPlastic)
	rod(m, b, V(0, 2.95, -0.12), V(0, 3.12, -0.35), 0.18, pink, M.SmoothPlastic)
	P(m, V(0.4, 0.4, 0.4), b * CFrame.new(0, 3.12, -0.42), pink, M.SmoothPlastic, BALL)
	rod(m, b, V(0, 3.08, -0.58), V(0, 2.9, -0.78), 0.12, dark, M.SmoothPlastic)
	P(m, V(0.13, 0.12, 0.1), b * CFrame.new(0, 3.05, -0.6), C.White, M.SmoothPlastic)
	for _, x in { -0.16, 0.16 } do
		P(m, V(0.07, 0.07, 0.07), b * CFrame.new(x, 3.2, -0.48), C.NearBlack, M.SmoothPlastic, BALL)
	end
	return 3.3
end

builders.Walkman = function(m, b)
	local blue, silver = rgb(40, 110, 220), rgb(200, 204, 212)
	local cf = b * CFrame.new(0, 0, 0.1) * A(rad(10), 0, 0)
	P(m, V(1.1, 1.5, 0.4), cf * CFrame.new(0, 0.75, 0), blue, M.SmoothPlastic)
	P(m, V(0.9, 0.6, 0.04), cf * CFrame.new(0, 0.9, -0.21), rgb(30, 30, 40), M.Glass, { transp = 0.2, refl = 0.3 })
	for _, x in { -0.22, 0.22 } do
		P(m, V(0.05, 0.24, 0.24), facing(cf * CFrame.new(x, 0.9, -0.21)), C.White, M.SmoothPlastic, CYL)
	end
	P(m, V(1.12, 0.12, 0.42), cf * CFrame.new(0, 0.3, 0), silver, M.Metal)
	for i = 0, 3 do
		P(m, V(0.18, 0.1, 0.25), cf * CFrame.new(-0.36 + i * 0.24, 1.55, 0), if i == 0 then C.Signal else silver, M.SmoothPlastic)
	end
	-- foam headphones behind
	local hp = b * CFrame.new(0, 0, 0.55)
	rod(m, hp, V(-0.72, 0.5, 0), V(-0.55, 1.6, 0), 0.08, silver, M.Metal)
	rod(m, hp, V(-0.55, 1.6, 0), V(0.55, 1.6, 0), 0.08, silver, M.Metal)
	rod(m, hp, V(0.55, 1.6, 0), V(0.72, 0.5, 0), 0.08, silver, M.Metal)
	for _, x in { -0.75, 0.75 } do
		P(m, V(0.5, 0.5, 0.5), hp * CFrame.new(x, 0.42, 0), rgb(255, 150, 40), M.Fabric, BALL)
	end
	return 1.7
end

builders.FlipPhone = function(m, b)
	local body, dark = rgb(170, 176, 190), rgb(50, 52, 60)
	local cf = b * CFrame.new(0, 0, 0.2) * A(rad(15), 0, 0)
	P(m, V(0.55, 1, 0.12), cf * CFrame.new(0, 0.5, 0), body, M.Metal)
	P(m, V(0.55, 0.14, 0.14), cf * CFrame.new(0, 1.0, 0.02), dark, M.SmoothPlastic, CYL)
	local top = cf * CFrame.new(0, 1.0, 0) * A(rad(15), 0, 0)
	P(m, V(0.55, 1, 0.1), top * CFrame.new(0, 0.5, 0), body, M.Metal)
	P(m, V(0.44, 0.6, 0.02), top * CFrame.new(0, 0.55, -0.06), rgb(120, 200, 255), M.Neon)
	P(m, V(0.12, 0.25, 0.1), top * CFrame.new(0.18, 1.1, 0.02), dark, M.SmoothPlastic) -- stub antenna
	for r = 0, 3 do
		for c = -1, 1 do
			P(m, V(0.12, 0.09, 0.02), cf * CFrame.new(c * 0.15, 0.18 + r * 0.15, -0.065), if r == 3 and c ~= 0 then rgb(90, 200, 110) else C.White, M.SmoothPlastic, { shadow = false })
		end
	end
	return 2.1
end

builders.VHSStack = function(m, b)
	local spines = { rgb(255, 80, 80), rgb(60, 160, 255), rgb(255, 210, 40), rgb(90, 210, 110) }
	for i = 0, 3 do
		local cf = b * CFrame.new(0, 0.14 + i * 0.28, 0) * A(0, rad((i % 2) * 10 - 5 + i), 0)
		P(m, V(1.5, 0.28, 0.85), cf, rgb(28, 28, 32), M.SmoothPlastic)
		P(m, V(1.1, 0.18, 0.02), cf * CFrame.new(0, 0, -0.43), spines[i + 1], M.SmoothPlastic)
	end
	-- one tape propped on top, reels showing
	local top = b * CFrame.new(0.1, 1.5, 0.05) * A(rad(25), rad(-10), 0)
	P(m, V(1.2, 0.7, 0.15), top, rgb(28, 28, 32), M.SmoothPlastic)
	for _, x in { -0.3, 0.3 } do
		P(m, V(0.04, 0.3, 0.3), facing(top * CFrame.new(x, 0.08, -0.08)), C.White, M.SmoothPlastic, CYL)
	end
	P(m, V(0.8, 0.18, 0.02), top * CFrame.new(0, -0.2, -0.08), C.Ivory, M.SmoothPlastic)
	return 1.85
end

builders.Basketball = function(m, b)
	local dark = rgb(40, 24, 16)
	P(m, V(0.12, 0.6, 0.6), up(b * CFrame.new(0, 0.06, 0)), dark, M.Plastic, CYL)
	local cf = b * CFrame.new(0, 0.7, 0) * A(rad(20), rad(30), 0)
	P(m, V(1.2, 1.2, 1.2), cf, rgb(240, 120, 40), M.Rubber, BALL)
	P(m, V(0.04, 1.23, 1.23), cf, dark, M.Rubber, CYL)
	P(m, V(0.04, 1.23, 1.23), up(cf), dark, M.Rubber, CYL)
	P(m, V(0.04, 1.23, 1.23), facing(cf), dark, M.Rubber, CYL)
	return 1.3
end

builders.BikeHelmet = function(m, b)
	local red = rgb(240, 60, 60)
	local cf = b * CFrame.new(0, 0.15, 0)
	for i = 0, 4 do
		local d = 1.5 * math.sqrt(1 - (i / 5) ^ 2)
		P(m, V(0.18, d, d), up(cf * CFrame.new(0, 0.09 + i * 0.17, 0)), if i == 2 then C.White else red, M.SmoothPlastic, CYL)
	end
	P(m, V(0.1, 0.6, 0.6), up(cf * CFrame.new(0, 0.9, 0)), red, M.SmoothPlastic, CYL)
	for _, x in { -0.22, 0, 0.22 } do
		P(m, V(0.1, 0.06, 0.9), cf * CFrame.new(x, 0.9, 0), C.NearBlack, M.SmoothPlastic)
	end
	P(m, V(1.0, 0.08, 0.4), cf * CFrame.new(0, 0.62, -0.72) * A(rad(-15), 0, 0), C.NearBlack, M.SmoothPlastic)
	for _, x in { -1, 1 } do
		rod(m, cf, V(x * 0.6, 0.1, 0), V(0, -0.12, -0.35), 0.05, C.NearBlack, M.Fabric)
		P(m, V(0.04, 0.2, 0.2), cf * CFrame.new(x * 0.74, 0.3, 0.1) * A(0, 0, rad(-x * 12)), if x < 0 then rgb(255, 220, 40) else rgb(60, 200, 255), M.SmoothPlastic)
	end
	return 1.1
end

builders.ToyRobot = function(m, b)
	local tin, red = rgb(190, 196, 206), rgb(230, 60, 50)
	for _, x in { -0.22, 0.22 } do
		P(m, V(0.3, 0.15, 0.45), b * CFrame.new(x, 0.075, -0.05), red, M.Metal)
		P(m, V(0.22, 0.5, 0.22), b * CFrame.new(x, 0.4, 0), tin, M.Metal)
		P(m, V(0.18, 0.6, 0.18), b * CFrame.new(x * 2.6, 1.05, -0.05) * A(rad(-20), 0, 0), tin, M.Metal)
		P(m, V(0.2, 0.2, 0.2), b * CFrame.new(x * 2.6, 0.74, -0.16), red, M.Metal, BALL)
	end
	P(m, V(0.8, 0.8, 0.55), b * CFrame.new(0, 1.05, 0), tin, M.Metal, { refl = 0.2 })
	P(m, V(0.5, 0.35, 0.04), b * CFrame.new(0, 1.1, -0.29), rgb(40, 40, 60), M.SmoothPlastic)
	for i, c in { rgb(255, 210, 40), rgb(60, 200, 255), C.Signal } do
		P(m, V(0.08, 0.08, 0.08), b * CFrame.new(-0.3 + i * 0.15, 1.1, -0.32), c, M.Neon, BALL)
	end
	P(m, V(0.6, 0.5, 0.5), b * CFrame.new(0, 1.7, 0), tin, M.Metal, { refl = 0.2 })
	for _, x in { -0.14, 0.14 } do
		P(m, V(0.14, 0.14, 0.04), b * CFrame.new(x, 1.76, -0.26), rgb(255, 60, 60), M.Neon)
	end
	P(m, V(0.3, 0.06, 0.04), b * CFrame.new(0, 1.58, -0.26), rgb(40, 40, 60), M.SmoothPlastic)
	P(m, V(0.05, 0.3, 0.05), b * CFrame.new(0, 2.1, 0), tin, M.Metal)
	P(m, V(0.14, 0.14, 0.14), b * CFrame.new(0, 2.27, 0), C.Signal, M.SmoothPlastic, BALL)
	-- wind-up key in its back
	P(m, V(0.06, 0.06, 0.3), b * CFrame.new(0, 1.1, 0.42), rgb(255, 200, 40), M.Metal)
	P(m, V(0.5, 0.2, 0.04), b * CFrame.new(0, 1.1, 0.58), rgb(255, 200, 40), M.Metal)
	return 2.35
end

builders.YoYo = function(m, b)
	local cf = b * CFrame.new(0, 0.6, 0)
	for _, z in { -0.14, 0.14 } do
		P(m, V(0.22, 1.1, 1.1), facing(cf * CFrame.new(0, 0, z)), rgb(60, 220, 255), M.SmoothPlastic, with(CYL, { refl = 0.1 }))
		P(m, V(0.04, 0.7, 0.7), facing(cf * CFrame.new(0, 0, z * 1.85)), rgb(140, 255, 120), M.Neon, CYL)
	end
	P(m, V(0.08, 0.3, 0.3), facing(cf), C.White, M.SmoothPlastic, CYL)
	P(m, V(0.03, 1.5, 0.03), cf * CFrame.new(0, 0.75, 0), C.White, M.Fabric)
	P(m, V(0.16, 0.16, 0.16), cf * CFrame.new(0, 1.55, 0), C.White, M.Fabric, BALL)
	return 2.25
end

builders.PiggyBank = function(m, b)
	local pink, dark = rgb(255, 150, 180), rgb(225, 105, 145)
	P(m, V(1.3, 1.3, 1.3), b * CFrame.new(0, 0.85, 0.1), pink, M.SmoothPlastic, with(BALL, { refl = 0.15 }))
	P(m, V(1.1, 1.1, 1.1), b * CFrame.new(0, 0.85, 0.45), pink, M.SmoothPlastic, with(BALL, { refl = 0.15 }))
	P(m, V(0.3, 0.5, 0.5), facing(b * CFrame.new(0, 0.8, -0.62)), dark, M.SmoothPlastic, CYL)
	for _, x in { -0.1, 0.1 } do
		P(m, V(0.04, 0.1, 0.1), facing(b * CFrame.new(x, 0.8, -0.78)), rgb(120, 40, 70), M.SmoothPlastic, CYL)
	end
	for _, x in { -0.3, 0.3 } do
		P(m, V(0.1, 0.1, 0.1), b * CFrame.new(x, 1.15, -0.42), C.NearBlack, M.SmoothPlastic, BALL)
		P(m, V(0.3, 0.3, 0.08), b * CFrame.new(x * 1.2, 1.45, -0.15) * A(rad(-15), 0, 0), dark, M.SmoothPlastic)
		for _, z in { -0.25, 0.55 } do
			P(m, V(0.25, 0.35, 0.35), up(b * CFrame.new(x * 1.15, 0.17, z)), dark, M.SmoothPlastic, CYL)
		end
	end
	P(m, V(0.5, 0.04, 0.1), b * CFrame.new(0, 1.51, 0.2), C.NearBlack, M.SmoothPlastic)
	P(m, V(0.06, 0.3, 0.3), facing(b * CFrame.new(0, 1.65, 0.2)), rgb(255, 200, 50), M.Metal, CYL)
	P(m, V(0.15, 0.15, 0.15), b * CFrame.new(0, 1.0, 1.02), dark, M.SmoothPlastic, BALL)
	return 1.8
end

builders.CoinJar = function(m, b)
	local copper = rgb(196, 110, 60)
	P(m, V(0.95, 0.9, 0.9), up(b * CFrame.new(0, 0.55, 0)), copper, M.Metal, CYL)
	P(m, V(1.5, 1.0, 1.0), up(b * CFrame.new(0, 0.75, 0)), rgb(210, 235, 240), M.Glass, with(CYL, { transp = 0.6, refl = 0.2 }))
	P(m, V(0.2, 0.8, 0.8), up(b * CFrame.new(0, 1.6, 0)), rgb(200, 202, 210), M.Metal, CYL)
	local tag = P(m, V(0.55, 0.3, 0.02), b * CFrame.new(0, 0.85, -0.51), C.Parchment, M.SmoothPlastic)
	label(tag, "PENNIES", C.NearBlack, Palette.Fonts.Mono)
	for i, o in { V(0.75, 0.02, -0.4), V(0.95, 0.02, -0.1), V(-0.8, 0.02, -0.35) } do
		P(m, V(0.04, 0.26, 0.26), up(b * CFrame.new(o) * A(0, 0, rad(i * 4))), copper, M.Metal, CYL)
	end
	P(m, V(0.05, 0.26, 0.26), b * CFrame.new(-0.62, 0.14, -0.55) * A(0, rad(-30), 0), copper, M.Metal, CYL)
	return 1.7
end

---------------------------------------------------------------- v4 Uncommon
builders.PowerDrill = function(m, b)
	local teal, grey = rgb(30, 190, 170), rgb(50, 52, 60)
	P(m, V(1.0, 0.35, 0.7), b * CFrame.new(0.1, 0.175, 0), grey, M.Plastic)
	P(m, V(0.6, 0.06, 0.02), b * CFrame.new(0.1, 0.2, -0.36), rgb(120, 255, 120), M.Neon)
	P(m, V(0.35, 0.9, 0.4), b * CFrame.new(0.1, 0.8, 0) * A(0, 0, rad(-12)), teal, M.SmoothPlastic)
	P(m, V(1.3, 0.6, 0.6), b * CFrame.new(-0.15, 1.45, 0), teal, M.SmoothPlastic, CYL)
	P(m, V(0.4, 0.62, 0.62), b * CFrame.new(0.5, 1.45, 0), grey, M.Plastic, CYL)
	P(m, V(0.3, 0.42, 0.42), b * CFrame.new(-0.9, 1.45, 0), grey, M.Metal, CYL)
	P(m, V(0.2, 0.3, 0.3), b * CFrame.new(-1.15, 1.45, 0), C.Steel, M.Metal, CYL)
	P(m, V(0.6, 0.07, 0.07), b * CFrame.new(-1.55, 1.45, 0), rgb(200, 204, 212), M.Metal, { refl = 0.3 })
	P(m, V(0.12, 0.2, 0.18), b * CFrame.new(-0.12, 1.05, 0), C.Signal, M.SmoothPlastic)
	return 1.8
end

builders.Camcorder = function(m, b)
	local body, dark = rgb(60, 62, 70), rgb(30, 30, 34)
	local cf = b * A(0, rad(-25), 0)
	P(m, V(1.6, 0.8, 0.7), cf * CFrame.new(0, 0.45, 0), body, M.SmoothPlastic)
	P(m, V(0.5, 0.6, 0.6), cf * CFrame.new(-1.0, 0.5, 0), dark, M.SmoothPlastic, CYL)
	P(m, V(0.06, 0.5, 0.5), cf * CFrame.new(-1.26, 0.5, 0), rgb(60, 80, 140), M.Glass, with(CYL, { refl = 0.5 }))
	P(m, V(0.6, 0.3, 0.3), cf * CFrame.new(0.55, 1.0, 0), dark, M.SmoothPlastic, CYL)
	P(m, V(0.12, 0.34, 0.34), cf * CFrame.new(0.9, 1.0, 0), dark, M.Rubber, CYL)
	P(m, V(1.2, 0.1, 0.25), cf * CFrame.new(-0.2, 0.95, 0), dark, M.Plastic)
	P(m, V(0.7, 0.45, 0.06), cf * CFrame.new(-0.1, 0.5, -0.45) * A(0, rad(20), 0), dark, M.SmoothPlastic)
	P(m, V(0.6, 0.36, 0.02), cf * CFrame.new(-0.1, 0.5, -0.49) * A(0, rad(20), 0), rgb(110, 200, 240), M.SmoothPlastic, { refl = 0.2 })
	P(m, V(0.1, 0.1, 0.1), cf * CFrame.new(-0.6, 0.92, -0.2), rgb(255, 40, 40), M.Neon, BALL)
	P(m, V(1.0, 0.4, 0.06), cf * CFrame.new(0, 0.45, 0.38), C.NearBlack, M.Fabric)
	return 1.2
end

builders.Boombox = function(m, b)
	local chrome, dark = rgb(206, 210, 218), rgb(36, 36, 42)
	P(m, V(2.6, 1.3, 0.7), b * CFrame.new(0, 0.65, 0), chrome, M.Metal, { refl = 0.25 })
	for _, x in { -0.85, 0.85 } do
		P(m, V(0.08, 0.95, 0.95), facing(b * CFrame.new(x, 0.65, -0.36)), dark, M.Fabric, CYL)
		P(m, V(0.1, 0.45, 0.45), facing(b * CFrame.new(x, 0.65, -0.38)), rgb(90, 92, 100), M.Metal, CYL)
		P(m, V(0.12, 0.15, 0.15), facing(b * CFrame.new(x, 0.65, -0.4)), chrome, M.Metal, CYL)
		P(m, V(0.1, 0.45, 0.1), b * CFrame.new(x, 1.52, 0.05), dark, M.Plastic)
	end
	P(m, V(0.62, 0.42, 0.04), b * CFrame.new(0, 0.5, -0.36), dark, M.Glass, { refl = 0.3 })
	P(m, V(0.62, 0.14, 0.04), b * CFrame.new(0, 0.95, -0.36), rgb(255, 150, 40), M.Neon)
	for i = 0, 3 do
		P(m, V(0.12, 0.08, 0.2), b * CFrame.new(-0.27 + i * 0.18, 1.34, -0.15), dark, M.Plastic)
	end
	P(m, V(1.9, 0.14, 0.16), b * CFrame.new(0, 1.78, 0.05), dark, M.Plastic)
	rod(m, b, V(1.1, 1.3, 0.2), V(1.5, 2.6, 0.3), 0.05, chrome, M.Metal)
	return 2.6
end

builders.InstantCamera = function(m, b)
	local cream, dark = rgb(245, 242, 232), rgb(36, 36, 40)
	P(m, V(1.3, 0.9, 0.8), b * CFrame.new(0, 0.45, 0.1), cream, M.SmoothPlastic)
	P(m, V(1.2, 0.6, 0.04), b * CFrame.new(0, 0.45, -0.31), dark, M.SmoothPlastic)
	P(m, V(0.2, 0.5, 0.5), facing(b * CFrame.new(0, 0.42, -0.4)), dark, M.SmoothPlastic, CYL)
	P(m, V(0.04, 0.34, 0.34), facing(b * CFrame.new(0, 0.42, -0.5)), rgb(70, 90, 130), M.Glass, with(CYL, { refl = 0.5 }))
	P(m, V(0.35, 0.18, 0.04), b * CFrame.new(-0.4, 0.78, -0.32), rgb(240, 244, 255), M.Glass, { refl = 0.4 })
	P(m, V(0.16, 0.16, 0.04), b * CFrame.new(0.42, 0.78, -0.32), dark, M.Glass, { refl = 0.3 })
	P(m, V(0.12, 0.88, 0.02), b * CFrame.new(0.5, 0.45, -0.3), rgb(240, 70, 60), M.SmoothPlastic)
	P(m, V(0.12, 0.1, 0.1), b * CFrame.new(0.45, 0.95, -0.1), rgb(240, 70, 60), M.SmoothPlastic) -- shutter
	-- a fresh photo leaning in front
	local ph = b * CFrame.new(0.85, 0.42, -0.45) * A(rad(10), rad(-20), 0)
	P(m, V(0.65, 0.8, 0.03), ph, C.White, M.SmoothPlastic)
	local img = P(m, V(0.55, 0.55, 0.02), ph * CFrame.new(0, 0.08, -0.02), rgb(90, 160, 220), M.SmoothPlastic)
	canvas(img, function(f)
		grad(f, rgb(120, 190, 255), rgb(255, 200, 140), 90)
		blob(f, rgb(255, 230, 90), 0.7, 0.3, 0.25, 0.25, true)
		blob(f, rgb(90, 180, 90), 0.5, 0.9, 1.2, 0.35, true)
	end)
	return 1.0
end

builders.Trumpet = function(m, b)
	local brass, wood = rgb(232, 186, 80), rgb(110, 70, 40)
	P(m, V(0.9, 0.1, 0.5), b * CFrame.new(0, 0.05, 0), wood, M.Wood)
	for _, x in { -0.3, 0.3 } do
		P(m, V(0.08, 0.36, 0.08), b * CFrame.new(x, 0.25, 0), wood, M.Wood)
	end
	local cf = b * CFrame.new(0, 0.75, 0) * A(0, rad(-20), 0)
	local shiny = with(CYL, { refl = 0.3 })
	for i = 0, 4 do
		local d = 0.16 + (i / 4) ^ 2 * 0.9
		P(m, V(0.2, d, d), cf * CFrame.new(-0.7 - i * 0.18, 0, 0), brass, M.Metal, shiny)
	end
	P(m, V(0.03, 0.85, 0.85), cf * CFrame.new(-1.53, 0, 0), rgb(150, 110, 40), M.Metal, CYL)
	P(m, V(1.8, 0.1, 0.1), cf * CFrame.new(0.2, 0, 0), brass, M.Metal, shiny)
	P(m, V(1.3, 0.1, 0.1), cf * CFrame.new(-0.05, -0.35, 0), brass, M.Metal, shiny)
	P(m, V(0.1, 0.45, 0.1), cf * CFrame.new(0.65, -0.17, 0), brass, M.Metal)
	for i = 0, 2 do
		P(m, V(0.7, 0.18, 0.18), up(cf * CFrame.new(-0.05 + i * 0.2, -0.1, 0)), brass, M.Metal, shiny)
		P(m, V(0.06, 0.16, 0.16), up(cf * CFrame.new(-0.05 + i * 0.2, 0.3, 0)), C.Ivory, M.SmoothPlastic, CYL)
	end
	P(m, V(0.2, 0.16, 0.16), cf * CFrame.new(1.15, 0, 0), brass, M.Metal, CYL)
	P(m, V(0.08, 0.24, 0.24), cf * CFrame.new(1.27, 0, 0), brass, M.Metal, CYL)
	return 1.3
end

builders.Accordion = function(m, b)
	local red, y = rgb(220, 40, 50), 0.85
	for _, x in { -0.95, 0.95 } do
		P(m, V(0.45, 1.7, 0.8), b * CFrame.new(x, y, 0), red, M.SmoothPlastic, { refl = 0.15 })
		P(m, V(0.47, 0.08, 0.82), b * CFrame.new(x, y + 0.86, 0), C.Champagne, M.Metal)
	end
	for i = 0, 6 do
		P(m, V(0.2, 1.6, 0.75), b * CFrame.new(-0.6 + i * 0.2, y, 0), if i % 2 == 0 then rgb(30, 30, 36) else red, M.Fabric)
	end
	P(m, V(0.3, 1.4, 0.04), b * CFrame.new(-0.95, y, -0.42), C.Ivory, M.SmoothPlastic)
	for i = 0, 4 do
		P(m, V(0.16, 0.12, 0.04), b * CFrame.new(-1.0, y - 0.5 + i * 0.25, -0.45), C.NearBlack, M.SmoothPlastic)
	end
	for r = 0, 1 do
		for k = 0, 2 do
			P(m, V(0.04, 0.1, 0.1), facing(b * CFrame.new(0.88 + r * 0.14, y - 0.3 + k * 0.3, -0.42)), C.Ivory, M.SmoothPlastic, CYL)
		end
	end
	return 1.75
end

builders.Surfboard = function(m, b)
	local cf = b * CFrame.new(0, 0, 0.3) * A(rad(12), 0, 0)
	local col = rgb(60, 200, 230)
	P(m, V(1.1, 2.1, 0.14), cf * CFrame.new(0, 1.6, 0), col, M.SmoothPlastic, { refl = 0.15 })
	P(m, V(0.14, 1.1, 1.1), facing(cf * CFrame.new(0, 0.56, 0)), col, M.SmoothPlastic, CYL)
	P(m, V(0.14, 1.1, 1.1), facing(cf * CFrame.new(0, 2.65, 0)), col, M.SmoothPlastic, CYL)
	P(m, V(0.14, 0.5, 0.5), facing(cf * CFrame.new(0, 3.1, 0)), col, M.SmoothPlastic, CYL)
	P(m, V(0.12, 2.9, 0.02), cf * CFrame.new(0, 1.75, -0.08), C.White, M.SmoothPlastic)
	P(m, V(1.1, 0.25, 0.02), cf * CFrame.new(0, 2.1, -0.08), rgb(255, 140, 40), M.SmoothPlastic)
	P(m, V(0.06, 0.4, 0.35), cf * CFrame.new(0, 0.7, 0.22), C.NearBlack, M.Plastic)
	return 3.3
end

builders.BoxingGloves = function(m, b)
	local red = rgb(220, 40, 40)
	for i, x in { -0.5, 0.5 } do
		local cf = b * CFrame.new(x, 0, 0) * A(0, rad(if i == 1 then 15 else -15), 0)
		P(m, V(0.45, 0.6, 0.6), up(cf * CFrame.new(0, 0.225, 0)), red, M.Leather, CYL)
		P(m, V(0.12, 0.62, 0.62), up(cf * CFrame.new(0, 0.42, 0)), C.White, M.Leather, CYL)
		P(m, V(0.95, 0.95, 0.95), cf * CFrame.new(0, 0.95, 0), red, M.Leather, BALL)
		P(m, V(0.8, 0.8, 0.8), cf * CFrame.new(0, 0.82, 0.12), red, M.Leather, BALL)
		P(m, V(0.4, 0.4, 0.4), cf * CFrame.new(-x * 0.7, 0.72, -0.3), red, M.Leather, BALL)
	end
	rod(m, b, V(-0.3, 0.45, -0.2), V(0, 0.15, -0.35), 0.04, C.White, M.Fabric)
	rod(m, b, V(0, 0.15, -0.35), V(0.3, 0.45, -0.2), 0.04, C.White, M.Fabric)
	P(m, V(0.4, 0.04, 0.02), b * CFrame.new(0.45, 1.05, -0.5) * A(0, rad(-15), rad(15)), rgb(40, 60, 170), M.SmoothPlastic, { shadow = false })
	return 1.45
end

builders.Dollhouse = function(m, b)
	local wall, roof, wood = rgb(255, 240, 200), rgb(230, 80, 90), rgb(170, 120, 80)
	P(m, V(2.4, 0.15, 1.4), b * CFrame.new(0, 0.075, 0), wood, M.Wood)
	P(m, V(2.2, 1.9, 0.1), b * CFrame.new(0, 1.1, 0.6), wall, M.Wood)
	for _, x in { -1.05, 1.05 } do
		P(m, V(0.1, 1.9, 1.2), b * CFrame.new(x, 1.1, 0), wall, M.Wood)
	end
	P(m, V(2.2, 0.1, 1.2), b * CFrame.new(0, 1.1, 0), wood, M.Wood)
	P(m, V(2.2, 0.1, 1.2), b * CFrame.new(0, 2.05, 0), wood, M.Wood)
	for _, s in { -1, 1 } do
		P(m, V(1.45, 0.12, 1.4), b * CFrame.new(s * 0.58, 2.47, 0) * A(0, 0, rad(-s * 35)), roof, M.Wood)
	end
	P(m, V(0.25, 0.5, 0.25), b * CFrame.new(0.6, 2.8, 0.25), rgb(170, 70, 50), M.Brick)
	P(m, V(0.08, 0.85, 1.1), b * CFrame.new(0.2, 1.6, 0.05), rgb(250, 210, 220), M.Wood)
	for _, y in { 0.6, 1.6 } do
		P(m, V(0.4, 0.4, 0.02), b * CFrame.new(0.6, y, 0.54), rgb(150, 210, 255), M.Glass, { refl = 0.3 })
	end
	P(m, V(0.7, 0.2, 0.45), b * CFrame.new(-0.5, 1.25, 0.2), rgb(120, 170, 255), M.Fabric)
	P(m, V(0.2, 0.12, 0.4), b * CFrame.new(-0.78, 1.38, 0.2), C.White, M.Fabric)
	P(m, V(0.5, 0.05, 0.35), b * CFrame.new(0.4, 0.45, 0.1), wood, M.Wood)
	P(m, V(0.06, 0.3, 0.06), b * CFrame.new(0.4, 0.3, 0.1), wood, M.Wood)
	P(m, V(0.2, 0.25, 0.2), b * CFrame.new(-0.2, 0.27, 0.1), rgb(255, 200, 60), M.Wood)
	P(m, V(0.8, 0.02, 0.6), b * CFrame.new(-0.4, 0.16, -0.1), rgb(120, 200, 140), M.Fabric)
	return 3.0
end

builders.RockingHorse = function(m, b)
	local wood, white, red = rgb(160, 110, 70), rgb(250, 246, 236), rgb(220, 50, 50)
	local h = b * A(0, rad(-20), 0)
	for _, z in { -0.4, 0.4 } do
		P(m, V(1.2, 0.14, 0.12), h * CFrame.new(0, 0.1, z), wood, M.Wood)
		for _, s in { -1, 1 } do
			P(m, V(0.9, 0.14, 0.12), h * CFrame.new(s * 1.03, 0.22, z) * A(0, 0, rad(s * 15)), wood, M.Wood)
		end
	end
	for _, x in { -0.5, 0.5 } do
		P(m, V(0.12, 0.12, 0.9), h * CFrame.new(x, 0.12, 0), wood, M.Wood)
		for _, z in { -0.25, 0.25 } do
			rod(m, h, V(x * 1.1, 0.17, z * 1.6), V(x, 1.15, z * 0.8), 0.14, white, M.Wood)
		end
	end
	P(m, V(1.5, 0.6, 0.55), h * CFrame.new(0, 1.4, 0), white, M.Wood)
	P(m, V(0.55, 0.12, 0.62), h * CFrame.new(0.05, 1.75, 0), red, M.Leather)
	P(m, V(0.5, 0.45, 0.6), h * CFrame.new(0.05, 1.5, 0), red, M.Fabric)
	P(m, V(0.4, 0.9, 0.4), h * CFrame.new(-0.75, 1.95, 0) * A(0, 0, rad(25)), white, M.Wood)
	P(m, V(0.75, 0.36, 0.36), h * CFrame.new(-1.05, 2.4, 0) * A(0, 0, rad(20)), white, M.Wood)
	for _, z in { -0.19, 0.19 } do
		P(m, V(0.08, 0.08, 0.08), h * CFrame.new(-1.0, 2.5, z), C.NearBlack, M.SmoothPlastic, BALL)
	end
	P(m, V(0.14, 0.95, 0.2), h * CFrame.new(-0.58, 2.05, 0) * A(0, 0, rad(25)), red, M.Fabric)
	P(m, V(0.1, 0.2, 0.1), h * CFrame.new(-0.85, 2.65, 0), white, M.Wood)
	rod(m, h, V(0.75, 1.5, 0), V(1.05, 1.0, 0), 0.15, red, M.Fabric)
	P(m, V(0.06, 0.06, 0.7), h * CFrame.new(-0.92, 2.25, 0), rgb(220, 222, 228), M.Metal)
	return 2.75
end

builders.Gramophone = function(m, b)
	local wood, brass = rgb(110, 64, 36), rgb(226, 176, 74)
	P(m, V(1.6, 0.8, 1.6), b * CFrame.new(0, 0.4, 0), wood, M.Wood)
	P(m, V(1.7, 0.1, 1.7), b * CFrame.new(0, 0.85, 0), rgb(80, 46, 26), M.Wood)
	P(m, V(0.06, 1.3, 1.3), up(b * CFrame.new(0, 0.93, 0)), rgb(28, 28, 32), M.SmoothPlastic, with(CYL, { refl = 0.15 }))
	P(m, V(0.07, 0.35, 0.35), up(b * CFrame.new(0, 0.94, 0)), rgb(220, 60, 60), M.SmoothPlastic, CYL)
	P(m, V(0.3, 0.08, 0.08), b * CFrame.new(0.95, 0.5, 0), brass, M.Metal)
	P(m, V(0.08, 0.35, 0.08), b * CFrame.new(1.1, 0.4, 0), brass, M.Metal)
	-- horn from the back corner, flaring up toward the camera
	local o = V(0.4, 1.05, 0.5)
	local horn = b * CFrame.lookAt(o, o + V(-0.15, 0.7, -0.75))
	rod(m, b, V(0.4, 0.9, 0.5), o, 0.12, brass, M.Metal)
	for i = 0, 6 do
		local d = 0.18 + (i / 6) ^ 2 * 1.6
		P(m, V(0.24, d, d), facing(horn * CFrame.new(0, 0, -i * 0.22)), brass, M.Metal, with(CYL, { refl = 0.25 }))
	end
	P(m, V(0.04, 1.5, 1.5), facing(horn * CFrame.new(0, 0, -1.43)), rgb(120, 80, 30), M.Metal, CYL)
	rod(m, b, V(0.4, 1.05, 0.5), V(0.05, 1.0, -0.2), 0.07, brass, M.Metal)
	return 2.8
end

builders.Candelabra = function(m, b)
	local silver = rgb(214, 218, 226)
	local shiny = with(CYL, { refl = 0.35 })
	P(m, V(0.15, 1.0, 1.0), up(b * CFrame.new(0, 0.075, 0)), silver, M.Metal, shiny)
	P(m, V(0.4, 0.5, 0.5), up(b * CFrame.new(0, 0.3, 0)), silver, M.Metal, shiny)
	P(m, V(1.2, 0.16, 0.16), up(b * CFrame.new(0, 1.0, 0)), silver, M.Metal, shiny)
	P(m, V(0.3, 0.3, 0.3), b * CFrame.new(0, 0.85, 0), silver, M.Metal, with(BALL, { refl = 0.35 }))
	P(m, V(1.9, 0.1, 0.1), b * CFrame.new(0, 1.55, 0), silver, M.Metal, { refl = 0.35 })
	P(m, V(0.4, 0.12, 0.12), up(b * CFrame.new(0, 1.78, 0)), silver, M.Metal, shiny)
	for _, x in { -0.9, -0.45, 0, 0.45, 0.9 } do
		local cy = if x == 0 then 2.0 else 1.65
		P(m, V(0.12, 0.26, 0.26), up(b * CFrame.new(x, cy, 0)), silver, M.Metal, shiny)
		P(m, V(0.6, 0.16, 0.16), up(b * CFrame.new(x, cy + 0.36, 0)), C.Ivory, M.SmoothPlastic, CYL)
		P(m, V(0.1, 0.18, 0.1), b * CFrame.new(x, cy + 0.76, 0), rgb(255, 170, 60), M.Neon)
	end
	return 2.85
end

builders.ActionFigure = function(m, b)
	local f = blister(m, b, 1.9, rgb(255, 80, 60), rgb(255, 190, 40))
	local skin, blue, red = rgb(255, 205, 160), rgb(50, 90, 220), rgb(220, 40, 40)
	P(m, V(0.4, 0.75, 0.04), f * CFrame.new(0, 0.95, 0.12), red, M.Fabric)
	P(m, V(0.24, 0.24, 0.24), f * CFrame.new(0, 1.35, 0), skin, M.SmoothPlastic, BALL)
	P(m, V(0.26, 0.08, 0.26), f * CFrame.new(0, 1.42, 0), C.NearBlack, M.SmoothPlastic)
	P(m, V(0.36, 0.42, 0.18), f * CFrame.new(0, 1.05, 0), blue, M.SmoothPlastic)
	P(m, V(0.38, 0.07, 0.2), f * CFrame.new(0, 0.85, 0), rgb(255, 210, 40), M.SmoothPlastic)
	for _, x in { -1, 1 } do
		P(m, V(0.14, 0.45, 0.16), f * CFrame.new(x * 0.09, 0.6, 0), red, M.SmoothPlastic)
		P(m, V(0.11, 0.42, 0.14), f * CFrame.new(x * 0.25, 1.05 + (if x > 0 then 0.18 else 0), 0) * A(0, 0, rad(if x > 0 then 40 else 0)), blue, M.SmoothPlastic)
	end
	return 1.95
end

builders.Microscope = function(m, b)
	local brass, black = rgb(214, 168, 70), rgb(30, 30, 34)
	P(m, V(1.1, 0.18, 0.9), b * CFrame.new(0, 0.09, 0.05), black, M.Metal)
	P(m, V(0.22, 0.9, 0.25), b * CFrame.new(0, 0.6, 0.35), brass, M.Metal)
	P(m, V(0.22, 0.6, 0.22), b * CFrame.new(0, 1.3, 0.2) * A(rad(-30), 0, 0), brass, M.Metal)
	P(m, V(0.8, 0.06, 0.7), b * CFrame.new(0, 0.75, -0.05), black, M.Metal)
	P(m, V(0.04, 0.3, 0.3), b * CFrame.new(0, 0.4, -0.05) * A(0, 0, rad(90)) * A(0, 0, rad(-30)), rgb(200, 210, 214), M.Glass, with(CYL, { refl = 0.5 }))
	local t = b * CFrame.new(0, 1.55, -0.1) * A(rad(-20), 0, 0)
	P(m, V(1.1, 0.3, 0.3), up(t), brass, M.Metal, with(CYL, { refl = 0.3 }))
	P(m, V(0.3, 0.36, 0.36), up(t * CFrame.new(0, 0.62, 0)), black, M.Metal, CYL)
	P(m, V(0.25, 0.14, 0.14), up(t * CFrame.new(0, -0.65, 0)), brass, M.Metal, CYL)
	for _, x in { -0.2, 0.2 } do
		P(m, V(0.1, 0.32, 0.32), b * CFrame.new(x, 1.1, 0.3), brass, M.Metal, CYL)
	end
	return 2.3
end

---------------------------------------------------------------- v4 Rare
builders.GoKart = function(m, b)
	local red, dark = rgb(235, 50, 40), rgb(36, 36, 42)
	local cf = b * A(0, rad(-25), 0)
	P(m, V(2.6, 0.15, 1.2), cf * CFrame.new(0, 0.35, 0), red, M.Metal)
	P(m, V(0.3, 0.3, 1.4), cf * CFrame.new(-1.4, 0.4, 0), dark, M.Plastic)
	P(m, V(0.7, 0.3, 0.9), cf * CFrame.new(-0.95, 0.55, 0) * A(0, 0, rad(12)), red, M.SmoothPlastic)
	P(m, V(0.04, 0.3, 0.3), cf * CFrame.new(-1.3, 0.58, 0) * A(0, 0, rad(12)), C.White, M.SmoothPlastic, CYL)
	for _, x in { -1.0, 1.0 } do
		for _, z in { -0.72, 0.72 } do
			local d = if x > 0 then 0.75 else 0.6
			P(m, V(0.35, d, d), facing(cf * CFrame.new(x, d / 2, z)), dark, M.Rubber, CYL)
			P(m, V(0.37, d * 0.5, d * 0.5), facing(cf * CFrame.new(x, d / 2, z)), rgb(220, 222, 228), M.Metal, CYL)
		end
	end
	P(m, V(0.6, 0.15, 0.7), cf * CFrame.new(0.45, 0.5, 0), dark, M.Leather)
	P(m, V(0.15, 0.7, 0.7), cf * CFrame.new(0.8, 0.85, 0) * A(0, 0, rad(15)), dark, M.Leather)
	rod(m, cf, V(-0.45, 0.45, 0), V(-0.15, 1.0, 0), 0.08, dark, M.Metal)
	P(m, V(0.08, 0.6, 0.6), cf * CFrame.new(-0.15, 1.0, 0) * A(0, 0, rad(-60)), dark, M.Rubber, CYL)
	P(m, V(0.5, 0.45, 0.45), cf * CFrame.new(1.1, 0.65, 0.35), rgb(200, 204, 212), M.Metal)
	rod(m, cf, V(1.2, 0.7, 0.55), V(1.5, 0.9, 0.55), 0.1, rgb(200, 204, 212), M.Metal)
	P(m, V(0.2, 0.2, 1.4), cf * CFrame.new(1.45, 0.35, 0), dark, M.Plastic)
	return 1.3
end

builders.Handheld = function(m, b)
	local f = blister(m, b, 1.8, rgb(60, 160, 255), rgb(130, 90, 255))
	local h = f * CFrame.new(0, 0.8, 0.05)
	local dark = rgb(50, 50, 60)
	P(m, V(0.8, 1.2, 0.16), h, rgb(196, 198, 204), M.SmoothPlastic)
	P(m, V(0.6, 0.5, 0.02), h * CFrame.new(0, 0.27, -0.09), rgb(60, 60, 70), M.SmoothPlastic)
	P(m, V(0.46, 0.38, 0.02), h * CFrame.new(0, 0.27, -0.1), rgb(150, 190, 80), M.SmoothPlastic)
	P(m, V(0.24, 0.08, 0.02), h * CFrame.new(-0.2, -0.22, -0.09), dark, M.SmoothPlastic)
	P(m, V(0.08, 0.24, 0.02), h * CFrame.new(-0.2, -0.22, -0.09), dark, M.SmoothPlastic)
	for _, o in { V(0.15, -0.26, -0.09), V(0.28, -0.16, -0.09) } do
		P(m, V(0.04, 0.13, 0.13), facing(h * CFrame.new(o)), rgb(200, 40, 90), M.SmoothPlastic, CYL)
	end
	for _, x in { -0.08, 0.08 } do
		P(m, V(0.12, 0.04, 0.02), h * CFrame.new(x, -0.45, -0.09) * A(0, 0, rad(25)), rgb(120, 120, 130), M.SmoothPlastic)
	end
	return 1.85
end

builders.Synth = function(m, b)
	local wood, panel = rgb(120, 70, 40), rgb(36, 36, 42)
	P(m, V(2.4, 0.35, 1.1), b * CFrame.new(0, 0.175, 0), panel, M.Metal)
	P(m, V(2.2, 0.12, 0.55), b * CFrame.new(0, 0.41, -0.25), C.White, M.SmoothPlastic)
	for _, k in { 1, 2, 4, 5, 6, 8, 9, 11, 12, 13 } do
		P(m, V(0.09, 0.1, 0.32), b * CFrame.new(-1.1 + k * 0.157, 0.5, -0.12), C.NearBlack, M.SmoothPlastic)
	end
	for _, x in { -1.25, 1.25 } do
		P(m, V(0.12, 0.8, 1.15), b * CFrame.new(x, 0.4, 0), wood, M.Wood)
	end
	local pcf = b * CFrame.new(0, 0.75, 0.35) * A(rad(30), 0, 0)
	P(m, V(2.4, 0.6, 0.08), pcf, panel, M.Metal)
	for r = 0, 1 do
		for k = 0, 3 do
			P(m, V(0.08, 0.14, 0.14), facing(pcf * CFrame.new(-0.75 + k * 0.5, 0.13 - r * 0.26, -0.06)), if r == 0 then rgb(255, 150, 40) else C.White, M.SmoothPlastic, CYL)
		end
	end
	P(m, V(0.06, 0.06, 0.02), pcf * CFrame.new(1.0, 0.18, -0.05), rgb(255, 40, 40), M.Neon)
	return 1.1
end

builders.GoldRecord = function(m, b)
	local cf = b * CFrame.new(0, 0, 0.15) * A(rad(8), 0, 0) * CFrame.new(0, 1.3, 0)
	P(m, V(2.0, 2.5, 0.14), cf, C.NearBlack, M.Wood)
	P(m, V(1.8, 2.3, 0.04), cf * CFrame.new(0, 0, -0.07), C.White, M.SmoothPlastic)
	P(m, V(0.04, 1.35, 1.35), facing(cf * CFrame.new(0, 0.25, -0.1)), rgb(255, 200, 60), M.Metal, with(CYL, { refl = 0.45 }))
	P(m, V(0.05, 0.45, 0.45), facing(cf * CFrame.new(0, 0.25, -0.11)), rgb(230, 60, 60), M.SmoothPlastic, CYL)
	P(m, V(0.06, 0.08, 0.08), facing(cf * CFrame.new(0, 0.25, -0.12)), C.NearBlack, M.SmoothPlastic, CYL)
	local pl = P(m, V(1.0, 0.3, 0.03), cf * CFrame.new(0, -0.8, -0.1), C.Champagne, M.Metal)
	label(pl, "1,000,000 SOLD", C.NearBlack, Palette.Fonts.SerifUpright)
	P(m, V(1.9, 2.4, 0.02), cf * CFrame.new(0, 0, -0.14), rgb(230, 240, 255), M.Glass, { transp = 0.85, refl = 0.3, shadow = false })
	return 2.6
end

builders.HoloCard = function(m, b)
	local cf = b * CFrame.new(0, 0, 0.1) * A(rad(10), 0, 0)
	P(m, V(0.9, 0.12, 0.45), b * CFrame.new(0, 0.06, 0.05), rgb(40, 40, 48), M.SmoothPlastic)
	P(m, V(1.1, 1.6, 0.14), cf * CFrame.new(0, 0.92, 0), rgb(220, 235, 255), M.Glass, { transp = 0.5, refl = 0.3 })
	local lab = P(m, V(1.0, 0.28, 0.02), cf * CFrame.new(0, 1.55, -0.08), rgb(230, 50, 50), M.SmoothPlastic)
	label(lab, "GEM MINT 10", C.White)
	local card = P(m, V(0.85, 1.15, 0.02), cf * CFrame.new(0, 0.8, -0.05), C.White, M.SmoothPlastic, { refl = 0.2 })
	canvas(card, function(f)
		local g = Instance.new("UIGradient")
		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, rgb(255, 90, 200)),
			ColorSequenceKeypoint.new(0.33, rgb(90, 230, 255)),
			ColorSequenceKeypoint.new(0.66, rgb(255, 240, 90)),
			ColorSequenceKeypoint.new(1, rgb(170, 100, 255)),
		})
		g.Rotation = 45
		g.Parent = f
		blob(f, C.White, 0.5, 0.42, 0.75, 0.5, true)
		blob(f, rgb(255, 160, 40), 0.5, 0.45, 0.38, 0.34, true)
		blob(f, rgb(40, 40, 60), 0.5, 0.86, 0.8, 0.12)
	end)
	return 1.75
end

builders.MarbleBust = function(m, b)
	local marble = rgb(236, 234, 228)
	P(m, V(1.0, 0.9, 1.0), b * CFrame.new(0, 0.45, 0), rgb(60, 58, 56), M.Marble)
	P(m, V(1.1, 0.1, 1.1), b * CFrame.new(0, 0.95, 0), rgb(80, 78, 74), M.Marble)
	P(m, V(1.3, 0.6, 0.75), b * CFrame.new(0, 1.3, 0), marble, M.Marble)
	for _, x in { -0.6, 0.6 } do
		P(m, V(0.6, 0.6, 0.6), b * CFrame.new(x, 1.38, 0), marble, M.Marble, BALL)
	end
	P(m, V(0.3, 0.35, 0.35), up(b * CFrame.new(0, 1.75, 0)), marble, M.Marble, CYL)
	P(m, V(0.75, 0.75, 0.75), b * CFrame.new(0, 2.2, 0), marble, M.Marble, BALL)
	P(m, V(0.45, 0.45, 0.45), b * CFrame.new(0, 2.0, -0.15), marble, M.Marble, BALL)
	P(m, V(0.1, 0.22, 0.14), b * CFrame.new(0, 2.2, -0.38), marble, M.Marble)
	P(m, V(0.5, 0.06, 0.08), b * CFrame.new(0, 2.32, -0.33), marble, M.Marble)
	for i = 0, 4 do
		local a = rad(-80 + i * 40)
		P(m, V(0.26, 0.26, 0.26), b * CFrame.new(math.sin(a) * 0.3, 2.47, math.cos(a) * 0.12 + 0.08), marble, M.Marble, BALL)
	end
	P(m, V(0.5, 0.18, 0.03), b * CFrame.new(0, 0.6, -0.51), C.Champagne, M.Metal)
	return 2.65
end

builders.PearlNecklace = function(m, b)
	local navy, satin = rgb(26, 32, 70), rgb(250, 244, 230)
	P(m, V(1.6, 0.3, 1.2), b * CFrame.new(0, 0.15, 0), navy, M.Fabric)
	local lid = b * CFrame.new(0, 0.3, 0.6) * A(rad(15), 0, 0) * CFrame.new(0, 0.5, 0)
	P(m, V(1.6, 1.0, 0.1), lid, navy, M.Fabric)
	P(m, V(1.4, 0.85, 0.02), lid * CFrame.new(0, 0, -0.06), satin, M.Fabric)
	P(m, V(1.45, 0.04, 1.05), b * CFrame.new(0, 0.31, 0), satin, M.Fabric)
	for i = 0, 16 do
		local a = rad(-165 + i * 20.6)
		P(m, V(0.13, 0.13, 0.13), b * CFrame.new(math.sin(a) * 0.55, 0.39, -math.cos(a) * 0.35 + 0.05), rgb(250, 246, 240), M.SmoothPlastic, with(BALL, { refl = 0.3 }))
	end
	P(m, V(0.12, 0.1, 0.1), b * CFrame.new(0, 0.39, 0.42), rgb(255, 200, 60), M.Metal)
	return 1.3
end

builders.MusicBox = function(m, b)
	local wood, skin, pink = rgb(150, 70, 50), rgb(255, 214, 180), rgb(255, 150, 200)
	P(m, V(1.4, 0.7, 1.0), b * CFrame.new(0, 0.35, 0), wood, M.Wood)
	P(m, V(1.45, 0.08, 1.05), b * CFrame.new(0, 0.04, 0), C.Champagne, M.Metal)
	P(m, V(1.2, 0.04, 0.8), b * CFrame.new(0, 0.71, 0), rgb(140, 30, 50), M.Fabric)
	local lid = b * CFrame.new(0, 0.7, 0.5) * A(rad(10), 0, 0)
	P(m, V(1.4, 1.0, 0.08), lid * CFrame.new(0, 0.5, 0), wood, M.Wood)
	P(m, V(1.1, 0.8, 0.02), lid * CFrame.new(0, 0.5, -0.05), rgb(200, 210, 214), M.Glass, { refl = 0.5 })
	P(m, V(0.05, 0.25, 0.25), up(b * CFrame.new(0, 0.74, -0.05)), C.Champagne, M.Metal, CYL)
	P(m, V(0.05, 0.26, 0.05), b * CFrame.new(0, 0.88, -0.05), skin, M.SmoothPlastic)
	P(m, V(0.08, 0.5, 0.5), up(b * CFrame.new(0, 1.03, -0.05)), pink, M.Fabric, CYL)
	P(m, V(0.12, 0.25, 0.1), b * CFrame.new(0, 1.18, -0.05), pink, M.SmoothPlastic)
	P(m, V(0.13, 0.13, 0.13), b * CFrame.new(0, 1.38, -0.05), skin, M.SmoothPlastic, BALL)
	P(m, V(0.08, 0.08, 0.08), b * CFrame.new(0, 1.46, -0.02), rgb(90, 50, 30), M.SmoothPlastic, BALL)
	for _, x in { -1, 1 } do
		rod(m, b, V(x * 0.06, 1.27, -0.05), V(x * 0.12, 1.5, -0.05), 0.04, skin, M.SmoothPlastic)
	end
	P(m, V(0.2, 0.06, 0.06), b * CFrame.new(0.8, 0.4, 0), C.Champagne, M.Metal)
	P(m, V(0.04, 0.25, 0.12), b * CFrame.new(0.92, 0.4, 0), C.Champagne, M.Metal)
	P(m, V(0.08, 0.14, 0.02), b * CFrame.new(0, 0.4, -0.51), C.Champagne, M.Metal)
	return 1.7
end

builders.AntiqueGlobe = function(m, b)
	local wood, brass = rgb(110, 66, 38), rgb(214, 170, 80)
	P(m, V(0.15, 1.1, 1.1), up(b * CFrame.new(0, 0.075, 0)), wood, M.Wood, CYL)
	P(m, V(0.8, 0.18, 0.18), up(b * CFrame.new(0, 0.55, 0)), wood, M.Wood, CYL)
	P(m, V(0.3, 0.3, 0.3), b * CFrame.new(0, 0.95, 0), wood, M.Wood, BALL)
	local g = b * CFrame.new(0, 1.75, 0) * A(0, 0, rad(23))
	P(m, V(1.3, 1.3, 1.3), g, rgb(90, 140, 170), M.SmoothPlastic, BALL)
	local land = { { V(0.3, 0.4, -0.85), 0.5 }, { V(-0.5, -0.2, -0.8), 0.55 }, { V(0.7, -0.3, -0.6), 0.4 }, { V(-0.2, 0.8, -0.5), 0.4 }, { V(0.1, -0.7, -0.7), 0.45 }, { V(-0.8, 0.3, 0.4), 0.5 } }
	for _, l in land do
		local s = l[2]
		P(m, V(s, s, s), g * CFrame.new(l[1].Unit * (0.65 - s * 0.4)), rgb(214, 190, 130), M.SmoothPlastic, BALL)
	end
	P(m, V(0.05, 1.45, 1.45), g * A(0, rad(55), 0), brass, M.Metal, with(CYL, { refl = 0.3 }))
	P(m, V(0.06, 1.5, 1.5), up(b * CFrame.new(0, 1.75, 0)), wood, M.Wood, CYL)
	for _, y in { -0.75, 0.75 } do
		P(m, V(0.1, 0.1, 0.1), g * CFrame.new(0, y, 0), brass, M.Metal, BALL)
	end
	rod(m, b, V(0, 0.95, 0), V(0.28, 1.09, 0), 0.08, brass, M.Metal)
	return 2.45
end

builders.Briefcase = function(m, b)
	local leather, gold = rgb(40, 32, 30), rgb(230, 186, 80)
	P(m, V(1.9, 1.3, 0.45), b * CFrame.new(0, 0.65, 0), leather, M.Leather)
	P(m, V(1.95, 0.05, 0.5), b * CFrame.new(0, 1.0, 0), rgb(70, 58, 52), M.Leather)
	for _, x in { -0.9, 0.9 } do
		for _, y in { 0.07, 1.23 } do
			P(m, V(0.15, 0.15, 0.5), b * CFrame.new(x, y, 0), gold, M.Metal, { refl = 0.3 })
		end
		P(m, V(0.25, 0.16, 0.06), b * CFrame.new(x * 0.6, 1.05, -0.25), gold, M.Metal, { refl = 0.35 })
	end
	for i = 0, 2 do
		P(m, V(0.07, 0.13, 0.13), b * CFrame.new(-0.08 + i * 0.08, 1.05, -0.25), gold, M.Metal, CYL)
	end
	for _, x in { -0.25, 0.25 } do
		P(m, V(0.08, 0.15, 0.12), b * CFrame.new(x, 1.37, 0), gold, M.Metal)
	end
	P(m, V(0.6, 0.12, 0.14), b * CFrame.new(0, 1.47, 0), leather, M.Leather)
	return 1.55
end

builders.NeonSign = function(m, b)
	local board, pink, blue = rgb(30, 28, 40), rgb(255, 80, 170), rgb(80, 220, 255)
	local cf = b * CFrame.new(0, 0, 0.2) * A(rad(5), 0, 0)
	P(m, V(2.8, 1.5, 0.15), cf * CFrame.new(0, 0.95, 0), board, M.Metal)
	for _, x in { -1.2, 1.2 } do
		P(m, V(0.15, 0.25, 0.5), cf * CFrame.new(x, 0.12, 0), board, M.Metal)
	end
	for _, s in { -1, 1 } do
		P(m, V(2.6, 0.06, 0.06), cf * CFrame.new(0, 0.95 + s * 0.65, -0.1), blue, M.Neon)
		P(m, V(0.06, 1.3, 0.06), cf * CFrame.new(s * 1.3, 0.95, -0.1), blue, M.Neon)
	end
	local t = 0.08
	local function bar(x: number, y: number, w: number, h: number, rot: number?)
		P(m, V(w, h, t), cf * CFrame.new(x, 0.95 + y, -0.12) * A(0, 0, rad(rot or 0)), pink, M.Neon)
	end
	bar(-1.0, 0, t, 0.8) -- E
	bar(-0.82, 0.36, 0.36, t)
	bar(-0.85, 0, 0.3, t)
	bar(-0.82, -0.36, 0.36, t)
	bar(-0.14, 0, t, 0.85, -14) -- A
	bar(0.14, 0, t, 0.85, 14)
	bar(0, -0.08, 0.26, t)
	bar(0.8, 0.36, 0.6, t) -- T
	bar(0.8, -0.04, t, 0.8)
	return 1.75
end

builders.Telescope = function(m, b)
	local brass, wood = rgb(220, 174, 80), rgb(110, 66, 38)
	for i = 0, 2 do
		local a = rad(i * 120 + 30)
		rod(m, b, V(math.sin(a) * 0.9, 0, math.cos(a) * 0.9), V(0, 1.6, 0), 0.12, wood, M.Wood)
	end
	P(m, V(0.3, 0.3, 0.3), b * CFrame.new(0, 1.65, 0), brass, M.Metal, BALL)
	local t = b * CFrame.new(0, 1.85, 0) * A(0, rad(-20), 0) * A(0, 0, rad(25))
	P(m, V(2.6, 0.34, 0.34), t, brass, M.Metal, with(CYL, { refl = 0.3 }))
	P(m, V(0.4, 0.44, 0.44), t * CFrame.new(1.2, 0, 0), brass, M.Metal, with(CYL, { refl = 0.3 }))
	P(m, V(0.03, 0.36, 0.36), t * CFrame.new(1.41, 0, 0), rgb(150, 200, 230), M.Glass, with(CYL, { refl = 0.5 }))
	for _, x in { -0.5, 0.3 } do
		P(m, V(0.08, 0.4, 0.4), t * CFrame.new(x, 0, 0), wood, M.Wood, CYL)
	end
	P(m, V(0.5, 0.18, 0.18), t * CFrame.new(-1.5, 0, 0), brass, M.Metal, CYL)
	return 2.7
end

---------------------------------------------------------------- v4 Epic
builders.Motorbike = function(m, b)
	local red, chrome, tyre = rgb(220, 40, 40), rgb(222, 224, 230), rgb(30, 30, 34)
	local cf = b * A(0, rad(-20), 0)
	for _, x in { -1.3, 1.3 } do
		P(m, V(0.3, 1.4, 1.4), facing(cf * CFrame.new(x, 0.7, 0)), tyre, M.Rubber, CYL)
		P(m, V(0.32, 0.9, 0.9), facing(cf * CFrame.new(x, 0.7, 0)), chrome, M.Metal, with(CYL, { refl = 0.3 }))
		P(m, V(0.34, 0.3, 0.3), facing(cf * CFrame.new(x, 0.7, 0)), rgb(60, 60, 66), M.Metal, CYL)
	end
	P(m, V(0.8, 0.6, 0.5), cf * CFrame.new(0, 0.95, 0), rgb(80, 80, 90), M.Metal)
	for _, s in { -1, 1 } do
		P(m, V(0.3, 0.5, 0.3), cf * CFrame.new(s * 0.2, 1.35, 0) * A(0, 0, rad(-s * 25)), chrome, M.Metal, { refl = 0.3 })
		rod(m, cf, V(-1.3, 0.7, s * 0.15), V(-0.95, 1.8, s * 0.15), 0.1, chrome, M.Metal)
		rod(m, cf, V(-0.95, 1.85, 0), V(-0.8, 2.05, s * 0.45), 0.07, chrome, M.Metal)
	end
	rod(m, cf, V(1.3, 0.7, 0), V(0.35, 1.05, 0), 0.12, chrome, M.Metal)
	P(m, V(0.9, 0.45, 0.55), cf * CFrame.new(-0.35, 1.6, 0), red, M.SmoothPlastic, { refl = 0.25 })
	P(m, V(0.92, 0.1, 0.57), cf * CFrame.new(-0.35, 1.6, 0), C.White, M.SmoothPlastic)
	P(m, V(0.9, 0.2, 0.5), cf * CFrame.new(0.45, 1.5, 0), C.NearBlack, M.Leather)
	P(m, V(0.8, 0.12, 0.4), cf * CFrame.new(1.2, 1.5, 0) * A(0, 0, rad(-20)), red, M.SmoothPlastic)
	P(m, V(0.7, 0.1, 0.35), cf * CFrame.new(-1.3, 1.5, 0), red, M.SmoothPlastic)
	P(m, V(0.2, 0.4, 0.4), cf * CFrame.new(-1.12, 1.78, 0), chrome, M.Metal, CYL)
	P(m, V(0.04, 0.32, 0.32), cf * CFrame.new(-1.23, 1.78, 0), C.Lemon, M.Neon, CYL)
	rod(m, cf, V(0.1, 0.75, 0.3), V(1.4, 0.9, 0.3), 0.18, chrome, M.Metal)
	rod(m, cf, V(0.2, 0.6, -0.2), V(0.35, 0, -0.45), 0.06, chrome, M.Metal)
	return 2.2
end

builders.PrototypeConsole = function(m, b)
	local dark = rgb(40, 40, 48)
	P(m, V(2.0, 0.7, 1.4), b * CFrame.new(0, 0.35, 0.1), dark, M.SmoothPlastic)
	P(m, V(1.7, 0.06, 1.1), b * CFrame.new(0, 0.73, 0.1), rgb(30, 120, 60), M.SmoothPlastic)
	P(m, V(0.4, 0.08, 0.4), b * CFrame.new(0, 0.79, 0.1), rgb(220, 180, 80), M.Metal)
	for _, o in { V(-0.6, 0.79, -0.2), V(-0.6, 0.79, 0.35), V(0.55, 0.79, 0.4) } do
		P(m, V(0.3, 0.08, 0.2), b * CFrame.new(o), C.NearBlack, M.SmoothPlastic)
	end
	P(m, V(2.02, 0.06, 1.42), b * CFrame.new(0, 0.86, 0.1), rgb(220, 235, 255), M.Glass, { transp = 0.7, refl = 0.3, shadow = false })
	local s = P(m, V(1.1, 0.24, 0.03), b * CFrame.new(0, 0.35, -0.61), C.Signal, M.SmoothPlastic)
	label(s, "NOT FOR SALE", C.White, Palette.Fonts.Mono)
	P(m, V(0.1, 0.06, 0.03), b * CFrame.new(0.8, 0.35, -0.61), rgb(80, 255, 120), M.Neon)
	-- debug board standing behind, cabled in
	P(m, V(1.0, 0.7, 0.05), b * CFrame.new(0.3, 1.2, 0.75) * A(rad(10), 0, 0), rgb(30, 120, 60), M.SmoothPlastic)
	P(m, V(0.3, 0.2, 0.06), b * CFrame.new(0.1, 1.3, 0.72) * A(rad(10), 0, 0), C.NearBlack, M.SmoothPlastic)
	P(m, V(0.08, 0.08, 0.06), b * CFrame.new(0.6, 1.4, 0.72), rgb(255, 60, 60), M.Neon)
	rod(m, b, V(-0.9, 0.4, -0.4), V(-1.3, 0.03, -0.8), 0.06, C.NearBlack, M.Rubber)
	rod(m, b, V(-1.3, 0.03, -0.8), V(-0.6, 0.12, -1.0), 0.06, C.NearBlack, M.Rubber)
	local pad = b * CFrame.new(-0.3, 0.12, -1.0) * A(0, rad(12), 0)
	P(m, V(0.9, 0.22, 0.45), pad, rgb(200, 200, 210), M.SmoothPlastic)
	for i, c in { rgb(255, 70, 70), rgb(60, 160, 255) } do
		P(m, V(0.1, 0.1, 0.1), pad * CFrame.new(0.15 + i * 0.12, 0.12, 0), c, M.SmoothPlastic, BALL)
	end
	return 1.55
end

builders.Violin = function(m, b)
	local wood, dark = rgb(170, 80, 30), rgb(40, 26, 20)
	local cf = b * CFrame.new(0, 0, 0.3) * A(rad(12), 0, 0)
	local gloss = with(CYL, { refl = 0.15 })
	P(m, V(0.3, 1.1, 1.1), facing(cf * CFrame.new(0, 0.65, 0)), wood, M.Wood, gloss)
	P(m, V(0.3, 0.9, 0.9), facing(cf * CFrame.new(0, 1.5, 0)), wood, M.Wood, gloss)
	P(m, V(0.6, 0.5, 0.3), cf * CFrame.new(0, 1.08, 0), wood, M.Wood)
	P(m, V(0.14, 1.5, 0.06), cf * CFrame.new(0, 1.75, -0.18), dark, M.Wood)
	P(m, V(0.14, 0.9, 0.14), cf * CFrame.new(0, 2.35, -0.05), wood, M.Wood)
	P(m, V(0.16, 0.35, 0.16), cf * CFrame.new(0, 2.95, -0.05), wood, M.Wood)
	P(m, V(0.22, 0.22, 0.22), cf * CFrame.new(0, 3.18, -0.05), wood, M.Wood, BALL)
	for _, y in { 2.88, 3.0 } do
		P(m, V(0.4, 0.04, 0.04), cf * CFrame.new(0, y, -0.05), dark, M.Wood)
	end
	P(m, V(0.32, 0.12, 0.04), cf * CFrame.new(0, 0.9, -0.18), C.Ivory, M.Wood)
	P(m, V(0.2, 0.4, 0.04), cf * CFrame.new(0, 0.42, -0.17), dark, M.Wood)
	for _, x in { -0.04, 0.04 } do
		P(m, V(0.015, 2.3, 0.015), cf * CFrame.new(x, 1.6, -0.21), rgb(230, 230, 230), M.Metal, { shadow = false })
	end
	for _, x in { -0.25, 0.25 } do
		P(m, V(0.04, 0.35, 0.02), cf * CFrame.new(x, 0.95, -0.16), dark, M.SmoothPlastic)
	end
	-- the bow, leaning alongside
	rod(m, b, V(0.8, 0, 0.2), V(1.0, 3.0, 0.5), 0.05, dark, M.Wood)
	rod(m, b, V(0.73, 0.2, 0.2), V(0.92, 2.85, 0.48), 0.03, C.Ivory, M.Fabric)
	P(m, V(0.12, 0.2, 0.1), b * CFrame.new(0.78, 0.25, 0.22), dark, M.Wood)
	return 3.25
end

builders.ChampionRing = function(m, b)
	local gold = rgb(255, 196, 50)
	local shiny = { refl = 0.4 }
	P(m, V(1.2, 0.5, 1.0), b * CFrame.new(0, 0.25, 0), rgb(30, 30, 40), M.Leather)
	P(m, V(1.0, 0.06, 0.8), b * CFrame.new(0, 0.51, 0), rgb(120, 20, 40), M.Fabric)
	P(m, V(1.2, 0.9, 0.1), b * CFrame.new(0, 0.5, 0.5) * A(rad(15), 0, 0) * CFrame.new(0, 0.45, 0), rgb(30, 30, 40), M.Leather)
	local rc = b * CFrame.new(0, 0.95, -0.05)
	ring(m, rc * A(rad(90), 0, 0), 12, 0.32, V(0.18, 0.22, 0.09), gold, M.Metal, shiny)
	P(m, V(0.55, 0.25, 0.45), rc * CFrame.new(0, 0.42, 0), gold, M.Metal, shiny)
	P(m, V(0.3, 0.12, 0.3), rc * CFrame.new(0, 0.56, 0) * A(0, rad(45), 0), rgb(40, 80, 220), M.Glass, { refl = 0.5 })
	for i = 0, 3 do
		local a = rad(i * 90 + 45)
		P(m, V(0.08, 0.08, 0.08), rc * CFrame.new(math.sin(a) * 0.24, 0.56, math.cos(a) * 0.2), rgb(240, 244, 255), M.Glass, with(BALL, { refl = 0.6, shadow = false }))
	end
	return 1.6
end

builders.CollectorPlush = function(m, b)
	local fur, belly, pink = rgb(170, 120, 240), rgb(250, 230, 250), rgb(255, 150, 190)
	P(m, V(1.3, 1.3, 1.3), b * CFrame.new(0, 0.7, 0), fur, M.Fabric, BALL)
	P(m, V(0.8, 0.8, 0.8), b * CFrame.new(0, 0.65, -0.3), belly, M.Fabric, BALL)
	P(m, V(1.2, 1.2, 1.2), b * CFrame.new(0, 1.7, 0), fur, M.Fabric, BALL)
	for _, x in { -0.28, 0.28 } do
		local ear = b * CFrame.new(x, 2.55, 0) * A(0, 0, rad(-x * 40))
		P(m, V(0.28, 0.85, 0.18), ear, fur, M.Fabric)
		P(m, V(0.14, 0.65, 0.02), ear * CFrame.new(0, 0, -0.1), pink, M.Fabric)
		P(m, V(0.24, 0.24, 0.24), b * CFrame.new(x * 0.8, 1.78, -0.47), C.NearBlack, M.SmoothPlastic, with(BALL, { refl = 0.3 }))
		P(m, V(0.07, 0.07, 0.07), b * CFrame.new(x * 0.8 + 0.04, 1.84, -0.58), C.White, M.SmoothPlastic, BALL)
		P(m, V(0.45, 0.45, 0.45), b * CFrame.new(x * 2.2, 0.95, -0.1), fur, M.Fabric, BALL)
		P(m, V(0.5, 0.5, 0.5), b * CFrame.new(x * 1.25, 0.22, -0.35), fur, M.Fabric, BALL)
	end
	P(m, V(0.1, 0.1, 0.1), b * CFrame.new(0, 1.62, -0.59), pink, M.SmoothPlastic, BALL)
	P(m, V(0.25, 0.22, 0.04), b * CFrame.new(0, 0.75, -0.7) * A(0, 0, rad(45)), rgb(240, 60, 90), M.Fabric)
	local tag = P(m, V(0.4, 0.28, 0.03), b * CFrame.new(0.55, 0.45, -0.6) * A(0, rad(-20), rad(-10)), rgb(255, 200, 60), M.Metal, { refl = 0.3 })
	label(tag, "1/100", C.NearBlack)
	return 3.0
end

builders.BronzeHorse = function(m, b)
	local bronze = rgb(150, 100, 50)
	local mo = { refl = 0.25 }
	P(m, V(2.4, 0.5, 1.0), b * CFrame.new(0, 0.25, 0), rgb(40, 38, 36), M.Marble)
	P(m, V(0.8, 0.2, 0.03), b * CFrame.new(0, 0.28, -0.51), C.Champagne, M.Metal)
	local cf = b * A(0, rad(-20), 0)
	P(m, V(1.4, 0.55, 0.5), cf * CFrame.new(0, 1.55, 0), bronze, M.Metal, mo)
	P(m, V(0.6, 0.6, 0.6), cf * CFrame.new(-0.6, 1.55, 0), bronze, M.Metal, with(BALL, mo))
	P(m, V(0.62, 0.62, 0.62), cf * CFrame.new(0.6, 1.55, 0), bronze, M.Metal, with(BALL, mo))
	P(m, V(0.32, 0.85, 0.35), cf * CFrame.new(-0.83, 2.05, 0) * A(0, 0, rad(33)), bronze, M.Metal, mo)
	P(m, V(0.12, 0.8, 0.12), cf * CFrame.new(-0.7, 2.12, 0) * A(0, 0, rad(33)), rgb(120, 80, 40), M.Metal)
	P(m, V(0.65, 0.3, 0.28), cf * CFrame.new(-1.2, 2.35, 0) * A(0, 0, rad(35)), bronze, M.Metal, mo)
	P(m, V(0.08, 0.18, 0.08), cf * CFrame.new(-1.0, 2.65, 0), bronze, M.Metal)
	rod(m, cf, V(-0.6, 1.35, 0.15), V(-0.6, 0.5, 0.15), 0.14, bronze, M.Metal)
	rod(m, cf, V(-0.6, 1.35, -0.15), V(-0.85, 0.95, -0.15), 0.14, bronze, M.Metal)
	rod(m, cf, V(-0.85, 0.95, -0.15), V(-0.72, 0.7, -0.15), 0.12, bronze, M.Metal)
	rod(m, cf, V(0.6, 1.35, 0.15), V(0.7, 0.5, 0.15), 0.14, bronze, M.Metal)
	rod(m, cf, V(0.6, 1.35, -0.15), V(0.5, 0.5, -0.15), 0.14, bronze, M.Metal)
	rod(m, cf, V(0.95, 1.7, 0), V(1.25, 1.1, 0), 0.14, bronze, M.Metal)
	return 2.75
end

builders.Tiara = function(m, b)
	local silver, box = rgb(226, 230, 238), rgb(30, 30, 70)
	P(m, V(1.6, 0.35, 1.2), b * CFrame.new(0, 0.175, 0), box, M.Fabric)
	P(m, V(1.4, 0.04, 1.0), b * CFrame.new(0, 0.36, 0), rgb(40, 40, 100), M.Fabric)
	P(m, V(1.6, 1.0, 0.1), b * CFrame.new(0, 0.35, 0.6) * A(rad(15), 0, 0) * CFrame.new(0, 0.5, 0), box, M.Fabric)
	local function arc(a: number): (number, number)
		return math.sin(a) * 0.55, -math.cos(a) * 0.35 + 0.1
	end
	for i = -4, 4 do
		local a = rad(i * 18)
		local x, z = arc(a)
		local h = 0.25 + (4 - math.abs(i)) * 0.08
		local cf = b * CFrame.new(x, 0.38 + h / 2, z) * A(0, -a, 0)
		P(m, V(0.1, h, 0.04), cf, silver, M.Metal, { refl = 0.45 })
		local big = i == 0
		P(m, if big then V(0.18, 0.18, 0.18) else V(0.1, 0.1, 0.1), cf * CFrame.new(0, h / 2 + 0.05, 0), if big then rgb(60, 110, 255) else rgb(235, 245, 255), M.Glass, with(BALL, { refl = 0.6, transp = 0.1, shadow = false }))
		if i < 4 then
			local am = rad((i + 0.5) * 18)
			local bx, bz = arc(am)
			P(m, V(0.2, 0.06, 0.04), b * CFrame.new(bx, 0.42, bz) * A(0, -am, 0), silver, M.Metal, { refl = 0.45 })
		end
	end
	return 1.35
end

builders.RubyRing = function(m, b)
	local gold = rgb(255, 200, 60)
	P(m, V(1.0, 0.35, 0.8), b * CFrame.new(0, 0.175, 0), rgb(20, 20, 30), M.Leather)
	P(m, V(0.7, 0.25, 0.5), b * CFrame.new(0, 0.4, 0), rgb(120, 20, 40), M.Fabric)
	local rc = b * CFrame.new(0, 0.78, 0)
	ring(m, rc * A(rad(90), 0, 0), 12, 0.28, V(0.16, 0.12, 0.07), gold, M.Metal, { refl = 0.4 })
	for i = 0, 3 do
		local a = rad(i * 90 + 45)
		P(m, V(0.04, 0.22, 0.04), rc * CFrame.new(math.sin(a) * 0.12, 0.36, math.cos(a) * 0.12), gold, M.Metal)
	end
	P(m, V(0.36, 0.36, 0.36), rc * CFrame.new(0, 0.46, 0) * A(rad(45), 0, rad(45)), rgb(220, 20, 50), M.Glass, { refl = 0.5, transp = 0.15 })
	return 1.55
end

builders.SuitOfArmor = function(m, b)
	local steel = rgb(196, 200, 208)
	local mo = { refl = 0.35 }
	P(m, V(1.4, 0.15, 1.0), b * CFrame.new(0, 0.075, 0), rgb(70, 46, 32), M.Wood)
	for _, x in { -0.25, 0.25 } do
		P(m, V(0.32, 0.15, 0.5), b * CFrame.new(x, 0.22, -0.08), steel, M.Metal, mo)
		P(m, V(0.26, 0.6, 0.28), b * CFrame.new(x, 0.6, 0), steel, M.Metal, mo)
		P(m, V(0.24, 0.24, 0.24), b * CFrame.new(x, 0.95, -0.08), steel, M.Metal, with(BALL, mo))
		P(m, V(0.3, 0.55, 0.32), b * CFrame.new(x, 1.25, 0), steel, M.Metal, mo)
		P(m, V(0.22, 0.6, 0.24), b * CFrame.new(x * 2.85, 2.0, 0), steel, M.Metal, mo)
		P(m, V(0.2, 0.55, 0.22), b * CFrame.new(x * 2.85, 1.45, -0.05), steel, M.Metal, mo)
		P(m, V(0.26, 0.26, 0.26), b * CFrame.new(x * 2.85, 1.12, -0.08), steel, M.Metal, with(BALL, mo))
		P(m, V(0.5, 0.5, 0.5), b * CFrame.new(x * 2.6, 2.35, 0), steel, M.Metal, with(BALL, mo))
	end
	P(m, V(0.85, 0.35, 0.5), b * CFrame.new(0, 1.6, 0), steel, M.Metal, mo)
	P(m, V(0.95, 0.75, 0.55), b * CFrame.new(0, 2.15, 0), steel, M.Metal, mo)
	P(m, V(0.06, 0.7, 0.06), b * CFrame.new(0, 2.15, -0.28), steel, M.Metal, mo)
	P(m, V(0.15, 0.4, 0.4), up(b * CFrame.new(0, 2.58, 0)), steel, M.Metal, CYL)
	P(m, V(0.55, 0.6, 0.55), b * CFrame.new(0, 2.95, 0), steel, M.Metal, mo)
	P(m, V(0.4, 0.05, 0.04), b * CFrame.new(0, 3.0, -0.29), C.NearBlack, M.SmoothPlastic)
	P(m, V(0.08, 0.25, 0.4), b * CFrame.new(0, 3.37, 0.05), rgb(220, 40, 40), M.Fabric)
	return 3.5
end

builders.DoubloonChest = function(m, b)
	local wood, iron, gold = rgb(120, 74, 40), rgb(60, 60, 66), rgb(255, 200, 50)
	local shiny = { refl = 0.35 }
	P(m, V(2.0, 0.9, 1.2), b * CFrame.new(0, 0.45, 0), wood, M.Wood)
	local lid = b * CFrame.new(0, 0.9, 0.6) * A(rad(15), 0, 0)
	P(m, V(2.0, 1.2, 0.25), lid * CFrame.new(0, 0.6, 0.12), wood, M.Wood)
	for _, x in { -0.7, 0.7 } do
		P(m, V(0.12, 0.92, 1.22), b * CFrame.new(x, 0.45, 0), iron, M.Metal)
		P(m, V(0.12, 1.22, 0.27), lid * CFrame.new(x, 0.6, 0.12), iron, M.Metal)
	end
	P(m, V(1.8, 0.2, 1.0), b * CFrame.new(0, 0.95, 0), gold, M.Metal, shiny)
	P(m, V(0.7, 0.7, 0.7), b * CFrame.new(-0.35, 1.0, 0), gold, M.Metal, with(BALL, shiny))
	P(m, V(0.6, 0.6, 0.6), b * CFrame.new(0.4, 1.0, 0.05), gold, M.Metal, with(BALL, shiny))
	for i, o in { V(-0.7, 1.12, -0.3), V(0.1, 1.33, -0.2), V(0.75, 1.15, -0.25), V(-0.1, 1.38, 0.1) } do
		P(m, V(0.04, 0.3, 0.3), b * CFrame.new(o) * A(rad(i * 25), rad(i * 40), 0), gold, M.Metal, with(CYL, shiny))
	end
	P(m, V(0.3, 0.35, 0.05), b * CFrame.new(0, 0.7, -0.62), gold, M.Metal, shiny)
	for i = 1, 5 do
		P(m, V(0.04, 0.26, 0.26), up(b * CFrame.new(-0.7 + i * 0.25, 0.02, -0.8 - (i % 2) * 0.2)), gold, M.Metal, with(CYL, shiny))
	end
	return 2.05
end

builders.Pinball = function(m, b)
	local body, chrome = rgb(40, 60, 200), rgb(220, 222, 228)
	for _, x in { -0.6, 0.6 } do
		for _, z in { -1.05, 1.05 } do
			P(m, V(0.12, 0.95, 0.12), b * CFrame.new(x, 0.475, z), chrome, M.Metal)
		end
	end
	local tilt = b * CFrame.new(0, 1.15, 0) * A(rad(-6), 0, 0)
	P(m, V(1.4, 0.5, 2.4), tilt, body, M.SmoothPlastic, { refl = 0.1 })
	P(m, V(1.3, 0.02, 2.3), tilt * CFrame.new(0, 0.26, 0), rgb(140, 70, 230), M.SmoothPlastic)
	P(m, V(1.3, 0.03, 2.3), tilt * CFrame.new(0, 0.43, 0), rgb(220, 235, 255), M.Glass, { transp = 0.75, refl = 0.3, shadow = false })
	for i, c in { rgb(255, 60, 60), rgb(255, 220, 40), rgb(60, 200, 255) } do
		P(m, V(0.15, 0.3, 0.3), up(tilt * CFrame.new(-0.4 + (i - 1) * 0.4, 0.34, 0.4 + (i % 2) * 0.3)), c, M.Neon, CYL)
	end
	for _, s in { -1, 1 } do
		P(m, V(0.35, 0.08, 0.1), tilt * CFrame.new(s * 0.2, 0.3, -0.9) * A(0, rad(s * 25), 0), C.White, M.SmoothPlastic)
	end
	P(m, V(0.12, 0.12, 0.12), tilt * CFrame.new(0.1, 0.33, -0.4), chrome, M.Metal, with(BALL, { refl = 0.5 }))
	P(m, V(1.4, 1.5, 0.4), b * CFrame.new(0, 2.1, 1.15), body, M.SmoothPlastic)
	local glass = P(m, V(1.2, 1.1, 0.04), b * CFrame.new(0, 2.15, 0.93), C.NearBlack, M.SmoothPlastic)
	canvas(glass, function(f)
		grad(f, rgb(255, 90, 200), rgb(60, 40, 160), 90)
		blob(f, rgb(255, 230, 60), 0.5, 0.35, 0.5, 0.5, true)
		blob(f, rgb(20, 20, 30), 0.5, 0.86, 0.8, 0.16)
		blob(f, rgb(255, 120, 40), 0.5, 0.86, 0.6, 0.08)
	end)
	P(m, V(1.4, 0.15, 0.42), b * CFrame.new(0, 2.92, 1.15), rgb(255, 90, 190), M.Neon)
	P(m, V(0.06, 0.06, 0.25), b * CFrame.new(0.55, 1.1, -1.28), chrome, M.Metal)
	P(m, V(0.4, 0.3, 0.03), b * CFrame.new(0, 0.95, -1.22), chrome, M.Metal)
	return 3.0
end

builders.Meteorite = function(m, b)
	local rock, pit = rgb(70, 66, 64), rgb(40, 38, 36)
	P(m, V(0.2, 1.3, 1.3), up(b * CFrame.new(0, 0.1, 0)), rgb(60, 40, 30), M.Wood, CYL)
	P(m, V(0.5, 0.12, 0.03), b * CFrame.new(0, 0.1, -0.66), C.Champagne, M.Metal)
	for _, l in { { V(0, 0.75, 0), 1.1 }, { V(0.35, 0.65, 0.1), 0.85 }, { V(-0.3, 0.95, -0.05), 0.8 }, { V(0.1, 1.15, 0.15), 0.7 }, { V(-0.35, 0.55, 0.15), 0.7 }, { V(0.25, 1.0, -0.25), 0.55 } } do
		local s = l[2]
		P(m, V(s, s, s), b * CFrame.new(l[1]), rock, M.Slate, BALL)
	end
	for _, o in { V(-0.1, 0.8, -0.55), V(0.25, 0.6, -0.4), V(-0.35, 1.05, -0.38), V(0.3, 1.0, -0.5) } do
		P(m, V(0.16, 0.16, 0.16), b * CFrame.new(o), pit, M.Slate, BALL)
	end
	for _, o in { V(0.05, 1.25, -0.2), V(-0.5, 0.7, -0.2) } do
		P(m, V(0.2, 0.2, 0.2), b * CFrame.new(o), rgb(150, 150, 156), M.CorrodedMetal, BALL)
	end
	return 1.5
end

---------------------------------------------------------------- v4 Legendary (gold, metal, glass)
builders.PlatinumMic = function(m, b)
	local plat, gold = rgb(229, 228, 226), rgb(255, 200, 60)
	P(m, V(0.15, 1.2, 1.2), up(b * CFrame.new(0, 0.075, 0)), C.NearBlack, M.Metal, CYL)
	P(m, V(0.06, 1.25, 1.25), up(b * CFrame.new(0, 0.16, 0)), gold, M.Metal, with(CYL, { refl = 0.4 }))
	P(m, V(2.0, 0.09, 0.09), up(b * CFrame.new(0, 1.15, 0)), plat, M.Metal, with(CYL, { refl = 0.5 }))
	P(m, V(0.25, 0.18, 0.22), b * CFrame.new(0, 2.2, 0), gold, M.Metal, { refl = 0.4 })
	local cf = b * CFrame.new(0, 2.6, 0) * A(rad(-15), 0, 0)
	P(m, V(0.5, 0.28, 0.28), up(cf * CFrame.new(0, -0.25, 0)), plat, M.Metal, with(CYL, { refl = 0.5 }))
	P(m, V(0.08, 0.36, 0.36), up(cf), gold, M.Metal, with(CYL, { refl = 0.4 }))
	P(m, V(0.62, 0.62, 0.62), cf * CFrame.new(0, 0.3, 0), plat, M.DiamondPlate, with(BALL, { refl = 0.4 }))
	P(m, V(0.05, 0.64, 0.64), up(cf * CFrame.new(0, 0.3, 0)), gold, M.Metal, with(CYL, { refl = 0.4 }))
	return 3.2
end

builders.GoldMedal = function(m, b)
	local gold, walnut = rgb(255, 196, 40), C.Walnut
	P(m, V(1.2, 0.2, 0.7), b * CFrame.new(0, 0.1, 0), walnut, M.Wood)
	P(m, V(0.12, 1.9, 0.12), b * CFrame.new(0, 1.15, 0.25), walnut, M.Wood)
	P(m, V(0.12, 0.1, 0.45), b * CFrame.new(0, 2.05, 0.05), walnut, M.Wood)
	for _, s in { -1, 1 } do
		local cf = b * CFrame.new(s * 0.14, 1.62, -0.15) * A(0, 0, rad(-s * 18))
		P(m, V(0.28, 0.95, 0.03), cf, if s < 0 then rgb(220, 40, 50) else rgb(40, 80, 200), M.Fabric)
		P(m, V(0.08, 0.95, 0.035), cf, C.White, M.Fabric)
	end
	P(m, V(0.14, 0.14, 0.14), b * CFrame.new(0, 1.35, -0.15), gold, M.Metal, BALL)
	P(m, V(0.12, 0.75, 0.75), facing(b * CFrame.new(0, 0.95, -0.15)), gold, M.Metal, with(CYL, { refl = 0.45 }))
	P(m, V(0.04, 0.55, 0.55), facing(b * CFrame.new(0, 0.95, -0.22)), rgb(255, 220, 110), M.Metal, with(CYL, { refl = 0.4 }))
	for i = 0, 2 do
		P(m, V(0.28, 0.06, 0.03), b * CFrame.new(0, 0.95, -0.25) * A(0, 0, rad(i * 60)), rgb(220, 160, 30), M.Metal)
	end
	return 2.15
end

builders.GoldenDuck = function(m, b)
	P(m, V(1.6, 0.3, 1.6), b * CFrame.new(0, 0.15, 0), rgb(150, 20, 40), M.Fabric)
	for _, x in { -0.8, 0.8 } do
		P(m, V(0.2, 0.2, 0.2), b * CFrame.new(x, 0.15, -0.8), rgb(255, 200, 60), M.Metal, BALL)
	end
	local h = duck(m, b * CFrame.new(0, 0.28, 0), rgb(255, 196, 40), M.Metal, { refl = 0.45 })
	return h + 0.28
end

builders.MingVase = function(m, b)
	local por, blue = rgb(246, 246, 250), rgb(30, 60, 170)
	P(m, V(0.2, 1.1, 1.1), up(b * CFrame.new(0, 0.1, 0)), rgb(70, 30, 20), M.Wood, CYL)
	P(m, V(0.04, 1.12, 1.12), up(b * CFrame.new(0, 0.21, 0)), C.Champagne, M.Metal, CYL)
	P(m, V(0.2, 0.7, 0.7), up(b * CFrame.new(0, 0.3, 0)), por, M.SmoothPlastic, CYL)
	P(m, V(1.5, 1.5, 1.5), b * CFrame.new(0, 1.1, 0), por, M.SmoothPlastic, with(BALL, { refl = 0.15 }))
	P(m, V(0.08, 1.53, 1.53), up(b * CFrame.new(0, 1.1, 0)), blue, M.SmoothPlastic, CYL)
	P(m, V(0.1, 1.1, 1.1), up(b * CFrame.new(0, 1.65, 0)), blue, M.SmoothPlastic, CYL)
	P(m, V(0.9, 0.5, 0.5), up(b * CFrame.new(0, 2.2, 0)), por, M.SmoothPlastic, with(CYL, { refl = 0.15 }))
	P(m, V(0.08, 0.52, 0.52), up(b * CFrame.new(0, 2.35, 0)), blue, M.SmoothPlastic, CYL)
	P(m, V(0.12, 0.72, 0.72), up(b * CFrame.new(0, 2.68, 0)), blue, M.SmoothPlastic, CYL)
	-- a blue dragon winding round the belly
	local c = b * CFrame.new(0, 1.1, 0)
	for i = 0, 5 do
		local t, phi = -50 + i * 20, math.sin(i * 1.3) * 22 + 15
		P(m, V(0.24, 0.12, 0.06), c * A(0, rad(t), 0) * A(rad(phi), 0, 0) * CFrame.new(0, 0, -0.75) * A(0, 0, rad(i * 30)), blue, M.SmoothPlastic, { shadow = false })
	end
	for i = 0, 2 do
		P(m, V(0.18, 0.18, 0.18), c * A(0, rad(-35 + i * 35), 0) * A(rad(-25), 0, 0) * CFrame.new(0, 0, -0.7), blue, M.SmoothPlastic, BALL)
	end
	return 2.75
end

builders.RoyalCrown = function(m, b)
	local gold, velvet = rgb(255, 196, 50), rgb(150, 20, 40)
	local go = { refl = 0.4 }
	P(m, V(1.6, 0.35, 1.6), b * CFrame.new(0, 0.175, 0), velvet, M.Fabric)
	local c = b * CFrame.new(0, 0.35, 0)
	P(m, V(0.8, 0.8, 0.8), c * CFrame.new(0, 0.75, 0), velvet, M.Fabric, BALL)
	ring(m, c * CFrame.new(0, 0.3, 0), 8, 0.5, V(0.42, 0.4, 0.08), gold, M.Metal, go)
	local gems = { rgb(220, 20, 50), rgb(40, 90, 230), rgb(30, 190, 90), rgb(220, 20, 50) }
	for i = 1, 4 do
		P(m, V(0.14, 0.14, 0.14), c * A(0, rad(i * 90), 0) * CFrame.new(0, 0.3, 0.55), gems[i], M.Glass, with(BALL, { refl = 0.5 }))
		local pc = c * A(0, rad(i * 90 + 45), 0)
		P(m, V(0.12, 0.35, 0.06), pc * CFrame.new(0, 0.65, 0.5), gold, M.Metal, go)
		P(m, V(0.14, 0.14, 0.14), pc * CFrame.new(0, 0.88, 0.5), rgb(250, 246, 240), M.SmoothPlastic, with(BALL, { refl = 0.3 }))
	end
	for _, e in { V(-0.48, 0.5, 0), V(0.48, 0.5, 0), V(0, 0.5, -0.48), V(0, 0.5, 0.48) } do
		rod(m, c, e, V(0, 1.2, 0), 0.07, gold, M.Metal)
	end
	P(m, V(0.22, 0.22, 0.22), c * CFrame.new(0, 1.28, 0), gold, M.Metal, with(BALL, go))
	P(m, V(0.05, 0.25, 0.05), c * CFrame.new(0, 1.48, 0), gold, M.Metal, go)
	P(m, V(0.17, 0.05, 0.05), c * CFrame.new(0, 1.5, 0), gold, M.Metal, go)
	return 1.95
end

builders.Chandelier = function(m, b)
	local gold, crystal = rgb(240, 196, 90), rgb(235, 245, 255)
	local go = { refl = 0.35 }
	P(m, V(0.3, 0.3, 0.3), b * CFrame.new(0, 0.15, 0), gold, M.Metal, with(BALL, go))
	P(m, V(2.3, 0.12, 0.12), up(b * CFrame.new(0, 1.4, 0)), gold, M.Metal, with(CYL, go))
	P(m, V(0.5, 0.5, 0.5), b * CFrame.new(0, 0.85, 0), crystal, M.Glass, with(BALL, { refl = 0.5, transp = 0.2 }))
	P(m, V(0.12, 0.6, 0.6), up(b * CFrame.new(0, 2.0, 0)), gold, M.Metal, with(CYL, go))
	for i = 1, 6 do
		local a = rad(i * 60)
		local x, z = math.sin(a) * 0.9, math.cos(a) * 0.9
		rod(m, b, V(0, 0.9, 0), V(x, 1.15, z), 0.06, gold, M.Metal)
		P(m, V(0.1, 0.2, 0.2), up(b * CFrame.new(x, 1.2, z)), gold, M.Metal, CYL)
		P(m, V(0.16, 0.28, 0.16), b * CFrame.new(x, 1.43, z), rgb(255, 230, 170), M.Neon)
		P(m, V(0.12, 0.12, 0.12), b * CFrame.new(x, 0.98, z) * A(rad(45), 0, rad(45)), crystal, M.Glass, { refl = 0.6, transp = 0.1, shadow = false })
	end
	return 2.6
end

builders.PlatinumBar = function(m, b)
	local plat = rgb(228, 230, 234)
	P(m, V(1.6, 0.25, 1.0), b * CFrame.new(0, 0.125, 0), rgb(30, 30, 40), M.Fabric)
	local bar = b * CFrame.new(0, 0.45, 0) * A(0, rad(-10), 0)
	P(m, V(1.3, 0.4, 0.6), bar, plat, M.Metal, { refl = 0.5 })
	P(m, V(1.1, 0.06, 0.45), bar * CFrame.new(0, 0.22, 0), rgb(240, 242, 246), M.Metal, { refl = 0.5 })
	local s = P(m, V(0.7, 0.22, 0.02), bar * CFrame.new(0, 0, -0.31), rgb(200, 202, 208), M.Metal)
	label(s, "Pt 999.5", C.Slate, Palette.Fonts.Mono)
	local top = b * CFrame.new(0.1, 0.95, 0.2) * A(rad(25), rad(15), 0)
	P(m, V(1.2, 0.36, 0.55), top, plat, M.Metal, { refl = 0.5 })
	P(m, V(1.0, 0.05, 0.4), top * CFrame.new(0, 0.2, 0), rgb(240, 242, 246), M.Metal, { refl = 0.5 })
	return 1.3
end

builders.FirstComic = function(m, b)
	P(m, V(1.4, 0.2, 0.8), b * CFrame.new(0, 0.1, 0.05), rgb(255, 200, 60), M.Metal, { refl = 0.4 })
	local cf = b * CFrame.new(0, 0.2, 0.1) * A(rad(10), 0, 0)
	P(m, V(1.5, 2.1, 0.16), cf * CFrame.new(0, 1.05, 0), rgb(220, 235, 255), M.Glass, { transp = 0.5, refl = 0.3 })
	local lab = P(m, V(1.36, 0.35, 0.02), cf * CFrame.new(0, 1.88, -0.09), rgb(255, 200, 50), M.SmoothPlastic)
	label(lab, "ISSUE #1  9.8", C.NearBlack)
	local cover = P(m, V(1.2, 1.5, 0.02), cf * CFrame.new(0, 0.9, -0.05), C.White, M.SmoothPlastic)
	canvas(cover, function(f)
		grad(f, rgb(60, 140, 255), rgb(30, 40, 140), 90)
		blob(f, rgb(255, 220, 40), 0.5, 0.1, 0.92, 0.14)
		blob(f, rgb(240, 60, 60), 0.12, 0.1, 0.16, 0.12, true)
		blob(f, rgb(255, 80, 60), 0.5, 0.62, 0.35, 0.55, true)
		blob(f, rgb(255, 210, 170), 0.5, 0.33, 0.18, 0.14, true)
		blob(f, C.White, 0.8, 0.42, 0.25, 0.04)
		blob(f, C.White, 0.2, 0.52, 0.25, 0.04)
	end)
	P(m, V(0.04, 0.2, 0.2), facing(cf * CFrame.new(0.58, 1.88, -0.1)), rgb(200, 230, 255), M.Glass, with(CYL, { refl = 0.6 }))
	return 2.4
end

builders.AstroHelmet = function(m, b)
	local white = rgb(240, 240, 244)
	P(m, V(0.2, 1.2, 1.2), up(b * CFrame.new(0, 0.1, 0)), rgb(40, 42, 50), M.Metal, CYL)
	P(m, V(0.6, 0.3, 0.3), up(b * CFrame.new(0, 0.5, 0)), C.Steel, M.Metal, CYL)
	P(m, V(0.25, 1.3, 1.3), up(b * CFrame.new(0, 0.9, 0)), rgb(160, 164, 172), M.Metal, with(CYL, { refl = 0.3 }))
	P(m, V(1.8, 1.8, 1.8), b * CFrame.new(0, 1.85, 0), white, M.SmoothPlastic, with(BALL, { refl = 0.1 }))
	-- gold visor: a bigger-curved gold glass sphere bulging out of the front
	P(m, V(1.5, 1.5, 1.5), b * CFrame.new(0, 1.92, -0.22), rgb(255, 190, 60), M.Glass, with(BALL, { refl = 0.6 }))
	for _, x in { -1, 1 } do
		P(m, V(0.2, 0.25, 0.25), b * CFrame.new(x * 0.85, 2.1, -0.1), C.Steel, M.Metal)
		P(m, V(0.04, 0.18, 0.18), facing(b * CFrame.new(x * 0.85, 2.1, -0.24)), C.White, M.Neon, CYL)
		P(m, V(0.2, 0.2, 0.2), facing(b * CFrame.new(x * 0.45, 0.95, -0.62)), if x < 0 then C.Signal else rgb(40, 90, 220), M.Metal, CYL)
	end
	return 2.8
end

---------------------------------------------------------------- v4 Mythic (neon accents, one light)
builders.LostMasterpiece = function(m, b)
	local gold = rgb(255, 196, 60)
	local w, h = 2.6, 3.0
	local cf = b * CFrame.new(0, 0, -0.2) * A(rad(8), 0, 0) * CFrame.new(0, h / 2 + 0.05, 0)
	painting(m, b, gold, M.Metal, 0.36, function(f)
		grad(f, rgb(255, 150, 60), rgb(70, 40, 140), 270)
		blob(f, rgb(255, 230, 120), 0.7, 0.25, 0.22, 0.17, true)
		blob(f, rgb(30, 50, 110), 0.5, 0.82, 1.1, 0.4)
		blob(f, rgb(255, 200, 120), 0.7, 0.72, 0.08, 0.2)
		blob(f, rgb(20, 30, 20), 0.18, 0.55, 0.12, 0.7, true)
		local r = Random.new(1503)
		for _ = 1, 14 do
			blob(f, rgb(255, 240, 170), r:NextNumber(0.05, 0.95), r:NextNumber(0.04, 0.4), 0.03, 0.022, true)
		end
	end, w, h)
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			P(m, V(0.32, 0.32, 0.32), cf * CFrame.new(x * (w / 2 - 0.18), y * (h / 2 - 0.18), -0.18), rgb(255, 214, 110), M.Neon, BALL)
		end
	end
	P(m, V(0.7, 0.3, 0.14), cf * CFrame.new(0, h / 2 + 0.05, -0.08), gold, M.Metal, { refl = 0.4 })
	local lamp = P(m, V(0.5, 0.14, 0.2), cf * CFrame.new(0, h / 2 + 0.1, -0.35), C.DarkBronze, M.Metal)
	P(m, V(0.46, 0.04, 0.16), cf * CFrame.new(0, h / 2 + 0.02, -0.35), rgb(255, 230, 170), M.Neon)
	glow(lamp, rgb(255, 214, 150), 10, 2)
	return 3.35
end

builders.OceanSapphire = function(m, b)
	local blue, gold = rgb(20, 60, 200), rgb(255, 200, 60)
	P(m, V(0.9, 0.5, 0.9), b * CFrame.new(0, 0.25, 0), rgb(20, 24, 40), M.SmoothPlastic, { refl = 0.2 })
	P(m, V(0.06, 1.0, 1.0), up(b * CFrame.new(0, 0.5, 0)), rgb(80, 180, 255), M.Neon, CYL)
	for i = 0, 3 do
		local a = rad(i * 90 + 45)
		rod(m, b, V(math.sin(a) * 0.2, 0.5, math.cos(a) * 0.2), V(math.sin(a) * 0.26, 0.98, math.cos(a) * 0.26), 0.06, gold, M.Metal)
	end
	local g = b * CFrame.new(0, 1.2, 0)
	local gem = P(m, V(0.75, 0.75, 0.75), g * A(rad(45), rad(20), rad(45)), blue, M.Glass, { refl = 0.5, transp = 0.1 })
	P(m, V(0.62, 0.62, 0.62), g * A(0, rad(45), 0), rgb(40, 90, 230), M.Glass, { refl = 0.4, transp = 0.2 })
	for i = 0, 2 do
		P(m, V(0.6, 0.03, 0.02), g * CFrame.new(0, 0, -0.46) * A(0, 0, rad(i * 60)), C.White, M.Neon, { shadow = false })
	end
	glow(gem, rgb(80, 150, 255), 9, 3)
	return 1.85
end

builders.GoldToilet = function(m, b)
	local gold = rgb(255, 200, 50)
	local go = with(CYL, { refl = 0.5 })
	P(m, V(0.04, 1.1, 1.1), up(b * CFrame.new(0, 0.02, -0.1)), rgb(255, 230, 120), M.Neon, CYL)
	P(m, V(0.12, 0.85, 0.85), up(b * CFrame.new(0, 0.08, -0.1)), gold, M.Metal, go)
	P(m, V(0.6, 0.7, 0.7), up(b * CFrame.new(0, 0.42, -0.1)), gold, M.Metal, go)
	P(m, V(0.45, 1.25, 1.25), up(b * CFrame.new(0, 0.8, -0.25)), gold, M.Metal, go)
	P(m, V(0.45, 1.0, 1.0), up(b * CFrame.new(0, 0.8, -0.55)), gold, M.Metal, go)
	P(m, V(0.08, 1.3, 1.3), up(b * CFrame.new(0, 1.07, -0.25)), gold, M.Metal, go)
	P(m, V(0.08, 1.05, 1.05), up(b * CFrame.new(0, 1.07, -0.55)), gold, M.Metal, go)
	P(m, V(0.02, 0.75, 0.75), up(b * CFrame.new(0, 1.115, -0.4)), rgb(120, 220, 255), M.Neon, CYL)
	local tank = P(m, V(1.2, 1.0, 0.5), b * CFrame.new(0, 1.5, 0.55), gold, M.Metal, { refl = 0.5 })
	P(m, V(1.3, 0.12, 0.6), b * CFrame.new(0, 2.06, 0.55), gold, M.Metal, { refl = 0.5 })
	P(m, V(0.08, 1.25, 1.25), facing(b * CFrame.new(0, 1.7, 0.24)), gold, M.Metal, go)
	P(m, V(0.25, 0.06, 0.06), b * CFrame.new(-0.5, 1.85, 0.27), rgb(255, 230, 120), M.Metal, { refl = 0.5 })
	for _, o in { V(-0.9, 1.6, -0.3), V(0.85, 2.2, 0), V(0.7, 0.6, -0.9) } do
		P(m, V(0.14, 0.14, 0.14), b * CFrame.new(o) * A(rad(45), 0, rad(45)), rgb(255, 240, 160), M.Neon, { shadow = false })
	end
	glow(tank, rgb(255, 210, 100), 10, 2)
	return 2.15
end

builders.GoldenArcade = function(m, b)
	local s = 0.55
	local gold, dark = rgb(255, 196, 50), rgb(120, 80, 20)
	local go = { refl = 0.4 }
	local function at(x: number, y: number, z: number): CFrame
		return b * CFrame.new(x * s, y * s, z * s)
	end
	for _, x in { -1.15, 1.15 } do
		P(m, V(0.2, 6, 2.2) * s, at(x, 3, 0), gold, M.Metal, go)
		P(m, V(0.24, 0.24, 0.24) * s, at(x * 1.06, 4.4, -0.6), rgb(240, 244, 255), M.Glass, with(BALL, { refl = 0.6 }))
	end
	P(m, V(2.1, 6, 0.2) * s, at(0, 3, 1), dark, M.Metal)
	P(m, V(2.1, 3, 0.2) * s, at(0, 1.5, -1), gold, M.Metal, go)
	P(m, V(0.6, 0.7, 0.05) * s, at(0, 1.2, -1.12), rgb(200, 150, 40), M.Metal)
	P(m, V(0.08, 0.25, 0.05) * s, at(0, 1.3, -1.16), rgb(255, 60, 60), M.Neon)
	P(m, V(2.1, 0.3, 1) * s, at(0, 3.2, -0.9) * A(rad(-12), 0, 0), rgb(40, 40, 52), M.SmoothPlastic)
	P(m, V(0.1, 0.5, 0.1) * s, at(-0.5, 3.55, -0.95), C.NearBlack, M.Plastic)
	P(m, V(0.3, 0.3, 0.3) * s, at(-0.5, 3.8, -0.95), rgb(220, 20, 50), M.Glass, with(BALL, { refl = 0.4 }))
	for i, c in { rgb(255, 210, 40), rgb(60, 160, 255), rgb(60, 220, 120) } do
		P(m, V(0.08, 0.22, 0.22) * s, up(at(0.1 + i * 0.28, 3.42, -0.95)), c, M.Neon, CYL)
	end
	local screen = P(m, V(1.8, 1.5, 0.1) * s, at(0, 4.4, -0.55) * A(rad(-10), 0, 0), C.NearBlack, M.SmoothPlastic)
	canvas(screen, function(f)
		f.BackgroundColor3 = rgb(40, 20, 10)
		blob(f, rgb(255, 220, 80), 0.3, 0.35, 0.14, 0.12)
		blob(f, rgb(255, 220, 80), 0.55, 0.35, 0.14, 0.12)
		blob(f, rgb(255, 120, 40), 0.75, 0.3, 0.12, 0.1)
		blob(f, rgb(255, 255, 200), 0.5, 0.85, 0.2, 0.08)
	end)
	local marquee = P(m, V(2.1, 0.9, 0.3) * s, at(0, 5.65, -0.95), rgb(255, 220, 90), M.Neon)
	P(m, V(2.5, 0.2, 2.3) * s, at(0, 6.1, 0), gold, M.Metal, go)
	glow(marquee, rgb(255, 210, 90), 10, 2)
	return 6.2 * s
end

builders.MoonRock = function(m, b)
	local cool = rgb(140, 200, 255)
	P(m, V(1.3, 0.35, 1.3), b * CFrame.new(0, 0.175, 0), rgb(30, 32, 40), M.Metal)
	P(m, V(1.1, 0.04, 1.1), b * CFrame.new(0, 0.37, 0), cool, M.Neon)
	local pl = P(m, V(0.8, 0.18, 0.02), b * CFrame.new(0, 0.18, -0.66), C.Champagne, M.Metal)
	label(pl, "LUNAR SAMPLE", C.NearBlack, Palette.Fonts.Mono)
	local rock
	for _, l in { { V(0, 0.7, 0), 0.7 }, { V(0.2, 0.62, 0.1), 0.55 }, { V(-0.18, 0.8, -0.05), 0.5 }, { V(0.05, 0.92, 0.12), 0.45 } } do
		local s = l[2]
		rock = P(m, V(s, s, s), b * CFrame.new(l[1]), rgb(140, 140, 146), M.Slate, BALL)
	end
	P(m, V(1.0, 1.1, 1.1), up(b * CFrame.new(0, 0.89, 0)), rgb(220, 235, 255), M.Glass, with(CYL, { transp = 0.75, refl = 0.3, shadow = false }))
	P(m, V(0.12, 1.16, 1.16), up(b * CFrame.new(0, 1.45, 0)), rgb(200, 204, 212), M.Metal, with(CYL, { refl = 0.4 }))
	P(m, V(0.04, 0.5, 0.5), up(b * CFrame.new(0, 1.53, 0)), cool, M.Neon, CYL)
	glow(rock, cool, 8, 2)
	return 1.55
end

builders.TRexSkull = function(m, b)
	local bone, hole, tooth = rgb(214, 200, 170), rgb(36, 26, 22), rgb(240, 232, 210)
	P(m, V(2.6, 0.4, 1.2), b * CFrame.new(0, 0.2, 0), rgb(40, 36, 34), M.Slate)
	local cf = b * CFrame.new(0, 0.4, 0) * A(0, rad(-25), 0)
	P(m, V(1.2, 1.1, 0.9), cf * CFrame.new(0.6, 1.0, 0), bone, M.Concrete)
	P(m, V(1.3, 0.7, 0.7), cf * CFrame.new(-0.5, 1.05, 0), bone, M.Concrete)
	P(m, V(0.4, 0.55, 0.6), cf * CFrame.new(-1.25, 1.0, 0), bone, M.Concrete)
	P(m, V(2.0, 0.3, 0.6), cf * CFrame.new(-0.2, 0.45, 0) * A(0, 0, rad(8)), bone, M.Concrete)
	local eye
	for _, z in { -0.38, 0.38 } do
		P(m, V(0.36, 0.36, 0.36), cf * CFrame.new(0.55, 1.25, z), hole, M.SmoothPlastic, BALL)
		eye = P(m, V(0.18, 0.18, 0.18), cf * CFrame.new(0.55, 1.25, z * 1.18), rgb(255, 60, 40), M.Neon, BALL)
		P(m, V(0.3, 0.3, 0.3), cf * CFrame.new(0.45, 1.52, z * 0.8), bone, M.Concrete, BALL)
	end
	P(m, V(0.35, 0.3, 0.04), cf * CFrame.new(0.88, 0.95, -0.46), hole, M.SmoothPlastic)
	P(m, V(0.2, 0.12, 0.04), cf * CFrame.new(-1.15, 1.15, -0.31), hole, M.SmoothPlastic)
	for i = 0, 5 do
		P(m, V(0.1, 0.28, 0.1), cf * CFrame.new(-1.3 + i * 0.28, 0.6, -0.3) * A(0, 0, rad(5)), tooth, M.SmoothPlastic)
	end
	for i = 0, 4 do
		local x = -1.1 + i * 0.3
		P(m, V(0.09, 0.22, 0.09), cf * CFrame.new(x, 0.45 + (x + 0.2) * 0.14 + 0.24, -0.25), tooth, M.SmoothPlastic)
	end
	glow(eye, rgb(255, 80, 40), 8, 2)
	return 2.0
end

builders.PirateChest = function(m, b)
	local wood, iron, gold = rgb(84, 70, 48), rgb(50, 58, 56), rgb(255, 200, 50)
	local shiny = { refl = 0.35 }
	P(m, V(2.2, 1.0, 1.3), b * CFrame.new(0, 0.5, 0), wood, M.Wood)
	local lid = b * CFrame.new(0, 1.0, 0.65) * A(rad(15), 0, 0)
	P(m, V(2.2, 1.3, 0.25), lid * CFrame.new(0, 0.65, 0.12), wood, M.Wood)
	for _, x in { -0.75, 0.75 } do
		P(m, V(0.14, 1.02, 1.32), b * CFrame.new(x, 0.5, 0), iron, M.CorrodedMetal)
	end
	P(m, V(0.3, 0.3, 0.06), lid * CFrame.new(0, 0.75, -0.02), C.Ivory, M.SmoothPlastic)
	for _, a in { 40, -40 } do
		P(m, V(0.5, 0.07, 0.04), lid * CFrame.new(0, 0.5, -0.04) * A(0, 0, rad(a)), C.Ivory, M.SmoothPlastic)
	end
	local pile = P(m, V(2.0, 0.2, 1.1), b * CFrame.new(0, 1.05, 0), rgb(255, 214, 90), M.Neon)
	P(m, V(0.8, 0.8, 0.8), b * CFrame.new(-0.4, 1.1, 0), gold, M.Metal, with(BALL, shiny))
	P(m, V(0.65, 0.65, 0.65), b * CFrame.new(0.45, 1.1, 0.05), gold, M.Metal, with(BALL, shiny))
	for i, c in { rgb(220, 20, 50), rgb(40, 90, 230), rgb(30, 190, 90), rgb(170, 60, 220) } do
		P(m, V(0.2, 0.2, 0.2), b * CFrame.new(-0.75 + i * 0.32, 1.32 + (i % 2) * 0.12, -0.25) * A(rad(45), 0, rad(45)), c, M.Glass, { refl = 0.5 })
	end
	for i = 0, 3 do
		P(m, V(0.12, 0.12, 0.12), b * CFrame.new(0.8, 1.0 - i * 0.15, -0.67 - (i % 2) * 0.02), rgb(250, 246, 240), M.SmoothPlastic, with(BALL, { refl = 0.3 }))
	end
	for _, o in { V(-0.95, 0.25, -0.62), V(-0.85, 0.4, -0.64), V(0.9, 0.2, -0.62), V(-0.3, 0.12, -0.63), V(1.05, 0.7, 0.3) } do
		P(m, V(0.16, 0.16, 0.16), b * CFrame.new(o), rgb(170, 170, 160), M.Slate, BALL)
	end
	P(m, V(0.32, 0.38, 0.06), b * CFrame.new(0, 0.75, -0.67), gold, M.Metal, shiny)
	glow(pile, rgb(255, 200, 90), 10, 2)
	return 2.25
end

builders.GoldenIdol = function(m, b)
	local gold, stone = rgb(255, 190, 40), rgb(110, 100, 84)
	local go = { refl = 0.45 }
	P(m, V(1.2, 0.8, 1.2), b * CFrame.new(0, 0.4, 0), stone, M.Slate)
	P(m, V(1.22, 0.08, 1.22), b * CFrame.new(0, 0.55, 0), rgb(80, 255, 160), M.Neon)
	P(m, V(1.35, 0.12, 1.35), b * CFrame.new(0, 0.86, 0), rgb(90, 82, 70), M.Slate)
	local i = b * CFrame.new(0, 0.92, 0)
	P(m, V(1.0, 0.3, 0.6), i * CFrame.new(0, 0.15, -0.05), gold, M.Metal, go)
	P(m, V(0.7, 0.65, 0.5), i * CFrame.new(0, 0.6, 0), gold, M.Metal, go)
	for _, x in { -1, 1 } do
		P(m, V(0.18, 0.5, 0.2), i * CFrame.new(x * 0.42, 0.55, -0.1), gold, M.Metal, go)
		P(m, V(0.12, 0.35, 0.15), i * CFrame.new(x * 0.46, 1.25, 0), gold, M.Metal, go)
	end
	P(m, V(0.4, 0.15, 0.15), i * CFrame.new(0, 0.45, -0.3), gold, M.Metal, go)
	P(m, V(0.8, 0.7, 0.6), i * CFrame.new(0, 1.25, 0), gold, M.Metal, go)
	P(m, V(1.0, 0.2, 0.65), i * CFrame.new(0, 1.62, 0), gold, M.Metal, go)
	P(m, V(0.3, 0.4, 0.2), i * CFrame.new(0, 1.9, 0), gold, M.Metal, go)
	local eye
	for _, x in { -0.17, 0.17 } do
		eye = P(m, V(0.16, 0.1, 0.04), i * CFrame.new(x, 1.32, -0.31), rgb(60, 255, 140), M.Neon)
	end
	P(m, V(0.12, 0.2, 0.1), i * CFrame.new(0, 1.18, -0.33), gold, M.Metal, go)
	P(m, V(0.36, 0.06, 0.04), i * CFrame.new(0, 1.02, -0.31), rgb(150, 100, 20), M.Metal)
	glow(eye, rgb(80, 255, 150), 8, 2)
	return 3.05
end

---------------------------------------------------------------- v4 Secret (spectacular)
builders.AlienArtifact = function(m, b)
	local green, dark = rgb(90, 255, 120), rgb(24, 26, 34)
	P(m, V(0.3, 1.2, 1.2), up(b * CFrame.new(0, 0.15, 0)), dark, M.Metal, CYL)
	P(m, V(0.05, 1.25, 1.25), up(b * CFrame.new(0, 0.31, 0)), green, M.Neon, CYL)
	for k = 0, 2 do
		local a = rad(k * 120)
		rod(m, b, V(math.sin(a) * 0.5, 0.3, math.cos(a) * 0.5), V(math.sin(a) * 0.2, 1.0, math.cos(a) * 0.2), 0.1, dark, M.Metal)
	end
	local c = b * CFrame.new(0, 1.75, 0)
	P(m, V(0.9, 0.9, 0.9), c * A(rad(45), 0, rad(45)), rgb(60, 200, 90), M.Glass, { transp = 0.25, refl = 0.4 })
	local heart = P(m, V(0.4, 0.4, 0.4), c, green, M.Neon, BALL)
	ring(m, c * A(rad(70), 0, rad(20)), 12, 0.95, V(0.18, 0.06, 0.06), green, M.Neon, { shadow = false })
	ring(m, c * A(rad(-60), 0, rad(-30)), 8, 0.75, V(0.09, 0.09, 0.09), rgb(200, 255, 210), M.Neon, with(BALL, { shadow = false }))
	P(m, V(2.4, 2.4, 2.4), c, green, M.ForceField, with(BALL, { shadow = false }))
	glow(heart, green, 14, 3)
	return 2.95
end

builders.TimeMachine = function(m, b)
	local brass, copper, blue = rgb(220, 170, 70), rgb(190, 110, 60), rgb(90, 200, 255)
	P(m, V(0.25, 2.2, 2.2), up(b * CFrame.new(0, 0.125, 0)), copper, M.Metal, with(CYL, { refl = 0.3 }))
	P(m, V(0.06, 2.25, 2.25), up(b * CFrame.new(0, 0.27, 0)), blue, M.Neon, CYL)
	P(m, V(1.2, 0.3, 0.3), up(b * CFrame.new(0, 0.85, 0.2)), brass, M.Metal, CYL)
	-- the big clock, hands caught mid-spin
	local f = b * CFrame.new(0, 2.0, 0.2)
	P(m, V(0.16, 1.6, 1.6), facing(f), brass, M.Metal, with(CYL, { refl = 0.35 }))
	local face = P(m, V(0.17, 1.36, 1.36), facing(f * CFrame.new(0, 0, -0.01)), C.Ivory, M.SmoothPlastic, CYL)
	for i = 1, 12 do
		local a = rad(i * 30)
		P(m, V(0.05, 0.12, 0.03), f * CFrame.new(math.sin(a) * 0.56, math.cos(a) * 0.56, -0.1) * A(0, 0, -a), blue, M.Neon, { shadow = false })
	end
	P(m, V(0.05, 0.5, 0.03), f * CFrame.new(0, 0, -0.12) * A(0, 0, rad(-130)) * CFrame.new(0, 0.25, 0), C.NearBlack, M.Metal)
	P(m, V(0.04, 0.62, 0.03), f * CFrame.new(0, 0, -0.13) * A(0, 0, rad(40)) * CFrame.new(0, 0.31, 0), C.NearBlack, M.Metal)
	P(m, V(0.06, 0.14, 0.14), facing(f * CFrame.new(0, 0, -0.14)), brass, M.Metal, CYL)
	-- two smaller clocks orbiting
	for _, s in { -1, 1 } do
		local o = b * CFrame.new(s * 1.0, 1.3, -0.1) * A(rad(15), rad(s * 35), rad(s * 20))
		P(m, V(0.08, 0.6, 0.6), facing(o), brass, M.Metal, CYL)
		P(m, V(0.09, 0.5, 0.5), facing(o * CFrame.new(0, 0, -0.01)), C.Ivory, M.SmoothPlastic, CYL)
		P(m, V(0.03, 0.22, 0.02), o * CFrame.new(0, 0, -0.06) * A(0, 0, rad(s * 70)) * CFrame.new(0, 0.1, 0), C.NearBlack, M.Metal)
	end
	rod(m, b, V(0.5, 0.3, -0.6), V(0.6, 0.9, -0.75), 0.06, brass, M.Metal)
	P(m, V(0.14, 0.14, 0.14), b * CFrame.new(0.6, 0.92, -0.75), C.Signal, M.SmoothPlastic, BALL)
	P(m, V(2.6, 2.6, 2.6), b * CFrame.new(0, 1.6, 0.1), blue, M.ForceField, with(BALL, { shadow = false }))
	glow(face, blue, 12, 3)
	return 2.9
end

builders.DragonEgg = function(m, b)
	local shell, scale, ember = rgb(150, 30, 40), rgb(110, 20, 30), rgb(255, 130, 40)
	for i = 0, 5 do
		local a = rad(i * 60 + 15)
		rod(m, b, V(math.sin(a) * 0.9, 0.1, math.cos(a) * 0.9), V(math.sin(a + 2.2) * 0.9, 0.25, math.cos(a + 2.2) * 0.9), 0.14, rgb(40, 30, 26), M.Wood)
	end
	for i = 0, 3 do
		P(m, V(0.2, 0.2, 0.2), b * CFrame.new(math.sin(i * 1.7) * 0.6, 0.12, math.cos(i * 1.7) * 0.6), ember, M.Neon, BALL)
	end
	local egg = P(m, V(1.5, 1.5, 1.5), b * CFrame.new(0, 0.95, 0), shell, M.SmoothPlastic, with(BALL, { refl = 0.15 }))
	P(m, V(1.25, 1.25, 1.25), b * CFrame.new(0, 1.45, 0), shell, M.SmoothPlastic, with(BALL, { refl = 0.15 }))
	P(m, V(0.9, 0.9, 0.9), b * CFrame.new(0, 1.95, 0), shell, M.SmoothPlastic, with(BALL, { refl = 0.15 }))
	P(m, V(0.5, 0.5, 0.5), b * CFrame.new(0, 2.25, 0), shell, M.SmoothPlastic, with(BALL, { refl = 0.15 }))
	for i = 0, 9 do
		local row = if i < 5 then 0 else 1
		local yaw = rad(-80 + (i % 5) * 40 + row * 20)
		local r, y = if row == 0 then 0.72 else 0.56, if row == 0 then 1.1 else 1.7
		P(m, V(0.32, 0.32, 0.32), b * CFrame.new(math.sin(yaw) * r, y, -math.cos(yaw) * r), scale, M.Metal, with(BALL, { refl = 0.3 }))
	end
	for _, c in { { V(0.1, 1.5, -0.63), 25 }, { V(-0.12, 1.3, -0.66), -35 }, { V(0.05, 1.75, -0.52), -10 } } do
		P(m, V(0.05, 0.35, 0.03), b * CFrame.new(c[1]) * A(0, 0, rad(c[2])), ember, M.Neon, { shadow = false })
	end
	P(m, V(2.3, 2.3, 2.3), b * CFrame.new(0, 1.3, 0), ember, M.ForceField, with(BALL, { shadow = false }))
	glow(egg, ember, 12, 2.5)
	return 2.5
end

builders.GoldenGnome = function(m, b)
	local gold, bright = rgb(255, 200, 50), rgb(255, 230, 120)
	local go = { refl = 0.5 }
	P(m, V(0.3, 1.6, 1.6), up(b * CFrame.new(0, 0.15, 0)), rgb(30, 24, 40), M.Marble, CYL)
	P(m, V(0.06, 1.65, 1.65), up(b * CFrame.new(0, 0.3, 0)), bright, M.Neon, CYL)
	local g = b * CFrame.new(0, 0.3, 0)
	for _, x in { -0.22, 0.22 } do
		P(m, V(0.4, 0.3, 0.5), g * CFrame.new(x, 0.15, -0.05), gold, M.Metal, go)
		P(m, V(0.1, 0.1, 0.1), g * CFrame.new(x * 0.7, 1.95, -0.38), C.White, M.Glass, with(BALL, { refl = 0.6 }))
	end
	P(m, V(1.0, 1.1, 1.1), up(g * CFrame.new(0, 0.85, 0)), gold, M.Metal, with(CYL, go))
	P(m, V(0.15, 1.12, 1.12), up(g * CFrame.new(0, 0.75, 0)), rgb(200, 140, 30), M.Metal, CYL)
	P(m, V(0.2, 0.14, 0.04), g * CFrame.new(0, 0.75, -0.57), bright, M.Neon)
	local head = P(m, V(0.9, 0.9, 0.9), g * CFrame.new(0, 1.75, 0), gold, M.Metal, with(BALL, go))
	P(m, V(0.8, 0.8, 0.8), g * CFrame.new(0, 1.45, -0.25), bright, M.Metal, with(BALL, go))
	P(m, V(0.24, 0.24, 0.24), g * CFrame.new(0, 1.8, -0.45), gold, M.Metal, with(BALL, go))
	for i, s in { 1.0, 0.75, 0.5 } do
		P(m, V(0.32, s, s), up(g * CFrame.new(0, 2.05 + i * 0.3, 0.05 * i)), gold, M.Metal, with(CYL, go))
	end
	P(m, V(0.22, 0.22, 0.22), g * CFrame.new(0, 3.05, 0.18), bright, M.Neon, BALL)
	for _, o in { V(-0.9, 1.2, -0.2), V(0.9, 2.2, -0.2), V(-0.75, 2.6, 0), V(0.8, 0.8, -0.3) } do
		P(m, V(0.12, 0.12, 0.12), g * CFrame.new(o) * A(rad(45), 0, rad(45)), bright, M.Neon, { shadow = false })
	end
	P(m, V(2.6, 2.6, 2.6), g * CFrame.new(0, 1.6, 0), gold, M.ForceField, with(BALL, { shadow = false }))
	glow(head, rgb(255, 210, 90), 14, 3)
	return 3.45
end

builders.BlackStar = function(m, b)
	local violet = rgb(170, 90, 255)
	P(m, V(1.0, 0.8, 1.0), b * CFrame.new(0, 0.4, 0), rgb(20, 18, 28), M.Marble, { refl = 0.2 })
	P(m, V(0.7, 0.12, 0.7), b * CFrame.new(0, 0.86, 0), rgb(60, 30, 90), M.Fabric)
	for _, x in { -0.5, 0.5 } do
		for _, z in { -0.5, 0.5 } do
			P(m, V(0.06, 0.8, 0.06), b * CFrame.new(x, 0.4, z), violet, M.Neon)
		end
	end
	local g = b * CFrame.new(0, 1.65, 0)
	local gem = P(m, V(0.85, 0.85, 0.85), g * A(rad(45), rad(30), rad(45)), rgb(16, 12, 24), M.Glass, { refl = 0.7, transp = 0.05 })
	P(m, V(0.75, 0.75, 0.75), g * A(rad(10), rad(45), rad(-35)), rgb(30, 20, 44), M.Glass, { refl = 0.6 })
	P(m, V(0.65, 0.65, 0.65), g * A(0, 0, rad(45)), rgb(22, 16, 32), M.Glass, { refl = 0.6 })
	for i = 0, 3 do
		P(m, V(if i % 2 == 0 then 1.4 else 0.9, 0.04, 0.04), g * CFrame.new(0, 0, -0.55) * A(0, 0, rad(i * 45)), violet, M.Neon, { shadow = false })
	end
	ring(m, g * A(rad(75), 0, rad(-15)), 10, 1.05, V(0.12, 0.12, 0.12), C.White, M.Neon, with(BALL, { shadow = false }))
	P(m, V(1.9, 1.9, 1.9), g, rgb(140, 90, 255), M.ForceField, with(BALL, { shadow = false }))
	glow(gem, violet, 14, 3)
	return 2.6
end

-- Build an item's art at `base`. Returns the model and its height.
function ItemArt.build(art: string, base: CFrame): (Model, number)
	local m = Instance.new("Model")
	m.Name = "SOLD_Art_" .. art
	local f = builders[art]
	local h = 1
	if f then
		-- a broken builder must never break a reveal or a showroom: fall back to a box
		local ok, res = pcall(f, m, base)
		if ok and type(res) == "number" then
			h = res
		else
			m:ClearAllChildren()
			f = nil
		end
	end
	if not f then
		P(m, V(1, 1, 1), base * CFrame.new(0, 0.5, 0), C.Cardboard, M.Cardboard)
	end
	return m, h
end

function ItemArt.has(art: string): boolean
	return builders[art] ~= nil
end

return ItemArt
