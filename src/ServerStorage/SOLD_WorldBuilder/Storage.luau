-- Location A: Storage Units, B-Wing (x 114..238). Reached on foot through Gate A.
-- Loading corridor -> long aisle with 14 roll-up units (odd numbers north, even south).
-- Look: cool fluorescent strips overhead, a warm amber sconce beside every door, wet concrete, haze.
-- Only units with open doors get interiors: B-04 (shelving), B-07 (the featured lot, half open),
-- B-10 (workshop + dust sheets), B-11 (closed, light leaking under the door).

return function(Kit, root: Instance)
	local C, M, F = Kit.C, Kit.M, Kit.F
	local V = Vector3.new
	local S = Kit.model(nil, "Storage")
	local rng = Random.new(1962)

	local X0, UNIT_W, UNITS = 128, 14, 7
	local X_END = 238
	local AISLE_N, AISLE_S = -60, -44 -- aisle faces of the north / south unit fronts
	local AISLE_H, UNIT_H, DOOR_H = 16, 12, 9.5
	local doorColor = Color3.fromRGB(64, 52, 44)
	local ribColor = Color3.fromRGB(46, 38, 33)
	local frontColor = Color3.fromRGB(46, 45, 44)
	local galv = Color3.fromRGB(70, 71, 73)
	local concrete = Color3.fromRGB(42, 42, 43)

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
	-- wall sign
	local ws = Kit.decor(cor, "WingSign", V(8, 2.4, 0.1), CFrame.lookAt(V(120, 9, -57.9), V(120, 9, -40)), C.NearBlack, M.SmoothPlastic)
	local wg = Kit.gui(ws, Enum.NormalId.Front, 40, false)
	Kit.text(wg, { text = "B-WING  →", font = F.SansBold, textSize = 52, color = C.Ivory, size = UDim2.new(1, 0, 0.6, 0) })
	Kit.text(wg, { text = "UNITS B-01 — B-14", font = F.Mono, textSize = 22, color = C.Hazard, size = UDim2.new(1, 0, 0.35, 0), pos = UDim2.fromScale(0, 0.6) })

	---------------------------------------------------------------- FACILITY SHELL
	local shell = Kit.model(S, "Shell")
	Kit.box(shell, "Floor", V(114, 2, 54), V(183, -1, -52), concrete, M.Concrete, { refl = 0.1 })
	Kit.wall(shell, "WallWest", "Z", 127, -78, -26, AISLE_H, 2, Color3.fromRGB(54, 52, 50), M.Concrete, { { -58, -46, 12 } })
	Kit.wall(shell, "WallEast", "Z", 239, -78, -26, AISLE_H, 2, Color3.fromRGB(54, 52, 50), M.Concrete)
	Kit.wall(shell, "WallNorth", "X", -77, 126, 240, AISLE_H, 2, Color3.fromRGB(54, 52, 50), M.Concrete)
	Kit.wall(shell, "WallSouth", "X", -27, 126, 240, AISLE_H, 2, Color3.fromRGB(54, 52, 50), M.Concrete)
	Kit.box(shell, "AisleRoof", V(114, 1, 54), V(183, AISLE_H + 0.5, -52), Color3.fromRGB(30, 30, 31), M.Metal)
	-- unit roofs (interiors are 12 high)
	Kit.box(shell, "UnitRoofN", V(X_END - X0, 0.6, 16), V((X0 + X_END) / 2, UNIT_H + 0.3, -68), Color3.fromRGB(36, 36, 37), M.Metal)
	Kit.box(shell, "UnitRoofS", V(X_END - X0, 0.6, 16), V((X0 + X_END) / 2, UNIT_H + 0.3, -36), Color3.fromRGB(36, 36, 37), M.Metal)
	-- roll-up frame where the corridor meets the aisle
	Kit.cylX(shell, "DoorDrum", 12.4, 1.8, CFrame.new(127.6, 12.9, -52) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(70, 70, 72), M.Metal, { decor = true })
	for _, z in { -58.3, -45.7 } do
		Kit.decor(shell, "Track", V(0.6, 12, 0.6), V(127.6, 6, z), C.Hazard, M.Metal)
	end

	-- aisle floor details: centre seam, wet patches
	Kit.decor(shell, "Seam", V(X_END - X0, 0.02, 0.15), V((X0 + X_END) / 2, 0.01, -52), Color3.fromRGB(28, 28, 29), M.SmoothPlastic)
	for _ = 1, 9 do
		local x = rng:NextNumber(132, 232)
		local z = rng:NextNumber(-57, -47)
		local d = rng:NextNumber(2.5, 6)
		local p = Kit.cylY(shell, "Puddle", 0.02, d, V(x, 0.012, z), Color3.fromRGB(30, 30, 32), M.SmoothPlastic, { decor = true, refl = 0.22, transp = 0.45 })
		p.Size = V(0.02, d, d * rng:NextNumber(0.4, 0.8))
	end

	---------------------------------------------------------------- UNITS
	local units = Kit.model(S, "Units")
	local plan = {
		-- [number] = door state: "closed" | "open" | "half" | "crack"
		[4] = "open",
		[7] = "half",
		[10] = "open",
		[11] = "crack",
	}

	local function door(m: Model, x0: number, front: number, s: number, state: string)
		local cx = x0 + UNIT_W / 2
		local dz = front + s * 0.4
		local bottom = if state == "closed" then 0 elseif state == "crack" then 0.7 elseif state == "half" then 7 else DOOR_H
		local h = DOOR_H - bottom
		if h > 0.05 then
			Kit.box(m, "Door", V(10, h, 0.2), V(cx, bottom + h / 2, dz), doorColor, M.Metal, { shadow = true })
			local ribZ = front + s * 0.25
			local y = bottom + 0.45
			while y < DOOR_H - 0.2 do
				Kit.decor(m, "Rib", V(10, 0.22, 0.12), V(cx, y, ribZ), ribColor, M.Metal)
				y += 0.9
			end
			Kit.decor(m, "BottomBar", V(10, 0.35, 0.3), V(cx, bottom + 0.17, front + s * 0.2), Color3.fromRGB(36, 34, 32), M.Metal)
			Kit.decor(m, "Hasp", V(0.5, 0.7, 0.2), V(cx, bottom + 0.6, front + s * 0.05), C.Bronze, M.Metal)
			if state == "closed" then
				-- padlock
				Kit.decor(m, "Padlock", V(0.35, 0.42, 0.2), V(cx, bottom + 0.62, front - s * 0.12), Color3.fromRGB(112, 92, 52), M.Metal)
			end
		end
		if state ~= "closed" then
			-- rolled-up door drum tucked under the header
			Kit.cylX(m, "Drum", 10.2, 1.2, CFrame.new(cx, DOOR_H + 0.7, front + s * 0.9), Color3.fromRGB(62, 52, 44), M.Metal, { decor = true })
		end
	end

	local function sconce(m: Model, x: number, front: number, s: number)
		Kit.decor(m, "SconceBack", V(0.7, 2.8, 0.2), V(x, 6.5, front - s * 0.1), Color3.fromRGB(30, 28, 26), M.Metal)
		local bar = Kit.decor(m, "Sconce", V(0.22, 2.4, 0.18), V(x, 6.5, front - s * 0.25), Color3.fromRGB(255, 138, 58), M.Neon, { transp = 0.1 })
		Kit.point(bar, C.AmberLight, 2, 14)
	end

	local function plate(m: Model, cx: number, front: number, s: number, label: string)
		local pos = V(cx, 11, front - s * 0.06)
		local p = Kit.decor(m, "NumberPlate", V(3.4, 1.3, 0.08), CFrame.lookAt(pos, pos - V(0, 0, s)), Color3.fromRGB(24, 24, 24), M.Metal)
		local g = Kit.gui(p, Enum.NormalId.Front, 50, false)
		Kit.text(g, { text = label, font = Font.new(Font.fromEnum(Enum.Font.Oswald).Family, Enum.FontWeight.Bold), textSize = 48, color = Color3.fromRGB(226, 220, 206) })
	end

	local unitInfo = {}
	for side = 1, 2 do
		local s = if side == 1 then -1 else 1 -- -1: north units (interior toward -Z)
		local front = if side == 1 then AISLE_N else AISLE_S
		local back = front + s * 16
		-- partitions
		for k = 0, UNITS do
			local x = X0 + k * UNIT_W
			-- stops short of the front wall so it never z-fights the pillars
			Kit.box(units, "Partition", V(0.6, UNIT_H, 15.3), V(x, UNIT_H / 2, (front + s * 0.7 + back) / 2), galv, M.Metal)
		end
		-- front wall above the unit line up to the aisle roof
		Kit.box(units, "FrontUpper", V(X_END - X0, AISLE_H - DOOR_H, 0.6), V((X0 + X_END) / 2, DOOR_H + (AISLE_H - DOOR_H) / 2, front + s * 0.3), frontColor, M.Metal)
		-- the end bay (x 226..238) is a closed service room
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
			-- pillars either side of the door
			Kit.box(m, "Pillar", V(2, DOOR_H, 0.6), V(x0 + 1, DOOR_H / 2, front + s * 0.3), frontColor, M.Metal)
			Kit.box(m, "Pillar", V(2, DOOR_H, 0.6), V(x0 + UNIT_W - 1, DOOR_H / 2, front + s * 0.3), frontColor, M.Metal)
			Kit.decor(m, "Header", V(10.4, 0.5, 0.3), V(cx, DOOR_H + 0.25, front - s * 0.05), Color3.fromRGB(34, 33, 32), M.Metal)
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
	local function rack(parent, cf: CFrame, len: number)
		for _, x in { -len / 2, len / 2 } do
			for _, z in { -1, 1 } do
				Kit.decor(parent, "Upright", V(0.25, 9, 0.25), cf * CFrame.new(x, 4.5, z), Color3.fromRGB(46, 70, 110), M.Metal)
			end
		end
		for _, y in { 0.4, 3.2, 6, 8.8 } do
			Kit.box(parent, "Shelf", V(len + 0.3, 0.15, 2.2), cf * CFrame.new(0, y, 0), Color3.fromRGB(120, 92, 60), M.WoodPlanks, { shadow = false })
			Kit.decor(parent, "Beam", V(len + 0.3, 0.3, 0.12), cf * CFrame.new(0, y - 0.15, -1.1), C.Hazard, M.Metal)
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
	local function sheet(parent, size: Vector3, pos: Vector3, yaw: number)
		-- an object under a dust sheet: a soft block with draped skirts
		local cf = CFrame.new(pos + V(0, size.Y / 2, 0)) * CFrame.Angles(0, math.rad(yaw), 0)
		local cloth = Color3.fromRGB(196, 188, 170)
		local core = Kit.box(parent, "Sheet", size, cf, cloth, M.Fabric, { shadow = true })
		Kit.wedge(parent, "Drape", V(size.X + 0.1, size.Y * 0.35, 0.8), cf * CFrame.new(0, -size.Y * 0.325, -size.Z / 2 - 0.4) * CFrame.Angles(0, math.rad(180), 0), cloth, M.Fabric, { decor = true })
		Kit.wedge(parent, "Drape", V(size.X + 0.1, size.Y * 0.35, 0.8), cf * CFrame.new(0, -size.Y * 0.325, size.Z / 2 + 0.4), cloth, M.Fabric, { decor = true })
		return core
	end
	local function inspectable(inst: Instance, hint: string)
		Kit.tag(inst, "SOLD_Inspectable")
		inst:SetAttribute("Hint", hint)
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

	---------------------------------------------------------------- B-04: shelving and boxes (open)
	do
		local u = unitInfo[4]
		local m = Kit.model(u.model, "Contents")
		local s = u.s
		local backZ = u.back - s * 1.4
		rack(m, CFrame.new(u.cx, 0, backZ), 11)
		for _, y in { 0.48, 3.28, 6.08 } do
			local x = u.x0 + 1.6
			while x < u.x0 + 12.2 do
				local w = rng:NextNumber(1.2, 2.4)
				box(m, V(w, rng:NextNumber(1.2, 2.4), rng:NextNumber(1.4, 1.9)), V(x + w / 2, y + 0.08, backZ), rng:NextNumber(-6, 6))
				x += w + rng:NextNumber(0.15, 0.6)
			end
		end
		-- floor stack
		box(m, V(3, 2.4, 2.6), V(u.x0 + 3, 0, u.front + s * 5), 8)
		box(m, V(2.6, 2, 2.2), V(u.x0 + 3.2, 2.4, u.front + s * 5), -5)
		box(m, V(2, 1.6, 2), V(u.x0 + 3, 4.4, u.front + s * 5.1), 14)
		box(m, V(2.4, 1.4, 2), V(u.x0 + 6.4, 0, u.front + s * 4), 30)
		-- hand truck
		local ht = CFrame.new(u.x0 + 11, 0, u.front + s * 4) * CFrame.Angles(math.rad(-12), math.rad(20), 0)
		Kit.decor(m, "TruckFrame", V(1.6, 4.6, 0.2), ht * CFrame.new(0, 2.4, 0), C.Signal:Lerp(C.NearBlack, 0.4), M.Metal)
		Kit.decor(m, "TruckNose", V(1.6, 0.15, 1), ht * CFrame.new(0, 0.1, -0.5), C.Steel, M.Metal)
		for _, x in { -0.9, 0.9 } do
			Kit.cylX(m, "Wheel", 0.3, 1, ht * CFrame.new(x, 0.5, 0.3), C.NearBlack, M.Rubber, { decor = true })
		end
		bulb(m, V(u.cx, 9.5, u.front + s * 8), C.WarmLight, 1.2, 16)
	end

	---------------------------------------------------------------- B-07: THE FEATURED LOT (half open)
	do
		local u = unitInfo[7]
		local m = Kit.model(u.model, "Contents")
		u.model:SetAttribute("FeaturedLot", "LOT 001")
		local s = u.s
		local function at(dx: number, dz: number): Vector3
			return V(u.x0 + dx, 0, u.front + s * dz)
		end
		-- the steamer trunk (same piece that turns on the stage)
		local tp = at(7, 9)
		local trunk = Kit.model(m, "SteamerTrunk")
		Kit.box(trunk, "Body", V(6, 3, 3.4), tp + V(0, 1.5, 0), Color3.fromRGB(74, 50, 34), M.Wood, { shadow = true })
		Kit.cylX(trunk, "Lid", 6.1, 3.5, CFrame.new(tp + V(0, 3.1, 0)), Color3.fromRGB(66, 44, 30), M.Wood, { decor = true, shadow = true })
		for _, x in { -2.2, 2.2 } do
			Kit.decor(trunk, "Strap", V(0.5, 3.1, 3.55), tp + V(x, 1.6, 0), C.Leather, M.Leather)
		end
		Kit.decor(trunk, "Lock", V(0.9, 1.1, 0.3), tp + V(0, 2.6, -s * 1.82), C.Champagne, M.Metal)
		inspectable(trunk, "Heavy. Something shifts inside when tilted.")
		-- covered wardrobe / mirror (tall silhouette)
		local wardrobe = sheet(m, V(4, 8.5, 2.2), at(2.8, 13), 4)
		inspectable(wardrobe, "A tall frame under the sheet. Glass clinks when touched.")
		-- covered armchair
		local chairSheet = sheet(m, V(3.2, 3.4, 3), at(11.4, 12.4), -18)
		inspectable(chairSheet, "Carved legs poke out from under the cloth.")
		-- stacked crates with an old radio
		local crate = Kit.box(m, "Crate", V(3, 2.6, 2.6), CFrame.new(at(11.2, 4.5) + V(0, 1.3, 0)) * CFrame.Angles(0, math.rad(10), 0), Color3.fromRGB(120, 94, 64), M.WoodPlanks, { shadow = true })
		_ = crate
		local radio = Kit.model(m, "Radio")
		local rcf = CFrame.new(at(11.2, 4.5) + V(0, 3.45, 0)) * CFrame.Angles(0, math.rad(10 + (if s < 0 then 0 else 180)), 0)
		Kit.decor(radio, "Cabinet", V(2, 1.5, 1.1), rcf, Color3.fromRGB(96, 60, 36), M.Wood, { shadow = true })
		Kit.decor(radio, "Grille", V(1.1, 0.9, 0.05), rcf * CFrame.new(-0.3, 0.1, -0.56), Color3.fromRGB(170, 150, 110), M.Fabric)
		Kit.cylX(radio, "Dial", 0.1, 0.45, rcf * CFrame.new(0.6, 0.1, -0.57) * CFrame.Angles(0, math.rad(90), 0), C.Champagne, M.Metal, { decor = true })
		inspectable(radio, "Valve radio. The serial plate has been scratched off.")
		-- boxes and a rolled rug
		box(m, V(2.4, 2, 2), at(2.6, 5), -12)
		box(m, V(2, 1.6, 1.8), at(2.8, 5.2) + V(0, 2, 0), 8)
		Kit.cylX(m, "RolledRug", 7, 1.1, CFrame.new(at(7.5, 14.6) + V(0, 0.55, 0)), Color3.fromRGB(110, 40, 34), M.Fabric, { decor = true, shadow = true })
		-- a framed painting turned to face the wall
		local pcf = CFrame.new(at(13.1, 8) + V(0, 2.4, 0)) * CFrame.Angles(0, 0, math.rad(-8))
		local painting = Kit.decor(m, "PaintingBack", V(0.2, 4.4, 3.2), pcf, Color3.fromRGB(150, 120, 84), M.WoodPlanks, { shadow = true })
		inspectable(painting, "A canvas, face to the wall. The stretcher bars carry a gallery stamp.")
		-- light: bare bulb + a cold shaft from a ceiling vent
		bulb(m, V(u.x0 + 7, 8.6, u.front + s * 7), C.WarmLight, 1.5, 18, true)
		local vent = Kit.decor(m, "Vent", V(2, 0.2, 2), V(u.x0 + 4, UNIT_H - 0.1, u.front + s * 10), C.Steel, M.DiamondPlate)
		Kit.spot(vent, Enum.NormalId.Bottom, C.CoolLight, 1.4, 16, 40, true)
		dust(m, V(u.cx, 5, u.front + s * 8), V(12, 9, 14), 7)
		-- preview easel at the door
		local ep = V(u.x0 + 13.6, 0, u.front - s * 2.2)
		local ecf = CFrame.lookAt(ep, ep + V(-1, 0, -s)) -- angled toward players arriving from the corridor
		Kit.decor(m, "EaselLegL", V(0.15, 5, 0.15), ecf * CFrame.new(-1, 2.5, 0) * CFrame.Angles(0, 0, math.rad(-6)), C.NearBlack, M.Metal)
		Kit.decor(m, "EaselLegR", V(0.15, 5, 0.15), ecf * CFrame.new(1, 2.5, 0) * CFrame.Angles(0, 0, math.rad(6)), C.NearBlack, M.Metal)
		-- 3 x 3.8 studs at 80 px/stud = 240 x 304 px
		local board = Kit.decor(m, "PreviewBoard", V(3, 3.8, 0.1), ecf * CFrame.new(0, 3.7, -0.1) * CFrame.Angles(math.rad(-6), 0, 0), C.NearBlack, M.SmoothPlastic)
		local bg = Kit.gui(board, Enum.NormalId.Front, 80, false, "PreviewBoard")
		bg.LightInfluence = 0.4
		Kit.frame(bg, { color = Color3.fromRGB(18, 17, 17) })
		Kit.text(bg, { text = "LOT 001", font = F.Mono, textSize = 24, color = C.Champagne, size = UDim2.new(1, 0, 0, 30), pos = UDim2.fromOffset(0, 24) })
		Kit.text(bg, { text = "Unit B-07", font = F.Serif, textSize = 46, size = UDim2.new(1, 0, 0, 54), pos = UDim2.fromOffset(0, 58) })
		Kit.frame(bg, { size = UDim2.new(0.4, 0, 0, 2), pos = UDim2.new(0.3, 0, 0, 124), color = C.Champagne, transp = 0.4 })
		Kit.text(bg, { text = "PREVIEW", font = F.SansBold, textSize = 20, color = C.Ivory, size = UDim2.new(1, 0, 0, 26), pos = UDim2.fromOffset(0, 142) })
		Kit.text(bg, { text = "Look closely. Bid wisely.", font = F.Sans, textSize = 17, color = C.Parchment, size = UDim2.new(1, -20, 0, 24), pos = UDim2.fromOffset(10, 172) })
		Kit.text(bg, { text = "BIDDING ON THE\nAUCTION FLOOR", font = F.Mono, textSize = 15, color = C.Champagne, size = UDim2.new(1, 0, 0, 44), pos = UDim2.new(0, 0, 1, -70) })
		-- floor marking in front of the featured unit
		Kit.decor(m, "PreviewMark", V(10, 0.03, 0.4), V(u.cx, 0.02, u.front - s * 1.6), C.Champagne, M.Metal, { transp = 0.2 })
	end

	---------------------------------------------------------------- B-10: workshop and dust sheets (open)
	do
		local u = unitInfo[10]
		local m = Kit.model(u.model, "Contents")
		local s = u.s
		local function at(dx: number, dz: number): Vector3
			return V(u.x0 + dx, 0, u.front + s * dz)
		end
		-- workbench against the back wall
		local bz = u.back - s * 1.6
		Kit.box(m, "Bench", V(9, 0.4, 2.6), V(u.cx, 3.4, bz), Color3.fromRGB(116, 86, 56), M.WoodPlanks, { shadow = true })
		for _, x in { -4, 4 } do
			Kit.decor(m, "BenchLeg", V(0.4, 3.2, 2.2), V(u.cx + x, 1.6, bz), Color3.fromRGB(60, 60, 62), M.Metal)
		end
		local peg = Kit.decor(m, "Pegboard", V(9, 4, 0.2), V(u.cx, 6.6, u.back - s * 0.4), Color3.fromRGB(150, 118, 82), M.WoodPlanks)
		_ = peg
		-- tools on the pegboard
		Kit.decor(m, "Saw", V(3, 1, 0.08), V(u.cx - 2.6, 6.8, u.back - s * 0.55), C.Galvanized, M.Metal)
		Kit.decor(m, "Wrench", V(0.25, 2, 0.08), V(u.cx + 0.4, 6.6, u.back - s * 0.55), C.Steel, M.Metal)
		Kit.decor(m, "Hammer", V(0.2, 1.8, 0.08), V(u.cx + 1.2, 6.5, u.back - s * 0.55), C.Walnut, M.Wood)
		Kit.decor(m, "HammerHead", V(0.9, 0.35, 0.2), V(u.cx + 1.2, 7.4, u.back - s * 0.58), C.NearBlack, M.Metal)
		Kit.cylY(m, "Coil", 0.4, 1.6, CFrame.new(u.cx + 3, 6.8, u.back - s * 0.6) * CFrame.Angles(math.rad(90), 0, 0), Color3.fromRGB(150, 60, 40), M.Rubber, { decor = true })
		-- toolbox and a vice on the bench
		Kit.decor(m, "Toolbox", V(2.4, 1.2, 1.1), V(u.cx - 2.4, 4.2, bz), C.Signal:Lerp(C.NearBlack, 0.3), M.Metal, { shadow = true })
		Kit.decor(m, "Vice", V(1, 0.9, 1), V(u.cx + 3, 4.05, bz - s * 0.5), Color3.fromRGB(46, 70, 110), M.Metal)
		-- dust-sheeted furniture
		inspectable(sheet(m, V(3.2, 3.6, 3), at(3, 6), 20), "An upholstered chair. One leg is newer than the others.")
		inspectable(sheet(m, V(5, 3, 2.6), at(8, 4.5), -8), "A low cabinet. Two drawers, both locked.")
		-- grandfather clock (uncovered)
		local clock = Kit.model(m, "Clock")
		local cp = at(12.2, 11)
		Kit.box(clock, "Case", V(1.8, 7, 1.2), cp + V(0, 3.5, 0), Color3.fromRGB(70, 40, 26), M.Wood, { shadow = true })
		Kit.cylX(clock, "Face", 0.1, 1.3, CFrame.new(cp + V(0, 6, -s * 0.62)) * CFrame.Angles(0, math.rad(90), 0), C.Ivory, M.SmoothPlastic, { decor = true })
		Kit.decor(clock, "Pendulum", V(0.6, 0.6, 0.05), cp + V(0, 2.6, -s * 0.62), C.Champagne, M.Metal)
		inspectable(clock, "Stopped at 3:12. The pendulum is brass, the weights are missing.")
		-- paint cans
		for i = 0, 2 do
			Kit.cylY(m, "PaintCan", 1, 0.9, at(1.6 + i * 1, 13.6), Color3.fromRGB(150, 150, 146), M.Metal, { decor = true }).Position += V(0, 0.5, 0)
		end
		bulb(m, V(u.cx, 9.2, u.front + s * 9), C.WarmLight, 1.2, 16)
		dust(m, V(u.cx, 5, u.front + s * 8), V(12, 9, 14), 4)
	end

	---------------------------------------------------------------- B-11: light under the door
	do
		local u = unitInfo[11]
		local leak = Kit.decor(u.model, "Leak", V(10, 0.3, 1), V(u.cx, 0.15, u.front + u.s * 1.2), Color3.fromRGB(150, 190, 255), M.Neon, { transp = 0.6 })
		Kit.spot(leak, if u.s < 0 then Enum.NormalId.Back else Enum.NormalId.Front, Color3.fromRGB(150, 190, 255), 1.2, 8, 120)
		Kit.tag(leak, "SOLD_Pulse")
	end

	---------------------------------------------------------------- AISLE LIGHTING + ROOF STEEL
	local lights = Kit.model(S, "AisleLights")
	local k = 0
	for x = X0 + 7, X_END - 4, UNIT_W do
		k += 1
		Kit.decor(lights, "Beam", V(0.8, 1, 18), V(x - 7, AISLE_H - 0.5, -52), Color3.fromRGB(40, 40, 42), M.Metal)
		Kit.decor(lights, "Housing", V(1.2, 0.35, 7), V(x, AISLE_H - 0.6, -52), Color3.fromRGB(190, 192, 194), M.Metal)
		local tube = Kit.decor(lights, "Tube", V(0.5, 0.15, 6.6), V(x, AISLE_H - 0.85, -52), C.CoolLight, M.Neon, { transp = 0.05 })
		Kit.surfaceLight(tube, Enum.NormalId.Bottom, C.CoolLight, 0.9, 18, 110, k == 2)
		if k == 5 then
			Kit.tag(tube, "SOLD_Flicker")
			tube:SetAttribute("Style", "Fluorescent")
		end
	end

	---------------------------------------------------------------- END WALL: freight lift + stencil
	local endw = Kit.model(S, "EndWall")
	local ex = X_END - 0.05
	for _, z in { -54.6, -49.4 } do
		Kit.decor(endw, "LiftDoor", V(0.3, 9, 5), V(ex, 4.5, z), Color3.fromRGB(110, 112, 114), M.Metal)
	end
	Kit.decor(endw, "LiftFrame", V(0.2, 10, 11.2), V(ex + 0.05, 5, -52), C.Hazard, M.Metal)
	local st = Kit.decor(endw, "Stencil", V(0.1, 4.6, 14), CFrame.lookAt(V(ex - 0.2, 12.6, -52), V(0, 12.6, -52)), C.NearBlack, M.SmoothPlastic, { transp = 1 })
	local sg = Kit.gui(st, Enum.NormalId.Front, 20, false)
	Kit.text(sg, { text = "B-WING", font = Font.new(Font.fromEnum(Enum.Font.Oswald).Family, Enum.FontWeight.Bold), textSize = 84, color = Color3.fromRGB(214, 206, 190), transp = 0.15 })
	local lamp = Kit.decor(endw, "LiftLamp", V(0.3, 0.5, 2), V(ex - 0.2, 9.8, -52), C.Signal, M.Neon, { transp = 0.2 })
	Kit.tag(lamp, "SOLD_Pulse")

	---------------------------------------------------------------- AISLE PROPS
	local props = Kit.model(S, "Props")
	-- pallet with shrink-wrapped boxes
	local pp = V(222, 0, -47.6)
	Kit.box(props, "Pallet", V(4, 0.5, 4), pp + V(0, 0.25, 0), Color3.fromRGB(150, 120, 80), M.WoodPlanks)
	local wrap = Kit.box(props, "Wrapped", V(3.8, 3.2, 3.8), pp + V(0, 2.1, 0), C.Cardboard, M.Cardboard)
	Kit.decor(props, "ShrinkWrap", V(3.95, 3.3, 3.95), pp + V(0, 2.1, 0), Color3.fromRGB(220, 220, 225), M.Glass, { transp = 0.7 })
	_ = wrap
	-- flatbed cart
	local cp = V(146, 0, -57.4)
	Kit.box(props, "CartDeck", V(5, 0.3, 2.4), cp + V(0, 1, 0), Color3.fromRGB(46, 70, 110), M.Metal)
	Kit.decor(props, "CartHandle", V(0.15, 3, 2.4), cp + V(2.4, 2.5, 0), Color3.fromRGB(46, 70, 110), M.Metal)
	for _, x in { -2, 2 } do
		for _, z in { -1, 1 } do
			Kit.ball(props, "Caster", 0.7, cp + V(x, 0.35, z), C.NearBlack, M.Rubber, { decor = true })
		end
	end
	box(props, V(2, 1.4, 1.8), cp + V(-0.8, 1.15, 0), 6)
	-- fire extinguisher cabinets on two pillars (the one restrained red accent)
	for _, pos in { V(X0 + 3 * UNIT_W, 4, AISLE_N + 0.2), V(X0 + 5 * UNIT_W, 4, AISLE_S - 0.2) } do
		Kit.decor(props, "ExtCabinet", V(0.9, 1.8, 0.3), pos, Color3.fromRGB(140, 38, 32), M.Metal)
		Kit.decor(props, "ExtWindow", V(0.6, 0.9, 0.05), pos + V(0, 0.2, if pos.Z > -52 then -0.16 else 0.16), Color3.fromRGB(200, 200, 200), M.Glass, { transp = 0.4 })
	end
	-- CCTV at the entrance
	local cam = Kit.decor(props, "CCTV", V(0.8, 0.7, 1.6), CFrame.lookAt(V(129.5, 14.5, -45.5), V(150, 4, -52)), C.Ivory, M.SmoothPlastic)
	_ = cam
	local led = Kit.ball(props, "CCTVLed", 0.15, V(129.3, 14.2, -45.4), C.Signal, M.Neon, { decor = true })
	Kit.tag(led, "SOLD_Pulse")
	-- aisle haze motes
	dust(props, V(183, 8, -52), V(100, 12, 14), 10)

	S.Parent = root
	return S
end
