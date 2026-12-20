-- The Lounge (x 66..112, z -8..52): warm, low and social. Bar on the east wall,
-- two sofa groups on a rug, a linear fireplace on the south wall, the Recent Sales board north.

return function(Kit, root: Instance)
	local C, M, F = Kit.C, Kit.M, Kit.F
	local V = Vector3.new
	local L = Kit.model(nil, "Lounge")
	local leather = Color3.fromRGB(104, 66, 44)
	local velvet = Color3.fromRGB(46, 52, 46)

	-- Rugs
	Kit.decor(L, "RugBorder", V(30.6, 0.05, 26.6), V(86, 0.025, 22), C.Parchment, M.Fabric)
	Kit.decor(L, "Rug", V(30, 0.06, 26), V(86, 0.035, 22), Color3.fromRGB(58, 38, 32), M.Fabric)

	local function sofa(cf: CFrame, len: number, color: Color3)
		local m = Kit.model(L, "Sofa")
		Kit.box(m, "Base", V(len, 1.4, 3), cf * CFrame.new(0, 0.9, 0), color, M.Fabric)
		Kit.decor(m, "Cushion", V(len - 1.4, 0.5, 2.4), cf * CFrame.new(0, 1.85, -0.2), color, M.Fabric)
		Kit.decor(m, "Back", V(len, 2.4, 0.9), cf * CFrame.new(0, 2.4, 1.05), color, M.Fabric)
		Kit.decor(m, "ArmL", V(0.8, 1.6, 3), cf * CFrame.new(-len / 2 + 0.4, 2, 0), color, M.Fabric)
		Kit.decor(m, "ArmR", V(0.8, 1.6, 3), cf * CFrame.new(len / 2 - 0.4, 2, 0), color, M.Fabric)
		Kit.decor(m, "Legs", V(len - 0.6, 0.2, 2.6), cf * CFrame.new(0, 0.1, 0), C.Champagne, M.Metal)
	end
	local function coffee(pos: Vector3)
		Kit.box(L, "CoffeeTable", V(6, 0.3, 3.4), pos + V(0, 1.4, 0), C.NearBlack, M.Marble)
		Kit.decor(L, "CoffeeBase", V(5, 1.25, 2.4), pos + V(0, 0.625, 0), C.DarkBronze, M.Metal)
		-- a small auction catalogue on the table
		Kit.decor(L, "Catalogue", V(1.4, 0.12, 1.9), CFrame.new(pos + V(1.2, 1.62, 0.2)) * CFrame.Angles(0, math.rad(18), 0), C.Ivory, M.SmoothPlastic)
	end
	local function group(center: Vector3, color: Color3)
		sofa(CFrame.lookAt(center + V(0, 0, 5.5), center), 9, color)
		sofa(CFrame.lookAt(center + V(0, 0, -5.5), center), 9, color)
		-- leather club chair at the end
		local cf = CFrame.lookAt(center + V(6.5, 0, 0), center)
		sofa(cf, 3.6, leather)
		coffee(center)
	end
	group(V(80, 0, 14), velvet)
	group(V(92, 0, 32), Color3.fromRGB(62, 46, 40))

	-- Floor lamps
	for _, pos in { V(74, 0, 6), V(100, 0, 40) } do
		Kit.cylY(L, "LampBase", 0.3, 1.6, pos + V(0, 0.15, 0), C.NearBlack, M.Metal)
		Kit.decor(L, "LampStem", V(0.18, 6, 0.18), pos + V(0, 3.2, 0), C.Champagne, M.Metal)
		local shade = Kit.cylY(L, "LampShade", 1.6, 2.4, pos + V(0, 6.6, 0), C.Ivory, M.Fabric, { decor = true })
		Kit.point(shade, C.WarmLight, 1.2, 14)
	end

	-- Bar along the east wall
	local bar = Kit.model(L, "Bar")
	local bx = 104
	Kit.box(bar, "Counter", V(3, 3.8, 34), V(bx, 1.9, 22), C.Walnut, M.Wood)
	Kit.decor(bar, "Top", V(3.8, 0.3, 34.8), V(bx - 0.3, 3.95, 22), C.Ivory, M.Marble)
	Kit.decor(bar, "FrontInlay", V(0.05, 0.2, 34), V(bx - 1.53, 3.3, 22), C.Champagne, M.Metal)
	Kit.decor(bar, "FootRail", V(0.3, 0.3, 33), V(bx - 2.1, 0.9, 22), C.Champagne, M.Metal)
	local under = Kit.decor(bar, "UnderGlow", V(0.1, 0.2, 33), V(bx - 1.6, 0.25, 22), C.AmberLight, M.Neon, { transp = 0.5 })
	_ = under
	for z = 8, 36, 4 do
		local s = V(bx - 3.6, 0, z)
		Kit.cylY(bar, "StoolBase", 0.2, 1.6, s + V(0, 0.1, 0), C.NearBlack, M.Metal)
		Kit.decor(bar, "StoolStem", V(0.25, 2.6, 0.25), s + V(0, 1.5, 0), C.Champagne, M.Metal)
		Kit.cylY(bar, "StoolSeat", 0.5, 1.8, s + V(0, 3, 0), leather, M.Leather)
	end
	-- back bar: dark panel, three lit shelves of bottles
	Kit.decor(bar, "BackPanel", V(0.4, 12, 30), V(111.8, 7, 22), Color3.fromRGB(26, 22, 20), M.Wood)
	local bottleColors = { Color3.fromRGB(120, 70, 30), Color3.fromRGB(46, 70, 44), Color3.fromRGB(150, 110, 60), Color3.fromRGB(70, 30, 30), Color3.fromRGB(190, 180, 160) }
	local rng = Random.new(7)
	for i, y in { 5, 8, 11 } do
		Kit.decor(bar, "Shelf", V(1.6, 0.2, 28), V(111, y, 22), C.DarkBronze, M.Metal)
		local strip = Kit.decor(bar, "ShelfGlow", V(0.1, 0.1, 27), V(110.3, y - 0.2, 22), C.AmberLight, M.Neon, { transp = 0.4 })
		Kit.surfaceLight(strip, Enum.NormalId.Top, C.AmberLight, 0.8, 4, 90)
		for z = 9.5, 34.5, 1.6 + (i % 2) * 0.4 do
			local h = rng:NextNumber(1.3, 2.1)
			local col = bottleColors[rng:NextInteger(1, #bottleColors)]
			Kit.cylY(bar, "Bottle", h, 0.55, V(111, y + 0.1 + h / 2, z), col, M.Glass, { decor = true, transp = 0.25 })
		end
	end
	-- globe pendants over the bar
	for z = 10, 34, 8 do
		Kit.decor(bar, "Cable", V(0.1, 12, 0.1), V(bx - 0.4, 18, z), C.NearBlack, M.Metal)
		local globe = Kit.ball(bar, "Globe", 1.6, V(bx - 0.4, 11.4, z), C.SoftLight, M.Neon, { decor = true, transp = 0.35 })
		Kit.point(globe, C.WarmLight, 1.4, 16)
	end

	-- Linear fireplace on the south wall
	local fire = Kit.model(L, "Fireplace")
	Kit.box(fire, "Surround", V(22, 7, 1.6), V(86, 3.5, 52), C.NearBlack, M.Basalt)
	Kit.decor(fire, "Firebox", V(16, 1.8, 0.4), V(86, 2.6, 51.15), Color3.fromRGB(12, 10, 10), M.SmoothPlastic)
	local flame = Kit.decor(fire, "Flame", V(15, 0.7, 0.2), V(86, 2.1, 50.9), C.AmberLight, M.Neon, { transp = 0.15 })
	Kit.tag(flame, "SOLD_Flicker")
	flame:SetAttribute("Style", "Fire")
	Kit.point(flame, C.AmberLight, 1.8, 18)
	Kit.decor(fire, "Mantel", V(22.4, 0.5, 2.2), V(86, 7.25, 51.7), C.Walnut, M.Wood)
	-- painting over the fireplace
	local art = Kit.decor(fire, "Painting", V(12, 7, 0.2), V(86, 13, 51.8), C.NearBlack, M.SmoothPlastic)
	Kit.decor(fire, "PaintingFrame", V(12.8, 7.8, 0.15), V(86, 13, 51.95), C.Champagne, M.Metal)
	local ag = Kit.gui(art, Enum.NormalId.Front, 20, false)
	local canvas = Kit.frame(ag, { color = Color3.new(1, 1, 1) })
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(40, 34, 30)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(150, 104, 60)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(196, 160, 110)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(30, 30, 34)),
	})
	g.Rotation = 100
	g.Parent = canvas
	local pic = Kit.decor(fire, "PictureLight", V(4, 0.3, 0.6), V(86, 17.2, 51.4), C.Champagne, M.Metal)
	Kit.spot(pic, Enum.NormalId.Bottom, C.WarmLight, 1.4, 9, 70)

	-- Recent Sales board on the north wall (filled by the server as lots sell)
	local boardCf = CFrame.lookAt(V(84, 10, -7.6), V(84, 10, 10))
	Kit.decor(L, "BoardFrame", V(25, 11, 0.3), boardCf * CFrame.new(0, 0, 0.2), C.DarkBronze, M.Metal)
	local board = Kit.decor(L, "SalesBoard", V(24, 10, 0.3), boardCf, C.NearBlack, M.SmoothPlastic)
	local sg = Kit.gui(board, Enum.NormalId.Front, 25, true, "SalesBoard")
	Kit.tag(sg, "SOLD_Display")
	Kit.frame(sg, { color = Color3.fromRGB(16, 15, 15) })
	Kit.text(sg, { text = "Recent Sales", font = F.Serif, textSize = 64, align = Enum.TextXAlignment.Left, size = UDim2.new(1, -60, 0, 70), pos = UDim2.fromOffset(30, 16) })
	Kit.text(sg, { text = "TODAY AT SOLD!", font = F.Mono, textSize = 18, color = C.Champagne, align = Enum.TextXAlignment.Right, size = UDim2.new(1, -60, 0, 70), pos = UDim2.fromOffset(30, 16) })
	Kit.frame(sg, { size = UDim2.new(1, -60, 0, 2), pos = UDim2.fromOffset(30, 92), color = C.Champagne, transp = 0.5 })
	local list = Kit.text(sg, { name = "Sales", text = "No lots sold yet today.\nThe first hammer falls soon.", font = F.Mono, textSize = 24, color = C.Parchment, align = Enum.TextXAlignment.Left, valign = Enum.TextYAlignment.Top, wrap = true, size = UDim2.new(1, -60, 1, -120), pos = UDim2.fromOffset(30, 108) })
	list:SetAttribute("Bind", "RecentSales")

	-- Drum pendants over the seating
	for _, pos in { V(80, 0, 14), V(92, 0, 32), V(78, 0, 40), V(96, 0, 6) } do
		Kit.decor(L, "Cable", V(0.1, 9, 0.1), V(pos.X, 19.5, pos.Z), C.NearBlack, M.Metal)
		local drum = Kit.cylY(L, "Drum", 1.8, 5, V(pos.X, 14.2, pos.Z), Color3.fromRGB(196, 180, 150), M.Fabric, { decor = true })
		Kit.spot(drum, Enum.NormalId.Bottom, C.WarmLight, 2.2, 24, 85)
		Kit.spot(drum, Enum.NormalId.Top, C.WarmLight, 0.6, 10, 80)
	end

	-- Corner planters
	for _, pos in { V(70, 0, -4), V(108, 0, -4), V(70, 0, 48) } do
		Kit.cylY(L, "Pot", 2.6, 3, pos + V(0, 1.3, 0), C.Graphite, M.Concrete)
		for i = 1, 3 do
			Kit.ball(L, "Leaves", 3 - i * 0.4, pos + V((i - 2) * 0.6, 3.4 + i * 0.9, (i % 2) * 0.5), Color3.fromRGB(66, 86, 56), M.Grass, { decor = true })
		end
	end

	L.Parent = root
	return L
end
