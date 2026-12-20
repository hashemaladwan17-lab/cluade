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

local function painting(m: Model, b: CFrame, frameColor: Color3, frameMat: Enum.Material, thick: number, paint: (Frame) -> ()): number
	-- leaning against the wall behind it, tilted back a touch
	local cf = b * CFrame.new(0, 0, -0.2) * A(rad(8), 0, 0) * CFrame.new(0, 2.25, 0)
	local w, h = 3.2, 4.4
	P(m, V(w - thick, h - thick, 0.06), cf, rgb(40, 36, 30), M.Fabric)
	local canvasPart = P(m, V(w - thick * 2, h - thick * 2, 0.04), cf * CFrame.new(0, 0, -0.04), C.Ivory, M.SmoothPlastic)
	canvas(canvasPart, paint)
	for _, s in { -1, 1 } do
		P(m, V(thick, h, 0.22), cf * CFrame.new(s * (w - thick) / 2, 0, -0.05), frameColor, frameMat)
		P(m, V(w, thick, 0.22), cf * CFrame.new(0, s * (h - thick) / 2, -0.05), frameColor, frameMat)
	end
	return 4.4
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

-- Build an item's art at `base`. Returns the model and its height.
function ItemArt.build(art: string, base: CFrame): (Model, number)
	local m = Instance.new("Model")
	m.Name = "SOLD_Art_" .. art
	local f = builders[art]
	local h = 1
	if f then
		h = f(m, base)
	else
		P(m, V(1, 1, 1), base * CFrame.new(0, 0.5, 0), C.Cardboard, M.Cardboard)
	end
	return m, h
end

function ItemArt.has(art: string): boolean
	return builders[art] ~= nil
end

return ItemArt
