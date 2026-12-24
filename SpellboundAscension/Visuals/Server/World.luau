--!strict
-- Builds the first region, the Shattered Library: a floating academy island, a training ring of six
-- element crystals, an enemy arena and the boss platform. All parts, no uploaded assets.
-- Call World.build once from the server. It also sets the Lighting for the scene.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Elements = require(ReplicatedStorage:WaitForChild("SpellboundVisuals"):WaitForChild("Elements")) :: any

export type Anchors = {
	spawn: CFrame,
	crystals: { BasePart }, -- attribute Element names each one
	enemySpawns: { CFrame },
	bossSpawn: CFrame,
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

local ARENA_Z, BOSS_Z = -190, -320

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

function World.build(parent: Instance): Anchors
	local folder = Instance.new("Folder")
	folder.Name = "ShatteredLibrary"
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

	-- Enemy arena
	bridge(-97, -132)
	island(0, ARENA_Z, 62, rgb(142, 126, 178), M.Slate)
	disc(0, 0.2, ARENA_Z, 30, 0.6, rgb(110, 92, 152), M.Slate)
	local enemySpawns: { CFrame } = {}
	for i = 1, 8 do
		local a = (i - 0.5) / 8 * math.pi * 2
		local pos = v3(math.sin(a) * 42, 0, ARENA_Z + math.cos(a) * 42)
		table.insert(enemySpawns, CFrame.lookAt(pos, v3(0, 0, ARENA_Z)))
		local pillar = v3(math.sin(a) * 58, 0, ARENA_Z + math.cos(a) * 58)
		local h = rng:NextNumber(8, 22)
		part(Block, v3(4, h, 4), at(pillar + v3(0, h / 2, 0)) * turn(0, a, 0), PALE, M.Marble)
	end

	-- Boss platform
	bridge(-250, -270)
	island(0, BOSS_Z, 54, rgb(104, 76, 142), M.Slate)
	disc(0, 0.2, BOSS_Z, 36, 0.6, rgb(96, 40, 150), M.Marble)
	disc(0, 0.4, BOSS_Z, 33, 0.6, rgb(38, 26, 60), M.Marble)
	for _, s in { -1, 1 } do
		part(Block, v3(6, 34, 6), at(s * 13, 17, -272), PALE, M.Marble)
		lantern(s * 30, BOSS_Z + 30, rgb(178, 96, 255))
	end
	part(Block, v3(38, 6, 7), at(0, 36, -272), PALE, M.Marble)
	part(Block, v3(12, 1, 0.4), at(0, 36, -268.2), rgb(178, 96, 255), M.Neon)
	local bossSpawn = CFrame.lookAt(v3(0, 0.4, BOSS_Z - 14), v3(0, 0.4, 0))

	-- Distant floating islets
	for i = 1, 12 do
		local a = i / 12 * math.pi * 2
		local dist = rng:NextNumber(230, 360)
		local pos = v3(math.sin(a) * dist, rng:NextNumber(-30, 70), math.cos(a) * dist - 90)
		local r = rng:NextNumber(12, 26)
		if math.abs(pos.X) > 100 or pos.Z > 140 then -- keep the main path clear
			disc(pos.X, pos.Y, pos.Z, r, 3, GRASS, M.Grass)
			disc(pos.X, pos.Y - 2.5, pos.Z, r * 0.8, 9, SOIL, M.Slate)
			disc(pos.X, pos.Y - 11, pos.Z, r * 0.45, 10, SOIL, M.Slate)
			tree(pos.X, pos.Y, pos.Z, 1.5)
		end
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
		enemySpawns = enemySpawns,
		bossSpawn = bossSpawn,
		altar = altar,
		fusionTable = fusionTable,
	}
end

return World
