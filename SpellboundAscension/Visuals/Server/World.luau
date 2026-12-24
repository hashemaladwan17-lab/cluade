--!strict
-- Builds the academy island (six training crystals, the fusion table, the ascension altar) and then three
-- regions in a line, each an enemy arena followed by a boss platform. All parts, no uploaded assets.
-- Call World.build once from the server. It also sets the Lighting for the scene.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Elements = require(ReplicatedStorage:WaitForChild("SpellboundVisuals"):WaitForChild("Elements")) :: any

export type RegionAnchors = {
	arrival: CFrame, -- where travelling players appear
	center: Vector3,
	enemySpawns: { CFrame },
	bossSpawn: CFrame,
	bossCenter: Vector3,
}
export type Anchors = {
	spawn: CFrame,
	crystals: { BasePart }, -- attribute Element names each one
	regions: { RegionAnchors },
	altar: BasePart,
	fusionTable: BasePart,
}

local World = {}

local v3, at, turn = Vector3.new, CFrame.new, CFrame.Angles
local Block, Ball, Cylinder = Enum.PartType.Block, Enum.PartType.Ball, Enum.PartType.Cylinder
local M = Enum.Material
local rgb = Color3.fromRGB

local GRASS, SOIL, STONE = rgb(104, 186, 150), rgb(92, 74, 122), rgb(142, 136, 164)
local PALE, GOLD, WOOD = rgb(206, 200, 222), rgb(222, 176, 84), rgb(70, 46, 58)
local LEAVES = { rgb(236, 120, 168), rgb(206, 88, 150), rgb(250, 164, 196) }

local REGION_LENGTH = 260
World.ARENA_RADIUS = 52 -- the walkable part enemies stay inside
World.BOSS_RADIUS = 44

type Theme = { ground: Color3, inlay: Color3, accent: Color3, rock: Color3, material: Enum.Material }
local THEMES: { Theme } = {
	{ ground = rgb(142, 126, 178), inlay = rgb(110, 92, 152), accent = rgb(178, 96, 255), rock = PALE, material = M.Slate },
	{ ground = rgb(104, 64, 58), inlay = rgb(62, 40, 44), accent = rgb(255, 104, 40), rock = rgb(70, 50, 54), material = M.Basalt },
	{ ground = rgb(196, 226, 246), inlay = rgb(140, 186, 226), accent = rgb(80, 190, 255), rock = rgb(222, 240, 255), material = M.Glacier },
}

local root: Instance
local rng: Random

local function part(shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, parent: Instance?): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or M.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent or root
	return p
end

-- An upright cylinder whose top sits at topY.
local function disc(x: number, topY: number, z: number, radius: number, height: number, color: Color3, material: Enum.Material?): Part
	return part(Cylinder, v3(height, radius * 2, radius * 2), at(x, topY - height / 2, z) * turn(0, 0, math.pi / 2), color, material)
end

local function float(inst: PVInstance, spin: number, bob: number)
	inst:SetAttribute("Spin", spin)
	inst:SetAttribute("Bob", bob)
	inst:SetAttribute("Phase", rng:NextNumber(0, 6.28))
	CollectionService:AddTag(inst, "SpellboundFloat")
end

local function glow(p: BasePart, color: Color3, range: number)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = 1.6
	light.Parent = p
end

local function island(x: number, z: number, radius: number, top: Color3, topMaterial: Enum.Material)
	disc(x, 0, z, radius, 4, top, topMaterial)
	disc(x, -3.9, z, radius * 0.97, 8, SOIL, M.Slate)
	for i = 1, 5 do -- tapering underside
		local r = radius * (0.95 - i * 0.16)
		disc(x + rng:NextNumber(-3, 3), -10 - i * 9, z + rng:NextNumber(-3, 3), r, 12, SOIL:Lerp(Color3.new(0, 0, 0), i * 0.08), M.Slate)
	end
end

