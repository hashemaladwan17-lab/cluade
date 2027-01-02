--!strict
-- Builds the battlefield: a 1440 x 960 stud valley of real terrain with a ruined village on a stream, sawmill,
-- rail yard and two bases with their gates and depots, joined by roads, bridges, trenches and shell craters. Everything is placed for the
-- west half and turned 180 degrees for the east, so neither side has the better ground.
-- Models come from ReplicatedStorage.Assets when present; the ruins themselves are built here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.War.Config)
local Land = require(ReplicatedStorage.War.Land)

local WorldBuilder = {}

local V, CF, rgb = Vector3.new, CFrame.new, Color3.fromRGB
local M = Enum.Material
local HX, HZ = Config.World.HalfX, Config.World.HalfZ
local EDGE = Land.Edge
local CELL = 4
local NX, NZ = (HX + EDGE) * 2 // CELL, (HZ + EDGE) * 2 // CELL
local FLOOR, CEIL = -24, 156 -- voxel range in studs

-- Small deterministic generator, so every server builds the same valley.
local seed = 20261226
local function rnd(a: number?, b: number?): number
	seed = (seed * 48271) % 2147483647
	local t = seed / 2147483647
	if a then
		return a + ((b :: number) - a) * t
	end
	return t
end
local function pick(list: { any }): any
	return list[math.floor(rnd() * #list) + 1]
end
local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

----------------------------------------------------------------------------------------------------
-- Ground
----------------------------------------------------------------------------------------------------
local height: { number } = {}
local ground: { Enum.Material } = {}
local busy: { boolean } = {} -- roads, trenches, buildings: keep trees and clutter off
local stream: { [number]: number } = {} -- cells near the stream: how far to the middle of it

local function cell(x: number, z: number): (number, number)
	return math.floor((x + HX + EDGE) / CELL), math.floor((z + HZ + EDGE) / CELL)
end
local function at(ix: number, iz: number): number
	return math.clamp(iz, 0, NZ - 1) * NX + math.clamp(ix, 0, NX - 1) + 1
end
function WorldBuilder.height(x: number, z: number): number
	if math.abs(x) > HX + EDGE then -- the airfields
		return Config.Field.Y
	end
	local fx, fz = (x + HX + EDGE) / CELL - 0.5, (z + HZ + EDGE) / CELL - 0.5
	local ix, iz = math.floor(fx), math.floor(fz)
	local tx, tz = fx - ix, fz - iz
	local a = height[at(ix, iz)] * (1 - tx) + height[at(ix + 1, iz)] * tx
	local b = height[at(ix, iz + 1)] * (1 - tx) + height[at(ix + 1, iz + 1)] * tx
	return a * (1 - tz) + b * tz
end

-- Visit every cell within r of a segment; fn(cellIndex, distance).
local function along(ax: number, az: number, bx: number, bz: number, r: number, fn: (number, number, number) -> ())
	local x0, z0 = cell(math.min(ax, bx) - r, math.min(az, bz) - r)
	local x1, z1 = cell(math.max(ax, bx) + r, math.max(az, bz) + r)
	local dx, dz = bx - ax, bz - az
	local len2 = math.max(dx * dx + dz * dz, 1e-6)
	for iz = math.max(0, z0), math.min(NZ - 1, z1) do
		for ix = math.max(0, x0), math.min(NX - 1, x1) do
			local x, z = (ix + 0.5) * CELL - HX - EDGE, (iz + 0.5) * CELL - HZ - EDGE
			local t = math.clamp(((x - ax) * dx + (z - az) * dz) / len2, 0, 1)
			local d = math.sqrt((x - ax - dx * t) ^ 2 + (z - az - dz * t) ^ 2)
			if d <= r then
				fn(iz * NX + ix + 1, d, t)
			end
		end
	end
end
local function twice(fn: (sign: number) -> ())
	fn(1)
	fn(-1)
end

-- Level ground for a site, blending out to the hills.
local function pad(x: number, z: number, r: number, material: Enum.Material?)
	twice(function(s)
		local cx, cz = x * s, z * s
		local target = WorldBuilder.height(cx, cz)
		along(cx, cz, cx, cz, r * 1.7, function(i, d)
			local k = 1 - smooth(r, r * 1.7, d)
			height[i] += (target - height[i]) * k
			if material and d < r * (0.86 + 0.2 * math.noise(i % NX / 6, i / NX / 6)) then
				ground[i] = material
			end
		end)
	end)
end
-- The stream can be waded, and it runs in a valley of its own.
local STREAM = Config.Stream
local BANK, DEEP, LOW = 15, 8, 5.6 -- studs: middle to dry land, and bed and water below the banks
local bank = 0 -- how high the banks are
local function dig()
	for n = 1, #STREAM - 1 do
		local a, b = STREAM[n], STREAM[n + 1]
		twice(function(s)
			along(a[1] * s, a[2] * s, b[1] * s, b[2] * s, 96, function(i, d)
				stream[i] = math.min(stream[i] or 99, d)
			end)
		end)
	end
	bank = WorldBuilder.height(0, 0)
	for i, d in stream do
		local up = math.max(0, d - BANK)
		if up == 0 then
			height[i] = bank - DEEP * (1 - smooth(5, BANK, d))
			ground[i] = if d < 9 then M.Mud else M.Ground
		else -- hills are cut back from it and hollows filled, so it never runs out of its bed
			height[i] = math.clamp(height[i], bank - up * (0.1 + 0.006 * up), bank + up * (0.3 + 0.02 * up))
		end
		busy[i] = busy[i] or d < 30
	end
end
function WorldBuilder.water(): number -- how high it stands
	return bank - LOW
end
local function road(points: { { number } }, half: number, material: Enum.Material)
	local function level(x: number, z: number): number -- a road comes to the stream as high as its bridge
		local ix, iz = cell(x, z)
		return if (stream[at(ix, iz)] or 99) < 45 then bank else WorldBuilder.height(x, z)
	end
	for n = 1, #points - 1 do
		local a, b = points[n], points[n + 1]
		twice(function(s)
			local ha, hb = level(a[1] * s, a[2] * s), level(b[1] * s, b[2] * s)
			along(a[1] * s, a[2] * s, b[1] * s, b[2] * s, half * 3.2, function(i, d, t)
				if (stream[i] or 99) < BANK then
					return -- that is for a bridge
				end
				local k = 1 - smooth(half, half * 3.2, d)
				height[i] += (ha + (hb - ha) * t - height[i]) * k
				if d <= half then
					ground[i] = material
				elseif d <= half * 1.5 then
					ground[i] = M.Ground
				end
				if d <= half * 1.6 then
					busy[i] = true
				end
			end)
		end)
	end
end
local function trench(points: { { number } })
	for n = 1, #points - 1 do
		local a, b = points[n], points[n + 1]
		twice(function(s)
			along(a[1] * s, a[2] * s, b[1] * s, b[2] * s, 15, function(i, d)
				busy[i] = true
				if d < 6.5 then
					ground[i] = M.Mud
				elseif d < 12 and ground[i] ~= M.Mud then
					ground[i] = M.Ground
				end
			end)
		end)
	end
	-- depth comes from the distance to the whole line, so corners don't dig twice
	local dist: { [number]: number } = {}
	for n = 1, #points - 1 do
		local a, b = points[n], points[n + 1]
		twice(function(s)
			along(a[1] * s, a[2] * s, b[1] * s, b[2] * s, 15, function(i, d)
				dist[i] = math.min(dist[i] or 99, d)
			end)
		end)
	end
	for i, d in dist do
		height[i] += -6.6 * (1 - smooth(3.2, 7, d)) + 1.9 * smooth(6, 9, d) * (1 - smooth(10, 15, d))
	end
end
local function crater(x: number, z: number, r: number)
	twice(function(s)
		along(x * s, z * s, x * s, z * s, r * 1.5, function(i, d)
			height[i] += -r * 0.36 * (1 - smooth(0, r, d)) + r * 0.1 * smooth(r * 0.7, r, d) * (1 - smooth(r, r * 1.5, d))
			if d < r * 1.05 then
				ground[i] = M.Mud
			elseif d < r * 1.4 and ground[i] == M.Grass then
				ground[i] = M.Ground
			end
		end)
	end)
end
local function reserve(x: number, z: number, r: number)
	twice(function(s)
		along(x * s, z * s, x * s, z * s, r, function(i)
			busy[i] = true
		end)
	end)
end
local function isFree(x: number, z: number): boolean
	local ix, iz = cell(x, z)
	return not busy[at(ix, iz)]
end

local BUNKERS = { { -462, -40 }, { -470, -84 }, { -190, -4 }, { -166, -92 }, { -372, 128 } } -- slits face the centre (+X)
-- Bombed-out apartment blocks around the village (solid: cover and skyline, not rooms)
local RUINS = { { Name = "Ruin1", X = 24, Z = -160, Yaw = math.pi / 2 }, { Name = "Ruin3", X = -95, Z = -222, Yaw = math.pi / 2 }, { Name = "Ruin4", X = -30, Z = 252, Yaw = 0 }, { Name = "Ruin2", X = -178, Z = -170, Yaw = 0.9 } }
-- Their two windowless end walls: how far out, window spacing, floors.
local BLANK: { [string]: { number } } = { Ruin1 = { 50, 10.5, 4 }, Ruin2 = { 29.4, 7.5, 2 }, Ruin3 = { 36.7, 10.5, 4 } }
local MAIN_ROAD = table.move(Config.Road, 1, (#Config.Road + 1) // 2, 1, {}) -- the west half; everything here is mirrored
local TRACK_N = { { -540, -30 }, { -470, -170 }, { -330, -240 }, { -170, -210 }, { -77, -120 }, { -72, -46 }, { -76, 10 } }
local TRACK_S = { { -330, 62 }, { -300, 190 }, { -190, 300 }, { -40, 330 }, { 24, 318 }, { 96, 312 }, { 170, 210 } }

local DEPOT = { Config.Base.Depot.X, Config.Base.Depot.Z }
local TRACK_D = { { -632, -34 }, { -632, 14 } } -- into the depot
local PAD = { DEPOT[1] + Config.Base.Depot.Heli[1], Config.Base.Depot.Heli[2] } -- where the helicopter stands
local PATH_H = { { -574, 14 }, { -568, 56 }, { PAD[1] + 6, PAD[2] - 24 } } -- the way to it on foot
local HUT, YARD, STORE, LINE, POST, FIRE = { -586, 27 }, { -606, 27 }, { -624.5, 54 }, { -540, 92 }, { -585, 9 }, { -566, 22 } -- at headquarters: armoury, inspection, supplies, firing line, signpost, fireside
local RADAR = { -636, -190 } -- the army's radar, out of the way behind headquarters
local TRACK_G = { { -632, -34 }, { -640, -92 }, { RADAR[1] + 2, RADAR[2] + 24 } } -- up to it
local PATH_R = { { -568, 56 }, { -556, 78 }, { LINE[1] - 14, LINE[2] - 7 } } -- to the firing line
-- Shell holes in the open yards, x, z and radius: whoever fights for a sector has something to lie in.
local HOLES = {
	{ -586, -52, 10 }, { -562, -56, 8 }, { -496, -76, 9 }, { -548, -118, 8 }, { -568, -106, 7 }, { -586, -86, 8 },
	{ -262, 76, 10 }, { -242, 76, 8 }, { -296, 128, 10 }, { -258, 158, 8 }, { -278, 158, 7 }, { -268, 116, 8 }, { -248, 108, 7 }, { -277, 94, 8 },
	{ -48, -12, 7 }, { -6, 48, 7 },
}
-- Something still burning: x, z, height over the ground, size, flames
local BURNING: { { any } } = { { -142, 56, 5, 1.1, true }, { -52, 88, 9, 0.9, false }, { -24, 9, 2.5, 0.7, true }, { -228, 142, 12, 1.4, false }, { 24, -160, 38, 1.5, false } }
local function shapeGround()
	for iz = 0, NZ - 1 do
		for ix = 0, NX - 1 do
			local x, z = (ix + 0.5) * CELL - HX - EDGE, (iz + 0.5) * CELL - HZ - EDGE
			local i = iz * NX + ix + 1
			height[i] = Land.natural(x, z)
			local n = math.noise(x / 46 + 2, z / 46 + 5)
			ground[i] = if n > 0.28 then M.LeafyGrass elseif n < -0.38 then M.Ground else M.Grass
			busy[i] = false
		end
	end
	pad(-540, -70, 92, M.Ground)
	pad(-270, 110, 84, M.Ground)
	pad(0, 0, 118, M.Ground)
	pad(-150, -300, 40) -- farm
	pad(-440, 280, 38) -- chapel hill
	pad(DEPOT[1], DEPOT[2], 58, M.Ground)
	pad(PAD[1], PAD[2], 37, M.Ground)
	pad(-548, 14, 11) -- the command tent
	pad(LINE[1], LINE[2], 15)
	pad(RADAR[1], RADAR[2], 24)
	for _, r in RUINS do
		pad(r.X, r.Z, 56, M.Ground)
		reserve(r.X, r.Z, 64)
	end
	dig()
	road(TRACK_N, 6, M.Sand)
	road(TRACK_S, 6, M.Sand)
	road(TRACK_D, 6, M.Sand)
	road(TRACK_G, 4, M.Sand)
	road(PATH_H, 3, M.Sand)
	road(PATH_R, 2.5, M.Sand)
	road(MAIN_ROAD, 9, M.Sand)
	trench({ { -128, -150 }, { -118, -104 }, { -134, -72 }, { -120, -36 }, { -134, -8 } })
	trench({ { -128, 40 }, { -118, 82 }, { -136, 118 }, { -122, 164 }, { -138, 206 } })
	trench({ { -398, -60 }, { -388, -14 } })
	trench({ { -392, 44 }, { -402, 92 }, { -388, 140 }, { -400, 188 } })
	trench({ { -118, 82 }, { -84, 96 }, { -62, 84 } })
	for _ = 1, 95 do
		local x, z = rnd(-HX * 0.8, 0), rnd(-HZ * 0.9, HZ * 0.9)
		if isFree(x, z) then
			crater(x, z, rnd(7, 17))
		end
	end
	for _, h in HOLES do
		crater(h[1], h[2], h[3])
		reserve(h[1], h[2], h[3] + 2)
	end
	for _, b in BUNKERS do -- earth heaped against both flanks, so only the slit and the roof edge show
		twice(function(s)
			for _, side in { -17, 17 } do
				along((b[1] - 6) * s, (b[2] + side) * s, (b[1] + 5) * s, (b[2] + side) * s, 13, function(i, d)
					height[i] += 7.5 * (1 - smooth(1, 13, d))
					ground[i] = if d < 9 then M.Grass else M.Ground
				end)
			end
		end)
	end
	for _, b in BUNKERS do -- short leafy ground here: tall grass would grow through the roof
		twice(function(s)
			along(b[1] * s, b[2] * s, b[1] * s, b[2] * s, 44, function(i)
				if ground[i] == M.Grass then
					ground[i] = M.LeafyGrass
				end
			end)
		end)
	end
	-- roads and craters overlap in a different order on each side, so even the two halves out
	local total = NX * NZ
	for i = 1, total // 2 do
		local j = total + 1 - i
		local mean = (height[i] + height[j]) / 2
		height[i], height[j] = mean, mean
		ground[j], busy[j] = ground[i], busy[i]
	end
	-- steep ground is bare rock
	for iz = 1, NZ - 2 do
		for ix = 1, NX - 2 do
			local i = iz * NX + ix + 1
			local slope = math.max(math.abs(height[i + 1] - height[i - 1]), math.abs(height[i + NX] - height[i - NX])) / (2 * CELL)
			if slope > 0.95 and ground[i] ~= M.Mud and ground[i] ~= M.Sand then
				ground[i] = M.Rock
			end
		end
	end
end

local function writeTerrain(terrain: any)
	terrain:Clear()
	for material, color in {
		[M.Grass] = rgb(134, 128, 70),
		[M.LeafyGrass] = rgb(112, 114, 62),
		[M.Ground] = rgb(190, 164, 128),
		[M.Mud] = rgb(172, 146, 112),
		[M.Sand] = rgb(140, 119, 91),
		[M.Rock] = rgb(104, 102, 98),
		[M.Asphalt] = rgb(150, 147, 140),
	} do
		terrain:SetMaterialColor(material, color)
	end
	local ny = (CEIL - FLOOR) // CELL
	local STRIP = 40
	for start = 0, NX - 1, STRIP do
		local wide = math.min(STRIP, NX - start)
		local mats, occ = table.create(wide), table.create(wide)
		for ix = 1, wide do
			local mx, ox = table.create(ny), table.create(ny)
			for iy = 1, ny do
				local mz, oz = table.create(NZ, M.Air), table.create(NZ, 0)
				local y0 = FLOOR + (iy - 1) * CELL
				for iz = 1, NZ do
					local i = (iz - 1) * NX + start + ix
					local fill = (height[i] - y0) / CELL - 0.5 -- the smoothed surface sits half a voxel above the fill
					if fill > 0 then
						mz[iz] = ground[i]
						oz[iz] = if fill > 1 then 1 else fill
					end
				end
				mx[iy], ox[iy] = mz, oz
			end
			mats[ix], occ[ix] = mx, ox
		end
		local x0 = start * CELL - HX - EDGE
		terrain:WriteVoxels(Region3.new(V(x0, FLOOR, -HZ - EDGE), V(x0 + wide * CELL, CEIL, HZ + EDGE)), CELL, mats, occ)
		if start % (STRIP * 3) == 0 then
			task.wait()
		end
	end
	-- water lies in the same cells as the banks, so it has a channel of its own
	local ix0, ix1 = cell(-100, 0), cell(100, 0)
	local y0, tall = (bank - DEEP) // CELL * CELL, 4
	local fill = table.create(ix1 - ix0)
	for ix = ix0, ix1 - 1 do
		local column = table.create(tall)
		for iy = 1, tall do
			local row = table.create(NZ, 0)
			for iz = 0, NZ - 1 do
				if (stream[iz * NX + ix + 1] or 99) < BANK + 4 then
					row[iz + 1] = math.clamp((WorldBuilder.water() - y0) / CELL - iy + 0.5, 0, 1)
				end
			end
			column[iy] = row
		end
		table.insert(fill, column)
	end
	local x0 = ix0 * CELL - HX - EDGE
	terrain:WriteVoxelChannels(Region3.new(V(x0, y0, -HZ - EDGE), V(x0 + #fill * CELL, y0 + tall * CELL, HZ + EDGE)), CELL, { LiquidOccupancy = fill })
	-- the airfields behind the hills: level grass with a bank around it
	local f = Config.Field
	for _, s in { -1, 1 } do
		local mid = V(f.X * s, f.Y, f.Z * s)
		terrain:FillBlock(CF(mid - V(0, 10, 0)), V(f.HalfX * 2, 20, f.HalfZ * 2), M.Grass)
		for i = 1, 3 do
			local wide, up = 28 - i * 7, i * 2.4
			for _, e in { -1, 1 } do
				terrain:FillBlock(CF(mid + V(0, up / 2, e * (f.HalfZ - 15))), V(f.HalfX * 2, up, wide), M.LeafyGrass)
				terrain:FillBlock(CF(mid + V(e * (f.HalfX - 15), up / 2, 0)), V(wide, up, f.HalfZ * 2), M.LeafyGrass)
			end
		end
	end
	terrain.WaterColor, terrain.WaterTransparency, terrain.WaterReflectance = rgb(74, 80, 62), 0.35, 0.6
	terrain.WaterWaveSize, terrain.WaterWaveSpeed = 0.05, 8
end

----------------------------------------------------------------------------------------------------
-- Parts and models
----------------------------------------------------------------------------------------------------
local root: Model
local assets: Instance? = nil

-- Finer, war-worn textures: used where MaterialService has a variant by this name, ignored otherwise.
local WORN: { [Enum.Material]: string } = { [M.Brick] = "WarBrick", [M.Plaster] = "WarPlaster", [M.CorrodedMetal] = "WarRust", [M.Concrete] = "WarConcrete", [M.ClayRoofTiles] = "WarRoof" }

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, ghost: boolean?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, material
	p.MaterialVariant = WORN[material] or ""
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if ghost then
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	end
	p.CastShadow = not ghost and size.X * size.Y * size.Z > 1.5 -- nobody misses the shadow of a bolt
	p.Parent = parent
	return p
end
-- Lies against a wall or in the ground, where its own shadow would not be seen.
local function flush(p: Part)
	p.CastShadow = false
end
local function shade(c: Color3, k: number): Color3
	return Color3.new(math.clamp(c.R * k, 0, 1), math.clamp(c.G * k, 0, 1), math.clamp(c.B * k, 0, 1))
end

local variants: { [string]: { Model } } = {}
-- All models in Assets/<group> whose name starts with `name`.
local function find(group: string, name: string): { Model }
	local key = group .. "/" .. name
	if not variants[key] then
		variants[key] = {}
		local folder = assets and assets:FindFirstChild(group)
		for _, m in if folder then folder:GetChildren() else {} do
			if m:IsA("Model") and m.Name:sub(1, #name) == name then
				table.insert(variants[key], m)
			end
		end
	end
	return variants[key]
end
local function place(group: string, name: string, x: number, z: number, yaw: number, scale: number?, sink: number?, soft: boolean?): boolean
	local list = find(group, name)
	if #list == 0 then
		return false
	end
	local m = pick(list):Clone() :: Model
	if scale and scale ~= 1 then
		m:ScaleTo(m:GetScale() * scale)
	end
	local cf, size = m:GetBoundingBox()
	local toBottom = m:GetPivot().Position.Y - (cf.Position.Y - size.Y / 2)
	if name:sub(1, 7) == "Sandbag" and size.Z > size.X then -- some models lie across, some along
		yaw += math.pi / 2
	end
	m:PivotTo(CF(x, WorldBuilder.height(x, z) + toBottom - (sink or 0.3), z) * CFrame.Angles(0, yaw, 0))
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			if soft then -- grass and flowers: nothing walks into them, stops a bullet or blocks a bot's eye
				p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
			end
		end
	end
	local handle = m.PrimaryPart -- the invisible cube the models are held by; thousands of them on the map are no use
	if handle and handle.Transparency == 1 and handle.Size.Magnitude < 0.5 then
		handle:Destroy()
	end
	m.Parent = root
	return true
end
-- West half position, plus its east twin.
local function both(x: number, z: number, yaw: number, fn: (number, number, number) -> ())
	fn(x, z, yaw)
	fn(-x, -z, yaw + math.pi)
end
local function onGround(x: number, z: number, yaw: number): CFrame
	return CF(x, WorldBuilder.height(x, z), z) * CFrame.Angles(0, yaw, 0)
end

local BRICK = { rgb(126, 86, 70), rgb(116, 82, 68), rgb(134, 98, 80) }
local PLASTER = { rgb(178, 168, 148), rgb(160, 154, 142), rgb(170, 148, 124), rgb(146, 150, 144), rgb(184, 176, 164) }

local function rubble(parent: Instance, cf: CFrame, spread: number, count: number)
	for _ = 1, count do
		local s = rnd(0.5, 2.6)
		local r = spread * math.sqrt(rnd())
		local a = rnd(0, 6.28)
		part(parent, V(s * rnd(0.8, 1.6), s * rnd(0.4, 0.9), s), cf * CF(math.cos(a) * r, s * 0.15, math.sin(a) * r) * CFrame.Angles(rnd(-0.5, 0.5), rnd(0, 6), rnd(-0.5, 0.5)), shade(if rnd() < 0.6 then pick(BRICK) else rgb(142, 138, 130), rnd(0.75, 1.05)), if rnd() < 0.6 then M.Brick else M.Concrete)
	end
end

-- A war-damaged house you can fight through. w, d are multiples of 4; damage 0..1 eats the upper walls.
local function house(x: number, z: number, yaw: number, w: number, d: number, floors: number, damage: number)
	local model = Instance.new("Model")
	model.Name = "House"
	local base = onGround(x, z, yaw)
	local plaster, brick = pick(PLASTER), pick(BRICK)
	local H, T = 11, 1
	local trim = rgb(150, 146, 136)
	local wood = rgb(92, 72, 54)
	flush(part(model, V(w + 1.6, 9, d + 1.6), base * CF(0, -4.1, 0), rgb(120, 116, 108), M.Concrete)) -- footing
	flush(part(model, V(w - 1, 0.3, d - 1), base * CF(0, 0.5, 0), shade(wood, 0.9), M.WoodPlanks))
	local bite = rnd(0, 6.28) -- the corner that took the shell
	for side = 0, 3 do
		local long = if side % 2 == 0 then w else d
		local out = if side % 2 == 0 then d / 2 else w / 2
		local face = base * CFrame.Angles(0, side * math.pi / 2, 0) * CF(0, 0, out - T / 2)
		local n = long // 4
		local doorAt = if side == 0 then n // 2 + 1 elseif side == 2 then math.max(2, n // 3) else 0
		for f = 1, floors do
			local y = 0.4 + (f - 1) * H
			-- three bands of wall (below, beside and above the windows), each built from pieces as long
			-- as possible: a wall of small panels reads as stacked boxes
			local bands: { { { From: number, To: number } } } = { {}, {}, {} }
			local gaps: { [number]: boolean } = {}
			local function fill(band: number, from: number, to: number)
				local last = bands[band][#bands[band]]
				if last and from - last.To < 0.01 then
					last.To = to
				else
					table.insert(bands[band], { From = from, To = to })
				end
			end
			for i = 1, n do
				local lx = (i - (n + 1) / 2) * 4
				local angle = side * math.pi / 2 + math.atan2(lx, out)
				local hurt = damage * (f / floors) * (0.45 + 0.75 * math.max(0, math.cos(angle - bite)))
				if i == doorAt and f == 1 then
					fill(3, lx - 2, lx + 2)
					flush(part(model, V(4.5, 0.5, 1.5), face * CF(lx, y + 8.3, 0.1), trim, M.Concrete))
					for _, s in { -1, 1 } do
						flush(part(model, V(0.35, 8.2, 1.3), face * CF(lx + s * 1.95, y + 4.1, 0), wood, M.Wood))
					end
				elseif rnd() < hurt then -- blown out: the wall falls away in a slope on either side
					gaps[lx - 2], gaps[lx + 2] = true, true
					for _, s in { -1, 1 } do
						local tall = if gaps[lx - 2 * s] and s == -1 and i > 1 then rnd(1, 4) else rnd(3, H * 0.9)
						local wedge = part(model, V(T, tall, 2), face * CF(lx + s, y + tall / 2, 0) * CFrame.Angles(0, s * math.pi / 2, 0), brick, M.Brick)
						wedge.Shape = Enum.PartType.Wedge
					end
				elseif i > 1 and i < n and (i + side) % 2 == 0 then
					fill(1, lx - 2, lx + 2)
					fill(3, lx - 2, lx + 2)
					fill(2, lx - 2, lx - 1.3)
					fill(2, lx + 1.3, lx + 2)
					flush(part(model, V(3.4, 0.35, 1.7), face * CF(lx, y + 3.45, 0.25), trim, M.Concrete))
					flush(part(model, V(3.2, 0.5, 1.4), face * CF(lx, y + 8.05, 0.1), trim, M.Concrete))
					if rnd() < 0.55 then
						part(model, V(0.18, 4.7, 0.2), face * CF(lx, y + 5.8, 0), wood, M.Wood, true)
						part(model, V(2.6, 0.18, 0.2), face * CF(lx, y + 6.4, 0), wood, M.Wood, true)
					elseif rnd() < 0.35 then -- boarded up, gaps to shoot through
						part(model, V(3.6, 0.9, 0.2), face * CF(lx, y + 5, 0.65) * CFrame.Angles(0, 0, rnd(-0.15, 0.15)), wood, M.WoodPlanks)
						part(model, V(3.6, 0.9, 0.2), face * CF(lx, y + 7.2, 0.65) * CFrame.Angles(0, 0, rnd(-0.15, 0.15)), wood, M.WoodPlanks)
					end
				else
					for band = 1, 3 do
						fill(band, lx - 2, lx + 2)
					end
				end
			end
			for band, runs in bands do
				local low = if band == 1 then 0 elseif band == 2 then 3.4 else 8.2
				local high = if band == 1 then 3.4 elseif band == 2 then 8.2 else H
				local mid, tall = y + (low + high) / 2, high - low
				for _, r in runs do
					local wide, cx = r.To - r.From, (r.From + r.To) / 2
					part(model, V(wide, tall, T), face * CF(cx, mid, 0), brick, M.Brick)
					-- bare brick shows where the plaster was torn off beside a shell hole
					local from = r.From + (if gaps[r.From] then rnd(0.4, 2.2) else 0)
					local to = r.To - (if gaps[r.To] then rnd(0.4, 2.2) else 0)
					if to - from > 0.3 then
						flush(part(model, V(to - from, tall, 0.28), face * CF((from + to) / 2, mid, T / 2 + 0.12), plaster, M.Plaster))
					end
					if band == 1 and f == 1 then
						flush(part(model, V(wide, 1.7, 0.4), face * CF(cx, y + 0.65, T / 2 + 0.2), rgb(112, 108, 100), M.Concrete)) -- plinth
					end
				end
			end
			if rnd() > damage * 0.6 then
				flush(part(model, V(long + 0.7, 0.55, 1.6), face * CF(0, y + H, 0.12), trim, M.Concrete))
			end
		end
	end
	-- floors above, open over the stairs and wherever the roof came down
	for f = 1, floors - 1 do
		local y = 0.4 + f * H
		for ix = 1, w // 8 do
			for iz = 1, d // 8 do
				local px, pz = (ix - (w // 8 + 1) / 2) * 8, (iz - (d // 8 + 1) / 2) * 8
				local stairwell = ix == 1 and iz <= 2
				local open = math.max(0, math.cos(math.atan2(px, pz) - bite)) * damage > 0.55
				if not stairwell and not open then
					part(model, V(8, 0.6, 8), base * CF(px, y - 0.1, pz), shade(wood, rnd(0.8, 1)), M.WoodPlanks)
					part(model, V(0.5, 0.8, 8), base * CF(px, y - 0.75, pz), shade(wood, 0.7), M.Wood, true)
				end
			end
		end
		for s = 1, 11 do
			flush(part(model, V(4.4, 1, 1.5), base * CF(-w / 2 + 3.6, y - H + s - 0.4, -d / 2 + 1.6 + (12 - s) * 1.28), shade(wood, 0.85), M.WoodPlanks))
		end
	end
	-- roof
	local top = 0.4 + floors * H
	local rise = d * 0.32
	local slope = math.atan2(rise, d / 2)
	local run = math.sqrt(rise * rise + d * d / 4)
	for _, s in { -1, 1 } do
		local ribs = w // 4
		for i = 0, ribs do
			if rnd() > damage * 0.5 then
				part(model, V(0.45, 0.7, run), base * CF(-w / 2 + i * 4, top + rise / 2, s * d / 4) * CFrame.Angles(s * slope, 0, 0), shade(wood, 0.75), M.Wood, true)
			end
		end
		for i = 1, ribs do
			for row = 0, 2 do
				local px = (i - (ribs + 1) / 2) * 4
				if rnd() > damage * 1.05 then
					local back = (row + 0.5) / 3
					part(model, V(4, 0.35, run / 3 + 0.35), base * CF(px, top + rise * (1 - back) + 0.5, s * d / 2 * back) * CFrame.Angles(s * slope, 0, 0), shade(rgb(112, 70, 56), rnd(0.8, 1.05)), M.ClayRoofTiles)
				end
			end
		end
	end
	for i = 0, 5 do -- gable ends
		for _, s in { -1, 1 } do
			local span = d * (1 - (i + 0.5) / 6)
			if rnd() > damage * 0.7 then
				part(model, V(1, rise / 6, span), base * CF(s * (w / 2 - 0.5), top + rise * (i + 0.5) / 6, 0), shade(brick, rnd(0.92, 1.02)), M.Brick)
			end
		end
	end
	rubble(model, base * CF(math.sin(bite) * w * 0.55, 0, math.cos(bite) * d * 0.55), 9, math.floor(6 + damage * 22))
	rubble(model, base * CF(0, 0.6, 0), d * 0.35, math.floor(damage * 12))
	model.Parent = root
end

-- Steel-framed industrial hall
local function hall(x: number, z: number, yaw: number, w: number, d: number, h: number, damage: number)
	local model = Instance.new("Model")
	model.Name = "Hall"
	local base = onGround(x, z, yaw)
	local steel, sheet = rgb(92, 90, 86), pick({ rgb(120, 122, 116), rgb(126, 106, 88), rgb(104, 116, 120) })
	flush(part(model, V(w + 2, 9, d + 2), base * CF(0, -4.2, 0), rgb(128, 126, 120), M.Concrete))
	for side = 0, 3 do
		local long = if side % 2 == 0 then w else d
		local out = if side % 2 == 0 then d / 2 else w / 2
		local face = base * CFrame.Angles(0, side * math.pi / 2, 0) * CF(0, 0, out)
		local n = long // 6
		local gate = if side % 2 == 1 then n // 2 + 1 else (if side == 0 then 2 else n - 1)
		for i = 1, n do
			local lx = (i - (n + 1) / 2) * 6
			flush(part(model, V(0.7, h, 0.7), face * CF(lx - 3, h / 2, -0.4), steel, M.CorrodedMetal))
			local isGate = i == gate or (side % 2 == 1 and i == gate - 1)
			part(model, V(6, 3.4, 0.9), face * CF(lx, if isGate then h - 1.7 else 1.9, 0), if isGate then sheet else rgb(136, 132, 126), if isGate then M.CorrodedMetal else M.Concrete)
			if not isGate then
				if rnd() > damage * 0.55 then
					part(model, V(6, h - 8.4, 0.35), face * CF(lx, 3.4 + (h - 8.4) / 2, 0), shade(sheet, rnd(0.85, 1.05)), M.CorrodedMetal)
				end
				if rnd() > damage * 0.4 then
					part(model, V(6, 1.6, 0.35), face * CF(lx, h - 0.8, 0), shade(sheet, rnd(0.85, 1.05)), M.CorrodedMetal)
				end
				part(model, V(0.2, 3.4, 0.2), face * CF(lx, h - 3.3, 0), steel, M.Metal, true) -- clerestory window bars
			end
		end
		flush(part(model, V(long, 0.6, 0.6), face * CF(0, h, -0.4), steel, M.CorrodedMetal))
	end
	for i = 0, w // 12 do
		local lx = -w / 2 + i * 12
		part(model, V(0.6, 1, d), base * CF(lx, h + 0.4, 0), steel, M.CorrodedMetal, true)
	end
	for ix = 1, w // 8 do
		for iz = 1, d // 8 do
			if rnd() > damage * 0.75 then
				part(model, V(8, 0.3, 8), base * CF((ix - (w // 8 + 1) / 2) * 8, h + 1, (iz - (d // 8 + 1) / 2) * 8), shade(sheet, rnd(0.75, 0.95)), M.CorrodedMetal)
			end
		end
	end
	rubble(model, base * CF(w * 0.3, 0.3, d * 0.2), 8, 14)
	model.Parent = root
end

-- Buried concrete fighting position with a firing slit
local function bunker(x: number, z: number, yaw: number)
	local model = Instance.new("Model")
	model.Name = "Bunker"
	local base = onGround(x, z, yaw)
	local c = rgb(122, 120, 112)
	part(model, V(22, 6, 18), base * CF(0, -2.8, 0), c, M.Concrete)
	part(model, V(22, 4.2, 2), base * CF(0, 2.2, -8), c, M.Concrete)
	part(model, V(22, 1.6, 2), base * CF(0, 7.4, -8), c, M.Concrete)
	for _, s in { -1, 1 } do
		part(model, V(2, 8, 16), base * CF(s * 10, 4, 1), c, M.Concrete)
		part(model, V(2, 2.6, 2), base * CF(s * 3.6, 5.4, -8), c, M.Concrete)
		part(model, V(7, 8, 1.6), base * CF(s * 7, 4, 8.6), c, M.Concrete)
	end
	part(model, V(25, 1.6, 21), base * CF(0, 9, 0), shade(c, 0.9), M.Concrete)
	for i = 1, 3 do -- soil thrown over the roof, stepped so it reads as a mound
		part(model, V(25 - i * 4, 0.9, 20 - i * 4), base * CF(0, 9.4 + i * 0.75, 0.6) * CFrame.Angles(0, rnd(-0.05, 0.05), 0), shade(rgb(86, 80, 56), rnd(0.9, 1.05)), M.Ground)
	end
	for row = 0, 1 do -- sandbags along the parapet
		for i = 1, 10 - row do
			local p = part(model, V(2.5, 1, 1.6), base * CF((i - (11 - row) / 2) * 2.4, 10.2 + row * 0.8, -9.4) * CFrame.Angles(0, rnd(-0.1, 0.1), 0), shade(rgb(140, 124, 94), rnd(0.8, 1.05)), M.Fabric)
			local round = Instance.new("SpecialMesh")
			round.MeshType, round.Scale = Enum.MeshType.Sphere, V(1.12, 1.15, 1.15)
			round.Parent = p
		end
	end
	model.Parent = root
end

local function sandbags(x: number, z: number, yaw: number, length: number)
	if place("Props", "Sandbag", x, z, yaw) then
		return
	end
	local model = Instance.new("Model")
	model.Name = "Sandbags"
	local n = math.floor(length / 2.3)
	for row = 0, 3 do
		for i = 1, n - row % 2 do
			local lx = (i - (n - row % 2 + 1) / 2) * 2.3
			local gx, gz = x + math.cos(yaw) * lx, z - math.sin(yaw) * lx
			local p = part(model, V(2.5, 1, 1.6), CF(gx, WorldBuilder.height(gx, gz) + 0.35 + row * 0.82, gz) * CFrame.Angles(rnd(-0.06, 0.06), yaw + rnd(-0.09, 0.09), rnd(-0.05, 0.05)), shade(rgb(140, 124, 94), rnd(0.8, 1.05)), M.Fabric)
			local round = Instance.new("SpecialMesh") -- pillow shape
			round.MeshType = Enum.MeshType.Sphere
			round.Scale = V(1.12, 1.15, 1.15)
			round.Parent = p
		end
	end
	model.Parent = root
end

-- Three steel beams welded into a cross that no vehicle gets over, with a coil of wire beside it.
local function hedgehog(cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "Hedgehog"
	for _, a in { CFrame.Angles(0.62, 0, 0.62), CFrame.Angles(-0.62, 0.9, -0.62), CFrame.Angles(0.1, 0.5, 1.35) } do
		for _, s in { -1, 1 } do -- an H of three plates each
			part(m, V(0.9, 6.4, 0.16), cf * CF(0, 2, 0) * a * CF(0, 0, s * 0.36), rgb(98, 70, 54), M.CorrodedMetal)
		end
		part(m, V(0.16, 6.4, 0.7), cf * CF(0, 2, 0) * a, rgb(92, 66, 50), M.CorrodedMetal)
	end
	m.Parent = root
end

-- Barbed wire: steel pickets with strands between them and an apron pegged down in front (its own +Z). Only where
-- the ground is free, so a gap stays where a road or a house is.
local function wire(x: number, z: number, yaw: number, length: number)
	local m = Instance.new("Model")
	m.Name = "Wire"
	local steel, rust = rgb(70, 66, 62), rgb(112, 92, 78)
	local function strand(a: Vector3, b: Vector3)
		part(m, V(0.05, 0.05, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), rust, M.CorrodedMetal, true)
	end
	local last: { Vector3 }? = nil
	for k = 0, length // 5.6 do
		local lx = k * 5.6 - length / 2
		local function spot(out: number, up: number): Vector3
			local gx, gz = x + math.cos(yaw) * lx + math.sin(yaw) * out, z - math.sin(yaw) * lx + math.cos(yaw) * out
			return V(gx, WorldBuilder.height(gx, gz) + up, gz)
		end
		local foot, peg = spot(0, 0), spot(3.2, 0.1)
		if not (isFree(foot.X, foot.Z) and isFree(peg.X, peg.Z)) then
			last = nil
			continue
		end
		local lean = CFrame.Angles(rnd(-0.08, 0.08), rnd(0, 3), rnd(-0.08, 0.08))
		part(m, V(0.18, 5, 0.18), CF(foot + V(0, 0.9, 0)) * lean, steel, M.CorrodedMetal, true)
		part(m, V(0.12, 1.2, 0.12), CF(peg + V(0, 0.1, 0)) * lean, steel, M.CorrodedMetal, true)
		local now = { foot + V(0, 0.8, 0), foot + V(0, 1.8, 0), foot + V(0, 2.8, 0), peg + V(0, 0.4, 0) }
		strand(now[3], now[4])
		if last then
			for i, p in now do
				strand(last[i], p)
			end
			strand(last[3], now[if k % 2 == 0 then 1 else 4])
			-- a soldier is stopped by it, a bullet or a look is not
			local stop = part(m, V(5.6, 2.8, 0.4), CFrame.lookAt((last[2] + now[2]) / 2, now[2]) * CFrame.Angles(0, math.pi / 2, 0), steel, M.Metal, true)
			stop.Transparency, stop.CanCollide = 1, true
		end
		last = now
	end
	m.Parent = root
end

-- Shell-stripped tree
local function deadTree(x: number, z: number, scale: number)
	local model = Instance.new("Model")
	model.Name = "Stump"
	local bark = shade(rgb(86, 74, 62), rnd(0.8, 1.1))
	local function limb(cf: CFrame, length: number, thick: number, ghost: boolean): CFrame
		local p = part(model, V(length, thick, thick), cf * CF(0, length / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), bark, M.Wood, ghost)
		p.Shape = Enum.PartType.Cylinder
		return cf * CF(0, length, 0)
	end
	local cf = CF(x, WorldBuilder.height(x, z) - 1, z) * CFrame.Angles(rnd(-0.07, 0.07), rnd(0, 6.28), rnd(-0.07, 0.07))
	local thick = 1.7 * scale
	for s = 1, 4 do
		local tip = limb(cf, rnd(6, 8) * scale, thick, false)
		if s > 1 then
			for _ = 1, 2 do
				local b = limb(tip * CFrame.Angles(0, rnd(0, 6.28), 0) * CFrame.Angles(rnd(0.7, 1.15), 0, 0), rnd(5, 9) * scale, thick * 0.4, true)
				limb(b * CFrame.Angles(rnd(-0.7, 0.7), rnd(0, 6), 0), rnd(3, 5) * scale, thick * 0.2, true)
			end
		end
		cf = tip * CFrame.Angles(rnd(-0.13, 0.13), 0, rnd(-0.13, 0.13))
		thick *= 0.72
	end
	model.Parent = root
end

local function pole(x: number, z: number, yaw: number)
	if place("Props", "PowerPole", x, z, yaw) then
		return
	end
	local model = Instance.new("Model")
	model.Name = "PowerPole"
	local cf = onGround(x, z, yaw) * CFrame.Angles(rnd(-0.06, 0.06), 0, rnd(-0.08, 0.08))
	local trunk = part(model, V(30, 0.9, 0.9), cf * CF(0, 14, 0) * CFrame.Angles(0, 0, math.pi / 2), rgb(84, 70, 56), M.Wood)
	trunk.Shape = Enum.PartType.Cylinder
	part(model, V(7, 0.5, 0.5), cf * CF(0, 26, 0), rgb(84, 70, 56), M.Wood, true)
	model.Parent = root
end

local function fence(x: number, z: number, yaw: number, length: number)
	if place("Props", "Fence", x, z, yaw) then
		return
	end
	local model = Instance.new("Model")
	model.Name = "Wall"
	for i = 0, length // 4 - 1 do -- broken fieldstone wall
		local lx = i * 4 - length / 2
		local gx, gz = x + math.cos(yaw) * lx, z - math.sin(yaw) * lx
		if rnd() > 0.2 then
			part(model, V(4.1, rnd(4, 6.4), 1.5), CF(gx, WorldBuilder.height(gx, gz) + 1.3, gz) * CFrame.Angles(0, yaw + rnd(-0.05, 0.05), rnd(-0.05, 0.05)), shade(rgb(118, 114, 106), rnd(0.85, 1.05)), M.Cobblestone)
		else
			rubble(model, onGround(gx, gz, yaw), 2.5, 4)
		end
	end
	model.Parent = root
end

-- The ground at a spot given from another one, turned the same way.
local function beside(base: CFrame, x: number, z: number): CFrame
	local p = base * V(x, 0, z)
	return CF(p.X, WorldBuilder.height(p.X, p.Z), p.Z) * base.Rotation
end
local function model(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = root
	return m
end
-- A round bar that stands on cf.
local function tube(parent: Instance, cf: CFrame, length: number, thick: number, color: Color3, material: Enum.Material, ghost: boolean?): Part
	local p = part(parent, V(length, thick, thick), cf * CF(0, length / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), color, material, ghost)
	p.Shape = Enum.PartType.Cylinder
	return p
end
local function wedge(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = part(parent, size, cf, color, material)
	p.Shape = Enum.PartType.Wedge
	return p
end
-- Painted letters on the side of p that faces its own -Z.
local function letters(p: Part, text: string, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 40
	gui.LightInfluence, gui.MaxDistance = 1, 260
	local label = Instance.new("TextLabel")
	label.Size, label.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	label.Text, label.TextColor3, label.TextScaled = text, color, true
	label.Font = Enum.Font.SourceSansBold
	label.Parent = gui
	gui.Parent = p
end
local function sign(cf: CFrame, w: number, h: number, up: number, text: string, back: Color3, ink: Color3)
	local m = model("Sign")
	for _, s in { -1, 1 } do
		tube(m, cf * CF(s * (w / 2 - 0.4), -1, 0.15), up + h + 1, 0.25, rgb(110, 108, 104), M.Metal)
	end
	letters(part(m, V(w, h, 0.15), cf * CF(0, up + h / 2, 0) * CFrame.Angles(0, 0, rnd(-0.03, 0.03)), back, M.Metal), text, ink)
end

-- A light on a post. Off by day: Weather switches every part called Lamp.
local function lamp(cf: CFrame, tall: number, m: Model?)
	local post = m or model("LampPost")
	local steel = rgb(86, 88, 86)
	tube(post, cf * CF(0, -1, 0), tall + 1, 0.45, steel, M.Metal)
	part(post, V(0.25, 0.25, 3), cf * CF(0, tall - 0.2, -1.3), steel, M.Metal, true)
	local head = part(post, V(0.9, 0.3, 1.7), cf * CF(0, tall - 0.4, -2.8), rgb(214, 208, 190), M.SmoothPlastic, true)
	head.Name = "Lamp"
	local light = Instance.new("SpotLight")
	light.Face, light.Angle, light.Range, light.Brightness = Enum.NormalId.Bottom, 130, 48, 2.2
	light.Color, light.Shadows, light.Enabled = rgb(255, 214, 160), false, false
	light.Parent = head
end

-- The road bridge in the middle of Varna. x runs along the road; the deck is level with the banks.
local function stoneBridge(cf: CFrame)
	local m = model("Bridge")
	local stone, grey = rgb(128, 122, 110), rgb(134, 131, 124)
	for i = -2, 2 do
		part(m, V(8.6, 1.5, 21), cf * CF(i * 8.6, -0.6, 0), shade(grey, rnd(0.92, 1.04)), M.Concrete)
	end
	for _, z in { -7.5, -2.5, 2.5, 7.5 } do
		part(m, V(34, 1.2, 1.1), cf * CF(0, -1.9, z), shade(grey, 0.8), M.Concrete)
	end
	part(m, V(2.4, DEEP + 1, 17), cf * CF(0, -1.4 - (DEEP + 1) / 2, 0), stone, M.Cobblestone)
	for _, s in { -1, 1 } do
		for _, x in { -1, 1 } do -- the pier splits the water, upstream and down
			wedge(m, V(DEEP + 1, 1.2, 2.4), cf * CF(x * 0.6, -1.4 - (DEEP + 1) / 2, s * 9.7) * CFrame.Angles(0, if s == 1 then 0 else math.pi, math.pi / 2 * x * s) , stone, M.Cobblestone)
		end
		part(m, V(6, DEEP + 3, 23), cf * CF(s * 18.4, -1.35 - (DEEP + 3) / 2, 0), stone, M.Cobblestone)
		-- parapets: chest-high cover for whoever kneels, broken where the shells came down
		for i = 1, 9 do
			local x = (i - 5) * 4.7
			local broken = (i * 5 + s * 2) % 7 < 2
			part(m, V(4.72, if broken then rnd(0.7, 1.6) else 3, 1.1), cf * CF(x, if broken then 0.6 else 1.6, s * 10) * CFrame.Angles(0, 0, if broken then rnd(-0.12, 0.12) else 0), shade(stone, rnd(0.9, 1.05)), M.Cobblestone)
			if not broken then
				part(m, V(4.72, 0.4, 1.5), cf * CF(x, 3.2, s * 10), grey, M.Concrete)
			else
				rubble(m, cf * CF(x, 0.2, s * 8.6), 2, 4)
			end
		end
		for _, x in { -1, 1 } do
			part(m, V(1.8, 5, 1.8), cf * CF(x * 22.4, 1.6, s * 10), stone, M.Cobblestone)
			part(m, V(2.2, 0.5, 2.2), cf * CF(x * 22.4, 4.3, s * 10), grey, M.Concrete)
		end
	end
	for _ = 1, 14 do -- mud carried over it, and holes in the surface
		part(m, V(rnd(2, 6), 0.06, rnd(1.5, 3.4)), cf * CF(rnd(-17, 17), 0.17, rnd(-6.5, 6.5)) * CFrame.Angles(0, rnd(-0.3, 0.3), 0), shade(rgb(104, 90, 70), rnd(0.8, 1.1)), M.Ground, true)
	end
end

-- Logs and planks, put up by the engineers.
local function timberBridge(cf: CFrame)
	local m = model("TimberBridge")
	local log, plank = rgb(96, 78, 58), rgb(122, 102, 78)
	for i = -11, 11 do
		part(m, V(1.72, 0.5, 14.5 + rnd(-0.5, 0.5)), cf * CF(i * 1.8, -0.1 + rnd(-0.04, 0.04), rnd(-0.15, 0.15)) * CFrame.Angles(0, rnd(-0.015, 0.015), 0), shade(plank, rnd(0.8, 1.1)), M.WoodPlanks)
	end
	for _, z in { -5.4, 0, 5.4 } do
		part(m, V(42, 1.2, 1.2), cf * CF(0, -0.95, z), log, M.Wood)
	end
	for _, x in { -7, 7 } do
		for _, z in { -6, -2, 2, 6 } do
			tube(m, cf * CF(x, -DEEP - 3, z), DEEP + 1.6, 1.1, shade(log, rnd(0.85, 1.05)), M.Wood)
		end
		part(m, V(1.1, 0.9, 15), cf * CF(x, -1.9, 0), log, M.Wood)
	end
	for _, s in { -1, 1 } do
		part(m, V(40, 0.8, 0.9), cf * CF(0, 0.5, s * 6.9), log, M.Wood) -- keeps the wheels on
		for i = -3, 3 do
			tube(m, cf * CF(i * 6, 0, s * 7.2), 3.6, 0.35, log, M.Wood, true)
		end
		part(m, V(38, 0.3, 0.3), cf * CF(0, 3.1, s * 7.2) * CFrame.Angles(0, 0, rnd(-0.015, 0.015)), log, M.Wood, true)
	end
end

-- Where something happens that the server (Base) or a player's own machine looks after: an invisible mark in the map.
local spots: Model
local function spot(name: string, cf: CFrame): BasePart
	local p = part(spots, V(0.4, 0.4, 0.4), cf, rgb(0, 0, 0), M.SmoothPlastic, true)
	p.Name, p.Transparency = name, 1
	return p
end

-- Something to read, see Config.Papers. cf: the middle of the sheet, its writing upward.
local function paper(m: Instance, id: string, cf: CFrame)
	part(m, V(0.75, 0.04, 1.05), cf, rgb(224, 217, 196), M.SmoothPlastic, true)
	for k = 0, 4 do -- lines of writing
		part(m, V(0.52 - (k * 3 % 4) * 0.04, 0.01, 0.03), cf * CF(-0.02, 0.025, -0.32 + k * 0.14), rgb(70, 72, 86), M.SmoothPlastic, true)
	end
	spot("Paper", cf * CF(0, 0.5, 0)):SetAttribute("Id", id)
end
-- The same on a crate, where there is no table.
local function read(m: Instance, id: string, cf: CFrame)
	part(m, V(2.4, 2.2, 1.7), cf * CF(0, 1, 0), rgb(104, 86, 64), M.WoodPlanks)
	paper(m, id, cf * CF(0.3, 2.13, 0) * CFrame.Angles(0, 0.35, 0))
end

-- Guardhouse, barrier, lamps and a sandbagged post. x runs along the road.
local function checkpoint(cf: CFrame, text: string, manned: boolean)
	local m = model("Checkpoint")
	local hut = beside(cf, 2, 18)
	local wall, dark = rgb(112, 116, 96), rgb(70, 72, 64)
	part(m, V(10, 5, 10), hut * CF(0, -2.1, 0), rgb(124, 122, 116), M.Concrete)
	for side = 0, 3 do
		local face = hut * CFrame.Angles(0, side * math.pi / 2, 0) * CF(0, 0.4, 4.3)
		for _, s in { -1, 1 } do
			part(m, V(0.5, 8, 0.5), face * CF(s * 4.3, 4, 0), dark, M.Metal)
			if side ~= 0 then
				continue
			end
			part(m, V(2.8, 8, 0.35), face * CF(s * 2.9, 4, 0), wall, M.CorrodedMetal) -- the door is on the side away from the road
		end
		if side ~= 0 then
			part(m, V(8.4, 3.6, 0.35), face * CF(0, 1.8, 0), wall, M.CorrodedMetal)
			part(m, V(8.4, 1.2, 0.35), face * CF(0, 7.4, 0), wall, M.CorrodedMetal)
		end
	end
	part(m, V(12, 0.4, 12), hut * CF(0, 8.7, 0) * CFrame.Angles(0.05, 0, 0), dark, M.CorrodedMetal)
	part(m, V(5, 0.25, 2.2), hut * CF(0, 3.4, -2.8), rgb(110, 88, 64), M.WoodPlanks) -- papers are checked at the window
	if manned then
		part(m, V(0.9, 0.05, 1.2), hut * CF(-1, 3.56, -2.7) * CFrame.Angles(0, 0.3, 0), rgb(220, 214, 196), M.SmoothPlastic, true)
	else
		paper(m, "Leaflet", hut * CF(-1, 3.56, -2.7) * CFrame.Angles(0, 0.3, 0))
	end
	part(m, V(1.6, 1, 0.9), hut * CF(1.5, 4, -2.9), rgb(62, 68, 52), M.Metal)
	local post = beside(cf, 0, 11.6)
	part(m, V(1.2, 5, 1.2), post * CF(0, 1.5, 0), dark, M.Metal)
	-- the arm: down where guards stand, and then each player's own machine raises it (client Base)
	local gate, hinge = model(if manned then "BarrierGate" else "Arm"), post * CF(0, 3.6, 0)
	local arm = hinge * CFrame.Angles(if manned then -math.pi / 2 else 0.24, 0, 0)
	for i = 0, 9 do
		part(gate, V(0.3, 2.3, 0.3), arm * CF(0, 1.2 + i * 2.3, 0), if i % 2 == 0 then rgb(170, 46, 38) else rgb(222, 220, 212), M.Metal, true)
	end
	part(gate, V(1.4, 1.6, 1), arm * CF(0, -1.4, 0), dark, M.Metal, true)
	if manned then
		local mark = spot("Gate", hinge)
		mark.Parent, gate.PrimaryPart = gate, mark
		for _, z in { -9, 9.5 } do
			spot("Guard", beside(cf, 5, z) * CFrame.Angles(0, -math.pi / 2, 0)) -- they look down the road
		end
	end
	part(m, V(0.8, 4.4, 0.8), beside(cf, 0, -11.6) * CF(0, 1.6, 0), dark, M.Metal)
	lamp(beside(cf, 9, 13), 15, nil)
	lamp(beside(cf, -11, -13) * CFrame.Angles(0, math.pi, 0), 15, nil)
	sign(beside(cf, -24, 13.4) * CFrame.Angles(0, math.pi / 2, 0), 7, 4.4, 4.2, text, rgb(196, 188, 164), rgb(34, 34, 32))
	local nest = beside(cf, -7, -18)
	local yaw = math.atan2(-cf.XVector.Z, cf.XVector.X)
	sandbags(nest.X, nest.Z, yaw + math.pi / 2, 10)
	local wing = beside(cf, -2, -23)
	sandbags(wing.X, wing.Z, yaw, 9)
end

-- Four covered bays, fuel, tyres and an inspection ramp. The bays open toward -z.
local function depot(cf: CFrame)
	local m = model("Depot")
	local steel, sheet = rgb(92, 92, 88), rgb(112, 116, 104)
	part(m, V(62, 6, 30), cf * CF(0, -2.75, 6), rgb(128, 125, 118), M.Concrete)
	for i = 0, 4 do
		for _, z in { -8, 19 } do
			part(m, V(0.9, 15, 0.9), cf * CF((i - 2) * 15, 7.5, z), steel, M.CorrodedMetal)
		end
		part(m, V(0.6, 0.9, 30), cf * CF((i - 2) * 15, 15.6, 5.5) * CFrame.Angles(0.045, 0, 0), steel, M.CorrodedMetal, true)
	end
	for i = 1, 4 do
		local x = (i - 2.5) * 15
		letters(part(m, V(4, 2.6, 0.2), cf * CF(x, 14.2, -8.6), rgb(196, 188, 164), M.Metal, true), tostring(i), rgb(34, 34, 32))
		for k = -1, 1 do
			part(m, V(5, 0.25, 32), cf * CF(x + k * 5, 16.2, 5.5) * CFrame.Angles(0.045, 0, 0), shade(sheet, rnd(0.8, 1.02)), M.CorrodedMetal)
			part(m, V(5, 12, 0.3), cf * CF(x + k * 5, 7, 19.4), shade(sheet, rnd(0.8, 1.02)), M.CorrodedMetal)
		end
		part(m, V(0.4, 0.05, 24), cf * CF(x - 7.5, 0.28, 5), rgb(206, 200, 180), M.SmoothPlastic, true) -- worn paint
	end
	part(m, V(60, 1, 0.8), cf * CF(0, 15, -8), steel, M.CorrodedMetal, true)
	-- workbench, drums and tyres along the back wall
	part(m, V(9, 0.4, 2.6), cf * CF(-22, 3.3, 17.2), rgb(104, 84, 62), M.WoodPlanks)
	part(m, V(8.6, 3, 2.2), cf * CF(-22, 1.7, 17.2), steel, M.Metal)
	for i = 0, 5 do
		tube(m, cf * CF(-13 + i * 2.3 + (if i > 2 then 8 else 0), 0.25, 17 + rnd(-0.5, 0.5)), 3, 2, shade(pick({ rgb(92, 60, 44), rgb(72, 78, 58), rgb(64, 76, 88) }), rnd(0.8, 1.1)), M.CorrodedMetal)
	end
	for i = 0, 3 do
		for k = 0, 1 + i % 3 do
			local t = tube(m, cf * CF(16 + i * 3.6 + rnd(-0.2, 0.2), 0.25 + k * 1.05, 16.8 + rnd(-0.2, 0.2)), 1, 3.3, rgb(34, 34, 33), M.Slate)
			t.Color = shade(t.Color, rnd(0.85, 1.2))
		end
	end
	-- fuel, behind a low wall
	local tank = beside(cf, 45, 10)
	part(m, V(19, 5, 26), tank * CF(0, -2.2, 0), rgb(126, 123, 116), M.Concrete)
	for _, s in { -1, 1 } do
		part(m, V(19, 2.4, 0.8), tank * CF(0, 1.4, s * 12.6), rgb(134, 131, 124), M.Concrete)
		part(m, V(0.8, 2.4, 26), tank * CF(s * 9.1, 1.4, 0), rgb(134, 131, 124), M.Concrete)
		part(m, V(6, 4, 1.4), tank * CF(0, 2.2, s * 6), rgb(120, 118, 112), M.Concrete)
	end
	local drum = part(m, V(20, 8, 8), tank * CF(0, 6.4, 0) * CFrame.Angles(0, math.pi / 2, 0), rgb(120, 124, 108), M.CorrodedMetal)
	drum.Shape = Enum.PartType.Cylinder
	part(m, V(2.4, 4.6, 1.8), beside(cf, 33, -4) * CF(0, 2, 0), rgb(150, 58, 44), M.Metal) -- pump
	tube(m, tank * CF(-3, 6, -10.2) * CFrame.Angles(0, 0, math.pi / 2), 10, 0.3, steel, M.Metal, true)
	sign(beside(cf, 45, -8), 6, 2.6, 3, "FUEL\nNO FLAME", rgb(196, 188, 164), rgb(150, 40, 32))
	-- the ramp a mechanic works under
	local ramp = beside(cf, -44, 4)
	for _, s in { -1, 1 } do
		part(m, V(2.6, 5, 18), ramp * CF(s * 3.6, 0.6, 0), rgb(134, 131, 124), M.Concrete)
		wedge(m, V(2.6, 3.1, 9), ramp * CF(s * 3.6, 1.55, -13.5), rgb(134, 131, 124), M.Concrete)
	end
	lamp(beside(cf, 36, -9), 18, nil)
	lamp(beside(cf, -34, -10), 18, nil)
end

-- An army tent you can walk through. It opens at both ends, along z.
local function tent(cf: CFrame, long: number, cloth: Color3, beds: boolean)
	local m = model("Tent")
	local half, eave, ridge = 7, 4.2, 9.4
	local slope = math.atan2(ridge - eave, half)
	local span = math.sqrt(half ^ 2 + (ridge - eave) ^ 2)
	for _, s in { -1, 1 } do
		part(m, V(0.2, eave + 1.4, long), cf * CF(s * half, eave / 2 - 0.6, 0), cloth, M.Fabric)
		part(m, V(span + 0.9, 0.2, long + 1), cf * CF(s * half / 2, (eave + ridge) / 2, 0) * CFrame.Angles(0, 0, -s * slope), shade(cloth, rnd(0.94, 1.04)), M.Fabric)
		for _, e in { -1, 1 } do -- the ends, with a way in between them
			part(m, V(4.2, eave + 0.8, 0.2), cf * CF(s * 4.9, eave / 2 - 0.3, e * long / 2), cloth, M.Fabric)
			wedge(m, V(0.2, ridge - eave, half), cf * CF(s * half / 2, (eave + ridge) / 2, e * long / 2) * CFrame.Angles(0, -s * math.pi / 2, 0), cloth, M.Fabric)
			part(m, V(0.12, 0.12, 7), cf * CF(s * (half + 1.6), eave / 2, e * long / 3) * CFrame.Angles(0, s * math.pi / 2, 0) * CFrame.Angles(0.75, 0, 0), rgb(150, 142, 122), M.Fabric, true)
		end
		if beds then
			for i = 1, long // 8 do
				local at = cf * CF(s * 5, 0, (i - (long // 8 + 1) / 2) * 7.6)
				part(m, V(2.6, 0.5, 6.4), at * CF(0, 1.5, 0), shade(rgb(96, 100, 78), rnd(0.85, 1.1)), M.Fabric)
				part(m, V(2.2, 0.4, 1.2), at * CF(0, 1.9, 2.4), rgb(176, 170, 152), M.Fabric, true)
				for _, e in { -2.6, 2.6 } do
					part(m, V(2.4, 1.6, 0.2), at * CF(0, 0.5, e), rgb(80, 78, 72), M.Metal, true)
				end
			end
		end
	end
end

local function mast(cf: CFrame, tall: number)
	local m = model("Mast")
	local steel = rgb(140, 138, 132)
	part(m, V(6, 4, 6), cf * CF(0, -1.4, 0), rgb(126, 123, 116), M.Concrete)
	for i = 0, 2 do
		local a = i * math.pi * 2 / 3
		tube(m, cf * CF(math.cos(a) * 1.3, 0, math.sin(a) * 1.3), tall, 0.28, steel, M.Metal, i > 0)
		local far = beside(cf, math.cos(a) * 24, math.sin(a) * 24).Position
		local top = (cf * CF(0, tall * 0.85, 0)).Position
		tube(m, CFrame.lookAt(far, top) * CFrame.Angles(-math.pi / 2, 0, 0), (top - far).Magnitude, 0.09, rgb(70, 70, 68), M.Metal, true)
		for k = 1, tall // 5 do
			part(m, V(2.3, 0.14, 0.14), cf * CF(0, k * 5, 0) * CFrame.Angles(0, -a - math.pi / 6, 0) * CF(0, 0, 0.75) * CFrame.Angles(0, 0, if k % 2 == 0 then 0.5 else -0.5), steel, M.Metal, true)
		end
	end
	tube(m, cf * CF(0, tall, 0), 9, 0.14, steel, M.Metal, true)
	local dish = part(m, V(0.5, 4, 4), cf * CF(0, tall * 0.7, -1.9) * CFrame.Angles(0, math.pi / 2, 0.2), rgb(190, 188, 180), M.Metal, true)
	dish.Shape = Enum.PartType.Cylinder
end

-- A windsock that hangs half full.
local function windsock(m: Model, at: CFrame)
	tube(m, at, 17, 0.3, rgb(86, 88, 86), M.Metal)
	for i = 0, 4 do
		tube(m, at * CF(0.3 + i * 1.5, 16.2 - i * i * 0.13, 0) * CFrame.Angles(0, 0, -math.pi / 2 - i * 0.16), 1.56, 1.7 - i * 0.2, if i % 2 == 0 then rgb(196, 88, 40) else rgb(212, 206, 190), M.Fabric, true)
	end
end

-- A landing pad: the circle with its H, lamps along the edge, a windsock, drums and a fire point.
local function helipad(cf: CFrame)
	local m = model("Helipad")
	local white, steel = rgb(206, 202, 188), rgb(86, 88, 86)
	for ix = -1, 1 do
		for iz = -1, 1 do -- cast in nine fields
			part(m, V(15.9, 3, 17.9), cf * CF(ix * 16, -1.25, iz * 18), shade(rgb(132, 130, 123), 0.96 + 0.03 * ((ix * 2 + iz + 3) % 3)), M.Concrete)
		end
	end
	for i = 1, 28 do
		local a = i / 28 * math.pi * 2
		part(m, V(0.9, 0.06, 3.2), cf * CFrame.Angles(0, a, 0) * CF(14, 0.27, 0), white, M.SmoothPlastic, true)
	end
	for _, l in { { 1.4, 11, -3.4 }, { 1.4, 11, 3.4 }, { 5.6, 1.4, 0 } } do
		part(m, V(l[1], 0.06, l[2]), cf * CF(l[3], 0.27, 0), white, M.SmoothPlastic, true)
	end
	for i = 0, 11 do
		local side, off = i // 3, (i % 3 - 1) * 20
		local x, z = if side < 2 then off else (if side == 2 then -23.2 else 23.2), if side < 2 then (if side == 0 then -26.2 else 26.2) else off
		tube(m, cf * CF(x, 0.2, z), 0.5, 0.5, steel, M.Metal, true)
		part(m, V(0.34, 0.3, 0.34), cf * CF(x, 0.8, z), rgb(255, 206, 120), M.Neon, true)
	end
	windsock(m, beside(cf, 31, -18))
	local fire = beside(cf, -28, 16)
	part(m, V(4.4, 3.6, 0.3), fire * CF(0, 3.4, 0), rgb(150, 44, 34), M.WoodPlanks)
	for _, s in { -1, 1 } do
		tube(m, fire * CF(s * 1.8, -1, 0.3), 6, 0.25, steel, M.Metal)
		tube(m, fire * CF(s * 1.1, 1.9, -0.5), 2.2, 0.8, rgb(168, 40, 32), M.Metal)
	end
	for i = 0, 4 do
		tube(m, beside(cf, -28 - i % 2 * 2.3, -6 - i * 2.2) * CF(0, 0.1, 0), 3, 2, shade(rgb(78, 86, 62), 0.9 + i % 3 * 0.08), M.CorrodedMetal)
	end
end

local function flag(cf: CFrame, color: Color3)
	local m = model("Flag")
	part(m, V(3, 3, 3), cf * CF(0, -0.9, 0), rgb(134, 131, 124), M.Concrete)
	tube(m, cf, 30, 0.35, rgb(176, 174, 166), M.Metal)
	for i = 0, 5 do -- hangs in folds from the pole
		local fold = cf * CF(0.2 + i * 1.5, 26.6 - i * 0.22, math.sin(i * 1.3) * 0.35) * CFrame.Angles(0, math.cos(i * 1.3) * 0.35, 0)
		part(m, V(1.6, 1.9, 0.08), fold * CF(0.75, 1.9, 0), shade(color, 0.75), M.Fabric, true)
		part(m, V(1.6, 1.9, 0.08), fold * CF(0.75, 0, 0), rgb(206, 200, 184), M.Fabric, true)
		part(m, V(1.6, 1.9, 0.08), fold * CF(0.75, -1.9, 0), shade(color, 0.75), M.Fabric, true)
	end
end

-- Tall concrete slabs, side by side, along x. A gap where one is missing.
local function blastWall(x: number, z: number, yaw: number, count: number, missing: number)
	local m = model("BlastWall")
	for i = 1, count do
		if i ~= missing then
			local at = beside(onGround(x, z, yaw), (i - (count + 1) / 2) * 5.1, 0) * CFrame.Angles(rnd(-0.02, 0.02), rnd(-0.02, 0.02), 0)
			local grey = shade(rgb(140, 137, 130), rnd(0.9, 1.04))
			part(m, V(5, 11, 0.9), at * CF(0, 4.8, 0), grey, M.Concrete)
			part(m, V(5, 1.4, 3), at * CF(0, 0.2, 0), grey, M.Concrete)
		end
	end
end

-- Where the village buried its dead.
-- Concrete cast in fields, its top a hand above the grass.
local function slabs(m: Model, cf: CFrame, x0: number, z0: number, x1: number, z1: number, long: number, wide: number)
	local nx, nz = math.max(1, math.round((x1 - x0) / long)), math.max(1, math.round((z1 - z0) / wide))
	local dx, dz = (x1 - x0) / nx, (z1 - z0) / nz
	for ix = 1, nx do
		for iz = 1, nz do
			part(m, V(dx - 0.14, 3, dz - 0.14), cf * CF(x0 + (ix - 0.5) * dx, -1.25, z0 + (iz - 0.5) * dz), shade(rgb(124, 122, 116), rnd(0.9, 1.05)), M.Concrete)
		end
	end
end

-- A hangar with a round roof, its doors pushed open toward -z.
local function hangar(cf: CFrame, number: number)
	local m = model("Hangar")
	local steel, sheet = rgb(84, 86, 82), rgb(104, 110, 96)
	local A, B, LONG, N = 36, 25, 48, 12 -- half its width, how high, how deep, and sheets in the roof
	local function arch(a: number, off: number): Vector3
		return V(math.cos(a) * (A + off), math.sin(a) * (B + off), 0)
	end
	slabs(m, cf, -A, -LONG / 2, A, LONG / 2, 18, 16)
	for i = 1, N do
		local p, q = arch((i - 1) / N * math.pi, 0), arch(i / N * math.pi, 0)
		local out = CF((p + q) / 2) * CFrame.Angles(0, 0, math.atan2(q.Y - p.Y, q.X - p.X)) -- its X runs along the arch
		part(m, V((q - p).Magnitude + 0.35, 0.5, LONG), cf * out, shade(sheet, rnd(0.88, 1.04)), M.CorrodedMetal)
		for z = -1, 1 do
			part(m, V((q - p).Magnitude + 0.2, 1.2, 0.5), cf * CF(0, 0, z * (LONG / 2 - 2)) * out * CF(0, 0.8, 0), steel, M.Metal, true)
		end
	end
	for i = 1, N do -- the back wall, and what stands of the doors
		local x = (i - (N + 1) / 2) * 6
		local tall = B * math.sqrt(1 - (x / (A + 1.5)) ^ 2)
		part(m, V(6, tall, 0.4), cf * CF(x, tall / 2, LONG / 2 - 0.4), shade(sheet, rnd(0.82, 1)), M.CorrodedMetal)
		if i < 3 or i > N - 2 then
			local low = B * math.sqrt(1 - ((math.abs(x) + 3) / (A + 1.5)) ^ 2)
			part(m, V(5.8, low, 0.5), cf * CF(x, low / 2, -LONG / 2 + (if i % 2 == 0 then 0.9 else 0.2)), shade(rgb(92, 100, 84), rnd(0.9, 1.05)), M.CorrodedMetal)
		end
	end
	local front = part(m, V(5, 4, 0.2), cf * CF(0, B - 3.2, -LONG / 2 - 0.3), rgb(196, 188, 164), M.Metal, true)
	letters(front, tostring(number), rgb(34, 34, 32))
	part(m, V(44, 0.5, 0.5), cf * CF(0, B - 5.6, -LONG / 2), steel, M.Metal, true)
	for z = -1, 1, 2 do -- lamps under the roof
		local head = part(m, V(1.6, 0.4, 1.6), cf * CF(0, B - 4, z * 12), rgb(214, 208, 190), M.SmoothPlastic, true)
		head.Name = "Lamp"
		tube(m, head.CFrame, 3, 0.12, steel, M.Metal, true)
		local light = Instance.new("SpotLight")
		light.Face, light.Angle, light.Range, light.Brightness = Enum.NormalId.Bottom, 140, 44, 2
		light.Color, light.Shadows, light.Enabled = rgb(255, 220, 170), false, false
		light.Parent = head
	end
	-- a bench along the back, an engine on its stand, drums, crates and a ladder
	part(m, V(14, 0.4, 3), cf * CF(-18, 3.4, LONG / 2 - 3), rgb(104, 84, 62), M.WoodPlanks)
	part(m, V(13.4, 3, 2.6), cf * CF(-18, 1.75, LONG / 2 - 3), steel, M.Metal)
	for i = 1, 5 do
		part(m, V(rnd(0.5, 1.6), rnd(0.3, 0.8), rnd(0.4, 0.9)), cf * CF(-24 + i * 2.2, 3.85, LONG / 2 - 3 + rnd(-0.6, 0.6)) * CFrame.Angles(0, rnd(0, 3), 0), shade(pick({ rgb(120, 44, 36), rgb(70, 74, 76), rgb(88, 92, 66) }), rnd(0.8, 1.1)), M.Metal, true)
	end
	local stand = cf * CF(18, 0.25, 8) * CFrame.Angles(0, 0.3, 0)
	for _, z in { -3, 3 } do
		for _, x in { -1, 1 } do
			part(m, V(0.3, 4.4, 0.3), stand * CF(x * 1.4, 2, z) * CFrame.Angles(0, 0, x * 0.3), rgb(150, 128, 52), M.Metal, true)
		end
	end
	for _, e in { { 9, 3, 0, 1 }, { 1.6, 3.5, -4.6, 0.65 }, { 3, 2.2, 5.4, 0.5 }, { 1, 3.3, 1.4, 1.2 } } do
		local p = part(m, V(e[1], e[2], e[2]), stand * CF(0, 4.6, e[3]) * CFrame.Angles(0, math.pi / 2, 0), shade(rgb(112, 114, 116), e[4]), M.Metal)
		p.Shape = Enum.PartType.Cylinder
	end
	for i = 0, 5 do
		tube(m, cf * CF(4 + i % 3 * 2.4, 0.25, LONG / 2 - 2.4 - i // 3 * 2.3), 3, 2, shade(pick({ rgb(92, 60, 44), rgb(72, 78, 58), rgb(64, 76, 88) }), rnd(0.8, 1.1)), M.CorrodedMetal)
	end
	for i = 0, 2 do
		part(m, V(4.4, 2.6, 3), cf * CF(-29, 1.55 + i // 2 * 2.6, 4 + i % 2 * 3.4) * CFrame.Angles(0, rnd(-0.1, 0.1), 0), shade(rgb(96, 92, 66), rnd(0.85, 1.05)), M.WoodPlanks)
	end
end

-- The control tower. A ladder up its back, a walk around the cab, and the cab is open behind.
local function tower(cf: CFrame)
	local m = model("ControlTower")
	local wall, grey, steel, glass = rgb(150, 146, 134), rgb(126, 123, 116), rgb(86, 88, 86), rgb(110, 130, 132)
	part(m, V(30, 5, 20), cf * CF(0, -2.2, 0), grey, M.Concrete)
	part(m, V(28, 11, 18), cf * CF(0, 5.5, 0), wall, M.Plaster)
	part(m, V(29.4, 0.8, 19.4), cf * CF(0, 11.3, 0), grey, M.Concrete)
	for i = -2, 2 do
		for _, s in { -1, 1 } do
			if i == 0 and s == -1 then
				part(m, V(4, 7, 0.3), cf * CF(0, 3.7, -9.05), rgb(74, 82, 70), M.Metal)
				part(m, V(6, 0.3, 3), cf * CF(0, 8, -10.3), grey, M.Concrete)
			else
				part(m, V(3.4, 3.2, 0.2), cf * CF(i * 5.4, 6.2, s * 9.02), rgb(40, 48, 50), M.Glass, true)
				part(m, V(4, 0.35, 0.7), cf * CF(i * 5.4, 4.4, s * 9.2), grey, M.Concrete, true)
			end
		end
	end
	part(m, V(12, 26, 12), cf * CF(0, 24.5, 0), wall, M.Plaster)
	for y = 0, 2 do
		part(m, V(2.4, 3, 0.2), cf * CF(0, 18 + y * 7.4, -6.02), rgb(40, 48, 50), M.Glass, true)
		part(m, V(12.5, 0.5, 12.5), cf * CF(0, 14.6 + y * 7.4, 0), grey, M.Concrete)
	end
	local deck = cf * CF(0, 38, 0)
	part(m, V(24, 1, 24), deck, grey, M.Concrete)
	for side = 0, 3 do -- rails, with a gap where the ladder arrives; glass all round but behind
		local face = deck * CFrame.Angles(0, side * math.pi / 2, 0)
		for k = -1, 1 do
			if side ~= 2 or k ~= 0 then
				part(m, V(7.8, 0.25, 0.25), face * CF(k * 7.8, 3.6, -11.7), steel, M.Metal)
				part(m, V(7.8, 0.2, 0.2), face * CF(k * 7.8, 2.1, -11.7), steel, M.Metal, true)
			end
		end
		for k = 0, 3 do
			part(m, V(0.25, 3.6, 0.25), face * CF(-11.7 + k * 7.8, 2, -11.7), steel, M.Metal, true)
		end
		part(m, V(0.5, 8, 0.5), face * CF(-7, 4.5, -7), steel, M.Metal)
		for k = -1, 1 do
			if side ~= 2 or k ~= 0 then
				part(m, V(4.6, 2.6, 0.3), face * CF(k * 4.6, 1.8, -7), wall, M.Plaster)
				part(m, V(4.5, 4.6, 0.12), face * CF(k * 4.6, 5.5, -7) * CFrame.Angles(0.06, 0, 0), glass, M.Glass).Transparency = 0.72
			end
		end
	end
	part(m, V(17, 0.8, 17), deck * CF(0, 8.8, 0), grey, M.Concrete)
	part(m, V(9, 0.3, 2.6), deck * CF(0, 3.2, -5.2) * CFrame.Angles(-0.15, 0, 0), rgb(70, 76, 66), M.Metal) -- the desk, its set and its lamps
	for i = 0, 7 do
		part(m, V(0.3, 0.12, 0.3), deck * CF(-3.5 + i, 3.5, -5), pick({ rgb(190, 60, 44), rgb(90, 170, 90), rgb(220, 190, 110) }), M.Neon, true)
	end
	tube(m, deck * CF(5, 9, 5), 12, 0.2, steel, M.Metal, true)
	tube(m, deck * CF(-5, 9, 4), 8, 0.2, steel, M.Metal, true)
	part(m, V(1, 1, 1), deck * CF(0, 9.8, 0), rgb(200, 44, 32), M.Neon, true)
	local ladder = Instance.new("TrussPart")
	ladder.Anchored, ladder.Size, ladder.Color, ladder.Material = true, V(2, 40, 2), steel, M.Metal
	ladder.CFrame = cf * CF(0, 20, 13.1)
	ladder.Parent = m
	lamp(cf * CF(-16, 0, -6), 16, m)
end

-- A gun against what flies, in a ring of earth-filled boxes that is open behind.
local function flakPit(cf: CFrame)
	local spot = part(root, Vector3.one, cf, rgb(0, 0, 0), M.SmoothPlastic, true)
	spot.Name, spot.Transparency, spot.CanQuery = "Flak", 1, false -- Tanks puts the gun there
	local m = model("FlakPit")
	for k = 1, 9 do
		local at = cf * CFrame.Angles(0, k / 10 * math.pi * 2, 0) * V(0, 0, 9)
		part(m, V(5.4, 4.4, 3.4), CF(at.X, WorldBuilder.height(at.X, at.Z) + 1.9, at.Z) * cf.Rotation * CFrame.Angles(0, k / 10 * math.pi * 2, 0), shade(rgb(150, 136, 106), rnd(0.88, 1.06)), M.Fabric)
	end
end

-- An army's airfield: two runways, hangars, a control tower, fuel, and where its men wait for the next plane. Along x to
-- the front; cf is its middle. What it holds is all here: nothing beyond the hills is mirrored with the valley.
local function airfield(cf: CFrame, color: Color3, cloth: Color3)
	local f, pi = Config.Field, math.pi
	local m = model("Airfield")
	local white, steel = rgb(206, 202, 188), rgb(86, 88, 86)
	local half = f.Long / 2
	for n, z in { f.Main, f.Side } do
		slabs(m, cf, -half, z - f.Wide / 2, half, z + f.Wide / 2, 41, 28)
		for i = 0, 20 do -- the middle line, and lights along both edges
			part(m, V(20, 0.06, 1), cf * CF(-half + 5 + i * 40, 0.27, z), white, M.SmoothPlastic, true)
			for _, s in { -1, 1 } do
				tube(m, cf * CF(-half + 5 + i * 40, 0, z + s * (f.Wide / 2 + 2)), 0.7, 0.5, steel, M.Metal, true)
				part(m, V(0.4, 0.35, 0.4), cf * CF(-half + 5 + i * 40, 0.85, z + s * (f.Wide / 2 + 2)), if i < 2 then rgb(120, 220, 130) elseif i > 18 then rgb(230, 70, 50) else rgb(255, 214, 140), M.Neon, true)
			end
		end
		for _, s in { -1, 1 } do
			for k = -3, 3 do -- where it begins
				part(m, V(16, 0.06, 3), cf * CF(s * (half - 14), 0.27, z + k * 7), white, M.SmoothPlastic, true)
			end
			for k = 1, 3 do -- rubber left by what came down
				part(m, V(rnd(40, 90), 0.05, 1.3), cf * CF(s * 190 + rnd(-40, 40), 0.265, z + rnd(-7, 7)), rgb(58, 56, 53), M.SmoothPlastic, true).Transparency = 0.45
			end
		end
		local name = part(m, V(26, 0.06, 14), cf * CF(-half + 42, 0.27, z), white, M.SmoothPlastic, true)
		name.Transparency = 1
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence = Enum.NormalId.Top, Enum.SurfaceGuiSizingMode.PixelsPerStud, 12, 1
		local label = Instance.new("TextLabel")
		label.Size, label.BackgroundTransparency, label.Rotation = UDim2.fromScale(1, 1), 1, 90
		label.Text, label.TextColor3, label.TextScaled, label.Font = tostring(n), white, true, Enum.Font.SourceSansBold
		label.Parent, gui.Parent = gui, name
	end
	-- the taxiway behind them, the ways across and the apron in front of the hangars
	slabs(m, cf, -half, 42, 70, 60, 40, 18)
	for _, x in { -half + 12, -170 } do
		slabs(m, cf, x - 12, f.Main + f.Wide / 2, x + 12, f.Side - f.Wide / 2, 24, 20)
		slabs(m, cf, x - 12, f.Side + f.Wide / 2, x + 12, 42, 24, 14)
	end
	slabs(m, cf, -300, 60, -40, 112, 26, 26)
	for i = 0, 11 do
		part(m, V(20, 0.06, 0.5), cf * CF(-half + 20 + i * 40, 0.27, 51), rgb(196, 160, 60), M.SmoothPlastic, true)
	end
	for i = 1, 3 do
		hangar(cf * CF(-340 + i * 85, 0, 138), i)
	end
	tower(cf * CF(4, 0, 92))
	for i, x in { -300, -212, -128, -40 } do
		lamp(cf * CF(x, 0, 113), 20, nil)
	end
	-- where the men wait: tents, the flag, and which runway is whose
	tent(cf * CF(-384, 0, 84) * CFrame.Angles(0, pi / 2, 0), 24, cloth, true)
	tent(cf * CF(-384, 0, 106) * CFrame.Angles(0, pi / 2, 0), 24, cloth, true)
	tent(cf * CF(-340, 0, 112), 24, cloth, false)
	flag(cf * CF(-312, 0, 84), color)
	local ink, back = rgb(34, 34, 32), rgb(196, 188, 164)
	sign(cf * CF(-362, 0, 37) * CFrame.Angles(0, pi, 0), 9, 4, 3, "RUNWAY 2\nFIGHTER", back, ink)
	sign(cf * CF(-376, 0, 37) * CFrame.Angles(0, pi, 0), 11, 4, 3, "RUNWAY 1, CROSS HERE\nTRANSPORT PLANE", back, ink)
	windsock(m, cf * CF(44, 0, 74))
	-- bombs on their trolley beside the fighter
	local cart = cf * CF(-318, 0.25, 35) * CFrame.Angles(0, 0.2, 0)
	part(m, V(13, 0.4, 4), cart * CF(0, 1.5, 0), rgb(92, 96, 70), M.Metal)
	for _, x in { -4.6, 4.6 } do
		for _, z in { -2, 2 } do
			part(m, V(0.6, 1.6, 1.6), cart * CF(x, 0.8, z) * CFrame.Angles(0, pi / 2, 0), rgb(34, 34, 33), M.SmoothPlastic, true).Shape = Enum.PartType.Cylinder
		end
	end
	for i = 0, 3 do
		local at = cart * CF(-3 + i // 2 * 6.2, 2.3, -1 + i % 2 * 2)
		part(m, V(3.6, 1.2, 1.2), at, rgb(86, 92, 70), M.Metal).Shape = Enum.PartType.Cylinder
		part(m, V(1.5, 1.2, 1.2), at * CF(1.8, 0, 0), rgb(86, 92, 70), M.Metal, true).Shape = Enum.PartType.Ball
		for k = 0, 1 do
			part(m, V(1.2, 0.1, 1.7), at * CF(-2, 0, 0) * CFrame.Angles(k * pi / 2, 0, 0), rgb(70, 76, 58), M.Metal, true)
		end
	end
	-- fuel, each tank behind its own wall, and a pump on the taxiway
	for i = 0, 2 do
		local at = cf * CF(72 + i * 30, 0, 112)
		part(m, V(27, 4, 24), at * CF(0, -1.7, 0), rgb(126, 123, 116), M.Concrete)
		for _, s in { -1, 1 } do
			part(m, V(27, 3, 1), at * CF(0, 1.5, s * 11.5), rgb(134, 131, 124), M.Concrete)
			part(m, V(1, 3, 24), at * CF(s * 13, 1.5, 0), rgb(134, 131, 124), M.Concrete)
			part(m, V(1.4, 3.6, 7), at * CF(s * 5, 2, 0), rgb(120, 118, 112), M.Concrete)
		end
		part(m, V(19, 9, 9), at * CF(0, 7, 0), shade(rgb(130, 134, 118), rnd(0.9, 1.05)), M.CorrodedMetal).Shape = Enum.PartType.Cylinder
		tube(m, at * CF(0, 11, 0), 1.6, 1.4, steel, M.Metal, true)
	end
	part(m, V(2.4, 4.6, 1.8), cf * CF(62, 2.2, 66), rgb(150, 58, 44), M.Metal)
	sign(cf * CF(72, 0, 92), 6, 2.6, 3, "FUEL\nNO FLAME", back, rgb(150, 40, 32))
	for _, x in { -446, 300 } do
		flakPit(cf * CF(x, 0, 78) * CFrame.Angles(0, -pi / 2, 0))
	end
	-- trees on the bank behind, bushes and grass where nobody mows
	for i = 1, 90 do
		local north = i % 3 == 0
		local p = (cf * CF(rnd(-450, 450), 0, if north then rnd(-186, -166) else rnd(150, 186))).Position
		if north or math.abs((cf:PointToObjectSpace(p)).X + 170) > 140 or cf:PointToObjectSpace(p).Z > 168 then
			place("Nature", if i % 5 == 0 then "Tree" elseif i % 7 == 0 then "Bush" else "Pine", p.X, p.Z, rnd(0, 6.28), rnd(0.8, 1.3), 0.4)
		end
	end
	for i = 1, 160 do
		local z = pick({ -146, -52, 34, 76, 100 })
		local p = (cf * CF(rnd(if z > 70 then 180 else -450, 450), 0, z + rnd(-10, 10))).Position
		place("Nature", if i % 6 == 0 then "Poppy" else "Grass", p.X, p.Z, rnd(0, 6.28), rnd(0.8, 1.3), 0.2, true)
	end
	-- its edge: nobody walks off into the country, planes go through (Tanks)
	for _, s in { -1, 1 } do
		for _, w in { { V(4, 300, f.HalfZ * 2), V(s * (f.HalfX - 6), 140, 0) }, { V(f.HalfX * 2, 300, 4), V(0, 140, s * (f.HalfZ - 6)) } } do
			local p = part(root, w[1], cf * CF(w[2]), rgb(0, 0, 0), M.SmoothPlastic)
			p.Name, p.Transparency, p.CastShadow, p.CanQuery = "Border", 1, false, false
		end
	end
end

local function graves(cf: CFrame)
	local m = model("Graves")
	local wood = rgb(98, 82, 64)
	for row = 0, 2 do
		for i = 0, 5 do
			if row * 6 + i < 15 then
				local at = beside(cf, i * 6 - 15 + rnd(-0.5, 0.5), row * 11 - 11) * CFrame.Angles(0, rnd(-0.07, 0.07), 0)
				local soil = part(m, V(3, 1.1, 6.4), at * CF(0, 0.15, 0), shade(rgb(100, 82, 60), rnd(0.85, 1.05)), M.Ground)
				local round = Instance.new("SpecialMesh")
				round.MeshType = Enum.MeshType.Sphere
				round.Parent = soil
				local cross = at * CF(0, 0, 3.7) * CFrame.Angles(rnd(-0.06, 0.06), 0, rnd(-0.08, 0.08))
				part(m, V(0.4, 5.4, 0.3), cross * CF(0, 1.9, 0), wood, M.Wood)
				part(m, V(2.4, 0.4, 0.3), cross * CF(0, 3.3, -0.05), wood, M.Wood, true)
			end
		end
	end
	local open = beside(cf, 9, 11) -- one is still being dug
	part(m, V(3, 0.1, 6.4), open * CF(0, 0.05, 0), rgb(44, 36, 28), M.Ground, true)
	part(m, V(2.6, 1.6, 5), open * CF(3.6, 0.3, 0) * CFrame.Angles(0, 0.1, 0.3), rgb(100, 82, 60), M.Ground)
	tube(m, open * CF(3.4, 0.4, -1) * CFrame.Angles(0.2, 0, -0.25), 4.4, 0.18, wood, M.Wood, true)
	read(m, "Graves", beside(cf, 14.5, 7.5) * CFrame.Angles(0, -0.5, 0))
end

-- What a family could not take any further.
local function handcart(cf: CFrame)
	local m = model("Handcart")
	local wood = rgb(110, 88, 62)
	local bed = cf * CF(0, 2.1, 0) * CFrame.Angles(0.16, 0, 0.05)
	part(m, V(4, 0.25, 7), bed, wood, M.WoodPlanks)
	for _, s in { -1, 1 } do
		part(m, V(0.2, 1.2, 7), bed * CF(s * 1.95, 0.6, 0), wood, M.WoodPlanks)
		part(m, V(0.2, 0.2, 4), bed * CF(s * 1.4, 0, -5.2), wood, M.Wood, true)
		local wheel = part(m, V(0.35, 3.6, 3.6), cf * CF(s * 2.4, 1.6, 0.6), rgb(74, 60, 46), M.Wood)
		wheel.Shape = Enum.PartType.Cylinder
	end
	paper(m, "Cart", bed * CF(2.08, 0.62, -2.3) * CFrame.Angles(0, 0, -math.pi / 2) * CFrame.Angles(0, math.pi / 2, 0))
	for i, c in { rgb(120, 60, 52), rgb(66, 80, 96), rgb(148, 134, 104), rgb(92, 72, 54), rgb(84, 96, 74) } do
		part(m, V(rnd(1.4, 2.6), rnd(0.9, 1.5), rnd(1.2, 2)), if i < 4 then bed * CF(rnd(-0.8, 0.8), 0.9 + i * 0.12, (i - 2) * 2) * CFrame.Angles(0, rnd(-0.4, 0.4), 0) else beside(cf, rnd(3, 6), rnd(-4, 4)) * CF(0, 0.5, 0) * CFrame.Angles(rnd(-0.3, 0.3), rnd(0, 6), 0), c, if i % 2 == 0 then M.Fabric else M.Wood)
	end
end

-- A sound that never stops, for those who come near.
local function loop(name: string, at: Vector3)
	local def = Config.Sounds[name]
	if def.Id == "" then
		return
	end
	local p = part(root, V(0.4, 0.4, 0.4), CF(at), rgb(0, 0, 0), M.SmoothPlastic, true)
	p.Name, p.Transparency = "Loop", 1
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.Looped, s.Playing = def.Id, def.Volume, true, true
	s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, def.Near or 10, def.Far or 100
	s.Parent = p
end

-- Something still burning: a column of smoke the wind leans on, and flames where `hot`.
local function burning(at: Vector3, size: number, hot: boolean, unlit: Model?)
	local spot = Instance.new("Attachment")
	spot.Name = if hot then "Fire" else "Smoke"
	local anchor = part(unlit or root, V(0.4, 0.4, 0.4), CF(at), rgb(0, 0, 0), M.SmoothPlastic, true)
	anchor.Name, anchor.Transparency = "Burning", 1
	spot.Parent = anchor
	local smoke: any = Instance.new("ParticleEmitter")
	smoke.Texture, smoke.Rate = "rbxasset://textures/particles/smoke_main.dds", 3
	smoke.Lifetime, smoke.Speed = NumberRange.new(9, 14), NumberRange.new(7, 10)
	smoke.Color = ColorSequence.new(if hot then rgb(34, 32, 30) else rgb(84, 80, 76), rgb(120, 116, 110))
	smoke.Size = NumberSequence.new(2.4 * size, 19 * size)
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.12, 0.35), NumberSequenceKeypoint.new(1, 1) })
	smoke.SpreadAngle, smoke.Rotation, smoke.RotSpeed = Vector2.new(6, 6), NumberRange.new(0, 360), NumberRange.new(-9, 9)
	smoke.Drag, smoke.WindAffectsDrag, smoke.LightInfluence = 0.12, true, 1
	smoke.EmissionDirection, smoke.Enabled = Enum.NormalId.Top, not unlit
	smoke.Parent = spot
	if hot then
		local fire: any = Instance.new("ParticleEmitter")
		fire.Texture, fire.Rate = "rbxasset://textures/particles/fire_main.dds", 16
		fire.Lifetime, fire.Speed = NumberRange.new(0.5, 1.1), NumberRange.new(3, 6)
		fire.Color = ColorSequence.new(rgb(255, 186, 104), rgb(150, 62, 30))
		fire.Size = NumberSequence.new(2.2 * size, 0.6 * size)
		fire.Transparency = NumberSequence.new(0.25, 1)
		fire.LightEmission, fire.LightInfluence = 0.8, 0
		fire.SpreadAngle, fire.Rotation, fire.RotSpeed = Vector2.new(12, 12), NumberRange.new(0, 360), NumberRange.new(-60, 60)
		fire.EmissionDirection, fire.Enabled = Enum.NormalId.Top, not unlit
		fire.Parent = spot
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows = rgb(255, 160, 84), 26 * size, 1.4, false
		light.Enabled, light.Parent = not unlit, spot
		if not unlit then
			loop("Fire", at)
		end
	end
end

-- A table with a radio set on it, its handset and a map sheet. Whoever works it stands or sits at -z.
local function desk(m: Model, cf: CFrame)
	local wood, green = rgb(104, 84, 62), rgb(78, 82, 58)
	part(m, V(7, 0.3, 2.6), cf * CF(0, 2.9, 1.6), wood, M.WoodPlanks)
	for _, s in { -1, 1 } do
		part(m, V(0.3, 3.2, 2.2), cf * CF(s * 3.1, 1.3, 1.6), wood, M.Wood)
	end
	local radio = part(m, V(2.6, 1.7, 1.4), cf * CF(-0.6, 3.9, 1.9), green, M.Metal)
	radio.Name = "Radio"
	part(m, V(2.2, 1.2, 0.1), cf * CF(-0.6, 3.95, 1.17), rgb(38, 40, 38), M.SmoothPlastic, true)
	for k = 0, 3 do
		local knob = part(m, V(0.12, 0.26, 0.26), cf * CF(-1.4 + k * 0.5, 3.6, 1.1) * CFrame.Angles(0, math.pi / 2, 0), rgb(196, 190, 170), M.SmoothPlastic, true)
		knob.Shape = Enum.PartType.Cylinder
	end
	part(m, V(0.8, 0.5, 0.05), cf * CF(-1.1, 4.25, 1.1), rgb(214, 170, 90), M.SmoothPlastic, true) -- dial
	part(m, V(1.3, 0.35, 0.5), cf * CF(1.7, 3.2, 1.3) * CFrame.Angles(0, 0.3, 0), rgb(30, 31, 30), M.SmoothPlastic, true) -- handset
	part(m, V(2, 0.04, 1.5), cf * CF(2.2, 3.07, 2) * CFrame.Angles(0, -0.12, 0), rgb(206, 200, 178), M.SmoothPlastic, true) -- map sheet
end

-- A generator: a housing on skids with a radiator, a panel and an exhaust.
local function generator(m: Model, cf: CFrame)
	local dark = rgb(46, 47, 44)
	for _, s in { -1, 1 } do
		part(m, V(0.3, 0.35, 4.6), cf * CF(s * 0.9, 0.15, 0), dark, M.Metal)
	end
	part(m, V(2.2, 1.5, 3.9), cf * CF(0, 1.05, 0), rgb(84, 86, 62), M.Metal)
	part(m, V(1.9, 0.5, 3.4), cf * CF(0, 2, 0), rgb(76, 78, 57), M.Metal)
	for k = 0, 5 do -- louvres
		part(m, V(0.06, 0.1, 1.5), cf * CF(-1.12, 0.65 + k * 0.17, 0.7) * CFrame.Angles(0, 0, 0.5), dark, M.Metal, true)
	end
	part(m, V(1.7, 1.1, 0.06), cf * CF(0, 1.05, -1.97), dark, M.DiamondPlate, true)
	part(m, V(0.06, 0.7, 0.9), cf * CF(-1.12, 1.2, -1), rgb(128, 128, 118), M.Metal, true)
	part(m, V(0.05, 0.2, 0.2), cf * CF(-1.16, 1.32, -0.8), rgb(190, 60, 44), M.SmoothPlastic, true)
	tube(m, cf * CF(0.5, 2.1, 1.3), 1.2, 0.26, rgb(58, 50, 46), M.CorrodedMetal, true)
end

-- A sector's command post: a radio under a camouflage net, a mast, a generator and the owner's flag. The server puts
-- the prompts on it and lights the fire when it is blown up (Posts). The open side is -z.
local function post(cf: CFrame, i: number)
	local m = model("Post" .. i)
	local wood, steel, green = rgb(104, 84, 62), rgb(92, 92, 88), rgb(78, 82, 58)
	desk(m, cf)
	part(m, V(3, 1.8, 2), cf * CF(-5.6, 0.8, -1.4), green, M.WoodPlanks).Name = "Crate"
	part(m, V(3, 1.8, 2), cf * CF(-5.4, 2.6, -1.3) * CFrame.Angles(0, 0.2, 0), green, M.WoodPlanks).Name = "Crate"
	generator(m, cf * CF(6.6, 0, 1.4))
	local dark = rgb(46, 47, 44)
	local plug, set = V(5.4, 0.9, 0.2), V(0.6, 3.1, 2.4)
	local bend = V(3.6, 0.05, 0.9)
	for _, leg in { { plug, bend }, { bend, V(2.6, 0.05, 1.9) }, { V(2.6, 0.05, 1.9), set } } do
		local a, b = cf * leg[1], cf * leg[2]
		part(m, V(0.12, 0.12, (b - a).Magnitude + 0.08), CFrame.lookAt((a + b) / 2, b), dark, M.SmoothPlastic, true)
	end
	-- net and mast: what comes down when the charge goes off
	local shelter = Instance.new("Model")
	shelter.Name = "Shelter"
	shelter.Parent = m
	for _, x in { -5.2, 5.2 } do
		for _, z in { -3.6, 4.6 } do
			tube(shelter, cf * CF(x, -0.6, z), if z < 0 then 8.2 else 6.8, 0.3, wood, M.Wood)
		end
	end
	-- the net hangs between the poles and is covered in scraps of cloth, some of them down over the edge
	local tilt = cf * CF(0, 7.2, 0.5) * CFrame.Angles(0.17, 0, 0)
	local function sag(x: number, z: number): Vector3
		return V(x, -0.9 * (1 - (x / 6.2) ^ 2) - 0.7 * (1 - (z / 5.2) ^ 2), z)
	end
	local function scrap(size: Vector3, at: CFrame)
		part(shelter, size, tilt * at, shade(pick({ rgb(88, 92, 62), rgb(74, 82, 54), rgb(104, 98, 70) }), rnd(0.8, 1.1)), M.LeafyGrass, true).CastShadow = true
	end
	for i = -2, 2 do
		for j = -2, 2 do
			local x, z = i * 2.45, j * 2.05
			local right, back = sag(x + 1, z) - sag(x - 1, z), sag(x, z + 1) - sag(x, z - 1)
			scrap(V(2.75, 0.08, 2.35), CFrame.fromMatrix(sag(x, z) + V(0, rnd(-0.07, 0.07), 0), right.Unit, back.Unit:Cross(right.Unit)) * CFrame.Angles(0, rnd(-0.12, 0.12), 0))
		end
	end
	for k = 1, 26 do
		local along, side = rnd(-1, 1), k % 4
		local at = if side < 2 then sag(along * 6, if side == 0 then -5.1 else 5.1) else sag(if side == 2 then -6.1 else 6.1, along * 5)
		local long = rnd(0.7, 1.9)
		scrap(V(rnd(0.6, 1.3), long, 0.06), CF(at) * CFrame.Angles(0, if side < 2 then 0 else math.pi / 2, 0) * CFrame.Angles(rnd(-0.35, 0.35), rnd(-0.5, 0.5), rnd(-0.25, 0.25)) * CF(0, -long / 2, 0))
	end
	tube(shelter, cf * CF(-7.6, -1, 4), 25, 0.35, steel, M.Metal)
	for k = 0, 2 do
		part(shelter, V(3.4 - k * 0.8, 0.1, 0.1), cf * CF(-7.6, 21 + k * 1.2, 4), steel, M.Metal, true)
	end
	-- flag
	tube(m, cf * CF(8.6, -1, -3), 17, 0.28, rgb(176, 174, 166), M.Metal)
	for k = 0, 3 do
		part(m, V(1.35, 3.4, 0.08), cf * CF(9.4 + k * 1.25, 14 - k * 0.15, -3 + math.sin(k * 1.4) * 0.25) * CFrame.Angles(0, math.cos(k * 1.4) * 0.3, 0), rgb(176, 172, 160), M.Fabric, true).Name = "Cloth"
	end
	burning((cf * CF(1, 2, 1)).Position, 0.9, true, m)
end

-- An army's radar: a trailer with a mast and the cabin of its crew, a generator, sandbags. It looks toward -z. Each machine
-- turns the antenna for itself (client Base); the server puts the prompts on the panel and sees to what it finds (Command).
local function radar(cf: CFrame)
	local m = model("Radar")
	local paint, dark, steel = rgb(104, 106, 84), rgb(46, 47, 44), rgb(122, 124, 118)
	slabs(m, cf, -8, -8, 8, 9.5, 8, 8.75)
	-- the trailer, jacked up level
	part(m, V(5.2, 0.6, 15), cf * CF(0, 2.5, 0.6), dark, M.Metal)
	part(m, V(1.1, 0.4, 3.4), cf * CF(0, 2.3, -8.3), dark, M.Metal, true)
	tube(m, cf * CF(0, 0.2, -9.6), 2.3, 0.3, steel, M.Metal, true)
	for _, x in { -2.5, 2.5 } do
		for _, z in { 2.6, 5.6 } do
			for _, w in { { 0.95, 2.7, dark }, { 1, 1.3, steel } } :: { { any } } do
				tube(m, cf * CF(x, 1.6, z) * CFrame.Angles(0, 0, math.pi / 2) * CF(0, -w[1] / 2, 0), w[1], w[2], w[3], M.Metal)
			end
		end
		part(m, V(1.2, 0.16, 7), cf * CF(x, 3.1, 4.1), paint, M.Metal, true)
		for _, z in { -6, 0, 7.7 } do
			part(m, V(1.6, 0.3, 0.35), cf * CF(x * 1.25, 2.3, z), steel, M.Metal, true)
			tube(m, cf * CF(x * 1.5, 0.2, z), 2.4, 0.3, steel, M.Metal, true)
			part(m, V(1.1, 0.16, 1.1), cf * CF(x * 1.5, 0.32, z), steel, M.Metal, true)
		end
	end
	-- the crew's cabin
	part(m, V(5.2, 4.8, 6.6), cf * CF(0, 5.2, 4.7), paint, M.Metal)
	part(m, V(5.4, 0.2, 6.8), cf * CF(0, 7.7, 4.7), shade(paint, 0.85), M.Metal)
	for k = -2, 2 do
		for _, x in { -2.66, 2.66 } do
			part(m, V(0.14, 4.6, 0.24), cf * CF(x, 5.2, 4.7 + k * 1.5), shade(paint, 0.88), M.Metal, true)
		end
	end
	part(m, V(2.2, 3.7, 0.12), cf * CF(-0.9, 4.9, 8.05), shade(paint, 0.78), M.Metal, true) -- its door
	part(m, V(0.7, 0.5, 0.06), cf * CF(-0.9, 6, 8.13), rgb(30, 36, 40), M.Glass, true)
	part(m, V(0.1, 0.5, 0.14), cf * CF(-0.05, 4.8, 8.16), steel, M.Metal, true)
	for k = 0, 2 do -- steps
		part(m, V(2, 0.16, 0.6), cf * CF(-0.9, 0.8 + k * 0.75, 9.8 - k * 0.6), steel, M.DiamondPlate)
	end
	local panel = part(m, V(1.5, 2.1, 0.5), cf * CF(1.5, 4.6, 8.2), shade(paint, 0.7), M.Metal) -- where its cables come out
	panel.Name = "Panel"
	for k = 0, 3 do
		tube(m, cf * CF(1.05 + k * 0.3, 5.1, 8.42) * CFrame.Angles(math.pi / 2, 0, 0), 0.14, 0.2, rgb(178, 166, 120), M.Metal, true)
	end
	part(m, V(1.5, 1.4, 1.2), cf * CF(3.2, 6, 4.2), rgb(150, 152, 144), M.Metal, true) -- cooling
	part(m, V(0.06, 1, 0.9), cf * CF(3.98, 6, 4.2), dark, M.DiamondPlate, true)
	-- the mast
	part(m, V(3.6, 0.8, 3.6), cf * CF(0, 3.2, -3.4), paint, M.Metal)
	tube(m, cf * CF(0, 3.4, -3.4), 7, 1.5, paint, M.Metal)
	tube(m, cf * CF(0, 10, -3.4), 5.6, 1, steel, M.Metal)
	for _, x in { -1, 1 } do
		local foot, top = (cf * CF(x * 2.2, 2.9, -6.6)).Position, (cf * CF(x * 0.5, 10, -3.6)).Position
		tube(m, CFrame.lookAt(foot, top) * CFrame.Angles(-math.pi / 2, 0, 0), (top - foot).Magnitude, 0.24, steel, M.Metal, true)
	end
	local hub = part(m, V(2, 1.1, 2), cf * CF(0, 15.9, -3.4), dark, M.Metal, true)
	hub.Name = "Hub"
	m.PrimaryPart = hub
	local antenna = Instance.new("Model")
	antenna.Name = "Antenna"
	antenna.Parent = m
	local face = cf * CF(0, 19.3, -4.6) * CFrame.Angles(0.16, 0, 0)
	part(antenna, V(1.1, 3.2, 1.1), cf * CF(0, 17.9, -3.4), paint, M.Metal, true)
	part(antenna, V(15, 5.2, 0.5), face, paint, M.Metal, true).CastShadow = true
	part(antenna, V(15.3, 0.25, 0.8), face * CF(0, 2.6, 0), shade(paint, 0.8), M.Metal, true)
	part(antenna, V(15.3, 0.25, 0.8), face * CF(0, -2.6, 0), shade(paint, 0.8), M.Metal, true)
	for k = -4, 4 do -- what stiffens it behind, and the rows of elements in front
		part(antenna, V(0.16, 5.1, 0.5), face * CF(k * 1.8, 0, 0.45), shade(paint, 0.8), M.Metal, true)
		part(antenna, V(0.5, 4.8, 0.1), face * CF(k * 1.62, 0, -0.29), rgb(176, 174, 160), M.SmoothPlastic, true)
	end
	part(antenna, V(11, 0.7, 0.4), face * CF(0, 3.3, 0), steel, M.Metal, true)
	part(antenna, V(2.6, 1, 1.5), cf * CF(0, 17.2, -1.7), dark, M.Metal, true)
	-- around it
	generator(m, beside(cf, -12.5, 4))
	local a, b = beside(cf, -11.4, 3) * V(0, 0.07, 0), cf * V(-2.6, 0.3, 7.4)
	part(m, V(0.16, 0.16, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), dark, M.SmoothPlastic, true)
	desk(m, beside(cf, -13, 11.5) * CFrame.Angles(0, math.pi / 2, 0))
	local _, yaw = cf:ToOrientation()
	for _, w in { { 0, -13.5, 0, 16 }, { -13.5, -6, math.pi / 2, 12 }, { 13.5, -7, math.pi / 2, 11 } } do
		local p = cf * V(w[1], 0, w[2])
		sandbags(p.X, p.Z, yaw + w[3], w[4])
	end
	sign(beside(cf, 15, 7.5) * CFrame.Angles(0, -math.pi / 2, 0), 6.4, 2.4, 4.2, "RADAR STATION\nKEEP CLEAR OF THE ANTENNA", rgb(206, 196, 160), rgb(34, 34, 32))
	lamp(beside(cf, 9.5, 12) * CFrame.Angles(0, 0.9, 0), 12)
	spot("Guard", beside(cf, 16, -1) * CFrame.Angles(0, -math.pi / 2, 0))
	burning((cf * CF(0, 4.5, 3)).Position, 1.1, true, m)
end

----------------------------------------------------------------------------------------------------
-- Headquarters at work
----------------------------------------------------------------------------------------------------
-- Gun models from Assets, for show. cf: where the middle of the gun goes, with its barrel to -z and its sights up.
local function gun(m: Model, id: string, cf: CFrame)
	local folder = assets and assets:FindFirstChild("Guns")
	local source = folder and folder:FindFirstChild(id)
	if not (source and source:IsA("Model")) then
		return
	end
	local g = source:Clone()
	g:PivotTo(cf)
	g:PivotTo(g:GetPivot() + cf.Position - g:GetBoundingBox().Position)
	for _, p in g:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		end
	end
	g.Parent = m
end

-- A hut with a counter: fighters change what they carry here. The open side is -z.
local function armoury(cf: CFrame)
	local m = model("Armoury")
	local steel, sheet, wood = rgb(92, 92, 88), rgb(104, 110, 92), rgb(112, 92, 68)
	part(m, V(19, 6, 12), cf * CF(0, -2.8, 0), rgb(128, 125, 118), M.Concrete)
	for _, s in { -1, 1 } do
		for _, z in { -5.4, 5.4 } do
			part(m, V(0.6, if z < 0 then 10.4 else 9, 0.6), cf * CF(s * 8.9, if z < 0 then 5.2 else 4.5, z), steel, M.CorrodedMetal)
		end
		part(m, V(0.3, 8.8, 10.6), cf * CF(s * 9, 4.6, 0), sheet, M.CorrodedMetal)
	end
	for i = 0, 3 do
		part(m, V(4.5, 9, 0.3), cf * CF(-6.75 + i * 4.5, 4.6, 5.5), shade(sheet, 0.86 + i * 0.05), M.CorrodedMetal)
		part(m, V(4.9, 0.25, 13.6), cf * CF(-7.05 + i * 4.7, 9.75, -0.3) * CFrame.Angles(-0.12, 0, 0), shade(sheet, 0.8 + i * 0.05), M.CorrodedMetal)
	end
	letters(part(m, V(9, 1.7, 0.2), cf * CF(0, 9.3, -5.8), rgb(196, 188, 164), M.Metal, true), "ARMOURY", rgb(34, 34, 32))
	-- the counter, and what lies on it
	part(m, V(17, 0.35, 2.6), cf * CF(0, 3.5, -4.6), wood, M.WoodPlanks)
	part(m, V(16.4, 3.3, 1.9), cf * CF(0, 1.7, -4.5), shade(wood, 0.75), M.WoodPlanks)
	gun(m, "Rifle", cf * CF(1.6, 3.84, -4.3) * CFrame.Angles(0, 1.45, 0) * CFrame.Angles(0, 0, math.pi / 2))
	part(m, V(3.6, 0.05, 1.7), cf * CF(1.6, 3.7, -4.3) * CFrame.Angles(0, 0.06, 0), rgb(86, 90, 70), M.Fabric, true) -- cleaning cloth
	part(m, V(1.7, 0.16, 1.3), cf * CF(-3.6, 3.75, -4.9) * CFrame.Angles(0, math.pi + 0.2, 0), rgb(96, 44, 38), M.Fabric, true) -- the book you sign
	paper(m, "Ledger", cf * CF(-3.6, 3.85, -4.9) * CFrame.Angles(0, math.pi + 0.2, 0))
	part(m, V(1.7, 1, 1), cf * CF(-6.6, 4.18, -4.4), rgb(70, 76, 54), M.Metal)
	-- racks along the back wall
	for _, y in { 1.3, 4.9 } do
		part(m, V(13.6, 0.3, 0.9), cf * CF(-1.6, y, 4.9), wood, M.WoodPlanks, true)
	end
	for i, id in { "Rifle", "Rifle", "Carbine", "Smg", "Shotgun", "Dmr", "Sniper", "Lmg" } do
		gun(m, id, cf * CF(-8.6 + i * 1.55, 3.3, 4.6) * CFrame.Angles(math.pi / 2 - 0.06, 0, 0))
	end
	for i = 0, 2 do -- ammunition and boxes of vests at the side
		part(m, V(2.6, 1.3, 1.5), cf * CF(7.4, 0.9 + i * 1.3, 3.4 + (i % 2) * 0.2) * CFrame.Angles(0, math.pi / 2 + i * 0.06, 0), shade(rgb(84, 88, 62), 0.9 + i * 0.08), M.WoodPlanks)
		part(m, V(2.2, 1.9, 2.4), cf * CF(7.4, 1.2 + i * 1.9, 0.4), shade(rgb(150, 126, 92), 0.9 + i * 0.05), M.Fabric)
	end
	lamp(beside(cf, -11, -5), 13, nil)
	spot("Armoury", cf * CF(0, 4.2, -5.6))
	spot("Armourer", cf * CF(1.5, 0.2, -2.65)) -- he looks at whoever comes
end

-- What belongs into the command tent: the radio desk with its operator, and a board with the map of the front.
local function command(cf: CFrame)
	local m = model("Command")
	local wood = rgb(104, 84, 62)
	desk(m, cf * CF(4.6, 0, -4) * CFrame.Angles(0, -math.pi / 2, 0))
	part(m, V(1.8, 1.8, 1.8), cf * CF(5.2, 0.9, -4), rgb(84, 88, 62), M.WoodPlanks) -- he sits on a crate behind it
	spot("Operator", cf * CF(5.1, 1.8, -4) * CFrame.Angles(0, math.pi / 2, 0))
	spot("Command", cf * CF(1.9, 3.6, -3.4))
	part(m, V(0.2, 4.6, 7), cf * CF(-5.9, 3.6, 1), wood, M.WoodPlanks)
	for _, z in { -3.3, 3.3 } do
		part(m, V(0.3, 5.6, 0.3), cf * CF(-6.1, 2.6, 1 + z), wood, M.Wood)
	end
	local board = part(m, V(6.6, 4.24, 0.05), cf * CF(-5.77, 3.6, 1) * CFrame.Angles(0, -math.pi / 2, 0), rgb(186, 178, 150), M.SmoothPlastic, true)
	board.Name = "Board" -- each player's own machine draws the map on it
	part(m, V(3.4, 0.3, 2.2), cf * CF(-4.4, 2.8, 7.4), wood, M.WoodPlanks)
	for _, s in { -1, 1 } do
		part(m, V(0.3, 2.8, 2), cf * CF(-4.4 + s * 1.5, 1.4, 7.4), wood, M.Wood)
	end
	paper(m, "RadioLog", cf * CF(-4.9, 2.98, 7.3) * CFrame.Angles(0, 0.3, 0))
	local mug = tube(m, cf * CF(-3.6, 2.95, 7.1), 0.5, 0.4, rgb(70, 84, 66), M.Metal, true)
	mug.Name = "Mug"
	part(m, V(0.5, 0.5, 0.5), cf * CF(0, 8.4, 0), rgb(226, 216, 180), M.SmoothPlastic, true).Name = "Lamp"
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = rgb(255, 214, 160), 20, 1.1, false
	light.Parent = m:FindFirstChild("Lamp")
	sign(beside(cf, 9.6, -13), 5, 1.8, 3.4, "COMMAND", rgb(196, 188, 164), rgb(34, 34, 32))
end

-- A painted box in front of the last shed of the depot, and the workshop in that shed. Vehicles drive into it toward +z.
local function bay(cf: CFrame)
	local m = model("Bay")
	local L, W, yellow, steel = Config.Inspect.Long, Config.Inspect.Wide, rgb(206, 168, 60), rgb(96, 96, 92)
	part(m, V(W + 2, 4, L + 2), cf * CF(0, -1.88, 0), rgb(126, 123, 116), M.Concrete, true) -- flush with the ground: wheels never feel it
	for _, s in { -1, 1 } do
		part(m, V(0.6, 0.06, L), cf * CF(s * W / 2, 0.14, 0), yellow, M.SmoothPlastic, true)
		for k = -2, 2 do -- hatched at both ends
			part(m, V(3.4, 0.06, 0.6), cf * CF(k * W / 5, 0.14, s * (L / 2 - 1.2)) * CFrame.Angles(0, 0.7, 0), yellow, M.SmoothPlastic, true)
		end
	end
	local shed = cf * CF(-3.5, 0.25, 35.4) -- the floor at its back wall
	part(m, V(7, 0.4, 2.6), shed * CF(-3, 3, 0), rgb(104, 84, 62), M.WoodPlanks)
	part(m, V(6.6, 2.8, 2.2), shed * CF(-3, 1.4, 0), steel, M.Metal)
	part(m, V(1.8, 0.9, 1), shed * CF(-5, 3.6, 0), rgb(160, 52, 40), M.Metal)
	tube(m, shed * CF(-2.4, 3.35, 0.3) * CFrame.Angles(0, 0.4, math.pi / 2), 1.8, 0.22, steel, M.Metal, true)
	for i = 0, 2 do -- the trolley with the drawers
		part(m, V(2.6, 0.9, 1.7), shed * CF(4.4, 0.9 + i * 0.95, -12) * CFrame.Angles(0, 0.3, 0), shade(rgb(160, 52, 40), 0.9 + i * 0.06), M.Metal)
	end
	part(m, V(2.8, 0.2, 1.9), shed * CF(4.4, 3.3, -12) * CFrame.Angles(0, 0.3, 0), rgb(52, 52, 50), M.Metal)
	letters(part(m, V(9, 2.2, 0.2), cf * CF(-3.5, 11.8, 10.4), rgb(196, 188, 164), M.Metal, true), "INSPECTION\nSTOP IN THE BOX", rgb(34, 34, 32))
	spot("Bay", cf)
	spot("Mechanic", cf * CF(W / 2 + 1, 0, 9.5) * CFrame.Angles(0, math.pi / 2, 0)) -- beside what stands in the box
	spot("Mechanic", shed * CF(-2.6, 0, -2.2) * CFrame.Angles(0, math.pi, 0)) -- and at the bench
end

-- Where those off duty sit: three crates round a drum with a fire in it, a rifle against one of them.
local function fireside(cf: CFrame)
	local m = model("Fireside")
	local drum = beside(cf, 0, 0)
	tube(m, drum, 3, 2, rgb(112, 74, 52), M.CorrodedMetal)
	burning((drum * CF(0, 2.9, 0)).Position, 0.3, true, nil)
	for i, a in { -2.2, 0.2, 2.3 } do
		local at = beside(cf * CFrame.Angles(0, a, 0), 0, 4.2)
		part(m, V(1.9, 2.1, 1.9), at * CF(0, 0.65, 0), shade(rgb(84, 88, 62), 0.84 + i * 0.07), M.WoodPlanks)
		if i < 3 then
			spot("Rest", at * CF(0, 1.7, 0))
		else
			gun(m, "Rifle", at * CF(1.25, 1.7, 0.2) * CFrame.Angles(math.pi / 2 - 0.16, 0, 0))
			paper(m, "Letter", at * CF(0.1, 1.73, 0) * CFrame.Angles(0, 0.5, 0))
		end
	end
	part(m, V(2.4, 0.9, 0.9), drum * CF(-3.2, 0.3, -2.6) * CFrame.Angles(0, 0.6, 0.1), rgb(122, 96, 70), M.Wood) -- what it burns
	part(m, V(2.2, 0.7, 0.8), drum * CF(-3.3, 0.9, -2.7) * CFrame.Angles(0, 0.2, 0), rgb(112, 88, 64), M.Wood)
end

-- Crates on pallets, sacks and drums under a net: what the lorry takes to the front.
local function dump(cf: CFrame)
	local m = model("Dump")
	for i, at in { { -3.4, 0, 1 }, { 1, 0.2, 2 }, { 1.2, -0.1, 1 }, { -3.2, 4.2, 2 }, { 1.4, 4.4, 1 } } do
		local pallet = cf * CF(at[1], 0, at[2] + (if at[2] < 2 then -2 else 0))
		part(m, V(3.9, 0.5, 3.4), pallet * CF(0, 0.2, 0), rgb(122, 102, 78), M.WoodPlanks)
		for k = 1, at[3] do
			part(m, V(3.4, 1.7, 2.8), pallet * CF(0, 1.3 + (k - 1) * 1.72, 0) * CFrame.Angles(0, (i % 3 - 1) * 0.05 + k * 0.04, 0), shade(rgb(84, 88, 62), 0.85 + (i * 7 % 5) * 0.05), M.WoodPlanks)
		end
	end
	sign(cf * CF(4.2, 0, -7.6), 4.6, 2.2, 2.6, "SUPPLIES\nLOAD HERE", rgb(196, 188, 164), rgb(34, 34, 32))
	spot("Load", cf * CF(0, 2, 0))
end

-- A roofed firing line with sandbag rests, and boards at 25, 50, 75 and 100 metres. Shots go toward +z.
local function range(cf: CFrame)
	local m = model("Range")
	local wood, sheet = rgb(112, 92, 68), rgb(104, 110, 92)
	part(m, V(26, 4, 9), cf * CF(0, -1.8, -2), rgb(128, 125, 118), M.Concrete)
	for i = -2, 2 do
		for _, z in { -5.6, 1.6 } do
			part(m, V(0.5, if z < 0 then 9 else 10, 0.5), cf * CF(i * 6.2, if z < 0 then 4.5 else 5, z), wood, M.Wood)
		end
		if i < 2 then
			part(m, V(6.3, 0.25, 9.4), cf * CF(i * 6.2 + 3.1, 9.6, -2) * CFrame.Angles(-0.13, 0, 0), shade(sheet, 0.86 + i * 0.05), M.CorrodedMetal)
			part(m, V(4.6, 0.3, 1.8), cf * CF(i * 6.2 + 3.1, 3.1, 1.2), wood, M.WoodPlanks) -- a bench to rest the gun on
			for _, s in { -1, 1 } do
				part(m, V(0.3, 3, 1.4), cf * CF(i * 6.2 + 3.1 + s * 2, 1.6, 1.2), wood, M.Wood)
			end
			local bag = part(m, V(1.9, 0.8, 1.1), cf * CF(i * 6.2 + 3.1, 3.6, 1.5), rgb(140, 124, 94), M.Fabric)
			local round = Instance.new("SpecialMesh")
			round.MeshType = Enum.MeshType.Sphere
			round.Parent = bag
		end
	end
	sign(beside(cf, -16, -5), 6, 3, 3.4, "FIRING RANGE\nONE SHOOTER A BENCH", rgb(196, 188, 164), rgb(34, 34, 32))
	lamp(beside(cf, 15, -4) * CFrame.Angles(0, math.pi, 0), 14, nil)
	spot("Range", cf)
	for i, far in Config.Range.Metres do
		for side = 0, 1 do
			local at = beside(cf, (i - 2.5) * 6.2 + (side - 0.5) * 3.6, far / 0.28) * CFrame.Angles(0, 0, 0)
			for _, s in { -1, 1 } do
				part(m, V(0.25, 7.2, 0.25), at * CF(s * 1.35, 2.4, 0.2), wood, M.Wood, true)
			end
			local board = part(m, V(3.2, 5.4, 0.2), at * CF(0, 3.4, 0), rgb(190, 176, 146), M.WoodPlanks)
			board.Name = "Target" -- client Base measures the shots on it
			board:SetAttribute("Metres", far)
			for _, piece in { { 1.9, 2.9, 2.6 }, { 1, 1.1, 4.7 } } do -- a man from the waist up
				part(m, V(piece[1], piece[2], 0.05), at * CF(0, piece[3], -0.12), rgb(52, 54, 48), M.SmoothPlastic, true)
			end
			part(m, V(0.5, 0.5, 0.05), at * CF(0, 3.4, -0.16), rgb(222, 216, 200), M.SmoothPlastic, true) -- what you aim at
			if side == 0 then
				letters(part(m, V(2.4, 1.4, 0.1), at * CF(1.8, 7, 0), rgb(222, 216, 200), M.Metal, true), far .. " m", rgb(34, 34, 32))
				for k = 0, 2 do -- an earth bank stops what goes through
					local bank = part(m, V(9 - k * 1.6, 2.6, 6 - k * 1.3), at * CF(1.8, 0.6 + k * 2, 5) * CFrame.Angles(0, 0, 0), shade(rgb(104, 92, 70), 0.9 + k * 0.05), M.Ground)
					bank.CastShadow = false
				end
			end
		end
	end
end

-- Which way to go: boards on one post. Each points along its own angle.
local function fingers(cf: CFrame, list: { { any } })
	local m = model("Signpost")
	tube(m, cf * CF(0, -1, 0), 10, 0.4, rgb(104, 84, 62), M.Wood)
	for i, f in list do
		local board = cf * CF(0, 8.4 - i * 1.25, 0) * CFrame.Angles(0, f[2], 0) * CF(1.9, 0, 0)
		for _, s in { 0, math.pi } do
			letters(part(m, V(4.2, 1, 0.12), board * CFrame.Angles(0, s, 0) * CF(0, 0, -0.07), rgb(196, 188, 164), M.WoodPlanks, true), f[1], rgb(34, 34, 32))
		end
	end
end

----------------------------------------------------------------------------------------------------
-- The valley
----------------------------------------------------------------------------------------------------
local function furnish()
	local pi = math.pi
	local function h(x: number, z: number, yaw: number, w: number, d: number, floors: number, damage: number)
		reserve(x, z, math.max(w, d) * 0.75)
		both(x, z, yaw, function(px, pz, y)
			house(px, pz, y, w, d, floors, damage)
		end)
	end
	-- Varna village: streets around the square
	h(-46, 40, 0.05, 32, 24, 2, 0.45)
	h(-50, -34, pi + 0.04, 28, 24, 2, 0.7)
	h(-92, 38, -0.06, 28, 24, 1, 0.35)
	h(-94, -30, pi, 32, 24, 2, 0.3)
	h(-8, 74, pi / 2, 32, 24, 3, 0.55)
	h(-52, 88, 0.1, 24, 24, 1, 0.85)
	h(-50, -84, pi / 2, 28, 24, 2, 0.5)
	h(-96, -84, 0, 24, 16, 1, 0.75)
	for _, r in RUINS do
		both(r.X, r.Z, r.Yaw, function(x, z, yaw)
			local blank = place("Buildings", r.Name, x, z, yaw, 1, 2) and BLANK[r.Name]
			if not blank then
				return
			end
			for _, turn in { 0, pi } do
				local face = onGround(x, z, yaw) * CFrame.Angles(0, turn, 0) * CF(0, -6, blank[1])
				for floor = 1, blank[3] do
					for i = 1, 4 do
						local at = face * CF((i - 2.5) * blank[2], floor * 11, 0)
						local bricked = (i * 3 + floor * 2 + blank[3]) % 5 == 0
						part(root, V(4.6, 7, 0.8), at, rgb(150, 146, 136), M.Concrete, true)
						part(root, V(3.6, 6, 1), at, if bricked then BRICK[1] else rgb(20, 21, 22), if bricked then M.Brick else M.SmoothPlastic, true)
					end
				end
			end
		end)
	end
	-- farm on the north track, chapel hill to the south
	h(-150, -300, 0.4, 36, 24, 2, 0.4)
	h(-186, -276, 0.4 + pi / 2, 28, 16, 1, 0.6)
	h(-440, 280, -0.3, 40, 24, 2, 0.5)
	h(-340, -150, 0.7, 28, 24, 1, 0.55)
	h(-210, 230, 1.1, 28, 24, 2, 0.6)
	-- sawmill / rail yard
	local function hl(x: number, z: number, yaw: number, w: number, d: number, tall: number, damage: number)
		reserve(x, z, math.max(w, d) * 0.7)
		both(x, z, yaw, function(px, pz, y)
			hall(px, pz, y, w, d, tall, damage)
		end)
	end
	hl(-292, 128, 0.1, 72, 40, 19, 0.5)
	hl(-228, 142, 0.1 + pi / 2, 48, 32, 15, 0.7)
	hl(-588, -96, 0, 60, 40, 18, 0.15)
	hl(-520, -122, pi / 2, 48, 32, 15, 0.2)
	for _, b in BUNKERS do
		reserve(b[1], b[2], 18)
		both(b[1], b[2], -pi / 2, bunker)
	end

	local function props(name: string, list: { { number } }, fallback: ((number, number, number) -> ())?)
		for _, p in list do
			both(p[1], p[2], p[3] or 0, function(x, z, yaw)
				if not place("Props", name, x, z, yaw) and fallback then
					fallback(x, z, yaw)
				end
			end)
			reserve(p[1], p[2], 8)
		end
	end
	local function bags(length: number)
		return function(x: number, z: number, yaw: number)
			sandbags(x, z, yaw, length)
		end
	end
	local function block(size: Vector3, color: Color3, material: Enum.Material)
		return function(x: number, z: number, yaw: number)
			local p = part(root, size, onGround(x, z, yaw) * CF(0, size.Y / 2 - 0.2, 0), color, material)
			p.Name = "Barrier"
		end
	end
	props("Sandbag", { { -30, 24, 0.6 }, { -34, -14, -0.7 }, { -70, 4, pi / 2 }, { -116, 8, pi / 2 }, { -140, 6, pi / 2 }, { -300, 84, 0.3 }, { -248, 92, -0.4 }, { -334, 104, pi / 2 }, { -322, 148, pi / 2 }, { -472, 6, pi / 2 }, { -480, -56, pi / 2 }, { -504, -20, 0.2 }, { -560, -40, 0 }, { -160, 60, pi / 2 }, { -158, -40, pi / 2 }, { -210, 86, 1.2 }, { -410, 20, pi / 2 }, { -270, 60, 0.4 } }, bags(12))
	props("Barrier", { { -36, 10, 0.5 }, { -60, 12, 1.4 }, { -150, 22, 1.2 }, { -156, 12, 1.5 }, { -240, 62, 0.2 }, { -344, 58, 1.1 }, { -430, 14, 1.4 }, { -436, 4, 1.7 }, { -500, -36, 1.5 }, { -34, 16, 0.2 }, { -574, -64, 1.5 }, { -548, -54, 1.7 }, { -488, -56, 1.5 }, { -547, -102, 1.5 } }, block(V(8, 4, 2), rgb(136, 134, 126), M.Concrete))
	props("Hesco", { { -484, 24, pi / 2 }, { -484, 36, pi / 2 }, { -484, -104, pi / 2 }, { -484, -116, pi / 2 }, { -520, 30, 0 }, { -532, 30, 0 } }, block(V(10, 7, 6), rgb(140, 124, 98), M.Ground))
	props("BurntCar", { { -24, 8, 0.4 }, { -78, 14, 1.8 }, { -216, 48, 0.3 }, { -276, 58, 2.6 }, { -352, 40, 0.8 }, { -64, 62, 0.1 }, { -108, -60, 1.2 } })
	props("Tank", { { -142, 56, 0.5 }, { -350, -40, 2.2 }, { -96, 210, 1 } })
	props("Truck", { { -560, -52, 0.2 }, { -548, -6, 1.6 }, { -250, 116, 0.4 } })
	props("Crate", { { -300, 100, 0.3 }, { -264, 130, 0.8 }, { -570, -72, 0.1 }, { -556, -88, 1 }, { -40, -56, 0.4 }, { -530, -62, 0.7 } }, function(x, z, yaw)
		for i = 0, 2 do
			part(root, V(4, 2, 2.2), onGround(x, z, yaw) * CF(i % 2 * 0.6, 0.9 + i * 2, 0) * CFrame.Angles(0, rnd(-0.2, 0.2), 0), rgb(84, 88, 62), M.WoodPlanks)
		end
	end)
	props("Wire", { { -150, -60, pi / 2 }, { -150, -110, pi / 2 }, { -152, 96, pi / 2 }, { -152, 140, pi / 2 }, { -416, 70, pi / 2 }, { -416, 150, pi / 2 } }, function(x, z, yaw)
		wire(x, z, yaw, 28)
	end)
	props("Rubble", { { -28, 58, 0 }, { -54, -59, 1 }, { -80, 66, 2 } }, function(x, z, yaw)
		rubble(root, onGround(x, z, yaw), 8, 24)
	end)
	props("Tower", { { -502, 44, 0 }, { -664, -74, 0 } })
	for _, w in { { -122, 262, 0.2, 60 }, { -200, -230, 1.3, 48 }, { -280, -200, 0.4, 56 }, { -360, 230, 0.9, 48 }, { -420, -190, 0.1, 60 }, { -220, -90, 1.4, 52 }, { -300, 10, 0.2, 48 }, { -240, -20, 1.2, 40 } } do
		reserve(w[1], w[2], w[4] / 2)
		both(w[1], w[2], w[3], function(x, z, yaw)
			fence(x, z, yaw, w[4])
		end)
	end
	-- crossings
	local function along2(list: { { number } }, n: number, t: number): (number, number, number) -- a spot on a road, and its bearing
		local a, b = list[n], list[n + 1]
		return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, math.atan2(a[2] - b[2], b[1] - a[1])
	end
	local _, _, over = along2(Config.Road, #MAIN_ROAD - 1, 0)
	stoneBridge(CF(0, bank, 0) * CFrame.Angles(0, over, 0))
	local bx, bz, turn = along2(TRACK_S, 5, 0.46)
	both(bx, bz, turn, function(x, z, yaw)
		timberBridge(CF(x, bank + 0.35, z) * CFrame.Angles(0, yaw, 0))
	end)
	-- the way into headquarters, and the way into the village
	for n, spot in { { 2, 0.74 }, { 5, 0.62 } } do
		local x, z, yaw = along2(MAIN_ROAD, spot[1], spot[2])
		reserve(x, z, 34)
		both(x, z, yaw, function(px, pz, y)
			checkpoint(onGround(px, pz, y), if n == 1 then "STOP\nCHECKPOINT\nPAPERS READY" else "STOP\nCIVILIANS\nTURN BACK", n == 1)
		end)
	end
	local sx, sz, along = along2(MAIN_ROAD, 6, 0.45)
	both(sx, sz, along, function(x, z, yaw)
		sign(beside(onGround(x, z, yaw), 0, 13) * CFrame.Angles(0, pi / 2, 0), 8, 2.6, 4.5, "VARNA", rgb(214, 210, 196), rgb(30, 32, 34))
	end)
	-- headquarters: depot, tents, mast, flag and walls
	reserve(DEPOT[1], DEPOT[2], 62)
	both(DEPOT[1], DEPOT[2] + 12, 0, function(x, z, yaw)
		depot(onGround(x, z, yaw))
	end)
	for i, t in { { -548, 14, 0.1 }, { -528, 12, 0.02 }, { -508, 14, -0.06 }, { -541, -78, pi / 2 } } do
		reserve(t[1], t[2], 16)
		both(t[1], t[2], t[3], function(x, z, yaw)
			tent(onGround(x, z, yaw), 24, if x < 0 then rgb(104, 106, 82) else rgb(170, 160, 136), i == 2 or i == 3)
		end)
	end
	reserve(-566, 4, 6)
	both(-566, 4, 0, function(x, z, yaw)
		mast(onGround(x, z, yaw), 58)
	end)
	reserve(RADAR[1], RADAR[2], 22)
	both(RADAR[1], RADAR[2], -pi / 2, function(x, z, yaw)
		radar(onGround(x, z, yaw))
	end)
	reserve(PAD[1], PAD[2], 36)
	both(PAD[1], PAD[2], 0, function(x, z, yaw)
		helipad(onGround(x, z, yaw))
	end)
	reserve(-520, -46, 5)
	both(-520, -46, 0, function(x, z, yaw)
		flag(onGround(x, z, yaw), if x < 0 then Config.Teams.Red.Color else Config.Teams.Blue.Color)
	end)
	for _, w in { { -486, -128, 12, 5 }, { -486, 64, 7, 0 } } do
		reserve(w[1], w[2], 14)
		both(w[1], w[2], pi / 2, function(x, z, yaw)
			blastWall(x, z, yaw, w[3], w[4])
		end)
	end
	-- what the war left behind
	both(-392, 292, -0.3, function(x, z, yaw)
		graves(onGround(x, z, yaw))
	end)
	reserve(-392, 292, 26)
	both(-244, 256, 0.9, function(x, z, yaw)
		handcart(onGround(x, z, yaw))
	end)
	-- and what somebody wrote: a house or a hall, how it stands, and where in it
	for id, at in { School = { -92, 38, -0.06, 11, 0.65, 8.8 }, Farm = { -150, -300, 0.4, 15, 0.65, 8.8 }, Register = { -210, 230, 1.1, 11, 0.65, 8.8 }, Shift = { -292, 128, 0.1, -20, 0.3, 13 }, Bunker = { -166, -92, -pi / 2, -6.5, 0.2, 4 }, Crew = { -96, 210, 1, 9, 0, 3 } } :: { [string]: { number } } do
		both(at[1], at[2], at[3], function(x, z, yaw)
			local base = onGround(x, z, yaw)
			read(root, id, if at[5] > 0 then base * CF(at[4], at[5], at[6]) else beside(base, at[4], at[6]))
		end)
	end
	for _, b in BURNING do
		both(b[1], b[2], 0, function(x, z)
			burning(V(x, WorldBuilder.height(x, z) + b[3], z), b[4], b[5])
		end)
	end
	reserve(Config.Base.X, Config.Base.Z, Config.Base.Radius + 4) -- where soldiers deploy
	for _, w in { { -628, 4 }, { -612, -10 }, { -594, -22 }, { -574, -28 } } do -- and the way out for vehicles
		reserve(w[1], w[2], 16)
	end
	for _, w in { { HUT[1], HUT[2], 14 }, { YARD[1], YARD[2], 16 }, { POST[1], POST[2], 3 }, { FIRE[1], FIRE[2], 8 } } do -- see `headquarters`
		reserve(w[1], w[2], w[3])
	end
	for far = -8, Config.Range.Metres[#Config.Range.Metres] / 0.28 + 10, 12 do -- nothing grows between the bench and the boards
		reserve(LINE[1], LINE[2] + far, 17)
	end
	-- command posts, and the defences an army puts up around a sector it holds; the server takes those away again
	local function room(x: number, z: number, r: number): boolean
		for dx = -r, r, 4 do
			for dz = -r, r, 4 do
				if dx * dx + dz * dz <= r * r and not isFree(x + dx, z + dz) then
					return false
				end
			end
		end
		return math.abs(WorldBuilder.height(x + r, z) - WorldBuilder.height(x - r, z)) + math.abs(WorldBuilder.height(x, z + r) - WorldBuilder.height(x, z - r)) < r * 0.35
	end
	local function near(i: number, from: number, r: number, low: number, high: number): (number?, number) -- free ground out from a sector, in that direction
		local s = Config.Sectors[i]
		for turn = 0, 0.8, 0.1 do
			for _, side in { -1, 1 } do
				for out = low, high, 3 do
					local a = from + turn * side
					local x, z = s.X + math.cos(a) * out, s.Z + math.sin(a) * out
					if room(x, z, r) then
						return x, z
					end
				end
			end
		end
		return nil, 0
	end
	-- Where a line of defences fits best: a nest in the middle, and as much free ground as there is to both sides.
	local function position(i: number, dir: number, high: number): (number?, number, number)
		local s, best, bestX, bestZ, bestOut = Config.Sectors[i], 3, nil :: number?, 0, 0
		for turn = -1.2, 1.2, 0.15 do
			local a = dir + turn
			for out = 48, high, 4 do
				local x, z = s.X + math.cos(a) * out, s.Z + math.sin(a) * out
				if room(x, z, 7) then
					local score = 6 - out * 0.04 - math.abs(turn)
					for along = -28, 28, 7 do
						score += if isFree(x + math.sin(a) * along + math.cos(a) * 5, z - math.cos(a) * along + math.sin(a) * 5) then 1 else 0
					end
					for look = -0.6, 0.6, 0.3 do -- and its machine gun has something to shoot at
						for far = 8, 32, 6 do
							local lx, lz = x + math.cos(a + look) * far, z + math.sin(a + look) * far
							score -= if WorldBuilder.height(lx, lz) > WorldBuilder.height(x, z) + 2.5 then 1 else 0
						end
					end
					if score > best then
						best, bestX, bestZ, bestOut = score, x, z, a
					end
				end
			end
		end
		return bestX, bestZ, bestOut
	end
	for i = 1, 3 do
		local x, z = 20, -34 -- in the village: the only open ground beside the bridge
		for k = 0, if i < 3 then 7 else -1 do -- elsewhere: toward the rear first, then all round
			local px, pz = near(i, pi + (if k % 2 == 0 then 1 else -1) * (k + 1) // 2 * pi / 4, 10, 14, 38)
			if px then
				x, z = px, pz
				break
			end
		end
		reserve(x, z, 12)
		post(onGround(x, z, pi / 2), i)
		if i < 3 then
			post(onGround(-x, -z, -pi / 2), 6 - i)
		end
	end
	local map = root
	for i = 1, 3 do
		for _, dir in if i < 3 then { 0, pi } else { 0 } do -- the village is its own twin
			local mine, twin = Instance.new("Model"), Instance.new("Model")
			mine.Name, twin.Name = "Works" .. i .. (if dir == 0 then "Red" else "Blue"), "Works" .. 6 - i .. (if dir == 0 then "Blue" else "Red")
			mine.Parent, twin.Parent = map, map
			for line = 1, 2 do
				local cx, cz, out = position(i, dir, if i == 3 then 140 else 96)
				if cx then
					local right, ahead = V(math.sin(out), 0, -math.cos(out)), V(math.cos(out), 0, math.sin(out))
					local yaw = pi / 2 - out -- its X runs along the line
					local function put(off: number, forward: number, turn: number, r: number, build: (number, number, number) -> ())
						local p = V(cx, 0, cz) + right * off + ahead * forward
						if r > 0 and not room(p.X, p.Z, r) then
							return
						end
						for _, side in { { mine, 1 }, { twin, -1 } } do
							root = side[1] :: any
							build(p.X * side[2] :: number, p.Z * side[2] :: number, yaw + turn + (if side[2] == 1 then 0 else pi))
						end
					end
					local function wall(deep: number?): (number, number, number) -> ()
						return function(x, z, y)
							if not place("Props", "Sandbag3", x, z, y, nil, deep) then
								sandbags(x, z, y, 6.6)
							end
						end
					end
					-- wire first, it goes where the ground is still free; then tank obstacles; then the position itself
					put(0, 10, pi, 0, function(x, z, y)
						wire(x, z, y, 56)
					end)
					for _, off in { -28, -21, -14, 14, 21, 28 } do
						put(off, 4.5, rnd(-0.6, 0.6), 3, function(x, z, y)
							hedgehog(onGround(x, z, y))
						end)
					end
					put(0, 0, 0, 0, wall(1.6)) -- low, a machine gun fires over it
					put(0, -2.3, pi, 0, function(x, z, y)
						local spot = part(root, Vector3.one, onGround(x, z, y), rgb(0, 0, 0), M.SmoothPlastic, true)
						spot.Name, spot.Transparency, spot.CanQuery = "Nest", 1, false -- Tanks puts the gun there
					end)
					for _, s in { -1, 1 } do
						put(s * 5.8, -1.2, s * -0.42, 0, wall())
						put(s * 9.6, -5, s * -1.25, 0, wall())
						if line == 1 then
							put(s * 20, -3, s * 0.15, 5, function(x, z, y)
								sandbags(x, z, y, 12)
							end)
						end
					end
					for off = -30, 30, 6 do
						local p = V(cx, 0, cz) + right * off + ahead * 3
						reserve(p.X, p.Z, 9)
					end
				end
			end
			for k = 0, 7 do -- and a gun against what flies, behind it
				local x, z = near(i, dir + pi + (if k % 2 == 0 then 1 else -1) * (k + 1) // 2 * pi / 5, 12, 30, if i == 3 then 190 else 110)
				if x then
					reserve(x, z, 13)
					for _, side in { { mine, 1 }, { twin, -1 } } do
						root = side[1] :: any
						flakPit(onGround(x * side[2] :: number, z * side[2] :: number, -pi / 2 + dir + (if side[2] == 1 then 0 else pi)))
					end
					break
				end
			end
			root = map
		end
	end
	local best, hx, hz = math.huge, 0, 0 -- one at headquarters too, where there is room
	for x = -690, -480, 10 do
		for z = -240, 240, 10 do
			local d = math.abs(x - DEPOT[1]) + math.abs(z - DEPOT[2])
			if d < best and room(x, z, 12) then
				best, hx, hz = d, x, z
			end
		end
	end
	if best < math.huge then
		reserve(hx, hz, 13)
		both(hx, hz, -pi / 2, function(x, z, yaw)
			flakPit(onGround(x, z, yaw))
		end)
	end
	for n = 1, #STREAM - 2 do
		local a, b = STREAM[n], STREAM[n + 1]
		both((a[1] + b[1]) / 2, (a[2] + b[2]) / 2, 0, function(x, z)
			loop("River", V(x, WorldBuilder.water(), z))
		end)
	end
	-- poles along the main road
	for n = 1, #MAIN_ROAD - 1 do
		local a, b = MAIN_ROAD[n], MAIN_ROAD[n + 1]
		local x, z = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2 + 17
		if x < -70 then
			both(x, z, math.atan2(b[1] - a[1], b[2] - a[2]), pole)
		end
	end
	-- woods: thick on the flanks, thin near the road, nothing on sites
	local planted = 0
	for _ = 1, 4000 do
		if planted >= 340 then
			break
		end
		local x, z = rnd(-HX * 0.98, 0), rnd(-HZ * 0.98, HZ * 0.98)
		local density = math.noise(x / 120 + 11, z / 120 + 3) + math.abs(z) / HZ * 0.75 - 0.2
		if isFree(x, z) and rnd() < density then
			planted += 1
			reserve(x, z, 5)
			local s = rnd(0.8, 1.35)
			both(x, z, rnd(0, 6.28), function(px, pz, yaw)
				-- mostly pines, with leafy trees between them and a shell-stripped one here and there
				local kind = if planted % 12 == 0 then "DeadTree" elseif planted % 5 < 2 then "Tree" else "Pine"
				if not (place("Nature", kind, px, pz, yaw, s, 0.8) or (kind == "Tree" and place("Nature", "Pine", px, pz, yaw, s, 0.8))) then
					deadTree(px, pz, s)
				end
			end)
		end
	end
	for i = 1, 260 do
		local x, z = rnd(-HX * 0.96, 0), rnd(-HZ * 0.96, HZ * 0.96)
		if isFree(x, z) then
			both(x, z, rnd(0, 6.28), function(px, pz, yaw)
				if i % 3 == 0 then
					place("Nature", "Rock", px, pz, yaw, rnd(0.7, 1.5), 1)
				else
					place("Nature", "Bush", px, pz, yaw, rnd(0.8, 1.3), 0.9)
				end
			end)
		end
	end
	-- tall grass in drifts, and poppies where it thins out; roads, trenches and yards stay bare
	local grown = 0
	for _ = 1, 9000 do
		if grown >= 1000 then
			break
		end
		local x, z = rnd(-HX * 0.97, 0), rnd(-HZ * 0.97, HZ * 0.97)
		local ix, iz = cell(x, z)
		local soil = ground[at(ix, iz)]
		local n = math.noise(x / 60 + 21, z / 60 + 8)
		if n > -0.12 and not busy[at(ix, iz)] and (soil == M.Grass or soil == M.LeafyGrass) then
			grown += 1
			both(x, z, rnd(0, 6.28), function(px, pz, yaw)
				place("Nature", if n < 0 then "Poppy" else "Grass", px, pz, yaw, rnd(0.8, 1.35), 0.2, true)
			end)
		end
	end
	both(HUT[1], HUT[2], 0, function(x, z, yaw)
		armoury(onGround(x, z, yaw))
	end)
	both(-548, 14, 0.1, function(x, z, yaw)
		command(onGround(x, z, yaw))
	end)
	both(FIRE[1], FIRE[2], 0, function(x, z, yaw)
		fireside(onGround(x, z, yaw))
	end)
	both(YARD[1], YARD[2], 0, function(x, z, yaw)
		bay(onGround(x, z, yaw))
	end)
	both(STORE[1], STORE[2], 0, function(x, z, yaw)
		dump(onGround(x, z, yaw) * CF(0, 0.25, 0))
	end)
	both(LINE[1], LINE[2], 0, function(x, z, yaw)
		range(onGround(x, z, yaw))
	end)
	both(POST[1], POST[2], 0, function(x, z, yaw)
		fingers(onGround(x, z, yaw), { { "ARMOURY", -1.5 }, { "COMMAND", -0.14 }, { "RANGE", -1.1 }, { "HELIPAD", -1.5 }, { "INSPECTION", -2.4 } })
	end)
	for _, s in { 1, -1 } do
		local cf = CF(Config.Field.X * s, Config.Field.Y, Config.Field.Z * s) * CFrame.Angles(0, if s == 1 then 0 else pi, 0)
		airfield(cf, if s == 1 then Config.Teams.Red.Color else Config.Teams.Blue.Color, if s == 1 then rgb(104, 106, 82) else rgb(170, 160, 136))
		armoury(cf * CF(-322, 0, 101))
	end
	-- the edge of the world: invisible, and the mountains already say "no further"
	for _, w in { { V(4, 300, HZ * 2), V(HX, 80, 0) }, { V(HX * 2, 300, 4), V(0, 80, HZ) } } do
		for _, s in { -1, 1 } do
			local p = part(root, w[1], CF(w[2] * V(s, 1, s)), rgb(0, 0, 0), M.SmoothPlastic)
			p.Name, p.Transparency, p.CastShadow, p.CanQuery = "Border", 1, false, false
		end
	end
end

function WorldBuilder.build(parent: Instance, terrain: any, assetFolder: Instance?): Model
	assets = assetFolder
	table.clear(variants)
	root = Instance.new("Model")
	root.Name = "Map"
	spots = model("Spots")
	shapeGround()
	writeTerrain(terrain)
	furnish()
	root.Parent = parent
	return root
end

return WorldBuilder
