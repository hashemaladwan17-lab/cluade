--!strict
-- The country beyond the hills, for whoever flies: fields, woods, roads and villages to the horizon. Only a picture on a
-- few big meshes, drawn by each machine for itself a little at a time; nothing out there is solid (see shared Land).
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)
local Land = require(ReplicatedStorage.War.Land)
local Rules = require(ReplicatedStorage.War.Rules)

local Far = {}
local V = Vector3.new
local HX, HZ = Config.World.HalfX, Config.World.HalfZ
local SIDE = 2048 -- studs: a piece of country, the largest a mesh may be. They all carry the same picture, which has no seams
local ACROSS, DEEP = 5, 3 -- so many pieces

local function hash(i: number, j: number): number
	local n = math.sin(i * 127.1 + j * 311.7 + 3.3) * 43758.5453
	return n - math.floor(n)
end
-- Smooth noise, 0 to 1, that repeats after n.
local function repeats(n: number, salt: number): (number, number) -> number
	local at = table.create(n * n, 0)
	for i = 1, n * n do
		at[i] = hash(i, salt)
	end
	return function(u: number, v: number): number
		local x, y = u * n, v * n
		local ix, iy = x // 1, y // 1
		local fx, fy = x - ix, y - iy
		fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
		local x0, x1, y0, y1 = ix % n + 1, (ix + 1) % n + 1, iy % n * n, (iy + 1) % n * n
		local a, b = at[y0 + x0], at[y1 + x0]
		a += (at[y0 + x1] - a) * fx
		b += (at[y1 + x1] - b) * fx
		return a + (b - a) * fy
	end
end

