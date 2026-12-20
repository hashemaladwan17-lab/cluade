-- Central plaza between the unit rows: paving, fountain, the SOLD_AuctionBoard, seating, food truck.

return function(Kit, root)
	local C, M = Kit.C, Kit.M
	local model = Kit.model(root, "Plaza")
	local CZ = -42 -- plaza centre z
	local PW, PD = 128, 110 -- paved area (x -64..64, z -97..13)

	Kit.box(model, "Curb", Vector3.new(PW + 2, 0.3, PD + 2), Vector3.new(0, 0, CZ), C.White, M.Concrete)
	Kit.box(model, "Paving", Vector3.new(PW, 0.3, PD), Vector3.new(0, 0.05, CZ), C.Paver, M.Pavement)
	local G = 0.2 -- paving top

	-- sunburst under the fountain
	Kit.cylY(model, "Burst", 0.1, 30, Vector3.new(0, G + 0.03, -12), C.Cream, M.SmoothPlastic, { decor = true })
	Kit.cylY(model, "BurstRing", 0.1, 26, Vector3.new(0, G + 0.08, -12), C.Tomato, M.SmoothPlastic, { decor = true })
	Kit.cylY(model, "BurstIn", 0.1, 22, Vector3.new(0, G + 0.13, -12), C.Cream, M.SmoothPlastic, { decor = true })

	-- fountain
	local f = Kit.model(model, "Fountain")
	local fp = Vector3.new(0, G, -12)
	Kit.cylY(f, "Basin", 1.6, 16, fp + Vector3.new(0, 0.8, 0), C.White, M.SmoothPlastic)
	Kit.cylY(f, "Water", 0.2, 14.6, fp + Vector3.new(0, 1.55, 0), C.Water, M.Glass, { decor = true, transp = 0.15, refl = 0.15 })
	Kit.cylY(f, "Column", 4.5, 1.6, fp + Vector3.new(0, 3.6, 0), C.Sky, M.SmoothPlastic)
	Kit.cylY(f, "Bowl", 0.8, 6, fp + Vector3.new(0, 5.6, 0), C.White, M.SmoothPlastic, { decor = true, shadow = true })
	Kit.cylY(f, "BowlWater", 0.2, 5.2, fp + Vector3.new(0, 5.95, 0), C.Water, M.Glass, { decor = true, transp = 0.15, refl = 0.15 })
	Kit.ball(f, "Top", 1.6, fp + Vector3.new(0, 6.8, 0), C.Sunflower, M.SmoothPlastic, { decor = true, shadow = true })
	local spray = Instance.new("ParticleEmitter")
	spray.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	spray.Color = ColorSequence.new(Color3.fromRGB(220, 245, 255))
	spray.Size = NumberSequence.new(0.4, 0.1)
	spray.Lifetime = NumberRange.new(0.8, 1.1)
	spray.Speed = NumberRange.new(9, 11)
	spray.SpreadAngle = Vector2.new(16, 16)
	spray.Acceleration = Vector3.new(0, -24, 0)
	spray.Rate = 40
	spray.Transparency = NumberSequence.new(0.2, 1)
	spray.Parent = f:FindFirstChild("Top")

	-- the auction board (CLIENT puts a SurfaceGui on its Front face)
	local ab = Kit.model(model, "AuctionBoard")
	ab.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local BZ = -84
	local bcf = CFrame.lookAt(Vector3.new(0, 10, BZ), Vector3.new(0, 10, BZ + 1))
	local board = Kit.box(ab, "Board", Vector3.new(24, 12, 1), bcf, C.Navy, M.SmoothPlastic, { tag = "SOLD_AuctionBoard" })
	board.CastShadow = false
	Kit.box(ab, "Frame", Vector3.new(26.4, 14.4, 1), bcf * CFrame.new(0, 0, 1), C.Tomato, M.SmoothPlastic)
	for s = -1, 1, 2 do
		Kit.box(ab, "Leg", Vector3.new(1.6, 18.4, 1.6), CFrame.new(s * 11, G + 9.2, BZ - 2.3), C.White, M.SmoothPlastic)
		Kit.decor(ab, "Foot", Vector3.new(3, 0.6, 3), CFrame.new(s * 11, G + 0.3, BZ - 2.3), C.Navy, M.SmoothPlastic, { shadow = true })
	end
	Kit.box(ab, "Header", Vector3.new(28, 1.2, 4.4), CFrame.new(0, 17.8, BZ - 0.2), C.Sunflower, M.SmoothPlastic)
	local topper = Kit.box(ab, "Topper", Vector3.new(16, 3.6, 0.8), CFrame.new(0, 20.2, BZ - 0.8), C.Sunflower, M.SmoothPlastic)
	local tg = Kit.gui(topper, Enum.NormalId.Back, 30, false, "Title")
	Kit.text(tg, { text = "AUCTIONS", font = Kit.F.Fun, color = C.Navy, scaled = true, size = UDim2.fromScale(0.9, 0.8), pos = UDim2.fromScale(0.05, 0.1) })
	for i = -5, 5 do
		Kit.ball(ab, "Bulb", 0.7, Vector3.new(i * 2.4, 16.85, BZ + 1.8), C.Lemon, M.Neon, { decor = true })
	end

	-- seating + shade
	local seats = Kit.folder(model, "Seating")
	for _, p in { { -26, -52 }, { -26, -40 }, { 26, -52 }, { 26, -40 } } do
		Kit.bench(seats, CFrame.lookAt(Vector3.new(p[1], G, p[2]), Vector3.new(0, G, BZ)), C.Oak)
	end
	local canopies = { C.Tomato, C.Sky, C.Sunflower, C.Mint, C.Bubblegum, C.Tangerine }
	local picnics = { { -48, -24 }, { -48, -4 }, { -34, 4 }, { 34, 4 }, { -48, -44 }, { 48, -44 } }
	for i, p in picnics do
		Kit.picnic(seats, Vector3.new(p[1], G, p[2]), canopies[i], (i % 2) * math.rad(30))
	end

	-- planters with trees around the edge
	for _, p in { { -58, -91 }, { 58, -91 }, { -58, 7 }, { 58, 7 }, { -58, -66 }, { 58, -66 }, { -20, 7 }, { 20, 7 } } do
		Kit.planter(model, Vector3.new(p[1], G, p[2]), 6, C.White)
	end
	for _, p in { { -30, -88 }, { 30, -88 } } do
		Kit.flowerBed(model, CFrame.new(p[1], G, p[2]), 12, 4, C.Tomato)
	end
	for _, p in { { -40, -70 }, { 40, -70 }, { -12, 4 }, { 12, 4 }, { -40, 4 }, { 40, 4 } } do
		Kit.lamp(model, Vector3.new(p[1], G, p[2]))
	end

	-- food truck on the east side, serving window facing west
	local ft = Kit.model(model, "FoodTruck")
	local tcf = CFrame.new(50, G, -24) * CFrame.Angles(0, math.rad(90), 0)
	local function tt(x: number, y: number, z: number): CFrame
		return tcf * CFrame.new(x, y, z)
	end
	-- local axes: X along the truck (front = -X), serving side = -Z
	Kit.box(ft, "Body", Vector3.new(14, 7.5, 7), tt(1.5, 5.2, 0), C.Sky, M.SmoothPlastic)
	Kit.box(ft, "Cab", Vector3.new(5, 5.5, 7), tt(-8, 4.2, 0), C.White, M.SmoothPlastic)
	Kit.decor(ft, "Windshield", Vector3.new(0.2, 2.4, 6), tt(-10.55, 5.4, 0), Color3.fromRGB(160, 210, 240), M.Glass, { transp = 0.2 })
	Kit.decor(ft, "Bumper", Vector3.new(0.6, 0.8, 7.2), tt(-10.6, 1.8, 0), C.Galvanized, M.Metal)
	Kit.decor(ft, "Hatch", Vector3.new(8, 3, 0.2), tt(2, 6, -3.55), C.Navy, M.SmoothPlastic)
	Kit.decor(ft, "Awning", Vector3.new(9, 0.3, 2.6), tt(2, 8.0, -4.6) * CFrame.Angles(math.rad(-15), 0, 0), C.Sunflower, M.SmoothPlastic, { shadow = true })
	Kit.decor(ft, "Counter", Vector3.new(8.4, 0.4, 1.2), tt(2, 4.4, -4.0), C.White, M.SmoothPlastic, { shadow = true })
	Kit.decor(ft, "Stripe", Vector3.new(14.1, 0.8, 7.1), tt(1.5, 2.2, 0), C.Tomato, M.SmoothPlastic)
	for _, wx in { -7.5, 5 } do
		for s = -1, 1, 2 do
			Kit.cylX(ft, "Wheel", 1, 2.8, tt(wx, 1.4, s * 3.4) * CFrame.Angles(0, math.rad(90), 0), C.NearBlack, M.SmoothPlastic, { decor = true, shadow = true })
		end
	end
	local sign = Kit.box(ft, "RoofSign", Vector3.new(10, 2.6, 0.6), tt(2, 10.3, 0), C.Tomato, M.SmoothPlastic)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local g = Kit.gui(sign, face, 30, false, "Sign")
		Kit.text(g, { text = "SNACKS", font = Kit.F.Fun, color = C.White, scaled = true, size = UDim2.fromScale(0.9, 0.8), pos = UDim2.fromScale(0.05, 0.1) })
	end
end
