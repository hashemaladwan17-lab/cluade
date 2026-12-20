-- Location A: Storage Units, B-Wing (x 114..321). Reached on foot through Gate A.
-- Loading corridor -> one long, wide aisle with 18 big roll-up units (odd numbers north, even south).
-- Units are 20 wide, 22 deep and 14 high, with 16-stud doors. Look: cool fluorescent strips,
-- a warm amber sconce beside every door, wet concrete, haze.
-- Eight units are open (or half / cracked open) and furnished, each with its own story:
-- B-03 moving day, B-04 shelving, B-06 antiques, B-07 the featured lot, B-10 workshop,
-- B-12 a covered car, B-14 stacked furniture, B-15 records & books. Closed units are shells only.

return function(Kit, root: Instance)
	local C, M, F = Kit.C, Kit.M, Kit.F
	local V = Vector3.new
	local S = Kit.model(nil, "Storage")
	local rng = Random.new(1962)

	local X0, UNIT_W, UNITS = 128, 20, 9
	local X_END = X0 + UNITS * UNIT_W + 12 -- 12-stud service bay at the far end
	local AISLE_N, AISLE_S = -62, -42 -- aisle faces of the north / south unit fronts (aisle is 20 wide)
	local DEPTH = 22
	local AISLE_H, UNIT_H, DOOR_H, DOOR_W = 20, 14, 11, 16
	local MIDX = (X0 + X_END) / 2
	local doorColor = Color3.fromRGB(64, 52, 44)
	local ribColor = Color3.fromRGB(46, 38, 33)
	local frontColor = Color3.fromRGB(46, 45, 44)
	local galv = Color3.fromRGB(70, 71, 73)
	local concrete = Color3.fromRGB(42, 42, 43)
	local wallColor = Color3.fromRGB(54, 52, 50)

	---------------------------------------------------------------- LOADING CORRIDOR
	local cor = Kit.model(S, "LoadingCorridor")
	Kit.box(cor, "Floor", V(14, 2, 14), V(120, -1, -52), Color3.fromRGB(56, 55, 54), M.Concrete)
	Kit.wall(cor, "Wall", "X", -59, 114, 126, 14, 2, Color3.fromRGB(58, 56, 54), M.Concrete)
	Kit.wall(cor, "Wall", "X", -45, 114, 126, 14, 2, Color3.fromRGB(58, 56, 54), M.Concrete)
	Kit.box(cor, "Ceiling", V(14, 1, 16), V(120, 14.5, -52), C.Charcoal, M.Concrete)
	for x = 114.5, 125.5, 1 do
		for _, z in { -57.6, -46.4 } do
			Kit.decor(cor, "Hazard", V(1, 0.04, 0.8), V(x, 0.02, z), if (math.floor(x) % 2 == 0) then C.Hazard else C.NearBlack, M.SmoothPlastic)
		end
	end
	local cl = Kit.decor(cor, "CageLamp", V(1.4, 0.8, 1.4), V(120, 13.6, -52), C.NearBlack, M.Metal)
	Kit.ball(cor, "Bulb", 0.8, V(120, 13, -52), C.CoolLight, M.Neon, { decor = true, transp = 0.2 })
	Kit.spot(cl, Enum.NormalId.Bottom, C.CoolLight, 1.8, 18, 100)
	local ws = Kit.decor(cor, "WingSign", V(8, 2.4, 0.1), CFrame.lookAt(V(120, 9, -57.9), V(120, 9, -40)), C.NearBlack, M.SmoothPlastic)
	local wg = Kit.gui(ws, Enum.NormalId.Front, 40, false)
	Kit.text(wg, { text = "B-WING  →", font = F.SansBold, textSize = 52, color = C.Ivory, size = UDim2.new(1, 0, 0.6, 0) })
	Kit.text(wg, { text = string.format("UNITS B-01 — B-%02d", UNITS * 2), font = F.Mono, textSize = 22, color = C.Hazard, size = UDim2.new(1, 0, 0.35, 0), pos = UDim2.fromScale(0, 0.6) })

	---------------------------------------------------------------- FACILITY SHELL
	local shell = Kit.model(S, "Shell")
	local zN, zS = AISLE_N - DEPTH - 1, AISLE_S + DEPTH + 1 -- outer walls behind the unit rows
	Kit.box(shell, "Floor", V(X_END - X0 + 2, 2, zS - zN + 2), V(MIDX, -1, (zN + zS) / 2), concrete, M.Concrete, { refl = 0.1 })
	Kit.wall(shell, "WallWest", "Z", X0 - 1, zN, zS, AISLE_H, 2, wallColor, M.Concrete, { { -58, -46, 12 } })
	Kit.wall(shell, "WallEast", "Z", X_END + 1, zN, zS, AISLE_H, 2, wallColor, M.Concrete)
	Kit.wall(shell, "WallNorth", "X", zN, X0 - 2, X_END + 2, AISLE_H, 2, wallColor, M.Concrete)
	Kit.wall(shell, "WallSouth", "X", zS, X0 - 2, X_END + 2, AISLE_H, 2, wallColor, M.Concrete)
	Kit.box(shell, "AisleRoof", V(X_END - X0 + 4, 1, zS - zN + 2), V(MIDX, AISLE_H + 0.5, (zN + zS) / 2), Color3.fromRGB(30, 30, 31), M.Metal)
	Kit.box(shell, "UnitRoofN", V(X_END - X0, 0.6, DEPTH), V(MIDX, UNIT_H + 0.3, AISLE_N - DEPTH / 2), Color3.fromRGB(36, 36, 37), M.Metal)
	Kit.box(shell, "UnitRoofS", V(X_END - X0, 0.6, DEPTH), V(MIDX, UNIT_H + 0.3, AISLE_S + DEPTH / 2), Color3.fromRGB(36, 36, 37), M.Metal)
	-- roll-up frame where the corridor meets the aisle
	Kit.cylX(shell, "DoorDrum", 12.4, 1.8, CFrame.new(127.6, 12.9, -52) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(70, 70, 72), M.Metal, { decor = true })
	for _, z in { -58.3, -45.7 } do
		Kit.decor(shell, "Track", V(0.6, 12, 0.6), V(127.6, 6, z), C.Hazard, M.Metal)
	end
	-- aisle floor: centre seam, painted lane lines, wet patches
	Kit.decor(shell, "Seam", V(X_END - X0, 0.02, 0.15), V(MIDX, 0.01, -52), Color3.fromRGB(28, 28, 29), M.SmoothPlastic)
	for _, z in { AISLE_N + 2.2, AISLE_S - 2.2 } do
		Kit.decor(shell, "Lane", V(X_END - X0 - 4, 0.02, 0.3), V(MIDX, 0.012, z), C.Hazard:Lerp(C.NearBlack, 0.35), M.SmoothPlastic)
	end
	for _ = 1, 14 do
		local x = rng:NextNumber(134, X_END - 8)
		local z = rng:NextNumber(-59, -45)
		local d = rng:NextNumber(2.5, 7)
		local p = Kit.cylY(shell, "Puddle", 0.02, d, V(x, 0.012, z), Color3.fromRGB(30, 30, 32), M.SmoothPlastic, { decor = true, refl = 0.22, transp = 0.45 })
		p.Size = V(0.02, d, d * rng:NextNumber(0.4, 0.8))
	end

	---------------------------------------------------------------- UNITS
	local units = Kit.model(S, "Units")
	local plan = {
		-- [number] = door state: "closed" | "open" | "half" | "crack"
		[3] = "open",
		[4] = "open",
		[6] = "half",
		[7] = "half",
		[9] = "crack",
		[10] = "open",
		[11] = "crack",
		[12] = "open",
		[14] = "half",
		[15] = "open",
		[18] = "crack",
	}

	local function door(m: Model, x0: number, front: number, s: number, state: string)
		local cx = x0 + UNIT_W / 2
		local dz = front + s * 0.4
		local bottom = if state == "closed" then 0 elseif state == "crack" then 0.8 elseif state == "half" then 8 else DOOR_H
		local h = DOOR_H - bottom
		if h > 0.05 then
			Kit.box(m, "Door", V(DOOR_W, h, 0.2), V(cx, bottom + h / 2, dz), doorColor, M.Metal, { shadow = true })
			local ribZ = front + s * 0.25
			local y = bottom + 0.45
			while y < DOOR_H - 0.2 do
				Kit.decor(m, "Rib", V(DOOR_W, 0.22, 0.12), V(cx, y, ribZ), ribColor, M.Metal)
				y += 0.9
			end
			Kit.decor(m, "BottomBar", V(DOOR_W, 0.35, 0.3), V(cx, bottom + 0.17, front + s * 0.2), Color3.fromRGB(36, 34, 32), M.Metal)
			Kit.decor(m, "Hasp", V(0.5, 0.7, 0.2), V(cx, bottom + 0.6, front + s * 0.05), C.Bronze, M.Metal)
			if state == "closed" then
				Kit.decor(m, "Padlock", V(0.35, 0.42, 0.2), V(cx, bottom + 0.62, front - s * 0.12), Color3.fromRGB(112, 92, 52), M.Metal)
			end
		end
		if state ~= "closed" then
			Kit.cylX(m, "Drum", DOOR_W + 0.2, 1.3, CFrame.new(cx, DOOR_H + 0.75, front + s * 0.9), Color3.fromRGB(62, 52, 44), M.Metal, { decor = true })
		end
	end

	local function sconce(m: Model, x: number, front: number, s: number)
		Kit.decor(m, "SconceBack", V(0.7, 2.8, 0.2), V(x, 7.5, front - s * 0.1), Color3.fromRGB(30, 28, 26), M.Metal)
		local bar = Kit.decor(m, "Sconce", V(0.22, 2.4, 0.18), V(x, 7.5, front - s * 0.25), Color3.fromRGB(255, 138, 58), M.Neon, { transp = 0.1 })
		Kit.point(bar, C.AmberLight, 2, 16)
	end

	local function plate(m: Model, cx: number, front: number, s: number, label: string)
		local pos = V(cx, DOOR_H + 1.8, front - s * 0.06)
		local p = Kit.decor(m, "NumberPlate", V(4, 1.5, 0.08), CFrame.lookAt(pos, pos - V(0, 0, s)), Color3.fromRGB(24, 24, 24), M.Metal)
		local g = Kit.gui(p, Enum.NormalId.Front, 50, false)
		Kit.text(g, { text = label, font = Font.new(Font.fromEnum(Enum.Font.Oswald).Family, Enum.FontWeight.Bold), textSize = 58, color = Color3.fromRGB(226, 220, 206) })
	end

	local unitInfo = {}
	for side = 1, 2 do
		local s = if side == 1 then -1 else 1 -- -1: north units (interior toward -Z)
		local front = if side == 1 then AISLE_N else AISLE_S
		local back = front + s * DEPTH
		for k = 0, UNITS do
			local x = X0 + k * UNIT_W
			-- stops short of the front wall so it never z-fights the pillars
			Kit.box(units, "Partition", V(0.6, UNIT_H, DEPTH - 0.7), V(x, UNIT_H / 2, (front + s * 0.7 + back) / 2), galv, M.Metal)
		end
		Kit.box(units, "FrontUpper", V(X_END - X0, AISLE_H - DOOR_H, 0.6), V(MIDX, DOOR_H + (AISLE_H - DOOR_H) / 2, front + s * 0.3), frontColor, M.Metal)
		Kit.box(units, "ServiceWall", V(X_END - (X0 + UNITS * UNIT_W), DOOR_H, 0.6), V((X0 + UNITS * UNIT_W + X_END) / 2, DOOR_H / 2, front + s * 0.3), frontColor, M.Metal)
		for i = 1, UNITS do
			local num = if side == 1 then i * 2 - 1 else i * 2
			local label = string.format("B-%02d", num)
			local x0 = X0 + (i - 1) * UNIT_W
			local cx = x0 + UNIT_W / 2
			local m = Kit.model(units, "Unit" .. label)
			m:SetAttribute("Unit", label)
			Kit.tag(m, "SOLD_StorageUnit")
			local state = plan[num] or "closed"
			m:SetAttribute("Door", state)
			local pw = (UNIT_W - DOOR_W) / 2
			Kit.box(m, "Pillar", V(pw, DOOR_H, 0.6), V(x0 + pw / 2, DOOR_H / 2, front + s * 0.3), frontColor, M.Metal)
			Kit.box(m, "Pillar", V(pw, DOOR_H, 0.6), V(x0 + UNIT_W - pw / 2, DOOR_H / 2, front + s * 0.3), frontColor, M.Metal)
			Kit.decor(m, "Header", V(DOOR_W + 0.4, 0.5, 0.3), V(cx, DOOR_H + 0.25, front - s * 0.05), Color3.fromRGB(34, 33, 32), M.Metal)
			door(m, x0, front, s, state)
			sconce(m, x0 + UNIT_W - 1, front, s)
			plate(m, cx, front, s, label)
			unitInfo[num] = { model = m, x0 = x0, cx = cx, front = front, s = s, back = back }
		end
	end

	---------------------------------------------------------------- INTERIOR HELPERS
	local cardboard = C.Cardboard
	local function box(parent, size: Vector3, pos: Vector3, yaw: number?, color: Color3?)
		local cf = CFrame.new(pos + V(0, size.Y / 2, 0)) * CFrame.Angles(0, math.rad(yaw or 0), 0)
		local b = Kit.box(parent, "Box", size, cf, color or cardboard:Lerp(Color3.fromRGB(110, 84, 58), rng:NextNumber()), M.Cardboard, { shadow = true })
		Kit.decor(parent, "Tape", V(size.X + 0.02, 0.02, 0.4), cf * CFrame.new(0, size.Y / 2 + 0.01, 0), Color3.fromRGB(176, 150, 110), M.SmoothPlastic)
		return b
	end
	-- a loose pile of boxes on the floor around pos
	local function pile(parent, pos: Vector3, n: number)
		local y = 0
		for i = 1, n do
			local w = rng:NextNumber(1.6, 3)
			local h = rng:NextNumber(1.2, 2.2)
			box(parent, V(w, h, rng:NextNumber(1.6, 2.6)), pos + V(rng:NextNumber(-0.4, 0.4), y, rng:NextNumber(-0.4, 0.4)), rng:NextNumber(-14, 14))
			y += h
			if y > 5 or (i % 3 == 0) then
				y = 0
				pos += V(rng:NextNumber(2.2, 3), 0, rng:NextNumber(-0.6, 0.6))
			end
		end
	end
	local function rack(parent, cf: CFrame, len: number)
		for _, x in { -len / 2, len / 2 } do
			for _, z in { -1, 1 } do
				Kit.decor(parent, "Upright", V(0.25, 10, 0.25), cf * CFrame.new(x, 5, z), Color3.fromRGB(46, 70, 110), M.Metal)
			end
		end
		for _, y in { 0.4, 3.4, 6.4, 9.4 } do
			Kit.box(parent, "Shelf", V(len + 0.3, 0.15, 2.2), cf * CFrame.new(0, y, 0), Color3.fromRGB(120, 92, 60), M.WoodPlanks, { shadow = false })
			Kit.decor(parent, "Beam", V(len + 0.3, 0.3, 0.12), cf * CFrame.new(0, y - 0.15, -1.1), C.Hazard, M.Metal)
		end
	end
	local function stockRack(parent, cf: CFrame, len: number)
		rack(parent, cf, len)
		for _, y in { 0.48, 3.48, 6.48 } do
			local x = -len / 2 + 0.4
			while x < len / 2 - 1.2 do
				local w = rng:NextNumber(1.2, 2.4)
				local b = Kit.box(parent, "Box", V(w, rng:NextNumber(1.2, 2.4), rng:NextNumber(1.4, 1.9)), cf * CFrame.new(x + w / 2, y + 0.9, 0) * CFrame.Angles(0, math.rad(rng:NextNumber(-6, 6)), 0), cardboard:Lerp(Color3.fromRGB(110, 84, 58), rng:NextNumber()), M.Cardboard, { shadow = true })
				b.Position -= V(0, (2.4 - b.Size.Y) / 2 + 0.2, 0)
				x += w + rng:NextNumber(0.15, 0.6)
			end
		end
	end
	local function bulb(parent, pos: Vector3, color: Color3, brightness: number, range: number, flicker: boolean?)
		Kit.decor(parent, "Cord", V(0.06, UNIT_H - pos.Y, 0.06), V(pos.X, (UNIT_H + pos.Y) / 2, pos.Z), C.NearBlack, M.SmoothPlastic)
		local b = Kit.ball(parent, "Bulb", 0.5, pos, color, M.Neon, { decor = true, transp = 0.1 })
		Kit.point(b, color, brightness, range, true)
		if flicker then
			Kit.tag(b, "SOLD_Flicker")
			b:SetAttribute("Style", "Bulb")
		end
		return b
	end
	local function sheet(parent, size: Vector3, pos: Vector3, yaw: number, cloth: Color3?)
		-- an object under a dust sheet: a soft block with draped skirts
		local cf = CFrame.new(pos + V(0, size.Y / 2, 0)) * CFrame.Angles(0, math.rad(yaw), 0)
		cloth = cloth or Color3.fromRGB(196, 188, 170)
		local m = Kit.model(parent, "DustSheet") -- grouped so the reveal can lift the whole sheet
		local core = Kit.box(m, "Sheet", size, cf, cloth, M.Fabric, { shadow = true })
		m.PrimaryPart = core
		Kit.wedge(m, "Drape", V(size.X + 0.1, size.Y * 0.35, 0.8), cf * CFrame.new(0, -size.Y * 0.325, -size.Z / 2 - 0.4) * CFrame.Angles(0, math.rad(180), 0), cloth :: Color3, M.Fabric, { decor = true })
		Kit.wedge(m, "Drape", V(size.X + 0.1, size.Y * 0.35, 0.8), cf * CFrame.new(0, -size.Y * 0.325, size.Z / 2 + 0.4), cloth :: Color3, M.Fabric, { decor = true })
		return m
	end
	local function inspectable(inst: Instance, hint: string, slot: string?, base: CFrame?)
		Kit.tag(inst, "SOLD_Inspectable")
		inst:SetAttribute("Hint", hint)
		if slot then
			-- Slot links the object to Shared.Items lot slots; SlotBase is where the reveal stages the item
			inst:SetAttribute("Slot", slot)
			inst:SetAttribute("SlotBase", base)
		end
	end
	local function dust(parent, pos: Vector3, size: Vector3, rate: number)
		local p = Kit.decor(parent, "DustVolume", size, pos, C.NearBlack, M.SmoothPlastic, { transp = 1 })
		local e = Instance.new("ParticleEmitter")
		e.Name = "Dust"
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(255, 236, 210))
		e.LightEmission = 0.2
		e.LightInfluence = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.12), NumberSequenceKeypoint.new(1, 0) })
		e.Transparency = NumberSequence.new(0.35)
		e.Lifetime = NumberRange.new(6, 10)
		e.Rate = rate
		e.Speed = NumberRange.new(0.05, 0.25)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Acceleration = V(0, -0.02, 0)
		e.RotSpeed = NumberRange.new(-20, 20)
		e.Shape = Enum.ParticleEmitterShape.Box
		e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.Parent = p
	end
	-- unit-local placement: dx across the unit (0..UNIT_W), dz from the door inward (0..DEPTH)
	local function frame(num: number)
		local u = unitInfo[num]
		local m = Kit.model(u.model, "Contents")
		local function at(dx: number, dz: number): Vector3
			return V(u.x0 + dx, 0, u.front + u.s * dz)
		end
		-- a floor CFrame facing the door
		local function base(pos: Vector3, yaw: number?): CFrame
			return CFrame.lookAt(pos, pos + V(0, 0, -u.s)) * CFrame.Angles(0, math.rad(yaw or 0), 0)
		end
		return u, m, at, base
	end
	local function rug(parent, pos: Vector3, size: Vector3, color: Color3, yaw: number?)
		Kit.decor(parent, "Rug", V(size.X, 0.06, size.Z), CFrame.new(pos + V(0, 0.03, 0)) * CFrame.Angles(0, math.rad(yaw or 0), 0), color, M.Fabric)
	end
	local function chair(parent, cf: CFrame, color: Color3)
		Kit.box(parent, "ChairSeat", V(1.8, 0.25, 1.8), cf * CFrame.new(0, 1.9, 0), color, M.Wood, { shadow = true })
		Kit.decor(parent, "ChairBack", V(1.8, 2, 0.2), cf * CFrame.new(0, 3, 0.8), color, M.Wood)
		for _, x in { -0.75, 0.75 } do
			for _, z in { -0.75, 0.75 } do
				Kit.decor(parent, "ChairLeg", V(0.15, 1.8, 0.15), cf * CFrame.new(x, 0.9, z), color, M.Wood)
			end
		end
	end
	local function bicycle(parent, cf: CFrame)
		for _, z in { -1.6, 1.6 } do
			Kit.cylX(parent, "Wheel", 0.12, 2.4, cf * CFrame.new(0, 1.2, z) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, math.rad(90), 0), C.NearBlack, M.Rubber, { decor = true })
		end
		Kit.decor(parent, "Frame", V(0.12, 0.12, 3.2), cf * CFrame.new(0, 2, 0), Color3.fromRGB(40, 80, 70), M.Metal)
		Kit.decor(parent, "Fork", V(0.12, 1.6, 0.12), cf * CFrame.new(0, 1.8, -1.6), Color3.fromRGB(40, 80, 70), M.Metal)
		Kit.decor(parent, "Saddle", V(0.5, 0.15, 0.9), cf * CFrame.new(0, 2.7, 1), C.Leather, M.Leather)
		Kit.decor(parent, "Bars", V(1.6, 0.1, 0.1), cf * CFrame.new(0, 2.7, -1.5), C.Steel, M.Metal)
	end

	---------------------------------------------------------------- B-03: moving day (open)
	do
		local u, m, at = frame(3)
		pile(m, at(2, 16), 9)
		pile(m, at(11, 19), 7)
		pile(m, at(2, 6), 4)
		Kit.cylX(m, "Mattress", 6, 1.4, CFrame.new(at(15.5, 9) + V(0, 0.7, 0)) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(196, 200, 210), M.Fabric, { decor = true, shadow = true })
		Kit.decor(m, "Strap", V(1.5, 1.5, 0.2), at(15.5, 8) + V(0, 0.7, 0), C.Signal:Lerp(C.NearBlack, 0.3), M.Fabric)
		bicycle(m, CFrame.new(at(17.5, 16)) * CFrame.Angles(0, math.rad(8), 0))
		local lamp = Kit.model(m, "FloorLamp")
		Kit.decor(lamp, "Pole", V(0.15, 5, 0.15), at(8, 11) + V(0, 2.5, 0), C.Bronze, M.Metal)
		Kit.cylY(lamp, "Shade", 1.2, 1.8, at(8, 11) + V(0, 5.3, 0), Color3.fromRGB(220, 206, 170), M.Fabric, { decor = true })
		inspectable(lamp, "A floor lamp with the plug cut off.")
		bulb(m, V(u.cx, 11, u.front + u.s * 10), C.WarmLight, 1.1, 18)
	end

	---------------------------------------------------------------- B-04: shelving and boxes (open)
	do
		local u, m, at = frame(4)
		stockRack(m, CFrame.new(u.cx, 0, u.back - u.s * 1.4), 16)
		stockRack(m, CFrame.new(u.x0 + 1.6, 0, u.front + u.s * 11) * CFrame.Angles(0, math.rad(90), 0), 10)
		pile(m, at(9, 7), 6)
		-- hand truck
		local ht = CFrame.new(at(16, 5)) * CFrame.Angles(math.rad(-12), math.rad(20), 0)
		Kit.decor(m, "TruckFrame", V(1.6, 4.6, 0.2), ht * CFrame.new(0, 2.4, 0), C.Signal:Lerp(C.NearBlack, 0.4), M.Metal)
		Kit.decor(m, "TruckNose", V(1.6, 0.15, 1), ht * CFrame.new(0, 0.1, -0.5), C.Steel, M.Metal)
		for _, x in { -0.9, 0.9 } do
			Kit.cylX(m, "Wheel", 0.3, 1, ht * CFrame.new(x, 0.5, 0.3), C.NearBlack, M.Rubber, { decor = true })
		end
		bulb(m, V(u.cx, 11, u.front + u.s * 10), C.WarmLight, 1.2, 18)
	end

	---------------------------------------------------------------- B-06: antiques (half open)
	do
		local u, m, at = frame(6)
		rug(m, at(10, 12), V(10, 0, 7), Color3.fromRGB(96, 40, 36), 4)
		inspectable(sheet(m, V(3.4, 3.6, 3.2), at(6, 12), 14), "A wing-back chair, by the shape.")
		inspectable(sheet(m, V(3.4, 3.6, 3.2), at(14, 12.5), -12), "A matching chair. One arm is loose.")
		-- chest of drawers against the back wall
		local chest = Kit.model(m, "Chest")
		local cp = at(10, DEPTH - 1.6)
		Kit.box(chest, "Body", V(5, 4, 2), cp + V(0, 2, 0), Color3.fromRGB(92, 58, 36), M.Wood, { shadow = true })
		for i = 0, 2 do
			Kit.decor(chest, "Drawer", V(4.6, 1.1, 0.1), cp + V(0, 0.7 + i * 1.25, -u.s * 1.02), Color3.fromRGB(104, 66, 42), M.Wood)
			Kit.decor(chest, "Pull", V(0.6, 0.12, 0.1), cp + V(0, 0.7 + i * 1.25, -u.s * 1.1), C.Champagne, M.Metal)
		end
		inspectable(chest, "Three drawers. The bottom one is stuck.")
		-- gilt mirror leaning on the chest
		Kit.decor(m, "MirrorFrame", V(2.6, 3.4, 0.25), CFrame.new(cp + V(0, 5.6, -u.s * 0.6)) * CFrame.Angles(math.rad(-u.s * 8), 0, 0), C.Champagne, M.Metal)
		Kit.decor(m, "Mirror", V(2.2, 3, 0.05), CFrame.new(cp + V(0, 5.6, -u.s * 0.76)) * CFrame.Angles(math.rad(-u.s * 8), 0, 0), Color3.fromRGB(170, 178, 180), M.Glass, { refl = 0.4 })
		-- standing lamp, lit
		Kit.decor(m, "LampPole", V(0.15, 5.4, 0.15), at(17.5, 18) + V(0, 2.7, 0), C.Bronze, M.Metal)
		local shade = Kit.cylY(m, "LampShade", 1.3, 2, at(17.5, 18) + V(0, 5.8, 0), Color3.fromRGB(230, 200, 150), M.Fabric, { decor = true, transp = 0.1 })
		Kit.point(shade, C.WarmLight, 1.2, 14, true)
		pile(m, at(2, 19), 4)
		dust(m, V(u.cx, 6, u.front + u.s * 11), V(16, 10, 18), 6)
	end

	---------------------------------------------------------------- B-07: THE FEATURED LOT (half open)
	do
		local u, m, at, base = frame(7)
		u.model:SetAttribute("FeaturedLot", "LOT 001")
		-- always streamed in: its prompts and the reveal must exist for every player
		u.model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		local s = u.s
		-- the steamer trunk (same piece that turns on the stage)
		local tp = at(9, 12)
		local trunk = Kit.model(m, "SteamerTrunk")
		Kit.box(trunk, "Body", V(6, 3, 3.4), tp + V(0, 1.5, 0), Color3.fromRGB(74, 50, 34), M.Wood, { shadow = true })
		Kit.cylX(trunk, "Lid", 6.1, 3.5, CFrame.new(tp + V(0, 3.1, 0)), Color3.fromRGB(66, 44, 30), M.Wood, { decor = true, shadow = true })
		for _, x in { -2.2, 2.2 } do
			Kit.decor(trunk, "Strap", V(0.5, 3.1, 3.55), tp + V(x, 1.6, 0), C.Leather, M.Leather)
		end
		Kit.decor(trunk, "Lock", V(0.9, 1.1, 0.3), tp + V(0, 2.6, -s * 1.82), C.Champagne, M.Metal)
		trunk.PrimaryPart = trunk:FindFirstChild("Body") :: BasePart
		inspectable(trunk, "Heavy. Something shifts inside when tilted.", "Trunk", base(tp))
		-- covered tall shape (wardrobe / mirror / clock)
		local wardrobe = sheet(m, V(4.4, 9.5, 2.4), at(3.5, 19), 4)
		inspectable(wardrobe, "A tall frame under the sheet. Glass clinks when touched.", "Wardrobe", base(at(3.5, 19), 4))
		-- covered armchair
		local chairSheet = sheet(m, V(3.4, 3.6, 3.2), at(15.5, 17.5), -18)
		inspectable(chairSheet, "Carved legs poke out from under the cloth.", "Armchair", base(at(15.5, 17.5), -18))
		-- crate with an old radio
		Kit.box(m, "Crate", V(3, 2.6, 2.6), CFrame.new(at(16, 6) + V(0, 1.3, 0)) * CFrame.Angles(0, math.rad(10), 0), Color3.fromRGB(120, 94, 64), M.WoodPlanks, { shadow = true })
		local radio = Kit.model(m, "Radio")
		local rcf = CFrame.new(at(16, 6) + V(0, 3.35, 0)) * CFrame.Angles(0, math.rad(10 + (if s < 0 then 0 else 180)), 0)
		Kit.decor(radio, "Cabinet", V(2, 1.5, 1.1), rcf, Color3.fromRGB(96, 60, 36), M.Wood, { shadow = true })
		Kit.decor(radio, "Grille", V(1.1, 0.9, 0.05), rcf * CFrame.new(-0.3, 0.1, -0.56), Color3.fromRGB(170, 150, 110), M.Fabric)
		Kit.cylX(radio, "Dial", 0.1, 0.45, rcf * CFrame.new(0.6, 0.1, -0.57) * CFrame.Angles(0, math.rad(90), 0), C.Champagne, M.Metal, { decor = true })
		inspectable(radio, "Valve radio. The serial plate has been scratched off.", "Radio", base(at(16, 6) + V(0, 2.6, 0), 10))
		-- a framed painting turned to face the east partition
		local pcf = CFrame.new(at(19.1, 11) + V(0, 2.4, 0)) * CFrame.Angles(0, 0, math.rad(-8))
		local painting = Kit.decor(m, "PaintingBack", V(0.2, 4.4, 3.2), pcf, Color3.fromRGB(150, 120, 84), M.WoodPlanks, { shadow = true })
		inspectable(painting, "A canvas, face to the wall. The stretcher bars carry a gallery stamp.", "Painting", CFrame.lookAt(at(19.1, 11), at(19.1, 11) - V(1, 0, 0)))
		-- a steel lockbox tucked behind the crate by the door pillar: only explorers find it
		local lcf = base(at(18.6, 3.4), 25)
		local lockbox = Kit.model(m, "Lockbox")
		local lb = Kit.box(lockbox, "Body", V(1.5, 0.75, 1.1), lcf * CFrame.new(0, 0.375, 0), Color3.fromRGB(52, 56, 58), M.Metal, { shadow = true })
		lockbox.PrimaryPart = lb
		Kit.decor(lockbox, "Lid", V(1.56, 0.16, 1.16), lcf * CFrame.new(0, 0.83, 0), Color3.fromRGB(60, 64, 66), M.Metal)
		Kit.decor(lockbox, "Handle", V(0.6, 0.08, 0.12), lcf * CFrame.new(0, 0.95, 0), C.NearBlack, M.Metal)
		Kit.decor(lockbox, "Keyhole", V(0.18, 0.22, 0.04), lcf * CFrame.new(0, 0.55, -0.56), C.Champagne, M.Metal)
		inspectable(lockbox, "Locked. Heavier than it looks.", "Lockbox", lcf)
		-- set dressing: boxes, a rolled rug, old suitcases, a coat stand
		box(m, V(2.4, 2, 2), at(2.6, 6), -12)
		box(m, V(2, 1.6, 1.8), at(2.8, 6.2) + V(0, 2, 0), 8)
		box(m, V(2.6, 2.2, 2.2), at(9, 20), 6)
		Kit.cylX(m, "RolledRug", 7, 1.1, CFrame.new(at(11, 20.6) + V(0, 0.55, 0) + V(0, 2.2, 0)), Color3.fromRGB(110, 40, 34), M.Fabric, { decor = true, shadow = true })
		for i, c in { Color3.fromRGB(90, 62, 40), Color3.fromRGB(60, 70, 60) } do
			Kit.box(m, "Suitcase", V(2.6, 0.9, 1.8), CFrame.new(at(3, 11) + V(0, 0.45 + (i - 1) * 0.9, 0)) * CFrame.Angles(0, math.rad(i * 9), 0), c, M.Leather, { shadow = true })
		end
		Kit.decor(m, "CoatStand", V(0.2, 6, 0.2), at(13, 21) + V(0, 3, 0), C.Walnut, M.Wood)
		Kit.decor(m, "Coat", V(1.2, 2.6, 0.6), at(13, 20.7) + V(0, 4.3, 0), Color3.fromRGB(70, 66, 58), M.Fabric)
		-- light: bare bulb + a cold shaft from a ceiling vent
		bulb(m, V(u.cx, 10.5, u.front + s * 10), C.WarmLight, 1.5, 20, true)
		local vent = Kit.decor(m, "Vent", V(2, 0.2, 2), V(u.x0 + 6, UNIT_H - 0.1, u.front + s * 14), C.Steel, M.DiamondPlate)
		Kit.spot(vent, Enum.NormalId.Bottom, C.CoolLight, 1.4, 18, 40, true)
		dust(m, V(u.cx, 6, u.front + s * 11), V(16, 10, 18), 7)
		-- preview easel at the door
		local ep = V(u.x0 + UNIT_W - 1.2, 0, u.front - s * 2.6)
		local ecf = CFrame.lookAt(ep, ep + V(-1, 0, -s)) -- angled toward players arriving from the corridor
		Kit.decor(m, "EaselLegL", V(0.15, 5, 0.15), ecf * CFrame.new(-1, 2.5, 0) * CFrame.Angles(0, 0, math.rad(-6)), C.NearBlack, M.Metal)
		Kit.decor(m, "EaselLegR", V(0.15, 5, 0.15), ecf * CFrame.new(1, 2.5, 0) * CFrame.Angles(0, 0, math.rad(6)), C.NearBlack, M.Metal)
		-- 3 x 3.8 studs at 80 px/stud = 240 x 304 px
		local board = Kit.decor(m, "PreviewBoard", V(3, 3.8, 0.1), ecf * CFrame.new(0, 3.7, -0.1) * CFrame.Angles(math.rad(-6), 0, 0), C.NearBlack, M.SmoothPlastic)
		local bg = Kit.gui(board, Enum.NormalId.Front, 80, false, "PreviewBoard")
		bg.LightInfluence = 0.4
		Kit.frame(bg, { color = Color3.fromRGB(18, 17, 17) })
		Kit.tag(bg, "SOLD_Display")
		local lotNo = Kit.text(bg, { text = "LOT 001", font = F.Mono, textSize = 24, color = C.Champagne, size = UDim2.new(1, 0, 0, 30), pos = UDim2.fromOffset(0, 24) })
		lotNo:SetAttribute("Bind", "LotNo")
		Kit.text(bg, { text = "Unit B-07", font = F.Serif, textSize = 46, size = UDim2.new(1, 0, 0, 54), pos = UDim2.fromOffset(0, 58) })
		Kit.frame(bg, { size = UDim2.new(0.4, 0, 0, 2), pos = UDim2.new(0.3, 0, 0, 124), color = C.Champagne, transp = 0.4 })
		Kit.text(bg, { text = "PREVIEW", font = F.SansBold, textSize = 20, color = C.Ivory, size = UDim2.new(1, 0, 0, 26), pos = UDim2.fromOffset(0, 142) })
		Kit.text(bg, { text = "Look closely. Bid wisely.", font = F.Sans, textSize = 17, color = C.Parchment, size = UDim2.new(1, -20, 0, 24), pos = UDim2.fromOffset(10, 172) })
		Kit.text(bg, { text = "BIDDING ON THE\nAUCTION FLOOR", font = F.Mono, textSize = 15, color = C.Champagne, size = UDim2.new(1, 0, 0, 44), pos = UDim2.new(0, 0, 1, -70) })
		-- floor marking in front of the featured unit
		Kit.decor(m, "PreviewMark", V(DOOR_W, 0.03, 0.4), V(u.cx, 0.02, u.front - s * 1.6), C.Champagne, M.Metal, { transp = 0.2 })
	end

	---------------------------------------------------------------- B-10: workshop and dust sheets (open)
	do
		local u, m, at = frame(10)
		local s = u.s
		local bz = u.back - s * 1.6
		Kit.box(m, "Bench", V(12, 0.4, 2.6), V(u.cx, 3.4, bz), Color3.fromRGB(116, 86, 56), M.WoodPlanks, { shadow = true })
		for _, x in { -5.4, 5.4 } do
			Kit.decor(m, "BenchLeg", V(0.4, 3.2, 2.2), V(u.cx + x, 1.6, bz), Color3.fromRGB(60, 60, 62), M.Metal)
		end
		Kit.decor(m, "Pegboard", V(12, 4.4, 0.2), V(u.cx, 6.8, u.back - s * 0.4), Color3.fromRGB(96, 76, 56), M.WoodPlanks)
		Kit.decor(m, "Saw", V(3, 1, 0.08), V(u.cx - 3.4, 7, u.back - s * 0.55), C.Galvanized, M.Metal)
		Kit.decor(m, "Wrench", V(0.25, 2, 0.08), V(u.cx + 0.4, 6.8, u.back - s * 0.55), C.Steel, M.Metal)
		Kit.decor(m, "Hammer", V(0.2, 1.8, 0.08), V(u.cx + 1.2, 6.7, u.back - s * 0.55), C.Walnut, M.Wood)
		Kit.decor(m, "HammerHead", V(0.9, 0.35, 0.2), V(u.cx + 1.2, 7.6, u.back - s * 0.58), C.NearBlack, M.Metal)
		Kit.cylY(m, "Coil", 0.4, 1.6, CFrame.new(u.cx + 3.6, 7, u.back - s * 0.6) * CFrame.Angles(math.rad(90), 0, 0), Color3.fromRGB(150, 60, 40), M.Rubber, { decor = true })
		Kit.decor(m, "Toolbox", V(2.4, 1.2, 1.1), V(u.cx - 2.4, 4.2, bz), C.Signal:Lerp(C.NearBlack, 0.3), M.Metal, { shadow = true })
		Kit.decor(m, "Vice", V(1, 0.9, 1), V(u.cx + 3, 4.05, bz - s * 0.5), Color3.fromRGB(46, 70, 110), M.Metal)
		inspectable(sheet(m, V(3.2, 3.6, 3), at(4, 8), 20), "An upholstered chair. One leg is newer than the others.")
		inspectable(sheet(m, V(5, 3, 2.6), at(11, 6.5), -8), "A low cabinet. Two drawers, both locked.")
		local clock = Kit.model(m, "Clock")
		local cp = at(17.5, 14)
		Kit.box(clock, "Case", V(1.8, 7, 1.2), cp + V(0, 3.5, 0), Color3.fromRGB(70, 40, 26), M.Wood, { shadow = true })
		Kit.cylX(clock, "Face", 0.1, 1.3, CFrame.new(cp + V(0, 6, -s * 0.62)) * CFrame.Angles(0, math.rad(90), 0), C.Ivory, M.SmoothPlastic, { decor = true })
		Kit.decor(clock, "Pendulum", V(0.6, 0.6, 0.05), cp + V(0, 2.6, -s * 0.62), C.Champagne, M.Metal)
		inspectable(clock, "Stopped at 3:12. The pendulum is brass, the weights are missing.")
		for i = 0, 3 do
			Kit.cylY(m, "PaintCan", 1, 0.9, at(1.6 + i * 1, 17), Color3.fromRGB(150, 150, 146), M.Metal, { decor = true }).Position += V(0, 0.5, 0)
		end
		Kit.cylY(m, "Drum", 3, 2, at(2, 13) + V(0, 1.5, 0), Color3.fromRGB(46, 70, 110), M.Metal)
		bulb(m, V(u.cx, 11, u.front + s * 11), C.WarmLight, 1.2, 18)
		dust(m, V(u.cx, 6, u.front + s * 11), V(16, 10, 18), 4)
	end

	---------------------------------------------------------------- B-12: a car under a cover (open)
	do
		local u, m, at = frame(12)
		local s = u.s
		local cover = Color3.fromRGB(120, 124, 118)
		local car = Kit.model(m, "CoveredCar")
		local ccf = CFrame.new(at(10, 11)) * CFrame.Angles(0, math.rad(2), 0)
		Kit.box(car, "Body", V(6.2, 2.4, 14), ccf * CFrame.new(0, 1.9, 0), cover, M.Fabric, { shadow = true })
		Kit.box(car, "Cabin", V(5.4, 1.8, 6.5), ccf * CFrame.new(0, 3.9, 1), cover, M.Fabric, { shadow = true })
		Kit.wedge(car, "Screen", V(5.4, 1.8, 2.2), ccf * CFrame.new(0, 3.9, -3.35) * CFrame.Angles(0, math.rad(180), 0), cover, M.Fabric, { decor = true })
		Kit.wedge(car, "Rear", V(5.4, 1.8, 1.6), ccf * CFrame.new(0, 3.9, 5.05), cover, M.Fabric, { decor = true })
		for _, x in { -2.7, 2.7 } do
			for _, z in { -4.5, 4.5 } do
				Kit.cylX(car, "Tyre", 0.9, 2.2, ccf * CFrame.new(x, 1.1, z), C.NearBlack, M.Rubber, { decor = true })
			end
		end
		inspectable(car, "Long bonnet. Chrome shows where the cover has slipped.")
		for i = 0, 3 do
			Kit.cylY(m, "Tyre", 0.9, 2.6, at(17.5, 4) + V(0, 0.45 + i * 0.9, 0), C.NearBlack, M.Rubber, { decor = true })
		end
		for i = 0, 1 do
			Kit.cylY(m, "OilDrum", 3.2, 2, at(2.2 + i * 2.3, 19.5) + V(0, 1.6, 0), if i == 0 then Color3.fromRGB(150, 50, 40) else Color3.fromRGB(46, 70, 110), M.Metal)
		end
		Kit.box(m, "Jerrycan", V(1.2, 1.6, 0.6), at(17, 18) + V(0, 0.8, 0), Color3.fromRGB(70, 82, 50), M.Metal, { shadow = true })
		Kit.decor(m, "Sign", V(3, 2, 0.1), V(u.cx, 8, u.back - s * 0.2), C.Hazard, M.Metal)
		bulb(m, V(u.cx, 11, u.front + s * 11), C.CoolLight, 1.2, 20)
	end

	---------------------------------------------------------------- B-14: stacked furniture (half open)
	do
		local u, m, at = frame(14)
		local s = u.s
		local oak = Color3.fromRGB(118, 84, 54)
		-- table upside down with chairs stacked on top
		local tcf = CFrame.new(at(8, 12))
		Kit.box(m, "TableTop", V(6, 0.3, 3.6), tcf * CFrame.new(0, 0.15, 0), oak, M.Wood, { shadow = true })
		for _, x in { -2.7, 2.7 } do
			for _, z in { -1.5, 1.5 } do
				Kit.decor(m, "TableLeg", V(0.3, 2.8, 0.3), tcf * CFrame.new(x, 1.7, z), oak, M.Wood)
			end
		end
		for i = 0, 2 do
			chair(m, CFrame.new(at(15, 9 + i * 0.1) + V(0, i * 2.1, 0)) * CFrame.Angles(0, math.rad(i * 12 - 10), 0), Color3.fromRGB(96 + i * 8, 66, 44))
		end
		-- wardrobe and a mattress against the back wall
		Kit.box(m, "Wardrobe", V(5, 9, 2.4), V(u.x0 + 4, 4.5, u.back - s * 1.5), Color3.fromRGB(84, 54, 34), M.Wood, { shadow = true })
		Kit.decor(m, "WardrobeSeam", V(0.08, 8.2, 0.1), V(u.x0 + 4, 4.6, u.back - s * 2.75), C.NearBlack, M.Wood)
		Kit.box(m, "Mattress", V(5, 8, 1), CFrame.new(V(u.x0 + 11, 4, u.back - s * 1.2)) * CFrame.Angles(math.rad(s * 6), 0, 0), Color3.fromRGB(206, 200, 186), M.Fabric, { shadow = true })
		inspectable(sheet(m, V(6, 2.6, 2.6), at(14.5, 17), 3, Color3.fromRGB(170, 160, 140)), "A low sideboard under the sheet. Something rattles.")
		pile(m, at(2, 6), 5)
		bulb(m, V(u.cx, 10.5, u.front + s * 10), C.WarmLight, 1.1, 18, true)
		dust(m, V(u.cx, 6, u.front + s * 11), V(16, 10, 18), 4)
	end

	---------------------------------------------------------------- B-15: records and books (open)
	do
		local u, m, at = frame(15)
		local s = u.s
		-- two bookcases on the back wall
		for _, dx in { 5, 15 } do
			local bc = V(u.x0 + dx, 0, u.back - s * 1.2)
			Kit.box(m, "Bookcase", V(7, 8, 1.6), bc + V(0, 4, 0), Color3.fromRGB(70, 46, 30), M.Wood, { shadow = true })
			for row = 0, 3 do
				local x = -3.1
				while x < 3 do
					local w = rng:NextNumber(0.25, 0.55)
					local h = rng:NextNumber(1.1, 1.6)
					local col = ({ Color3.fromRGB(110, 40, 34), Color3.fromRGB(46, 62, 92), Color3.fromRGB(60, 80, 56), Color3.fromRGB(150, 120, 80), Color3.fromRGB(40, 38, 36) })[rng:NextInteger(1, 5)]
					Kit.decor(m, "Book", V(w, h, 1.1), bc + V(x + w / 2, 0.5 + row * 1.9 + h / 2, -s * 0.35), col, M.SmoothPlastic)
					x += w + 0.04
				end
			end
		end
		-- crates of records
		for i = 0, 2 do
			local cp = at(3 + i * 3.4, 8)
			Kit.box(m, "RecordCrate", V(3, 1.6, 2.2), cp + V(0, 0.8, 0), Color3.fromRGB(140, 110, 74), M.WoodPlanks, { shadow = true })
			for k = 0, 9 do
				Kit.decor(m, "Sleeve", V(0.06, 1.5, 1.6), cp + V(-1.2 + k * 0.26, 1.7, 0), ({ C.Ivory, C.NearBlack, C.Signal, C.Champagne, C.Slate })[k % 5 + 1], M.SmoothPlastic)
			end
		end
		inspectable(m:FindFirstChild("RecordCrate") :: Instance, "Jazz, mostly. One sleeve is signed in silver pen.")
		-- gramophone on a desk
		local dp = at(14, 9)
		Kit.box(m, "Desk", V(5, 0.3, 2.6), dp + V(0, 3, 0), Color3.fromRGB(96, 62, 40), M.Wood, { shadow = true })
		for _, x in { -2.2, 2.2 } do
			Kit.decor(m, "DeskLeg", V(0.3, 3, 2.2), dp + V(x, 1.5, 0), Color3.fromRGB(80, 52, 34), M.Wood)
		end
		local g = Kit.model(m, "Gramophone")
		Kit.decor(g, "Base", V(1.6, 0.6, 1.6), dp + V(0.6, 3.45, 0), Color3.fromRGB(80, 46, 30), M.Wood)
		Kit.cylY(g, "Platter", 0.06, 1.3, dp + V(0.6, 3.78, 0), C.NearBlack, M.SmoothPlastic, { decor = true })
		Kit.decor(g, "Arm", V(0.1, 1.4, 0.1), CFrame.new(dp + V(0.6, 4.4, 0.6)) * CFrame.Angles(math.rad(30), 0, 0), C.Champagne, M.Metal)
		Kit.ball(g, "Horn", 1.8, dp + V(0.6, 5.4, -0.3), C.Champagne, M.Metal, { decor = true })
		inspectable(g, "A brass horn gramophone. It still turns.")
		bulb(m, V(u.cx, 11, u.front + s * 10), C.WarmLight, 1.2, 18)
	end

	---------------------------------------------------------------- cracked doors: light leaking under them
	for _, num in { 9, 11, 18 } do
		local u = unitInfo[num]
		local leak = Kit.decor(u.model, "Leak", V(DOOR_W, 0.3, 1), V(u.cx, 0.15, u.front + u.s * 1.2), if num == 11 then Color3.fromRGB(150, 190, 255) else C.WarmLight, M.Neon, { transp = 0.6 })
		Kit.spot(leak, if u.s < 0 then Enum.NormalId.Back else Enum.NormalId.Front, if num == 11 then Color3.fromRGB(150, 190, 255) else C.WarmLight, 1.2, 8, 120)
		Kit.tag(leak, "SOLD_Pulse")
	end

	---------------------------------------------------------------- AISLE LIGHTING + ROOF STEEL
	local lights = Kit.model(S, "AisleLights")
	local k = 0
	for x = X0 + UNIT_W / 2, X_END - 6, UNIT_W do
		k += 1
		Kit.decor(lights, "Beam", V(0.8, 1, 22), V(x - UNIT_W / 2, AISLE_H - 0.5, -52), Color3.fromRGB(40, 40, 42), M.Metal)
		for _, z in { -55, -49 } do
			Kit.decor(lights, "Housing", V(1.2, 0.35, 7), V(x, AISLE_H - 0.6, z), Color3.fromRGB(190, 192, 194), M.Metal)
			local tube = Kit.decor(lights, "Tube", V(0.5, 0.15, 6.6), V(x, AISLE_H - 0.85, z), C.CoolLight, M.Neon, { transp = 0.05 })
			if z == -55 then
				Kit.surfaceLight(tube, Enum.NormalId.Bottom, C.CoolLight, 1, 24, 120, k == 2)
			end
			if k == 5 and z == -49 then
				Kit.tag(tube, "SOLD_Flicker")
				tube:SetAttribute("Style", "Fluorescent")
			end
		end
	end

	---------------------------------------------------------------- END WALL: freight lift + stencil
	local endw = Kit.model(S, "EndWall")
	local ex = X_END + 0.0
	for _, z in { -54.6, -49.4 } do
		Kit.decor(endw, "LiftDoor", V(0.3, 9, 5), V(ex, 4.5, z), Color3.fromRGB(110, 112, 114), M.Metal)
	end
	Kit.decor(endw, "LiftFrame", V(0.2, 10, 11.2), V(ex + 0.05, 5, -52), C.Hazard, M.Metal)
	local st = Kit.decor(endw, "Stencil", V(0.1, 4.6, 14), CFrame.lookAt(V(ex - 0.2, 14.6, -52), V(0, 14.6, -52)), C.NearBlack, M.SmoothPlastic, { transp = 1 })
	local sg = Kit.gui(st, Enum.NormalId.Front, 20, false)
	Kit.text(sg, { text = "B-WING", font = Font.new(Font.fromEnum(Enum.Font.Oswald).Family, Enum.FontWeight.Bold), textSize = 84, color = Color3.fromRGB(214, 206, 190), transp = 0.15 })
	local lamp = Kit.decor(endw, "LiftLamp", V(0.3, 0.5, 2), V(ex - 0.2, 9.8, -52), C.Signal, M.Neon, { transp = 0.2 })
	Kit.tag(lamp, "SOLD_Pulse")

	---------------------------------------------------------------- AISLE PROPS
	local props = Kit.model(S, "Props")
	local function pallet(pos: Vector3, h: number)
		Kit.box(props, "Pallet", V(4, 0.5, 4), pos + V(0, 0.25, 0), Color3.fromRGB(150, 120, 80), M.WoodPlanks)
		Kit.box(props, "Wrapped", V(3.8, h, 3.8), pos + V(0, 0.5 + h / 2, 0), C.Cardboard, M.Cardboard)
		Kit.decor(props, "ShrinkWrap", V(3.95, h + 0.1, 3.95), pos + V(0, 0.5 + h / 2, 0), Color3.fromRGB(220, 220, 225), M.Glass, { transp = 0.7 })
	end
	pallet(V(X0 + 5.5 * UNIT_W, 0, AISLE_S - 3), 3.2)
	pallet(V(X0 + 8.4 * UNIT_W, 0, AISLE_N + 3), 2.4)
	-- flatbed carts
	for _, cp in { V(146, 0, -58.4), V(X0 + 6.5 * UNIT_W, 0, -46) } do
		Kit.box(props, "CartDeck", V(5, 0.3, 2.4), cp + V(0, 1, 0), Color3.fromRGB(46, 70, 110), M.Metal)
		Kit.decor(props, "CartHandle", V(0.15, 3, 2.4), cp + V(2.4, 2.5, 0), Color3.fromRGB(46, 70, 110), M.Metal)
		for _, x in { -2, 2 } do
			for _, z in { -1, 1 } do
				Kit.ball(props, "Caster", 0.7, cp + V(x, 0.35, z), C.NearBlack, M.Rubber, { decor = true })
			end
		end
		box(props, V(2, 1.4, 1.8), cp + V(-0.8, 1.15, 0), rng:NextNumber(-10, 10))
	end
	-- a forklift parked by the service bay
	local fl = CFrame.new(X_END - 6, 0, -46) * CFrame.Angles(0, math.rad(-90), 0)
	Kit.box(props, "ForkliftBody", V(3.4, 2.6, 5), fl * CFrame.new(0, 1.8, 0.5), C.Hazard, M.Metal)
	Kit.decor(props, "ForkliftCage", V(3.2, 3.4, 0.2), fl * CFrame.new(0, 4.8, -0.8), C.NearBlack, M.Metal)
	Kit.decor(props, "ForkliftRoof", V(3.4, 0.2, 3), fl * CFrame.new(0, 6.5, 0.6), C.NearBlack, M.Metal)
	Kit.decor(props, "Mast", V(2.6, 6, 0.4), fl * CFrame.new(0, 3.2, -2.3), C.NearBlack, M.Metal)
	for _, x in { -0.8, 0.8 } do
		Kit.decor(props, "Fork", V(0.3, 0.15, 3.2), fl * CFrame.new(x, 0.3, -4), C.Steel, M.Metal)
	end
	-- fire extinguisher cabinets on pillars (the one restrained red accent)
	for _, pos in { V(X0 + 3 * UNIT_W, 4, AISLE_N + 0.2), V(X0 + 6 * UNIT_W, 4, AISLE_S - 0.2) } do
		Kit.decor(props, "ExtCabinet", V(0.9, 1.8, 0.3), pos, Color3.fromRGB(140, 38, 32), M.Metal)
		Kit.decor(props, "ExtWindow", V(0.6, 0.9, 0.05), pos + V(0, 0.2, if pos.Z > -52 then -0.16 else 0.16), Color3.fromRGB(200, 200, 200), M.Glass, { transp = 0.4 })
	end
	-- CCTV at the entrance
	Kit.decor(props, "CCTV", V(0.8, 0.7, 1.6), CFrame.lookAt(V(129.5, 14.5, -45.5), V(160, 4, -52)), C.Ivory, M.SmoothPlastic)
	local led = Kit.ball(props, "CCTVLed", 0.15, V(129.3, 14.2, -45.4), C.Signal, M.Neon, { decor = true })
	Kit.tag(led, "SOLD_Pulse")
	-- aisle haze motes
	dust(props, V(MIDX, 9, -52), V(X_END - X0, 14, 18), 14)

	S.Parent = root
	return S
end