-- A pointed eight-sided crystal, made from two rings of corner wedges.
local function crystal(center: CFrame, width: number, height: number, color: Color3, material: Enum.Material, parent: Instance)
	for flip = 0, 1 do
		for quarter = 0, 3 do
			local p = Instance.new("CornerWedgePart")
			p.Size = v3(width / 2, height / 2, width / 2)
			-- A corner wedge's peak is over its +X, -Z corner, so this offset puts every peak on the axis.
			p.CFrame = center * turn(flip * math.pi, quarter * math.pi / 2, 0) * at(-width / 4, height / 4, width / 4)
			p.Color = color
			p.Material = material
			p.Anchored = true
			p.CanCollide = false
			p.Parent = parent
		end
	end
end

local function lantern(x: number, z: number, color: Color3)
	part(Block, v3(0.8, 9, 0.8), at(x, 4.5, z), WOOD, M.Wood)
	local lamp = part(Block, v3(1.8, 2.4, 1.8), at(x, 10, z), color, M.Neon)
	part(Block, v3(2.6, 0.5, 2.6), at(x, 11.4, z), WOOD, M.Wood)
	glow(lamp, color, 26)
end

local function bridge(zStart: number, zEnd: number)
	local length = math.abs(zEnd - zStart)
	local mid = (zStart + zEnd) / 2
	part(Block, v3(18, 2, length), at(0, -0.95, mid), STONE, M.Cobblestone)
	for _, s in { -1, 1 } do
		part(Block, v3(1.2, 3, length), at(s * 9, 1, mid), PALE, M.Marble)
	end
end

local function tree(x: number, y: number, z: number, size: number)
	local h = 11 * size
	part(Block, v3(1.8 * size, h, 1.8 * size), at(x, y + h / 2, z) * turn(0, rng:NextNumber(0, 3), 0.06), WOOD, M.Wood)
	for i = 1, 5 do
		local d = rng:NextNumber(7, 10) * size
		local offset = v3(rng:NextNumber(-4, 4), rng:NextNumber(-1, 4), rng:NextNumber(-4, 4)) * size
		local leaf = part(Ball, Vector3.one * d, at(v3(x, y + h, z) + offset), LEAVES[i % #LEAVES + 1])
		leaf.CanCollide = false
	end
end

local function bookshelf(cf: CFrame, height: number)
	part(Block, v3(14, height, 3), cf * at(0, height / 2, 0), WOOD, M.Wood)
	for row = 1, math.floor(height / 4) do
		local x = -6
		while x < 5.6 do
			local w, h = rng:NextNumber(0.6, 1.3), rng:NextNumber(2.2, 3.1)
			local el = Elements.get(Elements.ORDER[rng:NextInteger(1, 6)])
			local book = part(Block, v3(w, h, 1), cf * at(x + w / 2, row * 4 - 3.4 + h / 2, -1.3), el.dark:Lerp(el.main, 0.35))
			book.CanCollide = false
			x += w + 0.1
		end
	end
end

-- The open spellbook that floats over the fusion table.
local function giantBook()
	local book = Instance.new("Model")
	book.Name = "GreatSpellbook"
	local spine = part(Block, v3(1.4, 1.2, 17), at(0, 25, 0), GOLD, M.Metal, book)
	for _, s in { -1, 1 } do
		local tilt = at(0, 25, 0) * turn(0, 0, s * 0.28)
		part(Block, v3(12.6, 0.7, 17), tilt * at(s * 6.4, -0.4, 0), rgb(58, 26, 92), M.SmoothPlastic, book)
		part(Block, v3(11.6, 0.9, 15.6), tilt * at(s * 6, 0.4, 0), rgb(244, 232, 204), M.SmoothPlastic, book)
		for line = 1, 6 do
			part(Block, v3(9, 0.1, 0.5), tilt * at(s * 6, 0.9, -7 + line * 2), Elements.get(Elements.ORDER[line]).main, M.Neon, book)
		end
	end
	book.PrimaryPart = spine
	glow(spine, rgb(206, 160, 255), 60)
	book.Parent = root
	for _, p in book:GetChildren() do
		if p:IsA("BasePart") then
			p.CanCollide = false
		end
	end
	book:PivotTo(at(0, 27, 0) * turn(math.rad(55), 0, 0)) -- pages face the spawn
	float(book, 0, 1.4)
end

local function lighting()
	Lighting.ClockTime = 17.1
	Lighting.Brightness = 2.6
	Lighting.ExposureCompensation = 0.05
	Lighting.Ambient = rgb(128, 112, 160)
	Lighting.OutdoorAmbient = rgb(164, 146, 196)
	Lighting.EnvironmentDiffuseScale = 0.6
	local function effect(class: string, props: { [string]: any })
		local e = Lighting:FindFirstChildOfClass(class) or Instance.new(class)
		for k, v in props do
			(e :: any)[k] = v
		end
		e.Parent = Lighting
	end
	effect("Atmosphere", { Density = 0.26, Offset = 0.2, Color = rgb(206, 160, 214), Decay = rgb(92, 60, 140), Glare = 0.2, Haze = 1.4 })
	effect("BloomEffect", { Intensity = 0.35, Size = 20, Threshold = 1.6 })
	effect("ColorCorrectionEffect", { Saturation = 0.18, Contrast = 0.08 })
end

-- Slow drifting motes over an island.
local function motes(center: Vector3, width: number, color: Color3)
	local box = part(Block, v3(width, 30, width), at(center + v3(0, 16, 0)), color)
	box.Transparency = 1
	box.CanCollide = false
	box.CanQuery = false
	box.CanTouch = false
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.Rate = 14
	e.Lifetime = NumberRange.new(5, 9)
	e.Speed = NumberRange.new(0.5, 1.6)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.45), NumberSequenceKeypoint.new(1, 0) })
	e.Parent = box
