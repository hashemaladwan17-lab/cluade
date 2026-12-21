-- Ground, lawns, lane paint, perimeter fence, entrance gate and spawn.
-- Facility: x/z in [-160, 160], entrance on the south (+Z) side, asphalt top at Y = 0.

return function(Kit, root)
	local C, M = Kit.C, Kit.M
	local model = Kit.model(root, "Ground")
	local HALF = 160
	local GATE = 18 -- gate half-width

	-- meadow outside (top just under the asphalt so the two never z-fight)
	Kit.box(model, "Meadow", Vector3.new(2048, 2, 2048), Vector3.new(0, -1.02, 0), C.Grass, M.Grass)
	Kit.box(model, "Lot", Vector3.new(2 * HALF + 4, 2, 2 * HALF + 4), Vector3.new(0, -1, 0), C.Asphalt, M.Asphalt)

	-- perimeter lawn strips inside the fence
	local lawns = Kit.folder(model, "Lawns")
	Kit.lawn(lawns, "NorthStrip", 0, -157.5, 2 * HALF, 5)
	Kit.lawn(lawns, "WestStrip", -157.5, -1.5, 5, 307)
	Kit.lawn(lawns, "EastStrip", 157.5, -1.5, 5, 307)
	Kit.lawn(lawns, "SouthStripW", -(HALF + GATE + 6) / 2, 156, HALF - GATE - 6, 8)
	Kit.lawn(lawns, "SouthStripE", (HALF + GATE + 6) / 2, 156, HALF - GATE - 6, 8)
	-- lawns between the unit rows and the entrance
	Kit.lawn(lawns, "WestLawn", -58, 48, 76, 36)
	Kit.lawn(lawns, "EastLawn", 58, 48, 76, 36)
	Kit.lawn(lawns, "WestCorner", -141, 58, 28, 60)
	Kit.lawn(lawns, "EastCorner", 141, 58, 28, 60)
	-- entry forecourt: paved square from the gate to the cross lane (top 0.2)
	Kit.box(model, "ForecourtCurb", Vector3.new(106, 0.3, 62), Vector3.new(0, 0, 122), C.White, M.Concrete)
	Kit.box(model, "Forecourt", Vector3.new(104, 0.3, 60), Vector3.new(0, 0.05, 122), C.Paver, M.Pavement)
	Kit.box(model, "GateWalk", Vector3.new(48, 0.3, 8), Vector3.new(0, 0.05, 156), C.Paver, M.Pavement)

	-- lane paint (top at 0.05)
	local paint = Kit.folder(model, "Paint")
	local function dashes(axis: string, fixed: number, from: number, to: number, color: Color3)
		local p = from
		while p + 5 <= to do
			local c = p + 2.5
			local pos = if axis == "X" then Vector3.new(c, 0, fixed) else Vector3.new(fixed, 0, c)
			local size = if axis == "X" then Vector3.new(5, 0.1, 0.6) else Vector3.new(0.6, 0.1, 5)
			Kit.decor(paint, "Dash", size, pos, color, M.SmoothPlastic)
			p += 10
		end
	end
	dashes("X", -112, -124, 124, C.LaneYellow) -- lane A
	dashes("Z", -116, -98, 70, C.LaneYellow) -- lane B (between B aprons at x -124 and the Large D block back at -108.6)
	dashes("Z", 116, -98, 70, C.LaneYellow) -- lane C
	dashes("X", 80, -120, -16, C.LaneYellow) -- cross lane west
	dashes("X", 80, 16, 120, C.LaneYellow) -- cross lane east
	-- zebra crossings into the plaza / entrance
	for i = -4, 4 do
		Kit.decor(paint, "Zebra", Vector3.new(1.6, 0.1, 8), Vector3.new(i * 3, 0, 74), C.White, M.SmoothPlastic)
	end
	-- welcome arrow + "WELCOME" text painted in front of the spawn
	local welcome = Kit.decor(paint, "Welcome", Vector3.new(7, 0.1, 30), CFrame.new(0, 0.22, 124) * CFrame.Angles(0, math.rad(-90), 0), C.Tomato, M.SmoothPlastic)
	local wg = Kit.gui(welcome, Enum.NormalId.Top, 20, false, "Paint")
	Kit.text(wg, { text = "WELCOME!", font = Kit.F.Fun, color = C.White, scaled = true })

	-- fence: white posts + sky-blue rails, invisible collider so nobody leaves
	local fence = Kit.folder(model, "Fence")
	local F = HALF - 0.5
	local function run(axis: string, fixed: number, a: number, b: number)
		local len = b - a
		local mid = (a + b) / 2
		local n = math.max(1, math.floor(len / 16 + 0.5))
		for i = 0, n do
			local t = a + len * i / n
			local pos = if axis == "X" then Vector3.new(t, 4.5, fixed) else Vector3.new(fixed, 4.5, t)
			Kit.box(fence, "Post", Vector3.new(0.8, 9, 0.8), pos, C.White, M.SmoothPlastic)
			Kit.decor(fence, "PostCap", Vector3.new(1.2, 0.5, 1.2), pos + Vector3.new(0, 4.75, 0), C.Sky, M.SmoothPlastic)
		end
		for _, y in { 2, 5, 8 } do
			local size = if axis == "X" then Vector3.new(len, 0.5, 0.3) else Vector3.new(0.3, 0.5, len)
			local pos = if axis == "X" then Vector3.new(mid, y, fixed) else Vector3.new(fixed, y, mid)
			Kit.decor(fence, "Rail", size, pos, C.Sky, M.SmoothPlastic, { shadow = true })
		end
		local csize = if axis == "X" then Vector3.new(len, 20, 1) else Vector3.new(1, 20, len)
		local cpos = if axis == "X" then Vector3.new(mid, 10, fixed) else Vector3.new(fixed, 10, mid)
		Kit.box(fence, "Collider", csize, cpos, nil, nil, { transp = 1, query = false, shadow = false })
	end
	run("X", -F, -F, F)
	run("Z", -F, -F, F)
	run("Z", F, -F, F)
	run("X", F, -F, -GATE - 4)
	run("X", F, GATE + 4, F)

	-- entrance gate with the big sign
	local gate = Kit.model(model, "Gate")
	for s = -1, 1, 2 do
		local x = s * (GATE + 2)
		Kit.box(gate, "Pillar", Vector3.new(4, 20, 4), Vector3.new(x, 10, F), C.Cream, M.Brick)
		Kit.decor(gate, "PillarBase", Vector3.new(4.8, 1.6, 4.8), Vector3.new(x, 0.8, F), C.Tomato, M.SmoothPlastic, { shadow = true })
		Kit.decor(gate, "PillarCap", Vector3.new(5, 1, 5), Vector3.new(x, 20.5, F), C.Tomato, M.SmoothPlastic, { shadow = true })
		Kit.ball(gate, "PillarBall", 2.4, Vector3.new(x, 22.2, F), C.Sunflower, M.SmoothPlastic, { decor = true, shadow = true })
		Kit.flowerBed(gate, CFrame.new(x + s * 6, 0, F - 4), 6, 3, C.Tomato)
	end
	local board = Kit.box(gate, "GateSign", Vector3.new(2 * GATE + 2, 6, 1), Vector3.new(0, 16, F), C.Navy, M.SmoothPlastic)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local g = Kit.gui(board, face, 20, false, "Sign")
		Kit.text(g, {
			text = '<font color="#FFC828">SOLD!</font> SELF STORAGE',
			rich = true,
			font = Kit.F.Fun,
			color = C.White,
			scaled = true,
			size = UDim2.fromScale(0.92, 0.72),
			pos = UDim2.fromScale(0.04, 0.14),
		})
	end
	Kit.decor(gate, "SignTrim", Vector3.new(2 * GATE + 2.6, 0.6, 1.4), Vector3.new(0, 19.3, F), C.Sunflower, M.SmoothPlastic, { shadow = true })
	Kit.decor(gate, "SignTrim", Vector3.new(2 * GATE + 2.6, 0.6, 1.4), Vector3.new(0, 12.7, F), C.Sunflower, M.SmoothPlastic, { shadow = true })

	-- spawn just inside the gate, facing north
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "SpawnLocation"
	spawn.Size = Vector3.new(12, 0.4, 12)
	spawn.CFrame = CFrame.new(0, 0.3, 140)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = C.Sunflower
	spawn.Material = M.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.BottomSurface = Enum.SurfaceType.Smooth
	spawn.Parent = model
	Kit.decor(model, "SpawnRing", Vector3.new(14, 0.3, 14), Vector3.new(0, 0.25, 140), C.White, M.SmoothPlastic)

	-- outside the fence: rolling hills and trees
	local outside = Kit.folder(model, "Outside")
	local r = Kit.rng
	for i = 1, 70 do
		local a = r:NextNumber(0, math.pi * 2)
		local d = r:NextNumber(178, 330)
		local p = Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
		-- keep the gate approach clear
		local outsideFence = math.max(math.abs(p.X), math.abs(p.Z)) > 172
		if outsideFence and not (p.Z > 160 and math.abs(p.X) < 40) then
			Kit.tree(outside, p, r:NextNumber(1, 1.6))
		end
	end
	-- the showroom district (Showrooms section) sits south of the gate; cleared after placing so the rng sequence is unchanged
	for _, t in outside:GetChildren() do
		local trunk = t:FindFirstChild("Trunk")
		if trunk and trunk.Position.Z > 155 and trunk.Position.Z < 252 and math.abs(trunk.Position.X) < 215 then
			t:Destroy()
		end
	end
	for i = 1, 14 do
		local a = (i / 14) * math.pi * 2 + r:NextNumber(-0.15, 0.15)
		local d = r:NextNumber(420, 560)
		Kit.ball(outside, "Hill", r:NextNumber(160, 260), Vector3.new(math.cos(a) * d, -60, math.sin(a) * d), if i % 2 == 0 then C.Grass else C.GrassDark, M.Grass, { decor = true })
	end
	-- driveway out of the gate
	Kit.box(model, "Driveway", Vector3.new(2 * GATE + 4, 2, 120), Vector3.new(0, -1, HALF + 2 + 60), C.Asphalt, M.Asphalt)
end
