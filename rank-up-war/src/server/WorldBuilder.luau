--!strict
-- Builds the battlefield: a 1440 x 960 stud valley of real terrain with a ruined village, sawmill,
-- rail yard and two bases, joined by roads, trenches and shell craters. Everything is placed for the
-- west half and turned 180 degrees for the east, so neither side has the better ground.
-- Models come from ReplicatedStorage.Assets when present; the ruins themselves are built here.
local Config = require(game:GetService("ReplicatedStorage").War.Config)

local WorldBuilder = {}

local V, CF, rgb = Vector3.new, CFrame.new, Color3.fromRGB
local M = Enum.Material
local HX, HZ = Config.World.HalfX, Config.World.HalfZ
local EDGE = 120 -- mountains past the playable edge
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

local function cell(x: number, z: number): (number, number)
	return math.floor((x + HX + EDGE) / CELL), math.floor((z + HZ + EDGE) / CELL)
end
local function at(ix: number, iz: number): number
	return math.clamp(iz, 0, NZ - 1) * NX + math.clamp(ix, 0, NX - 1) + 1
end
local function wild(x: number, z: number): number
	return 15 * math.noise(x / 300 + 7.3, z / 300 + 1.7) + 6 * math.noise(x / 110 + 3.1, z / 110 + 9.2) + 1.6 * math.noise(x / 34, z / 34 + 4.4)
end
local function natural(x: number, z: number): number
	local h = 14 + (wild(x, z) + wild(-x, -z)) / 2 * 1.5
	local e = math.max(math.abs(x) - HX, math.abs(z) - HZ)
	local ridge = smooth(-70, EDGE, e)
	return h + ridge * (78 + 34 * math.noise(x / 70 + 0.5, z / 70 + 0.5) + 9 * math.noise(x / 30, z / 30))
end