end

local function prompt(target: BasePart, panel: string, label: string)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = label
	p.ObjectText = panel
	p.HoldDuration = 0
	p.MaxActivationDistance = 13
	p.RequiresLineOfSight = false
	p.Name = "SpellboundPanel"
	p.Parent = target
end

-- Jagged spikes, broken pillars and glowing cracks give each region its own silhouette.
local function dressArena(z: number, radius: number, theme: Theme, index: number)
	for i = 1, 14 do
		local a = (i + rng:NextNumber(-0.2, 0.2)) / 14 * math.pi * 2
		local pos = v3(math.sin(a) * radius, 0, z + math.cos(a) * radius)
		if math.abs(pos.X) > 15 then -- leave both bridges open
			local h = rng:NextNumber(7, 20)
			if index == 1 then
				part(Block, v3(4, h, 4), at(pos + v3(0, h / 2, 0)) * turn(0, a, 0), theme.rock, M.Marble)
				part(Block, v3(5.4, 1.2, 5.4), at(pos + v3(0, h + 0.4, 0)) * turn(0, a, 0), theme.rock, M.Marble)
			else
				crystal(at(pos + v3(0, h * 0.25, 0)) * turn(rng:NextNumber(-0.3, 0.3), a, rng:NextNumber(-0.3, 0.3)), h * 0.5, h * 2, theme.rock, theme.material, root)
				if i % 2 == 0 then
					crystal(at(pos + v3(3, h * 0.1, 0)) * turn(0.3, a, 0.3), h * 0.22, h, theme.accent, M.Neon, root)
				end
			end
		end
	end
	for i = 1, 9 do
		local a = rng:NextNumber(0, 6.28)
		local d = rng:NextNumber(12, radius - 14)
		local crack = part(Block, v3(0.5, 0.12, rng:NextNumber(6, 14)), at(math.sin(a) * d, 0.55, z + math.cos(a) * d) * turn(0, rng:NextNumber(0, 6), 0), theme.accent, M.Neon)
		crack.CanCollide = false
		crack.Transparency = 0.25
	end
end

