-- Showroom district south of the gate (8 SOLD_Plot showrooms), the GADGET SHOP kiosk in the plaza
-- and the WORLD'S RICHEST board in the forecourt. Contract: docs/V3_PROGRESSION.md "World".

return function(Kit, root)
	local C, M = Kit.C, Kit.M
	local model = Kit.model(root, "Showrooms")
	local LIME = Color3.fromRGB(120, 206, 70)
	local WHITE = Color3.new(1, 1, 1)

	-- promenade: paved strip just outside the gate, plots open onto its south edge (paver top 0.2)
	local PZ0, PZ1 = 160.3, 186
	local lot = Kit.folder(model, "District")
	Kit.box(lot, "PromenadeCurb", Vector3.new(394, 0.3, 187 - 160.2), Vector3.new(0, 0, (160.2 + 187) / 2), C.White, M.Concrete)
	Kit.box(lot, "Promenade", Vector3.new(392, 0.3, PZ1 - PZ0), Vector3.new(0, 0.05, (PZ0 + PZ1) / 2), C.Paver, M.Pavement)
	Kit.box(lot, "HubCurb", Vector3.new(34, 0.3, 28), Vector3.new(0, 0, 201), C.White, M.Concrete)
	Kit.box(lot, "Hub", Vector3.new(32, 0.3, 28), Vector3.new(0, 0.05, 200), C.Paver, M.Pavement)
	for _, x in { -150, -106, -62, 62, 106, 150 } do
		Kit.lamp(lot, Vector3.new(x, 0.2, 183))
		Kit.flowerBed(lot, CFrame.new(x, 0, 196), 5, 12, C.White)
	end

	-- hub pylon: tall enough to read over the gate sign from the plaza
	local pylon = Kit.model(lot, "Pylon")
	local pcf = CFrame.lookAt(Vector3.new(0, 0.2, 206), Vector3.new(0, 0.2, 0))
	local function pt(x: number, y: number, z: number): CFrame
		return pcf * CFrame.new(x, y, z)
	end
	Kit.box(pylon, "Plinth", Vector3.new(24, 1.2, 4), pt(0, 0.6, 0), C.Navy, M.SmoothPlastic)
	for s = -1, 1, 2 do
		Kit.box(pylon, "Post", Vector3.new(1.6, 34, 1.6), pt(s * 10, 1.2 + 17, 0), C.White, M.SmoothPlastic)
		Kit.ball(pylon, "Star", 2.4, pt(s * 10, 36.4, 0).Position, C.Sunflower, M.SmoothPlastic, { decor = true, shadow = true })
	end
	local head = Kit.box(pylon, "Header", Vector3.new(21.2, 8, 1), pt(0, 30, 0), C.Navy, M.SmoothPlastic)
	Kit.text(Kit.gui(head, Enum.NormalId.Front, 20, false, "Sign"), { text = "SHOWROOMS", font = Kit.F.Fun, color = C.Sunflower, scaled = true, size = UDim2.fromScale(0.9, 0.7), pos = UDim2.fromScale(0.05, 0.15) })
	Kit.decor(pylon, "HeaderTrim", Vector3.new(21.8, 0.6, 1.4), pt(0, 34.3, 0), C.Sunflower, M.SmoothPlastic, { shadow = true })
	local sub = Kit.box(pylon, "Subtitle", Vector3.new(19.6, 2.6, 0.8), pt(0, 23.4, 0), C.Tomato, M.SmoothPlastic)
	Kit.text(Kit.gui(sub, Enum.NormalId.Front, 20, false, "Sign"), { text = "SHOW OFF YOUR FINDS!", font = Kit.F.Fun, color = C.White, scaled = true, size = UDim2.fromScale(0.92, 0.7), pos = UDim2.fromScale(0.04, 0.15) })

	-- the 8 plots ------------------------------------------------------------
	local PAD = 0.4 -- pad top: rails, arch and backdrop stand on it
	local FLOOR = 0.5 -- walkable top of the inset floor
	local S = 36
	local plots = Kit.folder(model, "Plots")
	local XS = { -40, 40, -84, 84, -128, 128, -172, 172 } -- index 1..8, nearest the gate first
	local COLORS = { C.Tomato, C.Sky, C.Mint, C.Sunflower, C.Grape, C.Tangerine, C.Bubblegum, LIME }
	local DARK_TEXT = { [3] = true, [4] = true, [8] = true }
	local COLS = { -13.6, -7.6, 7.6, 13.6 }
	local ROWS = { 8, 14, 20, 26, 32 } -- depth from the entrance; rows 1-2 hold slots 1-8

	for i, px in XS do
		local col = COLORS[i]
		local ink = if DARK_TEXT[i] then C.Navy else C.White
		local m = Kit.model(plots, "Plot_" .. i)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		m:SetAttribute("PlotIndex", i)
		Kit.tag(m, "SOLD_Plot")
		-- plot frame: origin = entrance centre on the ground, LookVector = into the plot (local -Z inward)
		local cf = CFrame.lookAt(Vector3.new(px, 0, 190), Vector3.new(px, 0, 191))
		local function at(x: number, y: number, z: number): CFrame
			return cf * CFrame.new(x, y, z)
		end

		local pad = Kit.box(m, "Pad", Vector3.new(S, 0.4, S), at(0, 0.2, -S / 2), col, M.SmoothPlastic)
		m.PrimaryPart = pad
		Kit.box(m, "Floor", Vector3.new(S - 3, 0.1, S - 3), at(0, 0.45, -S / 2), col:Lerp(WHITE, 0.6), M.SmoothPlastic, { shadow = false })
		Kit.decor(m, "Carpet", Vector3.new(10, 0.06, 30), at(0, FLOOR + 0.03, -19), col, M.Fabric)
		Kit.box(m, "Approach", Vector3.new(16, 0.3, 4), at(0, 0.05, 2), C.Paver, M.Pavement)

		-- low rails on three sides, open front between the arch pillars
		local posts = {}
		local function post(p: Vector3)
			local key = string.format("%.1f,%.1f", p.X, p.Z)
			if posts[key] then
				return
			end
			posts[key] = true
			Kit.box(m, "RailPost", Vector3.new(0.6, 3.1, 0.6), at(p.X, PAD + 1.55, p.Z), C.White, M.SmoothPlastic)
			Kit.decor(m, "PostCap", Vector3.new(0.9, 0.3, 0.9), at(p.X, FLOOR + 3.15, p.Z), col, M.SmoothPlastic, { shadow = true })
		end
		local function rail(a: Vector3, b: Vector3)
			local len = (b - a).Magnitude
			local n = math.max(1, math.floor(len / 6 + 0.5))
			for k = 0, n do
				post(a:Lerp(b, k / n))
			end
			local mid = (a + b) / 2
			local lcf = cf * CFrame.lookAt(mid, b)
			Kit.box(m, "Rail", Vector3.new(0.4, 0.35, len), lcf + Vector3.new(0, FLOOR + 2.8, 0), col, M.SmoothPlastic)
			Kit.decor(m, "MidRail", Vector3.new(0.3, 0.3, len), lcf + Vector3.new(0, FLOOR + 1.5, 0), C.White, M.SmoothPlastic, { shadow = true })
		end
		local E, B = 17.4, -35.7
		rail(Vector3.new(-E, 0, -0.3), Vector3.new(-E, 0, B))
		rail(Vector3.new(E, 0, -0.3), Vector3.new(E, 0, B))
		rail(Vector3.new(-E, 0, B), Vector3.new(E, 0, B))
		rail(Vector3.new(-E, 0, -0.3), Vector3.new(-12.8, 0, -0.3))
		rail(Vector3.new(12.8, 0, -0.3), Vector3.new(E, 0, -0.3))

		-- number arch over the entrance; the Sign faces out to the promenade
		for s = -1, 1, 2 do
			Kit.box(m, "ArchPillar", Vector3.new(1.6, 17.1, 1.6), at(s * 12, PAD + 8.55, -0.9), col, M.SmoothPlastic)
			Kit.decor(m, "ArchBase", Vector3.new(2.2, 1, 2.2), at(s * 12, PAD + 0.5, -0.9), C.White, M.SmoothPlastic, { shadow = true })
			Kit.decor(m, "ArchCap", Vector3.new(2.2, 0.6, 2.2), at(s * 12, FLOOR + 17.3, -0.9), C.White, M.SmoothPlastic, { shadow = true })
			Kit.ball(m, "ArchBall", 1.8, at(s * 12, FLOOR + 18.5, -0.9).Position, C.Sunflower, M.SmoothPlastic, { decor = true, shadow = true })
		end
		local sign = Kit.box(m, "Sign", Vector3.new(25.2, 4, 1), at(0, FLOOR + 13.5, -0.9) * CFrame.Angles(0, math.pi, 0), C.Navy, M.SmoothPlastic)
		Kit.text(Kit.gui(sign, Enum.NormalId.Front, 20, false, "SurfaceGui"), { name = "Label", text = "EMPTY SHOWROOM", font = Kit.F.Fun, color = C.White, scaled = true, size = UDim2.fromScale(0.92, 0.72), pos = UDim2.fromScale(0.04, 0.14) })
		local disc = Kit.cylX(m, "NumberDisc", 1, 5.6, at(0, FLOOR + 18.1, -0.9) * CFrame.Angles(0, math.pi / 2, 0), C.White, M.SmoothPlastic, { decor = true, shadow = true })
		for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
			Kit.text(Kit.gui(disc, face, 20, false, "Number"), { text = tostring(i), font = Kit.F.Fun, color = col, scaled = true, size = UDim2.fromScale(0.7, 0.7), pos = UDim2.fromScale(0.15, 0.15) })
		end

		-- backdrop at the back, facing the entrance
		local back = Kit.box(m, "Backdrop", Vector3.new(26, 8, 0.8), at(0, PAD + 4, -34.9) * CFrame.Angles(0, math.pi, 0), col, M.SmoothPlastic)
		Kit.text(Kit.gui(back, Enum.NormalId.Front, 20, false, "Sign"), { text = "SHOWROOM " .. i, font = Kit.F.Fun, color = ink, scaled = true, size = UDim2.fromScale(0.86, 0.5), pos = UDim2.fromScale(0.07, 0.25) })
		Kit.decor(m, "BackdropTrim", Vector3.new(26.6, 0.6, 1.2), at(0, PAD + 8.3, -34.9), C.White, M.SmoothPlastic, { shadow = true })

		-- 20 display plinths; Pedestal_nn is the coloured top, LookVector toward the entrance
		local peds = Kit.folder(m, "Pedestals")
		local plinths = Kit.folder(m, "Plinths")
		for r, d in ROWS do
			for c, x in COLS do
				local slot = (r - 1) * #COLS + c
				Kit.box(plinths, "Skirt", Vector3.new(3.6, 0.4, 3.6), at(x, FLOOR + 0.2, -d), C.White, M.SmoothPlastic)
				Kit.box(plinths, "Body", Vector3.new(2.8, 1.9, 2.8), at(x, FLOOR + 1.35, -d), C.Cream, M.SmoothPlastic)
				local top = Kit.box(peds, string.format("Pedestal_%02d", slot), Vector3.new(3.4, 0.5, 3.4), at(x, FLOOR + 2.55, -d) * CFrame.Angles(0, math.pi, 0), col, M.SmoothPlastic)
				top:SetAttribute("Slot", slot)
			end
		end

		-- spawn pad for Home teleports: invisible, on the floor just inside the arch
		local spawn = Kit.box(m, "Spawn", Vector3.new(4, 1, 4), at(0, FLOOR + 0.5, -4), nil, nil, { transp = 1, collide = false, query = false, shadow = false })
		spawn.CanTouch = false

		for s = -1, 1, 2 do
			Kit.bush(m, at(s * 15, 0, 3).Position, 2.6)
		end
	end

	-- GADGET SHOP kiosk on the west side of the plaza, serving east -----------
	local kiosk = Kit.model(model, "GadgetShop")
	kiosk.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local kcf = CFrame.lookAt(Vector3.new(-52, 0.2, -57), Vector3.new(0, 0.2, -57))
	local function kt(x: number, y: number, z: number): CFrame
		return kcf * CFrame.new(x, y, z)
	end
	Kit.box(kiosk, "Deck", Vector3.new(10, 0.3, 7.6), kt(0, 0.15, 0), C.Navy, M.SmoothPlastic)
	Kit.box(kiosk, "Counter", Vector3.new(9, 3.4, 2), kt(0, 0.3 + 1.7, -2.2), C.Tomato, M.SmoothPlastic, { tag = "SOLD_ShopKiosk" })
	Kit.decor(kiosk, "CounterTop", Vector3.new(9.6, 0.3, 2.6), kt(0, 3.85, -2.2), C.White, M.SmoothPlastic, { collide = true, shadow = true })
	local front = Kit.decor(kiosk, "CounterFront", Vector3.new(8.2, 2.2, 0.1), kt(0, 2.1, -3.26), C.Sunflower, M.SmoothPlastic)
	Kit.text(Kit.gui(front, Enum.NormalId.Front, 30, false, "Sign"), { text = "X-RAY · FLASHLIGHT · CROWBAR", font = Kit.F.Fun, color = C.Navy, scaled = true, size = UDim2.fromScale(0.92, 0.6), pos = UDim2.fromScale(0.04, 0.2) })
	Kit.box(kiosk, "BackWall", Vector3.new(9, 9, 0.6), kt(0, 0.3 + 4.5, 3.1), C.Cream, M.SmoothPlastic)
	for s = -1, 1, 2 do
		Kit.box(kiosk, "SideWall", Vector3.new(0.6, 9, 6.8), kt(s * 4.8, 0.3 + 4.5, 0), C.Sky, M.SmoothPlastic)
	end
	Kit.box(kiosk, "Roof", Vector3.new(10.6, 0.6, 7.8), kt(0, 9.6, 0), C.White, M.SmoothPlastic)
	for k = 0, 4 do
		Kit.decor(kiosk, "Awning", Vector3.new(2.12, 0.25, 3), kt(-4.24 + k * 2.12, 8.9, -5) * CFrame.Angles(math.rad(-20), 0, 0), if k % 2 == 0 then C.Tomato else C.White, M.SmoothPlastic, { shadow = true })
	end
	-- shelves of gadgets on the back wall
	for _, y in { 4.6, 6.9 } do
		Kit.decor(kiosk, "Shelf", Vector3.new(8.2, 0.3, 1.2), kt(0, y, 2.2), C.Oak, M.Wood, { shadow = true })
	end
	Kit.cylX(kiosk, "Flashlight", 1.6, 0.6, kt(-2.8, 5.05, 2.2), C.Sunflower, M.SmoothPlastic, { decor = true })
	Kit.cylX(kiosk, "FlashlightHead", 0.5, 0.9, kt(-1.9, 5.2, 2.2), C.Graphite, M.Metal, { decor = true })
	Kit.ball(kiosk, "GoggleL", 0.8, kt(0.1, 5.15, 2.2).Position, C.Sky, M.Glass, { decor = true })
	Kit.ball(kiosk, "GoggleR", 0.8, kt(0.9, 5.15, 2.2).Position, C.Sky, M.Glass, { decor = true })
	Kit.decor(kiosk, "Crowbar", Vector3.new(2.4, 0.3, 0.3), kt(2.8, 4.9, 2.2) * CFrame.Angles(0, 0, math.rad(8)), C.Tomato, M.Metal)
	for k, c in { C.Mint, C.Grape, C.Tangerine, C.Bubblegum } do
		Kit.decor(kiosk, "GiftBox", Vector3.new(1.3, 1.1, 1), kt(-3.3 + (k - 1) * 2.2, 7.6, 2.2), c, M.SmoothPlastic)
	end
	local ksign = Kit.box(kiosk, "SignBoard", Vector3.new(12, 3.2, 0.6), kt(0, 11.5, -1), C.Sunflower, M.SmoothPlastic)
	Kit.text(Kit.gui(ksign, Enum.NormalId.Front, 30, false, "Sign"), { text = "GADGET SHOP", font = Kit.F.Fun, color = C.Navy, scaled = true, size = UDim2.fromScale(0.9, 0.72), pos = UDim2.fromScale(0.05, 0.14) })
	Kit.decor(kiosk, "SignTrim", Vector3.new(12.6, 0.5, 1), kt(0, 13.35, -1), C.Tomato, M.SmoothPlastic, { shadow = true })
	-- giant magnifier on the roof
	Kit.cylX(kiosk, "Lens", 0.4, 3.2, kt(0, 15.9, -1) * CFrame.Angles(0, math.pi / 2, 0), C.Water, M.Glass, { decor = true, transp = 0.2 })
	Kit.cylX(kiosk, "LensRim", 0.3, 3.8, kt(0, 15.9, -0.9) * CFrame.Angles(0, math.pi / 2, 0), C.Navy, M.SmoothPlastic, { decor = true })
	Kit.decor(kiosk, "Handle", Vector3.new(0.6, 2.4, 0.6), kt(1.6, 13.9, -1) * CFrame.Angles(0, 0, math.rad(35)), C.Tomato, M.SmoothPlastic)

	-- WORLD'S RICHEST board in the forecourt, mirroring the leaderboard, angled toward the spawn
	local gb = Kit.model(model, "GlobalBoard")
	gb.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local base = Vector3.new(36, 0, 106)
	local look = CFrame.lookAt(base, Vector3.new(0, 0, 140))
	local function lt(x: number, y: number, z: number): CFrame
		return look * CFrame.new(x, y, z)
	end
	Kit.box(gb, "Board", Vector3.new(16, 10, 1), lt(0, 9, 0), C.Navy, M.SmoothPlastic, { tag = "SOLD_GlobalBoard" }).CastShadow = false
	Kit.box(gb, "Frame", Vector3.new(17.6, 11.6, 1), lt(0, 9, 1), C.Tomato, M.SmoothPlastic)
	for s = -1, 1, 2 do
		Kit.box(gb, "Leg", Vector3.new(1.2, 16.4, 1.2), lt(s * 7.4, 8.2, 2.1), C.White, M.SmoothPlastic)
		Kit.decor(gb, "Foot", Vector3.new(2.4, 0.5, 2.4), lt(s * 7.4, 0.25, 2.1), C.Navy, M.SmoothPlastic, { shadow = true })
	end
	local top = Kit.box(gb, "Header", Vector3.new(18.4, 2.6, 1.6), lt(0, 16.1, 0.6), C.Sunflower, M.SmoothPlastic)
	Kit.text(Kit.gui(top, Enum.NormalId.Front, 30, false, "Title"), { text = "WORLD'S RICHEST", font = Kit.F.Fun, color = C.Navy, scaled = true, size = UDim2.fromScale(0.9, 0.78), pos = UDim2.fromScale(0.05, 0.11) })
	Kit.flowerBed(gb, lt(0, 0.2, -2.4), 16, 2.6, C.White)
end
