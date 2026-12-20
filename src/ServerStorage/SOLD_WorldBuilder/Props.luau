-- Life around the facility: trees, flower beds, parking + cars, forklift, dumpsters, pallets,
-- cones, lamps, flags and a direction signpost. All decor unless it is something you'd bump into.

return function(Kit, root)
	local C, M = Kit.C, Kit.M
	local model = Kit.model(root, "Props")
	local L = 0.4 -- lawn top

	-- trees ------------------------------------------------------------------
	local trees = Kit.folder(model, "Trees")
	local spots = {
		-- south strip (both sides of the gate)
		{ -150, 156 }, { -128, 156 }, { -106, 156 }, { -84, 156 }, { -62, 156 }, { -48, 156 },
		{ 48, 156 }, { 62, 156 }, { 84, 156 }, { 106, 156 }, { 128, 156 }, { 150, 156 },
		-- north strip beyond block A, side strips beyond blocks B/C
		{ -150, -157 }, { -128, -157 }, { -96, -157 }, { 96, -157 }, { 128, -157 }, { 150, -157 },
		{ -157, -140 }, { -157, -112 }, { 157, -140 }, { 157, -112 },
		{ -157, 40 }, { -157, 100 }, { -157, 130 }, { 157, 40 }, { 157, 100 }, { 157, 130 },
		-- lawns
		{ -86, 40 }, { -66, 56 }, { -42, 38 }, { -28, 58 }, { 86, 40 }, { 66, 56 }, { 42, 38 }, { 28, 58 },
		{ -146, 36 }, { -136, 66 }, { -146, 82 }, { 146, 36 }, { 136, 66 }, { 146, 82 },
		{ -144, 104 }, { -120, 112 }, { -134, 138 }, { -110, 142 },
	}
	for i, p in spots do
		Kit.tree(trees, Vector3.new(p[1], L, p[2]), 0.9 + (i % 4) * 0.12)
	end
	-- low hedges behind the long blocks (trees would poke the roofs)
	local hedges = Kit.folder(model, "Hedges")
	for x = -64, 64, 8 do
		Kit.bush(hedges, Vector3.new(x, L, -157.5), 3.4)
	end
	for z = -78, 18, 8 do
		Kit.bush(hedges, Vector3.new(-157.5, L, z), 3.4)
		Kit.bush(hedges, Vector3.new(157.5, L, z), 3.4)
	end

	-- flower beds + benches on the lawns --------------------------------------
	local beds = Kit.folder(model, "Beds")
	local borders = { C.White, C.Tomato, C.Sky, C.Sunflower }
	for i, p in { { -76, 48 }, { -54, 44 }, { 54, 44 }, { 76, 48 }, { -36, 50 }, { 36, 50 } } do
		Kit.flowerBed(beds, CFrame.new(p[1], L, p[2]), 10, 4, borders[(i % #borders) + 1])
	end
	for _, s in { -1, 1 } do
		Kit.bench(beds, CFrame.lookAt(Vector3.new(s * 58, L, 63), Vector3.new(s * 58, L, 80)))
		Kit.bench(beds, CFrame.lookAt(Vector3.new(s * 76, L, 63), Vector3.new(s * 76, L, 80)))
		Kit.flowerBed(beds, CFrame.new(s * 141, L, 50), 4, 14, C.White)
	end

	-- lamps along the lanes (no lights: daytime) -----------------------------
	local lamps = Kit.folder(model, "Lamps")
	for _, p in {
		{ -102, -78 }, { -102, -30 }, { -102, 18 }, { 102, -78 }, { 102, -30 }, { 102, 18 },
		{ -90, -100 }, { 90, -100 }, { -16, 92 }, { 16, 92 }, { -16, 124 }, { 16, 124 },
	} do
		Kit.lamp(lamps, Vector3.new(p[1], 0, p[2]))
	end

	-- parking lot east of the entry -----------------------------------------
	local park = Kit.folder(model, "Parking")
	for _, z in { 109, 137 } do
		for i = 0, 9 do
			Kit.decor(park, "StallLine", Vector3.new(0.4, 0.1, 16), Vector3.new(56 + i * 10, 0, z), C.White, M.SmoothPlastic)
		end
	end
	local function car(pos: Vector3, facing: number, color: Color3)
		local m = Kit.model(park, "Car")
		local cf = CFrame.new(pos) * CFrame.Angles(0, facing, 0)
		local function at(x, y, z)
			return cf * CFrame.new(x, y, z)
		end
		-- local Z = car length
		Kit.box(m, "Body", Vector3.new(4.6, 2, 9), at(0, 1.9, 0), color, M.SmoothPlastic)
		Kit.decor(m, "Hood", Vector3.new(4.4, 0.4, 2.6), at(0, 3.0, -2.9), color, M.SmoothPlastic, { shadow = true })
		Kit.decor(m, "Cabin", Vector3.new(4.2, 1.9, 4.4), at(0, 3.85, 0.6), Color3.fromRGB(170, 215, 240), M.Glass, { transp = 0.15, shadow = true })
		Kit.decor(m, "CabinRoof", Vector3.new(4.3, 0.3, 4.0), at(0, 4.95, 0.7), color, M.SmoothPlastic, { shadow = true })
		for _, wz in { -2.9, 2.9 } do
			for s = -1, 1, 2 do
				Kit.cylX(m, "Wheel", 0.8, 2, at(s * 2.1, 1, wz), C.NearBlack, M.SmoothPlastic, { decor = true, shadow = true })
			end
		end
		for s = -1, 1, 2 do
			Kit.decor(m, "Headlight", Vector3.new(0.9, 0.5, 0.1), at(s * 1.6, 2.2, -4.55), C.Lemon, M.Neon)
		end
	end
	local carColors = { C.Tomato, C.Sky, C.Sunflower, C.Mint, C.White, C.Grape, C.Tangerine }
	for i, slot in { 1, 3, 4, 7, 11, 14, 17 } do
		local top = slot <= 9
		local x = 61 + ((slot - 1) % 9) * 10
		car(Vector3.new(x, 0, if top then 109 else 137), if top then 0 else math.pi, carColors[i])
	end

	-- entry forecourt dressing (paving top 0.2)
	local fc = Kit.folder(model, "Forecourt")
	for _, p in { { -46, 146 }, { 46, 146 }, { 46, 98 } } do
		Kit.planter(fc, Vector3.new(p[1], 0.2, p[2]), 6, C.White)
	end
	for _, p in { { -20, 112 }, { 20, 112 }, { -20, 132 }, { 20, 132 } } do
		Kit.flowerBed(fc, CFrame.new(p[1], 0.2, p[2]), 3, 10, C.Sky)
	end
	for _, s in { -1, 1 } do
		Kit.bench(fc, CFrame.lookAt(Vector3.new(s * 32, 0.2, 122), Vector3.new(0, 0.2, 122)))
	end

	-- work corner: forklift, pallets of boxes, cones, dumpsters --------------
	local work = Kit.folder(model, "Work")
	local function pallet(pos: Vector3, boxes: number)
		local m = Kit.model(work, "Pallet")
		Kit.box(m, "Pallet", Vector3.new(4, 0.6, 4), pos + Vector3.new(0, 0.3, 0), C.Oak, M.WoodPlanks)
		local r = Kit.rng
		for b = 1, boxes do
			local sz = Vector3.new(r:NextNumber(1.6, 1.9), r:NextNumber(1.4, 1.8), r:NextNumber(1.6, 1.9))
			local ox = if b % 2 == 0 then 0.95 else -0.95
			local oz = if b > 2 then 0.95 else -0.95
			local oy = if b > 4 then 1 else 0
			Kit.box(m, "Box", sz, CFrame.new(pos + Vector3.new(ox, 0.6 + sz.Y / 2 + oy * 1.8, oz)) * CFrame.Angles(0, r:NextNumber(-0.15, 0.15), 0), C.Cardboard, M.Cardboard)
		end
	end
	local function forklift(cf: CFrame)
		local m = Kit.model(work, "Forklift")
		local function at(x, y, z)
			return cf * CFrame.new(x, y, z)
		end
		-- local -Z = forks
		Kit.box(m, "Body", Vector3.new(4, 2.6, 5.6), at(0, 2.1, 0.6), C.Sunflower, M.SmoothPlastic)
		Kit.box(m, "Weight", Vector3.new(4, 2.2, 1.4), at(0, 2.3, 3.9), C.Navy, M.SmoothPlastic)
		Kit.decor(m, "Seat", Vector3.new(2, 1.4, 1.6), at(0, 4.0, 1.6), C.NearBlack, M.SmoothPlastic, { shadow = true })
		for _, px in { -1.8, 1.8 } do
			for _, pz in { -1.6, 2.8 } do
				Kit.decor(m, "Guard", Vector3.new(0.25, 4.6, 0.25), at(px, 5.6, pz), C.NearBlack, M.Metal, { shadow = true })
			end
			Kit.decor(m, "Mast", Vector3.new(0.4, 8, 0.5), at(px * 0.6, 4.3, -2.6), C.Graphite, M.Metal, { shadow = true })
			Kit.decor(m, "Fork", Vector3.new(0.5, 0.2, 4), at(px * 0.5, 0.5, -4.8), C.Graphite, M.Metal, { shadow = true })
		end
		Kit.decor(m, "GuardRoof", Vector3.new(4, 0.25, 4.8), at(0, 8, 0.6), C.Sunflower, M.SmoothPlastic, { shadow = true })
		Kit.decor(m, "ForkPlate", Vector3.new(2.4, 1.6, 0.2), at(0, 1.2, -2.9), C.Graphite, M.Metal)
		for _, wz in { -1.2, 2.8 } do
			for s = -1, 1, 2 do
				Kit.cylX(m, "Wheel", 0.9, if wz < 0 then 2.2 else 1.8, at(s * 2.15, if wz < 0 then 1.1 else 0.9, wz), C.NearBlack, M.SmoothPlastic, { decor = true, shadow = true })
			end
		end
	end
	local function cone(pos: Vector3)
		local m = Kit.model(work, "Cone")
		Kit.decor(m, "Base", Vector3.new(1.4, 0.2, 1.4), pos + Vector3.new(0, 0.1, 0), C.Tangerine, M.SmoothPlastic)
		Kit.cylY(m, "Low", 0.8, 1, pos + Vector3.new(0, 0.6, 0), C.Tangerine, M.SmoothPlastic, { decor = true })
		Kit.cylY(m, "Band", 0.4, 0.8, pos + Vector3.new(0, 1.2, 0), C.White, M.SmoothPlastic, { decor = true })
		Kit.cylY(m, "Tip", 0.6, 0.55, pos + Vector3.new(0, 1.7, 0), C.Tangerine, M.SmoothPlastic, { decor = true })
	end
	local function dumpster(pos: Vector3, color: Color3)
		local m = Kit.model(work, "Dumpster")
		Kit.box(m, "Bin", Vector3.new(7, 4, 4.4), pos + Vector3.new(0, 2.4, 0), color, M.Metal)
		Kit.decor(m, "Lid", Vector3.new(7.2, 0.3, 4.8), CFrame.new(pos + Vector3.new(0, 4.6, 0.1)) * CFrame.Angles(math.rad(-6), 0, 0), color:Lerp(Color3.new(0, 0, 0), 0.2), M.Metal, { shadow = true })
		for _, x in { -3, 3 } do
			Kit.cylY(m, "Caster", 0.4, 0.8, pos + Vector3.new(x, 0.2, 0), C.NearBlack, M.SmoothPlastic, { decor = true })
		end
	end
	forklift(CFrame.new(-104, 0, -142) * CFrame.Angles(0, math.rad(-90), 0))
	pallet(Vector3.new(-92, 0, -148), 4)
	pallet(Vector3.new(-86, 0, -148), 6)
	pallet(Vector3.new(-115, 0, -148), 3)
	pallet(Vector3.new(96, 0, -148), 5)
	pallet(Vector3.new(102, 0, -148), 2)
	for _, p in { { -110, -128 }, { -104, -128 }, { 108, -138 }, { 114, -132 }, { -124, 92 }, { -118, 92 } } do
		cone(Vector3.new(p[1], 0, p[2]))
	end
	dumpster(Vector3.new(-149, 0, -126), C.Mint)
	dumpster(Vector3.new(149, 0, -126), C.Sky)

	-- moving truck parked north of block C
	local truck = Kit.model(work, "MovingTruck")
	local tcf = CFrame.new(140, 0, -118)
	local function tt(x, y, z)
		return tcf * CFrame.new(x, y, z)
	end
	-- local -Z = north (back doors), cab at +Z
	local box = Kit.box(truck, "Box", Vector3.new(7, 8, 14), tt(0, 5.6, -2), C.White, M.SmoothPlastic)
	Kit.decor(truck, "BoxStripe", Vector3.new(7.1, 1.2, 14.1), tt(0, 3.2, -2), C.Tomato, M.SmoothPlastic)
	Kit.box(truck, "Cab", Vector3.new(7, 5.4, 5), tt(0, 4.3, 7.5), C.Tomato, M.SmoothPlastic)
	Kit.decor(truck, "Windshield", Vector3.new(6, 2.2, 0.2), tt(0, 5.4, 10.05), Color3.fromRGB(170, 215, 240), M.Glass, { transp = 0.15 })
	Kit.decor(truck, "Bumper", Vector3.new(7.2, 0.8, 0.6), tt(0, 1.8, 10.1), C.Galvanized, M.Metal)
	Kit.decor(truck, "Chassis", Vector3.new(6, 0.8, 19), tt(0, 1.4, 0.4), C.Graphite, M.Metal)
	for _, wz in { -6.5, -3.5, 7.5 } do
		for sx = -1, 1, 2 do
			Kit.cylX(truck, "Wheel", 1, 2.6, tt(sx * 3, 1.3, wz), C.NearBlack, M.SmoothPlastic, { decor = true, shadow = true })
		end
	end
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		local g = Kit.gui(box, face, 20, false, "Livery")
		Kit.text(g, { text = '<font color="#EE483A">SOLD!</font> MOVING', rich = true, font = Kit.F.Fun, color = C.Navy, scaled = true, size = UDim2.fromScale(0.86, 0.36), pos = UDim2.fromScale(0.07, 0.12) })
	end

	-- bunting strung between the plaza lamps (lamp globes sit at 14 over paving 0.2)
	local bunting = Kit.folder(model, "Bunting")
	local pennants = { C.Tomato, C.Sunflower, C.Sky, C.Mint, C.Bubblegum, C.Tangerine }
	local n = 0
	local function garland(a: Vector3, b: Vector3)
		local len = (b - a).Magnitude
		local dir = (b - a).Unit
		local count = math.floor(len / 2.6)
		for i = 1, count - 1 do
			local t = i / count
			local sag = 4 * 1.6 * t * (1 - t)
			local p = a:Lerp(b, t) - Vector3.new(0, sag, 0)
			n += 1
			local cf = CFrame.lookAt(p, p + dir) * CFrame.new(0, -0.7, 0) * CFrame.Angles(0, 0, math.pi)
			Kit.wedge(bunting, "Pennant", Vector3.new(0.05, 1.4, 1.2), cf, pennants[(n % #pennants) + 1], M.SmoothPlastic, { decor = true })
		end
		-- the cord, as a few straight pieces following the sag
		for k = 0, 3 do
			local t0, t1 = k / 4, (k + 1) / 4
			local p0 = a:Lerp(b, t0) - Vector3.new(0, 6.4 * t0 * (1 - t0), 0)
			local p1 = a:Lerp(b, t1) - Vector3.new(0, 6.4 * t1 * (1 - t1), 0)
			Kit.decor(bunting, "Cord", Vector3.new(0.08, 0.08, (p1 - p0).Magnitude), CFrame.lookAt((p0 + p1) / 2, p1), C.White, M.SmoothPlastic)
		end
	end
	local Y = 0.2 + 13.2
	garland(Vector3.new(-40, Y, -70), Vector3.new(-40, Y, 4))
	garland(Vector3.new(40, Y, -70), Vector3.new(40, Y, 4))
	garland(Vector3.new(-12, Y, 4), Vector3.new(12, Y, 4))

	-- flags by the gate ------------------------------------------------------
	local flags = Kit.folder(model, "Flags")
	local flagColors = { C.Tomato, C.Sunflower, C.Sky, C.Mint }
	for i, x in { -37, -30, 30, 37 } do
		local s = if x < 0 then -1 else 1
		Kit.cylY(flags, "Pole", 20, 0.4, Vector3.new(x, L + 10, 154), C.White, M.Metal)
		Kit.ball(flags, "Knob", 0.8, Vector3.new(x, L + 20.3, 154), C.Sunflower, M.SmoothPlastic, { decor = true })
		Kit.decor(flags, "Flag", Vector3.new(4, 2.6, 0.1), Vector3.new(x + s * 2.2, L + 18, 154), flagColors[i], M.SmoothPlastic)
	end

	-- direction signpost at the plaza approach ------------------------------
	local post = Kit.model(model, "Signpost")
	local sp = Vector3.new(24, L, 34)
	Kit.cylY(post, "Pole", 11, 0.5, sp + Vector3.new(0, 5.5, 0), C.White, M.Metal)
	for i, t in { { "AUCTION BOARD  ^", C.Tomato }, { "<  ROWS B + D", C.Sky }, { "ROWS C + E  >", C.Mint }, { "ROW A  ^", C.Tangerine } } do
		local b = Kit.decor(post, "Arrow", Vector3.new(7, 1.4, 0.3), CFrame.new(sp + Vector3.new(0, 10.6 - i * 1.7, 0.4)), t[2], M.SmoothPlastic, { shadow = true })
		local g = Kit.gui(b, Enum.NormalId.Back, 40, false, "Sign")
		Kit.text(g, { text = t[1], font = Kit.F.Fun, color = C.White, scaled = true, size = UDim2.fromScale(0.92, 0.76), pos = UDim2.fromScale(0.04, 0.12) })
	end
end