local function region(index: number, theme: Theme): RegionAnchors
	local arenaZ = -190 - (index - 1) * REGION_LENGTH
	local bossZ = arenaZ - 130

	-- Arena
	bridge(arenaZ + 93, arenaZ + 58)
	island(0, arenaZ, 62, theme.ground, theme.material)
	disc(0, 0.2, arenaZ, 30, 0.6, theme.inlay, M.Slate)
	disc(0, 0.3, arenaZ, 8, 0.6, theme.accent, M.Neon).Transparency = 0.5
	dressArena(arenaZ, 57, theme, index)
	local center = v3(0, 0.4, arenaZ)
	local enemySpawns: { CFrame } = {}
	for i = 1, 8 do
		local a = (i - 0.5) / 8 * math.pi * 2
		table.insert(enemySpawns, CFrame.lookAt(center + v3(math.sin(a) * 38, 0, math.cos(a) * 38), center))
	end

	-- Boss platform and its gate
	bridge(arenaZ - 60, arenaZ - 80)
	island(0, bossZ, 54, theme.ground:Lerp(Color3.new(0, 0, 0), 0.25), theme.material)
	disc(0, 0.2, bossZ, 40, 0.6, theme.accent:Lerp(Color3.new(0, 0, 0), 0.35), M.Marble)
	disc(0, 0.4, bossZ, 37, 0.6, theme.inlay:Lerp(Color3.new(0, 0, 0), 0.4), M.Marble)
	local gateZ = arenaZ - 82
	for _, s in { -1, 1 } do
		part(Block, v3(6, 34, 6), at(s * 13, 17, gateZ), theme.rock, M.Marble)
		crystal(at(s * 13, 38, gateZ), 5, 10, theme.accent, M.Neon, root)
		lantern(s * 30, bossZ + 30, theme.accent)
	end
	part(Block, v3(38, 6, 7), at(0, 34, gateZ), theme.rock, M.Marble)
	part(Block, v3(12, 1, 0.4), at(0, 34, gateZ + 3.8), theme.accent, M.Neon)
	dressArena(bossZ, 50, theme, index)

	motes(center, 110, theme.accent)
	motes(v3(0, 0, bossZ), 90, theme.accent)

	-- Barrier to the next region. The client opens it once the server says that region is unlocked;
	-- the server also refuses damage in locked regions, so walking around it gains nothing.
	if index < #THEMES then
		local barrier = part(Block, v3(20, 22, 1), at(0, 10, bossZ - 56), THEMES[index + 1].accent, M.ForceField)
		barrier.Name = "RegionBarrier"
		barrier:SetAttribute("Region", index + 1)
		CollectionService:AddTag(barrier, "SpellboundBarrier")
	end

	return {
		arrival = CFrame.lookAt(v3(0, 0.4, arenaZ + 72), center),
		center = center,
		enemySpawns = enemySpawns,
		bossSpawn = CFrame.lookAt(v3(0, 0.4, bossZ - 14), v3(0, 0.4, 0)),
		bossCenter = v3(0, 0.4, bossZ),
	}
end

