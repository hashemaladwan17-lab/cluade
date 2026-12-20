-- Expedition Gallery (x 66..112, z -64..-10): where previews depart.
-- Three gates on the east wall (A open -> Storage Units; B Attic and C Shipwreck shuttered),
-- a departures board, floor lanes from the hall doorway to each gate, an inspection-kit wall.

return function(Kit, root: Instance)
	local C, M, F = Kit.C, Kit.M, Kit.F
	local V = Vector3.new
	local G = Kit.model(nil, "Gallery")

	local gates = {
		{ id = "A", z = -52, name = "STORAGE UNITS", place = "B-WING", open = true },
		{ id = "B", z = -37, name = "THE ATTIC", place = "ESTATE HOUSE", open = false },
		{ id = "C", z = -22, name = "SHIPWRECK", place = "THE DEEP", open = false },
	}

	for _, gate in gates do
		local m = Kit.model(G, "Gate" .. gate.id)
		m:SetAttribute("Location", gate.name)
		m:SetAttribute("Open", gate.open)
		Kit.tag(m, "SOLD_Gate")
		-- header sign above the opening
		local cf = CFrame.lookAt(V(111.6, 16, gate.z), V(90, 16, gate.z))
		Kit.decor(m, "SignFrame", V(12.6, 5, 0.3), cf * CFrame.new(0, 0, 0.15), C.DarkBronze, M.Metal)
		local sign = Kit.decor(m, "Sign", V(12, 4.4, 0.2), cf, C.NearBlack, M.SmoothPlastic)
		local g = Kit.gui(sign, Enum.NormalId.Front, 30, true, "GateSign")
		Kit.frame(g, { color = Color3.fromRGB(16, 15, 15) })
		local badge = Kit.frame(g, { size = UDim2.fromOffset(96, 96), pos = UDim2.fromOffset(18, 18), color = if gate.open then C.Champagne else C.Graphite, corner = 48 })
		Kit.text(badge, { text = gate.id, font = F.SansBold, textSize = 58, color = C.NearBlack })
		Kit.text(g, { text = gate.name, font = F.SansBold, textSize = 30, align = Enum.TextXAlignment.Left, size = UDim2.new(1, -140, 0, 48), pos = UDim2.fromOffset(132, 16) })
		Kit.text(g, { text = gate.place, font = F.Mono, textSize = 20, color = C.Parchment, align = Enum.TextXAlignment.Left, size = UDim2.new(1, -140, 0, 26), pos = UDim2.fromOffset(132, 64) })
		local status = Kit.text(g, { name = "Status", text = if gate.open then "OPEN FOR PREVIEW" else "ARRIVING SOON", font = F.Mono, textSize = 20, color = if gate.open then C.Champagne else C.Slate, align = Enum.TextXAlignment.Left, size = UDim2.new(1, -140, 0, 26), pos = UDim2.fromOffset(132, 92) })
		if gate.open then
			Kit.tag(g, "SOLD_Display")
			status:SetAttribute("Bind", "GateA")
		end
		-- gate lamp: warm when open, dark when shuttered
		local lamp = Kit.decor(m, "GateLamp", V(0.6, 0.6, 9), V(111.5, 13.3, gate.z), if gate.open then C.WarmLight else C.Graphite, if gate.open then M.Neon else M.Metal, { transp = if gate.open then 0.3 else 0 })
		if gate.open then
			Kit.spot(lamp, Enum.NormalId.Bottom, C.WarmLight, 2, 16, 80)
			Kit.tag(lamp, "SOLD_Pulse")
		else
			-- corrugated shutter filling the opening
			Kit.box(m, "Shutter", V(0.6, 12, 8), V(113, 6, gate.z), C.Galvanized, M.Metal)
			for y = 0.8, 11.4, 0.9 do
				Kit.decor(m, "Rib", V(0.25, 0.3, 8), V(112.6, y, gate.z), Color3.fromRGB(100, 102, 104), M.Metal)
			end
			Kit.decor(m, "Handle", V(0.4, 0.4, 2), V(112.5, 0.8, gate.z), C.NearBlack, M.Metal)
			local note = Kit.decor(m, "Notice", V(0.1, 2.2, 3.4), V(112.5, 5.5, gate.z), C.Ivory, M.SmoothPlastic)
			local ng = Kit.gui(note, Enum.NormalId.Left, 60, false)
			Kit.text(ng, { text = "NEW LOCATION", font = F.SansBold, textSize = 22, color = C.NearBlack, size = UDim2.new(1, 0, 0.4, 0), pos = UDim2.fromScale(0, 0.1) })
			Kit.text(ng, { text = "ARRIVING SOON", font = F.Mono, textSize = 18, color = C.Signal, size = UDim2.new(1, 0, 0.35, 0), pos = UDim2.fromScale(0, 0.5) })
		end
		-- floor lane from the hall doorway to the gate
		local from = V(67, 0.06, -28)
		local to = V(110, 0.06, gate.z)
		local len = (to - from).Magnitude
		Kit.decor(m, "Lane", V(0.5, 0.04, len), CFrame.lookAt((from + to) / 2, to), if gate.open then C.Champagne else C.Graphite, M.Metal, { transp = if gate.open then 0 else 0.3 })
		-- threshold plate
		Kit.decor(m, "Threshold", V(3, 0.06, 8), V(111.5, 0.03, gate.z), if gate.open then C.Champagne else C.Graphite, M.DiamondPlate)
	end

	-- Departures board on the north wall
	local bcf = CFrame.lookAt(V(89, 11, -63.7), V(89, 11, -40))
	Kit.decor(G, "BoardFrame", V(29, 11, 0.3), bcf * CFrame.new(0, 0, 0.2), C.DarkBronze, M.Metal)
	local board = Kit.decor(G, "Departures", V(28, 10, 0.3), bcf, C.NearBlack, M.SmoothPlastic)
	local dg = Kit.gui(board, Enum.NormalId.Front, 25, true, "Departures")
	Kit.tag(dg, "SOLD_Display")
	Kit.frame(dg, { color = Color3.fromRGB(14, 14, 15) })
	Kit.text(dg, { text = "Expeditions", font = F.Serif, textSize = 64, align = Enum.TextXAlignment.Left, size = UDim2.new(0.6, 0, 0, 70), pos = UDim2.fromOffset(30, 14) })
	for _, h in { { "GATE", 34 }, { "LOCATION", 104 }, { "STATUS", 380 } } do
		Kit.text(dg, { text = h[1], font = F.Mono, textSize = 18, color = C.Parchment, align = Enum.TextXAlignment.Left, size = UDim2.fromOffset(200, 24), pos = UDim2.fromOffset(h[2], 96) })
	end
	Kit.frame(dg, { size = UDim2.new(1, -60, 0, 2), pos = UDim2.fromOffset(30, 124), color = C.Champagne, transp = 0.5 })
	local rows = {
		{ "A", "STORAGE UNITS", "OPEN FOR PREVIEW", C.Champagne, "GateA" },
		{ "B", "THE ATTIC", "ARRIVING SOON", C.Slate },
		{ "C", "SHIPWRECK", "ARRIVING SOON", C.Slate },
	}
	for i, r in rows do
		local y = 138 + (i - 1) * 34
		Kit.text(dg, { text = r[1], font = F.SansBold, textSize = 26, color = r[4], align = Enum.TextXAlignment.Left, size = UDim2.fromOffset(60, 30), pos = UDim2.fromOffset(34, y) })
		Kit.text(dg, { text = r[2], font = F.Mono, textSize = 24, color = C.Ivory, align = Enum.TextXAlignment.Left, size = UDim2.fromOffset(300, 30), pos = UDim2.fromOffset(104, y) })
		local st = Kit.text(dg, { name = "Status" .. r[1], text = r[3], font = F.Mono, textSize = 22, color = r[4], align = Enum.TextXAlignment.Left, size = UDim2.fromOffset(300, 30), pos = UDim2.fromOffset(380, y) })
		if r[5] then
			st:SetAttribute("Bind", r[5])
		end
	end

	-- Inspection-kit wall (south side, against the lounge divider): what you'll use in Stage 2.
	local peg = Kit.model(G, "InspectionKit")
	local pcf = CFrame.lookAt(V(84, 6.5, -10.6), V(84, 6.5, -30))
	Kit.decor(peg, "Pegboard", V(16, 7, 0.3), pcf, Color3.fromRGB(96, 76, 56), M.WoodPlanks)
	Kit.decor(peg, "PegFrame", V(16.6, 7.6, 0.25), pcf * CFrame.new(0, 0, 0.15), C.NearBlack, M.Metal)
	-- flashlight
	Kit.cylX(peg, "Flashlight", 3, 0.6, pcf * CFrame.new(-5, 1, -0.5), C.NearBlack, M.Rubber, { decor = true })
	Kit.cylX(peg, "FlashHead", 0.8, 0.9, pcf * CFrame.new(-3.2, 1, -0.5), C.Steel, M.Metal, { decor = true })
	-- magnifier
	Kit.cylX(peg, "Lens", 0.15, 2, pcf * CFrame.new(0, 1.4, -0.4) * CFrame.Angles(0, math.rad(90), 0), C.Champagne, M.Metal, { decor = true })
	Kit.cylX(peg, "LensGlass", 0.17, 1.7, pcf * CFrame.new(0, 1.4, -0.4) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(180, 200, 210), M.Glass, { decor = true, transp = 0.4 })
	Kit.decor(peg, "LensHandle", V(0.3, 1.8, 0.3), pcf * CFrame.new(0, -0.5, -0.4), C.Walnut, M.Wood)
	-- UV lamp
	Kit.decor(peg, "UVBody", V(2.6, 0.7, 0.5), pcf * CFrame.new(4.6, 1, -0.45), C.NearBlack, M.SmoothPlastic)
	Kit.decor(peg, "UVTube", V(2.2, 0.25, 0.1), pcf * CFrame.new(4.6, 1, -0.73), Color3.fromRGB(130, 90, 255), M.Neon, { transp = 0.2 })
	local kg = Kit.decor(peg, "KitTitle", V(14, 1.4, 0.05), pcf * CFrame.new(0, -2.4, -0.2), C.NearBlack, M.SmoothPlastic, { transp = 1 })
	local kgg = Kit.gui(kg, Enum.NormalId.Front, 40, false)
	Kit.text(kgg, { text = "INSPECTION KIT  ·  TORCH  ·  LOUPE  ·  UV LAMP", font = F.Mono, textSize = 24, color = C.Ivory })
	local kl = Kit.decor(peg, "KitLight", V(14, 0.4, 0.8), pcf * CFrame.new(0, 4, -0.6), C.NearBlack, M.Metal)
	Kit.spot(kl, Enum.NormalId.Bottom, C.WarmLight, 0.8, 9, 70)

	-- Industrial cage lamps
	for _, pos in { V(78, 0, -50), V(78, 0, -26), V(98, 0, -50), V(98, 0, -26) } do
		Kit.decor(G, "Cable", V(0.1, 8, 0.1), V(pos.X, 20, pos.Z), C.NearBlack, M.Metal)
		local cage = Kit.cylY(G, "Cage", 1.6, 2.6, V(pos.X, 15.2, pos.Z), C.NearBlack, M.Metal, { decor = true })
		local bulb = Kit.ball(G, "Bulb", 0.9, V(pos.X, 14.3, pos.Z), C.WarmLight, M.Neon, { decor = true, transp = 0.45 })
		_ = cage
		Kit.point(bulb, C.WarmLight, 1.6, 26)
	end

	G.Parent = root
	return G
end