function WorldBuilder.height(x: number, z: number): number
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
local function road(points: { { number } }, half: number, material: Enum.Material)
	for n = 1, #points - 1 do
		local a, b = points[n], points[n + 1]
		twice(function(s)
			local ha, hb = WorldBuilder.height(a[1] * s, a[2] * s), WorldBuilder.height(b[1] * s, b[2] * s)
			along(a[1] * s, a[2] * s, b[1] * s, b[2] * s, half * 3.2, function(i, d, t)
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
local RUINS = { { Name = "Ruin1", X = 4, Z = -160, Yaw = math.pi / 2 }, { Name = "Ruin3", X = -80, Z = -222, Yaw = math.pi / 2 }, { Name = "Ruin4", X = -20, Z = 252, Yaw = 0 }, { Name = "Ruin2", X = -178, Z = -170, Yaw = 0.9 } }
-- Their two windowless end walls: how far out, window spacing, floors.
local BLANK: { [string]: { number } } = { Ruin1 = { 50, 10.5, 4 }, Ruin2 = { 29.4, 7.5, 2 }, Ruin3 = { 36.7, 10.5, 4 } }
local MAIN_ROAD = table.move(Config.Road, 1, (#Config.Road + 1) // 2, 1, {}) -- the west half; everything here is mirrored
local TRACK_N = { { -540, -30 }, { -470, -170 }, { -330, -240 }, { -170, -210 }, { -60, -120 }, { -12, -20 } }
local TRACK_S = { { -330, 62 }, { -300, 190 }, { -190, 300 }, { -40, 330 }, { 60, 300 } }

local function shapeGround()
	for iz = 0, NZ - 1 do
		for ix = 0, NX - 1 do
			local x, z = (ix + 0.5) * CELL - HX - EDGE, (iz + 0.5) * CELL - HZ - EDGE
			local i = iz * NX + ix + 1
			height[i] = natural(x, z)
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
	for _, r in RUINS do
		pad(r.X, r.Z, 56, M.Ground)
		reserve(r.X, r.Z, 64)
	end
	road(TRACK_N, 6, M.Sand)
	road(TRACK_S, 6, M.Sand)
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
	m:PivotTo(CF(x, WorldBuilder.height(x, z) + toBottom - (sink or 0.3), z) * CFrame.Angles(0, yaw, 0))
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			if soft then -- grass and flowers: nothing walks into them, stops a bullet or blocks a bot's eye
				p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
			end
		end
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
	part(model, V(w + 1.6, 9, d + 1.6), base * CF(0, -4.1, 0), rgb(120, 116, 108), M.Concrete) -- footing
	part(model, V(w - 1, 0.3, d - 1), base * CF(0, 0.5, 0), shade(wood, 0.9), M.WoodPlanks)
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
					part(model, V(4.5, 0.5, 1.5), face * CF(lx, y + 8.3, 0.1), trim, M.Concrete)
					for _, s in { -1, 1 } do
						part(model, V(0.35, 8.2, 1.3), face * CF(lx + s * 1.95, y + 4.1, 0), wood, M.Wood)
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
					part(model, V(3.4, 0.35, 1.7), face * CF(lx, y + 3.45, 0.25), trim, M.Concrete)
					part(model, V(3.2, 0.5, 1.4), face * CF(lx, y + 8.05, 0.1), trim, M.Concrete)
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
						part(model, V(to - from, tall, 0.28), face * CF((from + to) / 2, mid, T / 2 + 0.12), plaster, M.Plaster)
					end
					if band == 1 and f == 1 then
						part(model, V(wide, 1.7, 0.4), face * CF(cx, y + 0.65, T / 2 + 0.2), rgb(112, 108, 100), M.Concrete) -- plinth
					end
				end
			end
			if rnd() > damage * 0.6 then
				part(model, V(long + 0.7, 0.55, 1.6), face * CF(0, y + H, 0.12), trim, M.Concrete)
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
			part(model, V(4.4, 1, 1.5), base * CF(-w / 2 + 3.6, y - H + s - 0.4, -d / 2 + 1.6 + (12 - s) * 1.28), shade(wood, 0.85), M.WoodPlanks)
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
	part(model, V(w + 2, 9, d + 2), base * CF(0, -4.2, 0), rgb(128, 126, 120), M.Concrete)
	for side = 0, 3 do
		local long = if side % 2 == 0 then w else d
		local out = if side % 2 == 0 then d / 2 else w / 2
		local face = base * CFrame.Angles(0, side * math.pi / 2, 0) * CF(0, 0, out)
		local n = long // 6
		local gate = if side % 2 == 1 then n // 2 + 1 else (if side == 0 then 2 else n - 1)
		for i = 1, n do
			local lx = (i - (n + 1) / 2) * 6
			part(model, V(0.7, h, 0.7), face * CF(lx - 3, h / 2, -0.4), steel, M.CorrodedMetal)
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
		part(model, V(long, 0.6, 0.6), face * CF(0, h, -0.4), steel, M.CorrodedMetal)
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
	props("Sandbag", { { -22, 24, 0.6 }, { -26, -22, -0.7 }, { -70, 4, pi / 2 }, { -116, 8, pi / 2 }, { -140, 6, pi / 2 }, { -300, 84, 0.3 }, { -248, 92, -0.4 }, { -334, 104, pi / 2 }, { -322, 148, pi / 2 }, { -472, 6, pi / 2 }, { -480, -56, pi / 2 }, { -504, -20, 0.2 }, { -560, -40, 0 }, { -160, 60, pi / 2 }, { -158, -40, pi / 2 }, { -210, 86, 1.2 }, { -410, 20, pi / 2 }, { -270, 60, 0.4 } }, bags(12))
	props("Barrier", { { -36, 10, 0.5 }, { -60, 12, 1.4 }, { -150, 22, 1.2 }, { -156, 12, 1.5 }, { -240, 62, 0.2 }, { -344, 58, 1.1 }, { -430, 14, 1.4 }, { -436, 4, 1.7 }, { -500, -36, 1.5 }, { -18, -8, 0.2 } }, block(V(8, 4, 2), rgb(136, 134, 126), M.Concrete))
	props("Hesco", { { -484, 24, pi / 2 }, { -484, 36, pi / 2 }, { -484, -104, pi / 2 }, { -484, -116, pi / 2 }, { -520, 30, 0 }, { -532, 30, 0 }, { -590, 0, 0 }, { -602, 0, 0 } }, block(V(10, 7, 6), rgb(140, 124, 98), M.Ground))
	props("BurntCar", { { -24, 8, 0.4 }, { -78, 14, 1.8 }, { -216, 48, 0.3 }, { -276, 58, 2.6 }, { -352, 40, 0.8 }, { -64, 62, 0.1 }, { -108, -60, 1.2 } })
	props("Tank", { { -142, 56, 0.5 }, { -350, -40, 2.2 }, { -96, 210, 1 } })
	props("Truck", { { -560, -52, 0.2 }, { -548, -6, 1.6 }, { -250, 116, 0.4 } })
	props("Crate", { { -300, 100, 0.3 }, { -264, 130, 0.8 }, { -570, -72, 0.1 }, { -556, -88, 1 }, { -40, -56, 0.4 }, { -530, -62, 0.7 } }, function(x, z, yaw)
		for i = 0, 2 do
			part(root, V(4, 2, 2.2), onGround(x, z, yaw) * CF(i % 2 * 0.6, 0.9 + i * 2, 0) * CFrame.Angles(0, rnd(-0.2, 0.2), 0), rgb(84, 88, 62), M.WoodPlanks)
		end
	end)
	props("Wire", { { -150, -60, pi / 2 }, { -150, -110, pi / 2 }, { -152, 96, pi / 2 }, { -152, 140, pi / 2 }, { -416, 70, pi / 2 }, { -416, 150, pi / 2 } })
	props("Rubble", { { -28, 58, 0 }, { -70, -58, 1 }, { -80, 66, 2 }, { -20, -48, 3 } }, function(x, z, yaw)
		rubble(root, onGround(x, z, yaw), 8, 24)
	end)
	props("Tower", { { -502, 44, 0 }, { -610, -40, 0 } })
	for _, w in { { -122, 262, 0.2, 60 }, { -200, -230, 1.3, 48 }, { -280, -200, 0.4, 56 }, { -360, 230, 0.9, 48 }, { -420, -190, 0.1, 60 }, { -220, -90, 1.4, 52 }, { -300, 10, 0.2, 48 }, { -240, -20, 1.2, 40 } } do
		reserve(w[1], w[2], w[4] / 2)
		both(w[1], w[2], w[3], function(x, z, yaw)
			fence(x, z, yaw, w[4])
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
	shapeGround()
	writeTerrain(terrain)
	furnish()
	root.Parent = parent
	return root
end

return WorldBuilder
