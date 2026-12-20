-- Rental office by the entrance (walk-in lobby) and the SOLD_Leaderboard in the forecourt.

return function(Kit, root)
	local C, M = Kit.C, Kit.M
	local model = Kit.model(root, "Office")
	local X0, X1, Z0, Z1, H = -100, -60, 98, 126, 14 -- footprint, front faces east (+X)
	local CX, CZ = (X0 + X1) / 2, (Z0 + Z1) / 2
	local WALL = C.Sky

	Kit.lawn(model, "OfficeLawn", -129, 122, 50, 52)
	Kit.box(model, "Floor", Vector3.new(X1 - X0 + 8, 1, Z1 - Z0 + 2), Vector3.new(CX + 4, -0.45, CZ), C.Sidewalk, M.Concrete)
	Kit.decor(model, "Tiles", Vector3.new(X1 - X0 - 2, 0.1, Z1 - Z0 - 2), Vector3.new(CX, 0.05, CZ), C.Lemon, M.SmoothPlastic)

	-- walls (front has two shopfront windows and an open doorway)
	Kit.wall(model, "Wall", "Z", X0 + 0.5, Z0, Z1, H, 1, WALL, M.SmoothPlastic)
	Kit.wall(model, "Wall", "X", Z0 + 0.5, X0 + 1, X1 - 1, H, 1, WALL, M.SmoothPlastic)
	Kit.wall(model, "Wall", "X", Z1 - 0.5, X0 + 1, X1 - 1, H, 1, WALL, M.SmoothPlastic)
	Kit.wall(model, "Wall", "Z", X1 - 0.5, Z0, Z1, H, 1, WALL, M.SmoothPlastic, { { 101, 108.5, 10 }, { 109.5, 114.5, 9 }, { 115.5, 123, 10 } })
	for _, w in { { 101, 108.5 }, { 115.5, 123 } } do
		local len = w[2] - w[1]
		local mid = (w[1] + w[2]) / 2
		Kit.decor(model, "Glass", Vector3.new(0.3, 8.6, len), Vector3.new(X1 - 0.5, 5.7, mid), Color3.fromRGB(190, 230, 250), M.Glass, { transp = 0.55, collide = true })
		Kit.decor(model, "Sill", Vector3.new(1.4, 1.4, len), Vector3.new(X1 - 0.5, 0.7, mid), C.White, M.SmoothPlastic, { collide = true })
		Kit.decor(model, "Mullion", Vector3.new(0.5, 8.6, 0.4), Vector3.new(X1 - 0.5, 5.7, mid), C.White, M.SmoothPlastic)
	end
	-- side windows
	for _, z in { Z0, Z1 } do
		local s = if z == Z0 then -1 else 1
		for _, x in { -92, -78 } do
			Kit.decor(model, "Window", Vector3.new(7, 5, 0.2), Vector3.new(x, 7.5, z + s * 0.1), Color3.fromRGB(190, 230, 250), M.Glass, { transp = 0.2 })
			Kit.decor(model, "WindowFrame", Vector3.new(7.8, 5.8, 0.1), Vector3.new(x, 7.5, z + s * 0.05), C.White, M.SmoothPlastic)
		end
	end
	Kit.decor(model, "BaseBand", Vector3.new(0.2, 1.2, Z1 - Z0 + 0.4), Vector3.new(X0 - 0.1, 0.6, CZ), C.Navy, M.SmoothPlastic)

	-- roof, fascia sign, striped awning
	Kit.box(model, "Roof", Vector3.new(X1 - X0 + 1, 1, Z1 - Z0 + 1), Vector3.new(CX, H + 0.5, CZ), C.White, M.SmoothPlastic)
	local fascia = Kit.box(model, "Fascia", Vector3.new(0.6, 3.4, Z1 - Z0 + 1.2), Vector3.new(X1 + 0.3, H - 0.2, CZ), C.Tomato, M.SmoothPlastic)
	local fg = Kit.gui(fascia, Enum.NormalId.Right, 24, false, "Sign")
	Kit.text(fg, { text = "RENTAL OFFICE", font = Kit.F.Fun, color = C.White, scaled = true, size = UDim2.fromScale(0.8, 0.76), pos = UDim2.fromScale(0.1, 0.12) })
	for i = 0, 9 do
		local z = Z0 + 0.5 + (i + 0.5) * ((Z1 - Z0 - 1) / 10)
		Kit.decor(model, "Awning", Vector3.new(5.2, 0.3, (Z1 - Z0 - 1) / 10), CFrame.new(X1 + 2.6, 11.2, z) * CFrame.Angles(0, 0, math.rad(-18)), if i % 2 == 0 then C.Sunflower else C.White, M.SmoothPlastic, { shadow = true })
	end
	-- rooftop logo sign
	local logo = Kit.box(model, "Logo", Vector3.new(1, 6, 18), Vector3.new(CX + 6, H + 5, CZ), C.Sunflower, M.SmoothPlastic)
	local lg = Kit.gui(logo, Enum.NormalId.Right, 24, false, "Logo")
	Kit.text(lg, { text = "SOLD!", font = Kit.F.Fun, color = C.Tomato, scaled = true, size = UDim2.fromScale(0.9, 0.86), pos = UDim2.fromScale(0.05, 0.07) })
	for _, z in { CZ - 6, CZ + 6 } do
		Kit.decor(model, "LogoLeg", Vector3.new(0.6, 2, 0.6), Vector3.new(CX + 6, H + 1.5, z), C.Navy, M.Metal)
	end

	-- lobby: counter, plants, poster, ceiling light
	Kit.box(model, "Counter", Vector3.new(3, 3.6, 12), Vector3.new(-90, 1.9, CZ), C.Tomato, M.SmoothPlastic)
	Kit.decor(model, "CounterTop", Vector3.new(3.6, 0.3, 12.6), Vector3.new(-90, 3.85, CZ), C.White, M.SmoothPlastic, { shadow = true })
	Kit.cylY(model, "Bell", 0.6, 1, Vector3.new(-89.4, 4.3, CZ - 3), C.Sunflower, M.Metal, { decor = true })
	local poster = Kit.decor(model, "Poster", Vector3.new(0.1, 6, 10), Vector3.new(X0 + 1.05, 7, CZ), C.White, M.SmoothPlastic)
	local pg = Kit.gui(poster, Enum.NormalId.Right, 20, false, "Poster")
	Kit.frame(pg, { color = C.Sunflower, size = UDim2.fromScale(0.94, 0.9), pos = UDim2.fromScale(0.03, 0.05), corner = 16 })
	Kit.text(pg, { text = "BID SMART.\nFIND TREASURE!", font = Kit.F.Fun, color = C.Navy, scaled = true, wrap = true, size = UDim2.fromScale(0.86, 0.76), pos = UDim2.fromScale(0.07, 0.12), z = 3 })
	for _, z in { Z0 + 3, Z1 - 3 } do
		Kit.box(model, "Pot", Vector3.new(2.4, 2, 2.4), Vector3.new(X1 - 3, 1, z), C.Bubblegum, M.SmoothPlastic)
		Kit.bush(model, Vector3.new(X1 - 3, 1.6, z), 3)
	end
	local lamp = Kit.decor(model, "CeilingLamp", Vector3.new(8, 0.2, 8), Vector3.new(CX, H - 0.1, CZ), C.White, M.Neon)
	Kit.surfaceLight(lamp, Enum.NormalId.Bottom, Color3.fromRGB(255, 246, 228), 1.2, 16, 120)

	-- leaderboard in the forecourt, angled toward the spawn
	local lb = Kit.model(model, "Leaderboard")
	lb.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local base = Vector3.new(-36, 0, 106)
	local look = CFrame.lookAt(base, Vector3.new(0, 0, 140))
	local function lt(x: number, y: number, z: number): CFrame
		return look * CFrame.new(x, y, z)
	end
	Kit.box(lb, "Board", Vector3.new(12, 14, 1), lt(0, 9.5, 0), C.Navy, M.SmoothPlastic, { tag = "SOLD_Leaderboard" }).CastShadow = false
	Kit.box(lb, "Frame", Vector3.new(13.6, 15.6, 1), lt(0, 9.5, 1), C.Sunflower, M.SmoothPlastic)
	for s = -1, 1, 2 do
		Kit.box(lb, "Leg", Vector3.new(1.2, 18.6, 1.2), lt(s * 5.5, 9.3, 2.1), C.White, M.SmoothPlastic)
		Kit.decor(lb, "Foot", Vector3.new(2.4, 0.5, 2.4), lt(s * 5.5, 0.25, 2.1), C.Navy, M.SmoothPlastic, { shadow = true })
	end
	local top = Kit.box(lb, "Header", Vector3.new(14.4, 2.6, 1.6), lt(0, 18.6, 0.6), C.Tomato, M.SmoothPlastic)
	local hg = Kit.gui(top, Enum.NormalId.Front, 30, false, "Title")
	Kit.text(hg, { text = "TOP BIDDERS", font = Kit.F.Fun, color = C.White, scaled = true, size = UDim2.fromScale(0.9, 0.78), pos = UDim2.fromScale(0.05, 0.11) })
	Kit.flowerBed(lb, lt(0, 0, -2.4), 13, 2.6, C.White)
end