function World.build(parent: Instance): Anchors
	local folder = Instance.new("Folder")
	folder.Name = "SpellboundWorld"
	root = folder
	rng = Random.new(7) -- fixed seed, so every server looks the same

	-- Academy island
	island(0, 0, 100, GRASS, M.Grass)
	disc(0, 0.3, 0, 52, 1, STONE, M.Cobblestone)
	disc(0, 0.6, 0, 22, 1, PALE, M.Marble)
	part(Block, v3(16, 0.6, 50), at(0, 0.1, 74), STONE, M.Cobblestone)
	part(Block, v3(16, 0.6, 50), at(0, 0.1, -74), STONE, M.Cobblestone)

	-- Fusion table and the great book
	disc(0, 1.6, 0, 11, 2, STONE, M.Marble)
	local fusionTable = disc(0, 4.4, 0, 5, 3, rgb(58, 26, 92), M.Marble)
	fusionTable.Name = "FusionTable"
	disc(0, 4.7, 0, 4.2, 0.4, GOLD, M.Neon)
	giantBook()

	-- Training ring
	local crystals: { BasePart } = {}
	for i, id in Elements.ORDER do
		local el = Elements.get(id)
		local a = (i - 0.5) / 6 * math.pi * 2
		local x, z = math.sin(a) * 36, math.cos(a) * 36
		local plinth = disc(x, 2.4, z, 4.5, 3, STONE, M.Marble)
		plinth.Name = "Crystal" .. id
		plinth:SetAttribute("Element", id)
		disc(x, 2.6, z, 3.6, 0.4, el.main, M.Neon)
		local gem = Instance.new("Model")
		gem.Name = "Gem" .. id
		local core = part(Ball, Vector3.one, at(x, 9.5, z), el.light, M.Neon, gem)
		crystal(at(x, 9.5, z), 5, 10, el.main:Lerp(el.dark, 0.25), M.Glass, gem)
		crystal(at(x, 9.5, z) * turn(0, math.pi / 4, 0), 3.4, 11, el.main, M.Neon, gem)
		for k = 1, 3 do
			crystal(at(x, 7.5 + k * 1.2, z) * turn(0, k * 2.1, 0) * at(0, 0, 4.2), 1.1, 3, el.light, M.Neon, gem)
		end
		gem.PrimaryPart = core
		glow(core, el.main, 24)
		gem.Parent = root
		float(gem, 0.8, 0.7)
		table.insert(crystals, plinth)
	end

	-- Ascension altar, reached by broad steps on the east side
	for i = 1, 4 do
		disc(74, i * 0.9, 0, 17 - i * 2.4, 1.2, if i == 4 then GOLD else PALE, M.Marble)
	end
	local altar = part(Block, v3(5, 4, 5), at(74, 5.6, 0), rgb(250, 240, 214), M.Marble)
	altar.Name = "AscensionAltar"
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2
		local shard = part(Block, v3(1.2, 6, 1.2), at(74 + math.cos(a) * 7, 13, math.sin(a) * 7) * turn(0.2, a, 0.2), Elements.get(Elements.ORDER[i]).main, M.Neon)
		shard.CanCollide = false
		float(shard, 0, 1.2)
	end

	-- Broken library walls, trees and lanterns
	for i = 0, 6 do
		local a = math.rad(30 + i * 20)
		local pos = v3(-math.sin(a) * 86, 0, math.cos(a) * 86)
		bookshelf(CFrame.lookAt(pos, Vector3.zero), if i % 2 == 0 then 24 else 14)
	end
	for _, p in { v3(40, 0, 74), v3(-34, 0, 80), v3(66, 0, 50), v3(58, 0, -56), v3(30, 0, -82), v3(-32, 0, -84) } do
		tree(p.X, 0, p.Z, rng:NextNumber(1, 1.7))
	end
	for _, z in { 90, 62, -62, -90 } do
		lantern(-11, z, rgb(230, 156, 84))
		lantern(11, z, rgb(230, 156, 84))
	end

	motes(Vector3.zero, 170, rgb(255, 206, 240))
	prompt(fusionTable, "Spellbook", "Fuse spells")
	prompt(altar, "Ascend", "Ascend")

	local regions: { RegionAnchors } = {}
	for i, theme in THEMES do
		regions[i] = region(i, theme)
	end

	-- Distant floating islets
	for i = 1, 20 do
		local side = if i % 2 == 0 then 1 else -1
		local pos = v3(side * rng:NextNumber(150, 300), rng:NextNumber(-30, 60), 160 - i * 52)
		local r = rng:NextNumber(12, 26)
		disc(pos.X, pos.Y, pos.Z, r, 3, GRASS, M.Grass)
		disc(pos.X, pos.Y - 2.5, pos.Z, r * 0.8, 9, SOIL, M.Slate)
		disc(pos.X, pos.Y - 11, pos.Z, r * 0.45, 10, SOIL, M.Slate)
		tree(pos.X, pos.Y, pos.Z, 1.5)
	end

	local spawnCf = CFrame.lookAt(v3(0, 0.9, 84), v3(0, 0.9, 0))
	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Size = v3(12, 1, 12)
	spawnPad.CFrame = spawnCf
	spawnPad.Anchored = true
	spawnPad.Color = PALE
	spawnPad.Material = M.Marble
	spawnPad.Duration = 0
	spawnPad.Parent = root

	lighting()
	folder.Parent = parent
	return {
		spawn = spawnCf,
		crystals = crystals,
		regions = regions,
		altar = altar,
		fusionTable = fusionTable,
	}
end

return World
