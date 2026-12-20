-- Building shell: floors, walls, ceilings, trusses and openings for the hub.
-- Layout (studs): Hall x±64 z±64 · Lobby z 66..106 · Lounge x 66..112 z -8..52
-- Gallery x 66..112 z -64..-10 · Showroom x -112..-66 z -8..52. Floor top is y = 0.

return function(Kit, root: Instance)
	local C, M = Kit.C, Kit.M
	local V = Vector3.new
	local shell = Kit.model(nil, "Shell")

	local function portal(parent, axis, fixed, a, b, h, thick)
		-- bronze frame around an opening, proud of the wall on both sides
		local depth = thick + 0.8
		local w = 1.2
		if axis == "X" then
			Kit.box(parent, "PortalJamb", V(w, h + w, depth), V(a - w / 2, (h + w) / 2, fixed), C.DarkBronze, M.Metal)
			Kit.box(parent, "PortalJamb", V(w, h + w, depth), V(b + w / 2, (h + w) / 2, fixed), C.DarkBronze, M.Metal)
			Kit.box(parent, "PortalHead", V(b - a, w, depth), V((a + b) / 2, h + w / 2, fixed), C.DarkBronze, M.Metal)
		else
			Kit.box(parent, "PortalJamb", V(depth, h + w, w), V(fixed, (h + w) / 2, a - w / 2), C.DarkBronze, M.Metal)
			Kit.box(parent, "PortalJamb", V(depth, h + w, w), V(fixed, (h + w) / 2, b + w / 2), C.DarkBronze, M.Metal)
			Kit.box(parent, "PortalHead", V(depth, w, b - a), V(fixed, h + w / 2, (a + b) / 2), C.DarkBronze, M.Metal)
		end
	end

	---------------------------------------------------------------- HALL
	local hall = Kit.model(shell, "Hall")
	local H = 44
	Kit.box(hall, "Floor", V(132, 2, 132), V(0, -1, 0), C.Concrete, M.Concrete)
	-- polished inner field: slightly darker, faint sheen
	Kit.box(hall, "FloorField", V(120, 0.05, 120), V(0, 0.025, 0), Color3.fromRGB(44, 43, 43), M.Slate, { decor = true, collide = false, refl = 0.04 })
	Kit.wall(hall, "WallEast", "Z", 65, -66, 66, H, 2, Color3.fromRGB(62, 50, 45), M.Brick, { { -36, -20, 16 }, { 8, 28, 16 } })
	Kit.wall(hall, "WallWest", "Z", -65, -66, 66, H, 2, Color3.fromRGB(62, 50, 45), M.Brick, { { 8, 28, 16 } })
	Kit.wall(hall, "WallNorth", "X", -65, -66, 66, H, 2, Color3.fromRGB(62, 50, 45), M.Brick)
	Kit.wall(hall, "WallSouth", "X", 65, -66, 66, H, 2, Color3.fromRGB(62, 50, 45), M.Brick, { { -12, 12, 16 } })
	Kit.box(hall, "Ceiling", V(132, 2, 132), V(0, H + 1, 0), C.Charcoal, M.Concrete)
	portal(hall, "Z", 65, -36, -20, 16, 2)
	portal(hall, "Z", 65, 8, 28, 16, 2)
	portal(hall, "Z", -65, 8, 28, 16, 2)
	portal(hall, "X", 65, -12, 12, 16, 2)

	-- Wainscot: walnut panelling to 8 studs with a champagne cap rail, broken at openings.
	local wains = Kit.model(hall, "Wainscot")
	local function wainRun(axis, fixed, inward, from, to, openings)
		local cursor = from
		local function run(a, b)
			if b - a < 0.5 then
				return
			end
			local mid, len = (a + b) / 2, b - a
			if axis == "Z" then
				Kit.decor(wains, "Panel", V(0.4, 8, len), V(fixed + inward * 0.2, 4, mid), C.Walnut, M.WoodPlanks)
				Kit.decor(wains, "Rail", V(0.7, 0.35, len), V(fixed + inward * 0.35, 8.1, mid), C.Champagne, M.Metal)
				Kit.decor(wains, "Skirting", V(0.6, 0.6, len), V(fixed + inward * 0.3, 0.3, mid), C.NearBlack, M.SmoothPlastic)
			else
				Kit.decor(wains, "Panel", V(len, 8, 0.4), V(mid, 4, fixed + inward * 0.2), C.Walnut, M.WoodPlanks)
				Kit.decor(wains, "Rail", V(len, 0.35, 0.7), V(mid, 8.1, fixed + inward * 0.35), C.Champagne, M.Metal)
				Kit.decor(wains, "Skirting", V(len, 0.6, 0.6), V(mid, 0.3, fixed + inward * 0.3), C.NearBlack, M.SmoothPlastic)
			end
		end
		for _, o in openings do
			run(cursor, o[1] - 1.2)
			cursor = o[2] + 1.2
		end
		run(cursor, to)
	end
	wainRun("Z", 64, -1, -64, 64, { { -36, -20 }, { 8, 28 } })
	wainRun("Z", -64, 1, -64, 64, { { 8, 28 } })
	wainRun("X", 64, -1, -64, 64, { { -12, 12 } })

	-- Steel pilasters every 16 studs on the long walls; each carries a warm up/down wall washer.
	local pil = Kit.model(hall, "Pilasters")
	for z = -48, 48, 16 do
		for _, side in { -1, 1 } do
			local x = side * 63.4
			local skip = (side == 1 and ((z >= -38 and z <= -18) or (z >= 6 and z <= 30))) or (side == -1 and z >= 6 and z <= 30)
			if not skip then
				Kit.box(pil, "Pilaster", V(1.2, H, 2.2), V(x, H / 2, z), C.Steel, M.Metal, { shadow = false })
				local sconce = Kit.decor(pil, "Washer", V(0.8, 1.6, 1.4), V(x - side * 0.9, 14, z), C.DarkBronze, M.Metal)
				local glow = Kit.decor(pil, "WasherGlow", V(0.2, 1.2, 1), V(x - side * 1.35, 14, z), C.WarmLight, M.Neon)
				glow.Transparency = 0.2
				Kit.spot(sconce, Enum.NormalId.Top, C.WarmLight, 2.6, 30, 45)
				Kit.spot(sconce, Enum.NormalId.Bottom, C.WarmLight, 1.2, 16, 70)
			end
		end
	end

	-- Roof trusses (Warren pattern), one every 16 studs across the hall.
	local trusses = Kit.model(hall, "Trusses")
	local bottom, top = 37, 43
	for z = -56, 56, 16 do
		Kit.box(trusses, "Chord", V(128, 1, 1.2), V(0, bottom, z), C.Steel, M.Metal, { shadow = false, query = false })
		Kit.box(trusses, "Chord", V(128, 1, 1.2), V(0, top, z), C.Steel, M.Metal, { shadow = false, query = false })
		local step = 8
		for x = -64, 56, step do
			local a = V(x, bottom, z)
			local b = V(x + step, top, z)
			if (x / step) % 2 == 1 then
				a, b = V(x, top, z), V(x + step, bottom, z)
			end
			local len = (b - a).Magnitude
			Kit.decor(trusses, "Web", V(0.6, 0.6, len), CFrame.lookAt((a + b) / 2, b), C.Steel, M.Metal)
		end
	end
	-- Purlins running north-south tie the trusses together.
	for x = -48, 48, 24 do
		Kit.decor(trusses, "Purlin", V(0.8, 0.8, 128), V(x, top + 0.9, 0), C.Graphite, M.Metal)
	end

	---------------------------------------------------------------- LOBBY
	local lobby = Kit.model(shell, "Lobby")
	local LH = 30
	Kit.box(lobby, "Floor", V(68, 2, 42), V(0, -1, 87), Color3.fromRGB(66, 62, 58), M.Marble, { refl = 0.05 })
	Kit.wall(lobby, "WallEast", "Z", 33, 66, 108, LH, 2, Color3.fromRGB(42, 40, 39), M.Plaster)
	Kit.wall(lobby, "WallWest", "Z", -33, 66, 108, LH, 2, Color3.fromRGB(42, 40, 39), M.Plaster)
	Kit.wall(lobby, "WallSouth", "X", 107, -34, 34, LH, 2, Color3.fromRGB(42, 40, 39), M.Plaster, { { -8, 8, 14 } })
	Kit.box(lobby, "Ceiling", V(68, 2, 42), V(0, LH + 1, 87), C.Charcoal, M.Plaster)
	-- Recessed ceiling cove with warm uplight
	Kit.decor(lobby, "Cove", V(40, 0.6, 24), V(0, LH - 0.3, 87), C.NearBlack, M.SmoothPlastic)
	-- thin warm line around the recess edge; the light itself comes from a hidden panel
	for _, e in { { V(38, 0.2, 0.3), V(0, LH - 0.7, 75.9) }, { V(38, 0.2, 0.3), V(0, LH - 0.7, 98.1) }, { V(0.3, 0.2, 22), V(-18.9, LH - 0.7, 87) }, { V(0.3, 0.2, 22), V(18.9, LH - 0.7, 87) } } do
		Kit.decor(lobby, "CoveLine", e[1], e[2], C.WarmLight, M.Neon, { transp = 0.35 })
	end
	local coveGlow = Kit.decor(lobby, "CoveLight", V(36, 0.1, 20), V(0, LH - 0.7, 87), C.NearBlack, M.SmoothPlastic, { transp = 1 })
	Kit.surfaceLight(coveGlow, Enum.NormalId.Bottom, C.WarmLight, 2.4, 40, 85)
	portal(lobby, "X", 107, -8, 8, 14, 2)
	-- Street doors: glass with a cool exterior glow (the outside world at night).
	local doors = Kit.model(lobby, "StreetDoors")
	for i, x in { -4, 4 } do
		Kit.box(doors, "Glass", V(7.6, 13.6, 0.3), V(x, 6.8, 107), Color3.fromRGB(40, 52, 64), M.Glass, { transp = 0.35, refl = 0.15 })
		Kit.decor(doors, "Handle", V(0.3, 4, 0.6), V(x - (i == 1 and -3.2 or 3.2), 6, 106.6), C.Champagne, M.Metal)
	end
	Kit.decor(doors, "Mullion", V(0.5, 14, 0.6), V(0, 7, 107), C.DarkBronze, M.Metal)
	local street = Kit.decor(doors, "StreetGlow", V(16, 14, 0.2), V(0, 7, 110), Color3.fromRGB(26, 36, 52), M.SmoothPlastic)
	Kit.surfaceLight(street, Enum.NormalId.Front, Color3.fromRGB(150, 175, 220), 0.6, 18, 70)
	Kit.box(doors, "Vestibule", V(20, 16, 6), V(0, 8, 112), C.NearBlack, M.SmoothPlastic)

	---------------------------------------------------------------- SIDE ROOMS
	local RH = 24
	local function room(name, x0, x1, z0, z1, floorColor, floorMat, wallColor, wallMat)
		local m = Kit.model(shell, name)
		Kit.box(m, "Floor", V(x1 - x0 + 4, 2, z1 - z0 + 4), V((x0 + x1) / 2, -1, (z0 + z1) / 2), floorColor, floorMat)
		Kit.box(m, "Ceiling", V(x1 - x0 + 4, 2, z1 - z0 + 4), V((x0 + x1) / 2, RH + 1, (z0 + z1) / 2), C.Charcoal, M.Concrete)
		return m, wallColor, wallMat
	end

	-- Lounge
	local lounge, lwc, lwm = room("Lounge", 66, 112, -8, 52, Color3.fromRGB(92, 64, 44), M.WoodPlanks, Color3.fromRGB(60, 48, 40), M.Plaster)
	Kit.wall(lounge, "WallEast", "Z", 113, -10, 54, RH, 2, lwc, lwm)
	Kit.wall(lounge, "WallSouth", "X", 53, 66, 114, RH, 2, lwc, lwm)
	Kit.wall(lounge, "WallDivider", "X", -9, 66, 114, RH, 2, lwc, lwm)

	-- Expedition gallery
	local gallery, gwc, gwm = room("Gallery", 66, 112, -64, -10, Color3.fromRGB(52, 51, 50), M.Concrete, Color3.fromRGB(50, 44, 42), M.Brick)
	Kit.wall(gallery, "WallNorth", "X", -65, 66, 114, RH, 2, gwc, gwm)
	Kit.wall(gallery, "WallEast", "Z", 113, -66, -8, RH, 2, gwc, gwm, { { -56, -48, 12 }, { -41, -33, 12 }, { -26, -18, 12 } })
	portal(gallery, "Z", 113, -56, -48, 12, 2)
	portal(gallery, "Z", 113, -41, -33, 12, 2)
	portal(gallery, "Z", 113, -26, -18, 12, 2)

	-- Showroom
	local show, swc, swm = room("Showroom", -112, -66, -8, 52, Color3.fromRGB(26, 26, 28), M.Marble, Color3.fromRGB(34, 32, 33), M.Plaster)
	Kit.wall(show, "WallWest", "Z", -113, -10, 54, RH, 2, swc, swm)
	Kit.wall(show, "WallSouth", "X", 53, -114, -66, RH, 2, swc, swm)
	Kit.wall(show, "WallNorth", "X", -9, -114, -66, RH, 2, swc, swm)

	shell.Parent = root
	return shell
end
