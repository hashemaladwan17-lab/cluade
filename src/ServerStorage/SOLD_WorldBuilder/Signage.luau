-- Wayfinding: a plaque over every doorway (both sides), hanging signs in the hall,
-- and a directory totem in the lobby. Same grammar everywhere: name in sans caps, detail in mono gold.

return function(Kit, root: Instance)
	local C, M, F = Kit.C, Kit.M, Kit.F
	local V = Vector3.new
	local S = Kit.model(nil, "Signage")

	local function plaque(pos: Vector3, facing: Vector3, title: string, sub: string, width: number?)
		local w = width or 16
		local cf = CFrame.lookAt(pos, pos + facing)
		Kit.decor(S, "PlaqueFrame", V(w + 0.4, 3, 0.15), cf * CFrame.new(0, 0, 0.1), C.Champagne, M.Metal)
		local p = Kit.decor(S, "Plaque", V(w, 2.6, 0.2), cf, C.NearBlack, M.SmoothPlastic)
		local g = Kit.gui(p, Enum.NormalId.Front, 30, true)
		Kit.text(g, { text = title, font = F.SansBold, textSize = 38, size = UDim2.new(1, 0, 0.58, 0), pos = UDim2.fromScale(0, 0.04) })
		Kit.text(g, { text = sub, font = F.Mono, textSize = 18, color = C.Champagne, size = UDim2.new(1, 0, 0.34, 0), pos = UDim2.fromScale(0, 0.6) })
	end

	-- hall side
	plaque(V(63.75, 19.6, 18), V(-1, 0, 0), "THE LOUNGE", "BAR  ·  RECENT SALES")
	plaque(V(63.75, 19.6, -28), V(-1, 0, 0), "EXPEDITIONS", "PREVIEW GATES  A  ·  B  ·  C")
	plaque(V(-63.75, 19.6, 18), V(1, 0, 0), "COLLECTORS' GALLERY", "THE HOUSE COLLECTION")
	plaque(V(0, 19.6, 63.75), V(0, 0, -1), "LOBBY", "REGISTRATION  ·  CLAIMS")
	-- room side
	plaque(V(66.25, 19.6, 18), V(1, 0, 0), "AUCTION FLOOR", "MAIN HALL")
	plaque(V(66.25, 19.6, -28), V(1, 0, 0), "AUCTION FLOOR", "MAIN HALL")
	plaque(V(-66.25, 19.6, 18), V(-1, 0, 0), "AUCTION FLOOR", "MAIN HALL")
	-- storage side of Gate A
	plaque(V(114.25, 15.4, -52), V(1, 0, 0), "AUCTION HOUSE", "BACK TO THE HALL", 10)

	-- Hanging signs in the hall, read from the entrance
	local function hanging(pos: Vector3, lines: { { string } })
		local cf = CFrame.lookAt(pos, pos + V(0, 0, 1))
		for _, x in { -6.5, 6.5 } do
			Kit.decor(S, "Rod", V(0.1, 37 - pos.Y - 2, 0.1), V(pos.X + x, (37 + pos.Y + 2) / 2, pos.Z), C.NearBlack, M.Metal)
		end
		local p = Kit.decor(S, "HangingSign", V(15, 4, 0.3), cf, C.NearBlack, M.SmoothPlastic)
		Kit.decor(S, "HangingEdge", V(15.2, 0.15, 0.35), cf * CFrame.new(0, -2, 0), C.Champagne, M.Metal)
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			local g = Kit.gui(p, face, 30, true)
			for i, line in lines do
				local right = line[2] == "R"
				if face == Enum.NormalId.Back then
					right = not right -- seen from the other side, directions flip
				end
				local y = (i - 1) * 0.5
				local label = if right then line[1] .. "   ›" else "‹   " .. line[1]
				Kit.text(g, { text = label, font = F.SansBold, textSize = 28, align = if right then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left, size = UDim2.new(1, -40, 0.5, 0), pos = UDim2.new(0, 20, y, 0) })
			end
		end
	end
	hanging(V(-40, 17, 40), { { "COLLECTORS' GALLERY", "L" }, { "THE HOUSE COLLECTION", "L" } })
	hanging(V(40, 17, 40), { { "THE LOUNGE", "R" }, { "EXPEDITIONS", "R" } })

	-- Lobby directory totem
	local tp = V(-9, 0, 80)
	local tcf = CFrame.lookAt(tp, V(0, 0, 96))
	Kit.box(S, "Totem", V(4, 9, 0.8), tcf * CFrame.new(0, 4.5, 0), C.Walnut, M.Wood)
	Kit.decor(S, "TotemBase", V(4.4, 0.4, 1.2), tcf * CFrame.new(0, 0.2, 0), C.NearBlack, M.Metal)
	local face = Kit.decor(S, "TotemFace", V(3.4, 7.6, 0.05), tcf * CFrame.new(0, 5, -0.42), C.NearBlack, M.SmoothPlastic)
	local g = Kit.gui(face, Enum.NormalId.Front, 50, true, "Directory")
	Kit.text(g, { text = "SOLD<font color=\"#C9AA6E\">!</font>", rich = true, font = F.Serif, textSize = 64, size = UDim2.new(1, 0, 0, 70), pos = UDim2.fromOffset(0, 14) })
	Kit.text(g, { text = "DIRECTORY", font = F.Mono, textSize = 18, color = C.Champagne, size = UDim2.new(1, 0, 0, 24), pos = UDim2.fromOffset(0, 84) })
	local entries = {
		{ "AHEAD", "Auction Floor" },
		{ "HALL, LEFT", "Collectors' Gallery" },
		{ "HALL, RIGHT", "The Lounge" },
		{ "HALL, FAR RIGHT", "Expeditions" },
		{ "GATE A", "Storage Units" },
	}
	for i, e in entries do
		local y = 130 + (i - 1) * 46
		Kit.text(g, { text = e[1], font = F.Mono, textSize = 14, color = C.Champagne, align = Enum.TextXAlignment.Left, size = UDim2.new(1, -36, 0, 18), pos = UDim2.fromOffset(18, y) })
		Kit.text(g, { text = e[2], font = F.Sans, textSize = 22, align = Enum.TextXAlignment.Left, size = UDim2.new(1, -36, 0, 26), pos = UDim2.fromOffset(18, y + 16) })
	end
	Kit.text(g, { text = "PREVIEWS OPEN BEFORE EVERY AUCTION", font = F.Mono, textSize = 11, color = C.Parchment, size = UDim2.new(1, 0, 0, 20), pos = UDim2.new(0, 0, 1, -30) })

	S.Parent = root
	return S
end