local CROPS = { { 128, 120, 76 }, { 146, 132, 86 }, { 108, 108, 64 }, { 104, 92, 70 }, { 92, 98, 58 }, { 138, 124, 92 }, { 118, 116, 70 }, { 98, 104, 62 } }
-- The picture of 2048 x 2048 studs of it, in RGBA. rest: called now and then, to let the game go on.
function Far.paint(size: number, rest: () -> (), snow: boolean?): buffer
	local out = buffer.create(size * size * 4)
	local wide, woods, copse, crowns, blotch = repeats(5, 1), repeats(7, 2), repeats(26, 3), repeats(size // 4, 4), repeats(60, 5)
	local studs = SIDE / size
	local function put(x: number, y: number, r: number, g: number, b: number)
		if snow then
			local k = 0.5 + 0.35 * blotch(x % size / size, y % size / size) -- it lies thinner here and there
			r, g, b = r + (206 - r) * k, g + (210 - g) * k, b + (214 - b) * k
		end
		buffer.writeu32(out, (y % size * size + x % size) * 4, math.clamp(r, 0, 255) // 1 + math.clamp(g, 0, 255) // 1 * 256 + math.clamp(b, 0, 255) // 1 * 65536 + 0xFF000000)
	end
	for y = 0, size - 1 do
		local v = y / size
		local bend1, bend2 = 0.3 + 0.05 * math.sin(2 * math.pi * v + 1), 0
		for x = 0, size - 1 do
			local u = x / size
			bend2 = 0.55 + 0.06 * math.sin(2 * math.pi * u)
			local w = wide(u, v)
			local speck = hash(x, y)
			local road = math.min(math.abs(u - bend1), math.abs(v - bend2)) * SIDE
			local tree = woods(u, v) * 0.72 + copse(u, v) * 0.28
			local r, g, b
			if road < 5 then
				local k = 0.9 + speck * 0.14
				r, g, b = 150 * k, 136 * k, 112 * k
			elseif tree > 0.62 and road > 14 then -- woods
				local k = 0.55 + crowns(u, v) * 0.75 + speck * 0.1
				r, g, b = 56 * k, 64 * k, 38 * k
			else -- 53 fields, each in strips; they lie at an angle and still meet across the edge of the picture
				local a, c = u * 7 + v * 2 + w * 0.5, v * 7 - u * 2 + w * 0.4
				local i, j = a // 1, c // 1
				local id = (2 * i + 7 * j) % 53
				local fa, fc = a - i, c - j
				local strips = 1 + hash(id, 7) * 4 // 1
				local along, over = if id % 2 == 0 then fa else fc, if id % 2 == 0 then fc else fa
				local n = over * strips // 1
				local crop = CROPS[1 + hash(id * 5 + n, 9) * #CROPS // 1]
				local k = 0.93 + speck * 0.07 + (blotch(u, v) - 0.5) * 0.16 + 0.035 * math.sin(along * 0 + over * 281 * 0.9)
				local edge = math.min(fa, 1 - fa, fc, 1 - fc) * 281
				if edge < 5 and hash(id, 3) > 0.3 then -- a hedge
					k = 0.5 + crowns(u, v) * 0.5
					r, g, b = 70 * k, 78 * k, 46 * k
				else
					if strips > 1 and math.abs(over * strips - math.round(over * strips)) * 281 / strips < 1.5 then
						k *= 0.86
					end
					r, g, b = crop[1] * k, crop[2] * k, crop[3] * k
				end
				if road < 12 then -- the verge
					r, g, b = r * 0.86, g * 0.9, b * 0.84
				end
			end
			put(x, y, r, g, b)
		end
		if y % 8 == 7 then
			rest()
		end
	end
	-- a village where the roads meet, and a few farms: roofs with a lit and a dark side, and their shadows
	local function house(cu: number, cv: number, turn: number, long: number, deep: number, red: boolean)
		local cos, sin = math.cos(turn), math.sin(turn)
		local reach = (long + deep) / studs // 1 + 3
		local cx, cy = cu * size // 1, cv * size // 1
		for dy = -reach, reach do
			for dx = -reach, reach do
				local function inside(ox: number, oy: number): number?
					local a, c = ((dx - ox) * cos + (dy - oy) * sin) * studs, ((dy - oy) * cos - (dx - ox) * sin) * studs
					return if math.abs(a) < long / 2 and math.abs(c) < deep / 2 then c else nil
				end
				local side = inside(0, 0)
				if side then
					local k = (if side < 0 then 1.12 else 0.78) + hash(dx + cx, dy + cy) * 0.1
					if red then put(cx + dx, cy + dy, 126 * k, 82 * k, 64 * k) else put(cx + dx, cy + dy, 104 * k, 100 * k, 94 * k) end
				elseif inside(6 / studs, 7 / studs) then
					put(cx + dx, cy + dy, 52, 52, 36)
				end
			end
		end
	end
	local mu, mv = 0.3 + 0.05 * math.sin(2 * math.pi * 0.56 + 1), 0.55 + 0.06 * math.sin(2 * math.pi * 0.27)
	for i = 1, 34 do
		local off, side = (hash(i, 21) - 0.5) * 0.3, if i % 2 == 0 then 1 else -1
		local gap = (18 + hash(i, 22) * 26 + 20) / SIDE * side
		if i % 3 == 0 then
			house(0.3 + 0.05 * math.sin(2 * math.pi * (mv + off) + 1) + gap, mv + off, math.pi / 2 + (hash(i, 23) - 0.5) * 0.5, 34 + hash(i, 24) * 18, 24, hash(i, 25) > 0.35)
		else
			house(mu + off, 0.55 + 0.06 * math.sin(2 * math.pi * (mu + off)) + gap, (hash(i, 23) - 0.5) * 0.5, 34 + hash(i, 24) * 18, 24, hash(i, 25) > 0.35)
		end
	end
	for i = 1, 7 do
		local u, v, turn = hash(i, 31), hash(i, 32), hash(i, 33) * 3
		for k = 0, 2 do
			house(u + math.cos(turn + k * 1.57) * 30 / SIDE, v + math.sin(turn + k * 1.57) * 30 / SIDE, turn + (k + 1) * 1.57, 44 + k * 10, 24, k > 0)
		end
	end
	rest()
	return out
end

-- Where the lines of the mesh run along one axis: close together where it joins the valley (half) and around the
-- airfields (fields), wide apart far out.
function Far.lines(half: number, limit: number, fields: { number }): { number }
	local fixed = { 0, half - 8, half, limit }
	for _, at in fields do
		table.insert(fixed, at)
	end
	for at = SIDE / 2, limit, SIDE do
		table.insert(fixed, at)
	end
	table.sort(fixed)
	local out = { 0 }
	for i = 2, #fixed do
		local from, to = fixed[i - 1], fixed[i]
		if to - from > 0.5 then
			local step = math.clamp(28 + (from - half) * 0.22, 28, 130)
			local n = math.ceil((to - from) / step)
			for k = 1, n do
				table.insert(out, from + (to - from) * k / n)
			end
		end
	end
	local all = {}
	for i = #out, 2, -1 do
		table.insert(all, -out[i])
	end
	return table.move(out, 1, #out, #all + 1, all)
end

-- How high the picture lies: on the land, but out of sight below the real terrain of the valley and the airfields. From far
-- off it stands in for the valley, whose own ground is only loaded for those who are near.
function Far.height(x: number, z: number): number
	local f = Config.Field
	if math.max(math.abs(x) - HX, math.abs(z) - HZ) < Land.Edge - 1 then
		local off = math.huge -- how far the stream is, which has cut its own valley: see WorldBuilder
		for i = 2, #Config.Stream do
			local a, b = Vector2.new(Config.Stream[i - 1][1], Config.Stream[i - 1][2]), Vector2.new(Config.Stream[i][1], Config.Stream[i][2])
			for _, s in { -1, 1 } do
				local p = Vector2.new(x, z) * s - a
				off = math.min(off, (p - (b - a) * math.clamp(p:Dot(b - a) / (b - a):Dot(b - a), 0, 1)).Magnitude)
			end
		end
		local up = math.max(0, off - 15)
		return math.min(Land.natural(x, z), Land.natural(0, 0) + up * (0.3 + 0.02 * up) - (if up == 0 then 8 else 0)) - 14 - 8 * math.clamp((math.max(math.abs(x) - HX, math.abs(z) - HZ) + 40) / 80, 0, 1)
	elseif math.abs(math.abs(x) + f.X) < f.HalfX - 1 and math.abs(z - f.Z) < f.HalfZ - 1 then
		return f.Y - 8
	end
	return Land.far(x, z) - 1
end
-- Darker on the hills and mountains, where the woods are.
function Far.tint(h: number): Color3
	local k = math.clamp((h - 34) / 60, 0, 1)
	return Color3.new(1 - 0.36 * k, 1 - 0.27 * k, 1 - 0.36 * k)
end

-- The stream on its way out of the valley, and the lake it ends in: a level sheet, seen where the land lies lower.
function Far.water(level: number): { { Size: Vector3, CFrame: CFrame, Round: boolean } }
	local out, lake = {}, Land.Lake
	for _, s in { -1, 1 } do
		local from, to = HZ + Land.Edge, lake.Z - lake.Radius + 60
		local n = 12
		for i = 1, n do
			local a, b = (from + (to - from) * (i - 1) / n) * s, (from + (to - from) * i / n) * s
			local p, q = V(Land.river(a), level - 1, a), V(Land.river(b), level - 1, b)
			table.insert(out, { Size = V(62, 2, (q - p).Magnitude + 14), CFrame = CFrame.lookAt((p + q) / 2, q), Round = false })
		end
		table.insert(out, { Size = V(2, lake.Radius * 2 + 20, lake.Radius * 2 + 20), CFrame = CFrame.new(Land.river(lake.Z * s), level - 1, lake.Z * s) * CFrame.Angles(0, 0, math.pi / 2), Round = true })
	end
	return out
end

function Far.build()
	local spent = os.clock()
	local function rest()
		if os.clock() - spent > 0.0025 then
			task.wait()
			spent = os.clock()
		end
	end
	local assets = AssetService :: any
	local event = Rules.eventOf(Config, (ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Battle") :: Instance):GetAttribute("Event"))
	local snow = event ~= nil and event.Snow == true
	local folder = Instance.new("Folder")
	folder.Name = "Far"
	folder.Parent = workspace
	local f = Config.Field
	local xs = Far.lines(HX + Land.Edge, SIDE * ACROSS / 2, { -f.X - f.HalfX, -f.X - f.HalfX + 14, -f.X + f.HalfX - 14, -f.X + f.HalfX })
	local zs = Far.lines(HZ + Land.Edge, SIDE * DEEP / 2, { f.HalfZ - 14, f.HalfZ })
	local function still(object: any): any -- what no longer changes costs less as plain content
		local content = (Content :: any).fromObject(object)
		local ok, result, plain = pcall(function()
			return assets:CreateDataModelContentAsync(content)
		end)
		if ok and plain and result == (Enum :: any).CreateContentResult.Success then
			object:Destroy()
			return plain
		end
		return content
	end
	for _, w in Far.water(Land.natural(0, 0) - 5.6) do -- as deep below the banks as in the valley, see WorldBuilder
		local p = Instance.new("Part")
		p.Name = "Water"
		p.Shape = if w.Round then Enum.PartType.Cylinder else Enum.PartType.Block
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Size, p.CFrame = w.Size, w.CFrame
		p.Material, p.Color, p.Reflectance = Enum.Material.SmoothPlastic, Color3.fromRGB(78, 88, 78), 0.25
		p.Parent = folder
	end
	local ok, why = pcall(function()
		local size = 1024
		local image = assets:CreateEditableImage({ Size = Vector2.new(size, size) })
		image:WritePixelsBuffer(Vector2.zero, Vector2.new(size, size), Far.paint(size, rest, snow))
		local picture = still(image)
		for tx = 0, ACROSS - 1 do
			for tz = 0, DEEP - 1 do
				local x0, z0 = (tx - ACROSS / 2) * SIDE, (tz - DEEP / 2) * SIDE
				local cols: { number }, rows: { number } = {}, {}
				local lo: number, hi: number = math.huge, -math.huge
				for _, x in xs do
					if x > x0 - 0.5 and x < x0 + SIDE + 0.5 then table.insert(cols, x) end
				end
				for _, z in zs do
					if z > z0 - 0.5 and z < z0 + SIDE + 0.5 then table.insert(rows, z) end
				end
				local high: { { number } } = {} -- of every point
				for i, x in cols do
					high[i] = {}
					for k, z in rows do
						local y = Far.height(x, z)
						high[i][k] = y
						lo = math.min(lo, y)
						hi = math.max(hi, y)
					end
					rest()
				end
				local mesh = assets:CreateEditableMesh()
				local mid = V(x0 + SIDE / 2, (lo + hi) / 2, z0 + SIDE / 2) -- its points lie around the middle of its box
				local points: { { { number } } } = {}
				for i, x in cols do
					points[i] = {}
					for k, z in rows do
						local y = high[i][k]
						local slope = V(Land.far(x - 20, z) - Land.far(x + 20, z), 40, Land.far(x, z - 20) - Land.far(x, z + 20))
						points[i][k] = {
							mesh:AddVertex(V(x, y, z) - mid),
							mesh:AddUV(Vector2.new((x - x0) / SIDE, (z - z0) / SIDE)),
							mesh:AddNormal(slope.Unit),
							mesh:AddColor(Far.tint(y), 1),
						}
					end
					rest()
				end
				for i = 1, #cols - 1 do
					for k = 1, #rows - 1 do
						local a, b, c, d = points[i][k], points[i + 1][k], points[i][k + 1], points[i + 1][k + 1]
						for _, t in { { a, c, d }, { a, d, b } } do
							local face = mesh:AddFace(t[1][1], t[2][1], t[3][1])
							mesh:SetFaceUVs(face, { t[1][2], t[2][2], t[3][2] })
							mesh:SetFaceNormals(face, { t[1][3], t[2][3], t[3][3] })
							mesh:SetFaceColors(face, { t[1][4], t[2][4], t[3][4] })
						end
					end
					rest()
				end
				local part = assets:CreateMeshPartAsync(still(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
				part.Name = "Country"
				part.Size = V(SIDE, hi - lo, SIDE)
				part.CFrame = CFrame.new(mid)
				part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
				part.Material, part.Color = Enum.Material.Grass, Color3.new(1, 1, 1)
				part.TextureContent = picture
				part.Parent = folder
			end
		end
	end)
	if not ok then -- as with the maps: needs "Allow Mesh / Image APIs" once published. Bare land is better than none
		warn("No country to fly over: " .. tostring(why))
		for _, p in folder:GetChildren() do
			if p.Name == "Country" then
				p:Destroy()
			end
		end
		for x = -ACROSS + 1, ACROSS - 1, 2 do
			for _, z in { -1, 1 } do
				local p = Instance.new("Part")
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
				p.Size = V(SIDE, 4, SIDE)
				p.CFrame = CFrame.new(x * SIDE / 2, -28, z * SIDE / 2)
				p.Color, p.Material = Color3.fromRGB(112, 110, 68), Enum.Material.Grass
				p.Parent = folder
			end
		end
	end
end

return Far
