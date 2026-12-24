--!strict
-- Valedorn's outer district at dusk: a burning street, the Banner Plaza, the walls and the upper city.
-- Town.build runs once on the server and also sets the lighting. All parts, no uploaded assets.

local Lighting = game:GetService("Lighting")

local Town = {}
Town.PLAZA = Vector3.new(0, 0, -120)
Town.RADIUS = 58

local v3, at, rgb = Vector3.new, CFrame.new, Color3.fromRGB
local Cylinder = Enum.PartType.Cylinder
local M = Enum.Material
local STONE, DARK, TIMBER, PLASTER = rgb(92, 88, 100), rgb(48, 46, 58), rgb(44, 32, 30), rgb(150, 136, 122)
local ROOF, GOLD, FLAME = rgb(62, 36, 42), rgb(196, 158, 86), rgb(255, 128, 48)

local root: Instance
local rng = Random.new(9)

local function turn(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

local function part(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, class: string?): BasePart
	local p = Instance.new((class or "Part") :: any) :: BasePart
	p.Size, p.CFrame, p.Color, p.Material, p.Anchored = size, cf, color, material or M.Slate, true
	p.Parent = root
	return p
end

local function disc(x: number, topY: number, z: number, radius: number, height: number, color: Color3, material: Enum.Material): BasePart
	local p = part(v3(height, radius * 2, radius * 2), at(x, topY - height / 2, z) * turn(0, 0, 90), color, material)
	;(p :: Part).Shape = Cylinder
	return p
end

local function light(p: BasePart, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness = color, range, brightness
	l.Parent = p
end

local function fire(pos: Vector3, size: number)
	local p = part(v3(1, 1, 1), at(pos), FLAME)
	p.Transparency, p.CanCollide, p.CanQuery = 1, false, false
	local f = Instance.new("Fire")
	f.Size, f.Heat = size, size * 1.2
	f.Color, f.SecondaryColor = rgb(255, 120, 40), rgb(120, 20, 20)
	f.Parent = p
	light(p, FLAME, size * 2.4, 2)
end

local function gable(cf: CFrame, width: number, height: number, depth: number, color: Color3)
	for _, s in { -1, 1 } do
		part(v3(depth, height, width / 2), cf * at(s * width / 4, height / 2, 0) * turn(0, -s * 90, 0), color, M.Slate, "WedgePart")
	end
end

-- A leaning timber house whose front faces local -Z.
local function house(cf: CFrame, width: number, floors: number, burning: boolean)
	part(v3(width, 9, 14), cf * at(0, 4.5, 0), STONE, M.Cobblestone)
	part(v3(3.4, 6.4, 0.4), cf * at(-width * 0.2, 3.2, -7.1), TIMBER, M.WoodPlanks)
	local y = 9
	for floor = 1, floors do
		local w, d = width + floor * 1.2, 14 + floor * 1.6
		part(v3(w, 8, d), cf * at(0, y + 4, 0), PLASTER:Lerp(DARK, 0.25), M.Plaster)
		for _, h in { 0.3, 7.7 } do
			part(v3(w + 0.4, 0.7, d + 0.4), cf * at(0, y + h, 0), TIMBER, M.Wood)
		end
		for i = 0, 3 do
			part(v3(0.7, 8, 0.4), cf * at(-w / 2 + w * i / 3, y + 4, -d / 2 - 0.1), TIMBER, M.Wood)
		end
		part(v3(0.5, 9, 0.4), cf * at(0, y + 4, -d / 2 - 0.12) * turn(0, 0, 42), TIMBER, M.Wood)
		for _, s in { -1, 1 } do
			local lit = burning or rng:NextNumber() < 0.45
			part(v3(w * 0.17, 3.4, 0.3), cf * at(s * w / 3, y + 4.2, -d / 2 - 0.1), if lit then FLAME else rgb(22, 22, 34), if lit then M.Neon else M.Glass)
		end
		y += 8
	end
	gable(cf * at(0, y, 0), width + floors * 1.2 + 3, 9 + floors * 2, 18 + floors, ROOF)
	part(v3(2.4, 11, 2.4), cf * at(width * 0.3, y + 8, 3), DARK, M.Brick)
	if burning then
		fire((cf * at(-width * 0.25, y + 5, -3)).Position, 20)
		fire((cf * at(width * 0.3, y - 3, -8)).Position, 12)
	end
end

-- A tall squad standard: two colours and a simple emblem of our own.
local function standard(pos: Vector3, facing: number, field: Color3, trim: Color3, emblem: string)
	local cf = at(pos) * turn(0, facing, 0)
	part(v3(0.8, 32, 0.8), cf * at(0, 16, 0), TIMBER, M.Wood)
	part(v3(10, 0.7, 0.7), cf * at(0, 30, -0.3), GOLD, M.Metal)
	part(v3(8.4, 19, 0.25), cf * at(0, 20, -0.7), field, M.Fabric)
	for _, s in { -1, 1 } do
		part(v3(0.7, 19, 0.3), cf * at(s * 3.9, 20, -0.72), trim, M.Fabric)
		part(v3(0.25, 4, 4.2), cf * at(s * 2.1, 8.5, -0.7) * turn(180, s * 90, 0), field, M.Fabric, "WedgePart")
	end
	local face = cf * at(0, 21.5, -0.95)
	if emblem == "Ring" then -- a ring broken by a blade
		for i = 0, 6 do
			part(v3(2.1, 0.55, 0.2), face * turn(0, 0, 35 + i * 48) * at(0, 2.4, 0), trim, M.Metal)
		end
		part(v3(0.6, 7.5, 0.24), face, trim, M.Metal)
	elseif emblem == "Sun" then
		for i = 0, 7 do
			part(v3(0.5, 2, 0.2), face * turn(0, 0, i * 45) * at(0, 2.7, 0), trim, M.Metal)
		end
		part(v3(2.4, 2.4, 0.24), face * turn(0, 0, 45), trim, M.Metal)
	elseif emblem == "Tower" then
		part(v3(2.4, 5, 0.2), face, trim, M.Metal)
		for i = -1, 1 do
			part(v3(0.9, 1.2, 0.2), face * at(i * 1.3, 3, 0), trim, M.Metal)
		end
	else -- Thorn
		for i = 0, 2 do
			part(v3(0.6, 5.4, 0.2), face * turn(0, 0, i * 60 + 15), trim, M.Metal)
		end
	end
end

local function tower(x: number, z: number, width: number, height: number, color: Color3)
	part(v3(width, height, width), at(x, height / 2, z), color, M.Brick)
	part(v3(width + 3, 4, width + 3), at(x, height, z), DARK, M.Brick)
	for side = 0, 3 do -- pointed roof
		part(v3(width / 2 + 1, width * 1.7, width / 2 + 1), at(x, height + 2 + width * 0.85, z) * turn(0, side * 90, 0) * at(-width / 4 - 0.5, 0, width / 4 + 0.5), ROOF, M.Slate, "CornerWedgePart")
	end
	for i = 1, math.floor(height / 22) do
		part(v3(width * 0.16, 7, width + 0.6), at(x, i * 20, z), FLAME, M.Neon)
	end
end

local function lighting()
	Lighting.ClockTime = 17.75
	Lighting.GeographicLatitude = 20
	Lighting.Brightness = 2.2
	Lighting.ExposureCompensation = 0.15
	Lighting.Ambient = rgb(98, 82, 104)
	Lighting.OutdoorAmbient = rgb(132, 104, 124)
	Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = 0.4, 0.4
	local function effect(class: string, props: { [string]: any })
		local e = Instance.new(class :: any) :: any
		for k, v in props do
			e[k] = v
		end
		e.Parent = Lighting
	end
	effect("Atmosphere", { Density = 0.34, Offset = 0.1, Color = rgb(190, 84, 74), Decay = rgb(70, 16, 32), Glare = 0.6, Haze = 2 })
	effect("BloomEffect", { Intensity = 0.5, Size = 24, Threshold = 1.5 })
	effect("ColorCorrectionEffect", { Saturation = 0.05, Contrast = 0.16, TintColor = rgb(255, 238, 232) })
end

function Town.build(): CFrame
	local folder = Instance.new("Folder")
	folder.Name = "Town"
	root = folder
	local c = Town.PLAZA

	-- Ground, street and plaza
	part(v3(700, 4, 700), at(0, -2.4, -120), rgb(52, 48, 52), M.Ground)
	part(v3(30, 1, 130), at(0, -0.35, 5), STONE, M.Cobblestone)
	disc(c.X, 0.2, c.Z, 66, 1, STONE, M.Cobblestone)
	disc(c.X, 0.35, c.Z, 40, 1, rgb(74, 70, 84), M.Slate)
	disc(c.X, 0.45, c.Z, 38, 1, rgb(108, 102, 116), M.Cobblestone)
	disc(c.X, 0.55, c.Z, 11, 1, DARK, M.Marble)
	for i = 1, 26 do -- scorch marks and cracks
		local a, d = rng:NextNumber(0, 6.28), rng:NextNumber(12, 56)
		part(v3(0.5, 0.1, rng:NextNumber(5, 13)), at(math.sin(a) * d, 0.52, c.Z + math.cos(a) * d) * turn(0, rng:NextNumber(0, 180), 0), rgb(24, 20, 24), M.Slate).CanCollide = false
	end

	-- Two rows of houses, some of them burning
	for i = 0, 4 do
		for _, s in { -1, 1 } do
			local z = 52 - i * 23
			house(at(s * (25 + rng:NextNumber(0, 2)), 0, z) * turn(rng:NextNumber(-1, 1), s * 90, 0), 17, if (i + s) % 3 == 0 then 2 else 1, (i * 2 + s) % 5 == 0)
		end
	end
	house(at(0, 0, 82) * turn(0, 0, 0), 26, 2, false)
	-- Houses around the plaza
	for i, a in { 40, 68, 96, 264, 292, 320 } do
		local dir = turn(0, a, 0)
		house(at(c) * dir * at(0, 0, 80) * turn(0, 0, 0), 24, 1 + i % 2, i % 3 == 1)
	end

	-- Rubble, carts and barricades to fight around
	for i = 1, 16 do
		local a = i / 16 * math.pi * 2 + 0.2
		local d = rng:NextNumber(44, 56)
		local s = rng:NextNumber(2, 5)
		if math.abs(math.sin(a) * d) > 14 then
			part(v3(s * 1.4, s, s), at(math.sin(a) * d, s * 0.35, c.Z + math.cos(a) * d) * turn(rng:NextNumber(-25, 25), rng:NextNumber(0, 180), rng:NextNumber(-25, 25)), STONE, M.Slate)
		end
	end
	for i, p in { v3(-20, 0.5, -84), v3(23, 0.5, -90), v3(-44, 0.5, -130), v3(40, 0.5, -152) } do
		fire(p, 9 + i)
	end
	for z = 50, -40, -30 do -- iron street lamps
		for _, s in { -1, 1 } do
			part(v3(0.6, 11, 0.6), at(s * 13, 5.5, z), DARK, M.Metal)
			local lamp = part(v3(1.6, 2.2, 1.6), at(s * 13, 12, z), rgb(255, 176, 96), M.Neon)
			light(lamp, rgb(255, 160, 90), 26, 1.4)
		end
	end

	-- The four squads that matter tonight
	standard(v3(-17, 0, -60), 180, rgb(20, 19, 25), GOLD, "Ring")
	standard(v3(17, 0, -60), 180, rgb(232, 226, 212), GOLD, "Sun")
	standard(v3(-52, 0, -96), 118, rgb(28, 58, 92), rgb(190, 200, 214), "Tower")
	standard(v3(52, 0, -96), 242, rgb(34, 72, 50), rgb(206, 178, 120), "Thorn")

	-- The first Crown Knight, broken at the shoulder
	local sx = c.X
	part(v3(16, 8, 16), at(sx, 4, c.Z - 72), DARK, M.Marble)
	part(v3(7, 14, 5), at(sx, 15, c.Z - 72), STONE, M.Marble)
	part(v3(11, 9, 6), at(sx, 26, c.Z - 72), STONE, M.Marble)
	part(v3(4, 4.6, 4), at(sx, 33, c.Z - 72), STONE, M.Marble)
	part(v3(3.4, 10, 3.4), at(sx + 7, 27, c.Z - 69) * turn(48, 0, 0), STONE, M.Marble)
	part(v3(1, 3, 27), at(sx + 7, 32, c.Z - 60) * turn(58, 0, 0), rgb(120, 116, 128), M.Marble)
	part(v3(14, 21, 1.6), at(sx, 20, c.Z - 76) * turn(8, 0, 0), STONE:Lerp(DARK, 0.4), M.Marble)

	-- Cathedral behind the statue
	local cz = c.Z - 128
	part(v3(60, 74, 40), at(0, 37, cz), DARK:Lerp(STONE, 0.4), M.Brick)
	gable(at(0, 74, cz), 64, 40, 44, ROOF)
	local rose = part(v3(1.5, 24, 24), at(0, 56, cz + 20.4) * turn(0, 90, 0), rgb(255, 70, 60), M.Neon)
	;(rose :: Part).Shape = Cylinder
	for i = 0, 5 do
		part(v3(1.2, 25, 2), at(0, 56, cz + 20.6) * turn(0, 0, i * 30), DARK, M.Metal)
	end
	part(v3(14, 26, 2), at(0, 13, cz + 20), rgb(24, 20, 26), M.WoodPlanks)
	for _, s in { -1, 1 } do
		tower(s * 38, cz + 6, 18, 112, DARK:Lerp(STONE, 0.3))
	end

	-- City wall and the upper city, climbing out of the smoke
	for i = -9, 9 do
		local a = 180 + i * 13
		local cf = at(c) * turn(0, a, 0)
		part(v3(62, 86, 16), cf * at(0, 43, 245) * turn(0, 0, 0), DARK, M.Brick)
		for k = -2, 2 do
			part(v3(7, 8, 17), cf * at(k * 12, 90, 245), DARK, M.Brick)
		end
	end
	for i = 1, 15 do
		local x = (i - 8) * 27 + rng:NextNumber(-7, 7)
		tower(x, c.Z - 292 - rng:NextNumber(0, 40), rng:NextNumber(15, 26), 130 + 95 * (1 - math.abs(i - 8) / 8) + rng:NextNumber(0, 30), DARK:Lerp(rgb(90, 52, 66), 0.35))
	end

	-- A blade the size of a street, left in the wall by whatever came last time
	local giant = at(-128, 66, c.Z - 128) * turn(16, 0, -20)
	part(v3(20, 190, 5), giant, rgb(38, 38, 48), M.CorrodedMetal)
	part(v3(5, 178, 5.4), giant * at(-7, 0, 0), rgb(150, 26, 38), M.Metal)
	part(v3(58, 8, 9), giant * at(0, 98, 0), rgb(30, 29, 38), M.Metal)
	part(v3(7, 44, 7), giant * at(0, 122, 0), TIMBER, M.Wood)

	-- Drifting ash
	local ash = part(v3(150, 1, 260), at(0, 46, -70), rgb(0, 0, 0))
	ash.Transparency, ash.CanCollide, ash.CanQuery = 1, false, false
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(rgb(255, 150, 90), rgb(90, 80, 84))
	e.LightEmission, e.Rate, e.Lifetime, e.Speed = 0.6, 90, NumberRange.new(7, 11), NumberRange.new(3, 7)
	e.EmissionDirection, e.SpreadAngle = Enum.NormalId.Bottom, Vector2.new(35, 35)
	e.Size = NumberSequence.new(0.28)
	e.Parent = ash

	local spawnCf = at(0, 0.6, 48)
	local pad = Instance.new("SpawnLocation")
	pad.Size, pad.CFrame, pad.Anchored, pad.Duration = v3(8, 0.2, 8), spawnCf, true, 0
	pad.Transparency, pad.CanCollide = 1, false
	pad.Parent = root
	for _, d in pad:GetChildren() do
		d:Destroy() -- the default spawn decal
	end

	lighting()
	folder.Parent = workspace
	return spawnCf
end

return Town
