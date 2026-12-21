-- Storage-unit blocks. Contract: docs/V2_PLAN.md "World contract" (names/attributes matter).
-- Block-local frame: origin = centre of the door line on the ground, LookVector = out to the lane,
-- so local +Z runs inward toward the back wall and local +X is the lane viewer's left.

return function(Kit, root)
	local C, M = Kit.C, Kit.M
	local model = Kit.model(root, "Units")

	local FLOOR = 0.05 -- slab top (asphalt is at 0)
	-- clear interior W x D x H, door opening OW x OH, sign width (docs/V4_PLAN.md section 1)
	local SIZES = {
		Small = { W = 12, D = 14, H = 10, OW = 10, OH = 9, signW = 8 },
		Medium = { W = 16, D = 20, H = 12, OW = 14, OH = 11, signW = 10 },
		Large = { W = 24, D = 28, H = 14, OW = 22, OH = 13, signW = 14 },
	}

	local BLOCKS = {
		{ row = "A", n = 8, size = "Small", pos = Vector3.new(0, 0, -132), out = Vector3.new(0, 0, 1), color = C.Tomato },
		{ row = "B", n = 6, size = "Medium", pos = Vector3.new(-132, 0, -30), out = Vector3.new(1, 0, 0), color = C.Sky },
		{ row = "C", n = 6, size = "Medium", pos = Vector3.new(132, 0, -30), out = Vector3.new(-1, 0, 0), color = C.Mint },
		{ row = "D", n = 4, size = "Large", pos = Vector3.new(-79, 0, -30), out = Vector3.new(1, 0, 0), color = C.Sunflower, text = C.Navy },
		{ row = "E", n = 4, size = "Large", pos = Vector3.new(79, 0, -30), out = Vector3.new(-1, 0, 0), color = C.Tangerine },
	}

	local function ribs(door: BasePart, face: Enum.NormalId, color: Color3)
		local g = Kit.gui(door, face, 16, false, "Ribs")
		local dark = color:Lerp(Color3.new(0, 0, 0), 0.18)
		for i = 1, 14 do
			Kit.frame(g, { size = UDim2.new(1, 0, 0, 3), pos = UDim2.fromScale(0, i / 15), color = dark })
		end
		Kit.frame(g, { size = UDim2.new(1, 0, 0, 10), pos = UDim2.new(0, 0, 1, -10), color = color:Lerp(Color3.new(0, 0, 0), 0.35) })
		Kit.frame(g, { size = UDim2.fromOffset(44, 8), pos = UDim2.new(0.5, 0, 1, -26), anchor = Vector2.new(0.5, 0), color = C.Galvanized, corner = 4 })
	end

	for _, b in BLOCKS do
		local cf = CFrame.lookAt(b.pos, b.pos + b.out)
		local function at(x: number, y: number, z: number): CFrame
			return cf * CFrame.new(x, y, z)
		end
		local S = SIZES[b.size]
		local W, D, H, OW, OH = S.W, S.D, S.H, S.OW, S.OH
		local P = W + 1 -- unit pitch, 1-stud shared walls
		local TOP = FLOOR + 2 * OH + 0.95 -- fascia top: the lifted door hides in a slot inside the fascia (Medium = 23)
		local LIFT = OH + 0.2
		local L = b.n * P + 1
		local shell = Kit.model(model, "Block_" .. b.row)
		local wallH = H -- 0.05 .. 12.05
		local wallY = FLOOR + wallH / 2
		local fasH = TOP - (FLOOR + OH)
		local fasY = FLOOR + OH + fasH / 2

		-- slab: interiors + 8-stud apron
		Kit.box(shell, "Slab", Vector3.new(L + 2, 1, D + 9.6), at(0, FLOOR - 0.5, (D - 6.4) / 2), C.Sidewalk, M.Concrete)
		-- back wall, side walls
		Kit.box(shell, "BackWall", Vector3.new(L, wallH, 1), at(0, wallY, D + 0.5), C.Cream, M.SmoothPlastic)
		for k = 0, b.n do
			Kit.box(shell, "SideWall", Vector3.new(1, wallH, D), at(-L / 2 + 0.5 + k * P, wallY, D / 2), C.Cream, M.SmoothPlastic)
		end
		-- front piers between openings
		local function centre(k: number): number
			return (k - (b.n + 1) / 2) * P
		end
		for k = 0, b.n do
			local x0 = if k == 0 then -L / 2 else centre(k) + OW / 2
			local x1 = if k == b.n then L / 2 else centre(k + 1) - OW / 2
			Kit.box(shell, "Pier", Vector3.new(x1 - x0, OH, 1), at((x0 + x1) / 2, FLOOR + OH / 2, -0.5), C.White, M.SmoothPlastic)
		end
		-- fascia: front skin, back skin, end caps, trim
		Kit.box(shell, "FasciaFront", Vector3.new(L, fasH, 1.6), at(0, fasY, -1.6), C.Cream, M.SmoothPlastic)
		Kit.box(shell, "FasciaBack", Vector3.new(L, fasH, 0.25), at(0, fasY, -0.125), C.Cream, M.SmoothPlastic)
		for s = -1, 1, 2 do
			Kit.box(shell, "FasciaEnd", Vector3.new(0.4, fasH, 2.4), at(s * (L / 2 + 0.2), fasY, -1.2), C.Cream, M.SmoothPlastic)
		end
		Kit.decor(shell, "Stripe", Vector3.new(L + 0.8, 1.6, 0.1), at(0, FLOOR + OH + 0.8, -2.45), b.color, M.SmoothPlastic)
		Kit.decor(shell, "Stripe", Vector3.new(L + 0.8, 0.7, 0.1), at(0, TOP - 1.3, -2.45), b.color, M.SmoothPlastic)
		Kit.decor(shell, "Cap", Vector3.new(L + 1.6, 0.8, 3.4), at(0, TOP + 0.4, -1.1), b.color, M.SmoothPlastic)
		-- roof: one wedge, high edge at the fascia, low edge at the back
		Kit.wedge(shell, "Roof", Vector3.new(L + 0.8, TOP - FLOOR - H, D + 1.6), at(0, FLOOR + H + (TOP - FLOOR - H) / 2, (D + 1.6) / 2) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(196, 204, 214), M.Metal)
		-- colour band along the plain back wall
		Kit.decor(shell, "BackStripe", Vector3.new(L, 1.4, 0.1), at(0, 2.2, D + 1.05), b.color, M.SmoothPlastic)
		Kit.decor(shell, "BackStripe", Vector3.new(L, 0.5, 0.1), at(0, 3.5, D + 1.05), C.White, M.SmoothPlastic)
		-- big row letter on both end walls
		for k, face in { [0] = Enum.NormalId.Left, [b.n] = Enum.NormalId.Right } do
			local wall = Kit.decor(shell, "EndPanel", Vector3.new(0.1, H - 4, H - 4), at((if k == 0 then -1 else 1) * (L / 2 + 0.05), H / 2 + 0.5, D / 2), C.Cream, M.SmoothPlastic)
			local g = Kit.gui(wall, face, 24, false, "Letter")
			local disc = Kit.frame(g, { size = UDim2.fromScale(0.9, 0.9), pos = UDim2.fromScale(0.5, 0.5), anchor = Vector2.new(0.5, 0.5), color = b.color, corner = 999 })
			Kit.text(disc, { text = b.row, font = Kit.F.Fun, color = C.White, scaled = true, size = UDim2.fromScale(0.8, 0.8), pos = UDim2.fromScale(0.1, 0.1) })
		end

		for i = 1, b.n do
			local x = ((b.n + 1) / 2 - i) * P
			local id = string.format("%s-%02d", b.row, i)
			local u = Kit.model(model, string.format("Unit_%s%02d", b.row, i))
			u.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
			u:SetAttribute("UnitId", id)
			u:SetAttribute("Size", b.size)
			Kit.tag(u, "SOLD_Unit")

			local door = Kit.box(u, "Door", Vector3.new(OW, OH, 0.4), at(x, FLOOR + OH / 2, -0.5), b.color, M.SmoothPlastic)
			door:SetAttribute("Lift", LIFT)
			ribs(door, Enum.NormalId.Front, b.color)
			ribs(door, Enum.NormalId.Back, b.color)

			local bar = Kit.box(u, "Barrier", Vector3.new(OW, OH, 0.4), at(x, FLOOR + OH / 2, 0.25), nil, nil, { transp = 1, collide = true, query = false, shadow = false })
			bar.CanTouch = false

			Kit.box(u, "Interior", Vector3.new(W, H, D), at(x, FLOOR + H / 2, D / 2), nil, nil, { transp = 1, collide = false, query = false, shadow = false })

			local sign = Kit.box(u, "Sign", Vector3.new(S.signW, 5, 0.2), at(x, fasY - 0.1, -2.5), b.color, M.SmoothPlastic, { shadow = false })
			local sg = Kit.gui(sign, Enum.NormalId.Front, 40, false, "SignGui")
			Kit.text(sg, { name = "Label", text = id, font = Kit.F.Fun, color = b.text or C.White, scaled = true, size = UDim2.fromScale(0.9, 0.6), pos = UDim2.fromScale(0.05, 0.04) })
			local chip = Kit.frame(sg, { name = "SizeChip", size = UDim2.fromScale(0.62, 0.28), pos = UDim2.fromScale(0.5, 0.66), anchor = Vector2.new(0.5, 0), color = if b.size == "Large" then C.Navy else C.White, corner = 8 })
			Kit.text(chip, { name = "Size", text = string.upper(b.size), font = Kit.F.Fun, color = if b.size == "Large" then C.Sunflower else C.Navy, scaled = true, size = UDim2.fromScale(0.9, 0.8), pos = UDim2.fromScale(0.05, 0.1) })

			local front = Kit.box(u, "Front", Vector3.new(4, 1, 4), at(x, 0.5, -6.5) * CFrame.Angles(0, math.pi, 0), nil, nil, { transp = 1, collide = false, query = false, shadow = false })
			u.PrimaryPart = front

			local lamp = Kit.decor(u, "Lamp", Vector3.new(6, 0.2, 2), at(x, FLOOR + H - 0.1, D / 2), C.White, M.Neon)
			Kit.surfaceLight(lamp, Enum.NormalId.Bottom, Color3.fromRGB(255, 246, 228), 1.4, 18, 120)
			u.WorldPivot = at(x, 0, 0)
		end
	end
end
