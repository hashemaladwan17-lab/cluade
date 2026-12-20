-- Lobby: first impression. Spawn medallion facing the hall, the SOLD! crest over the hall
-- entrance, two service desks, walnut slat walls, planters and benches.

return function(Kit, root: Instance)
	local C, M, F = Kit.C, Kit.M, Kit.F
	local V = Vector3.new
	local lobby = Kit.model(nil, "Lobby")

	-- Spawn
	local spawnPos = V(0, 0, 94)
	local sp = Instance.new("SpawnLocation")
	sp.Name = "Spawn"
	sp.Anchored = true
	sp.Size = V(6, 0.2, 6)
	sp.CFrame = CFrame.lookAt(spawnPos + V(0, 0.1, 0), spawnPos + V(0, 0.1, -10))
	sp.Transparency = 1
	sp.CanCollide = false
	sp.CanQuery = false
	sp.CanTouch = true
	sp.Neutral = true
	sp.Duration = 0
	for _, d in sp:GetChildren() do
		d:Destroy()
	end
	sp.Parent = lobby
	Kit.cylY(lobby, "MedallionRing", 0.06, 11, spawnPos + V(0, 0.03, 0), C.Champagne, M.Metal, { decor = true })
	local disc = Kit.cylY(lobby, "Medallion", 0.07, 10.2, spawnPos + V(0, 0.04, 0), Color3.fromRGB(44, 41, 39), M.Marble, { decor = true, refl = 0.05 })
	local mtop = Kit.decor(lobby, "MedallionMark", V(6, 0.02, 6), spawnPos + V(0, 0.085, 0), C.NearBlack, M.SmoothPlastic, { transp = 1 })
	local mg = Kit.gui(mtop, Enum.NormalId.Top, 40, false)
	Kit.text(mg, { text = "S<font color=\"#C9AA6E\">!</font>", rich = true, font = F.Serif, color = C.Parchment, scaled = true, size = UDim2.fromScale(0.7, 0.7), pos = UDim2.fromScale(0.15, 0.15) })
	_ = disc

	-- Crest above the hall entrance (lobby side of the hall's south wall).
	local crestCf = CFrame.lookAt(V(0, 23, 66.35), V(0, 23, 80))
	Kit.decor(lobby, "CrestFrame", V(35, 10, 0.3), crestCf, C.DarkBronze, M.Metal)
	local crest = Kit.decor(lobby, "Crest", V(34, 9, 0.3), crestCf * CFrame.new(0, 0, -0.1), C.NearBlack, M.SmoothPlastic)
	local cg = Kit.gui(crest, Enum.NormalId.Front, 24, true)
	Kit.text(cg, { text = "SOLD<font color=\"#C9AA6E\">!</font>", rich = true, font = F.Serif, color = C.Ivory, textSize = 196, size = UDim2.new(1, 0, 0, 170), pos = UDim2.fromOffset(0, 0) })
	Kit.text(cg, { text = "A U C T I O N   H O U S E", font = F.Sans, color = C.Champagne, textSize = 26, size = UDim2.new(1, 0, 0, 30), pos = UDim2.fromOffset(0, 168) })
	-- warm grazing light on the crest
	local graze = Kit.decor(lobby, "CrestGraze", V(30, 0.4, 0.6), V(0, 17.6, 67), C.DarkBronze, M.Metal)
	Kit.spot(graze, Enum.NormalId.Top, C.WarmLight, 1.5, 14, 70)

	-- Service desks
	local function desk(side: number, title: string, sub: string)
		local x = side * 22
		local m = Kit.model(lobby, "Desk")
		local facing = CFrame.lookAt(V(x, 0, 86), V(0, 0, 86))
		Kit.box(m, "Body", V(14, 3.6, 3), facing * CFrame.new(0, 1.8, 0), C.Walnut, M.Wood)
		Kit.decor(m, "Top", V(14.6, 0.3, 3.6), facing * CFrame.new(0, 3.75, 0), C.Ivory, M.Marble)
		Kit.decor(m, "Kick", V(14.2, 0.5, 3.2), facing * CFrame.new(0, 0.25, 0.1), C.NearBlack, M.SmoothPlastic)
		Kit.decor(m, "Inlay", V(14.05, 0.15, 0.05), facing * CFrame.new(0, 3.2, -1.53), C.Champagne, M.Metal)
		local plate = Kit.decor(m, "Plaque", V(7, 1.6, 0.05), facing * CFrame.new(0, 2.1, -1.53), C.NearBlack, M.Metal)
		local g = Kit.gui(plate, Enum.NormalId.Front, 40, true)
		Kit.text(g, { text = title, font = F.SansBold, color = C.Ivory, textSize = 22, size = UDim2.new(1, 0, 0.55, 0) })
		Kit.text(g, { text = sub, font = F.Mono, color = C.Champagne, textSize = 14, size = UDim2.new(1, 0, 0.4, 0), pos = UDim2.fromScale(0, 0.55) })
		-- desk props: bidder paddles on registration, a brass bell and ledger on claims
		if side < 0 then
			-- five numbered paddles fanned out of a leather holder
			for i = 0, 4 do
				local pcf = facing * CFrame.new(-3.5, 4.3, 0.75 + i * 0.03) * CFrame.Angles(0, 0, math.rad(32 - i * 16))
				Kit.decor(m, "PaddleHandle", V(0.16, 1.3, 0.08), pcf * CFrame.new(0, 0.65, 0), C.Walnut, M.Wood)
				Kit.cylX(m, "Paddle", 0.06, 1.1, pcf * CFrame.new(0, 1.75, 0) * CFrame.Angles(0, math.rad(90), 0), C.Parchment, M.SmoothPlastic, { decor = true })
			end
			Kit.decor(m, "PaddleRack", V(3, 0.5, 0.6), facing * CFrame.new(-3.5, 4.15, 0.75), C.NearBlack, M.Leather)
		else
			local bp = facing * CFrame.new(3.5, 3.9, 0.4)
			Kit.cylY(m, "BellBase", 0.15, 0.9, bp * CFrame.new(0, 0.08, 0), C.Walnut, M.Wood, { decor = true })
			Kit.ball(m, "Bell", 0.75, (bp * CFrame.new(0, 0.35, 0)).Position, C.Champagne, M.Metal, { decor = true })
			Kit.decor(m, "Ledger", V(1.8, 0.25, 1.3), facing * CFrame.new(-2.5, 4.03, 0.5) * CFrame.Angles(0, math.rad(8), 0), Color3.fromRGB(70, 30, 30), M.Leather)
			Kit.decor(m, "LedgerPages", V(1.7, 0.2, 1.2), facing * CFrame.new(-2.5, 4.1, 0.5) * CFrame.Angles(0, math.rad(8), 0), C.Parchment, M.SmoothPlastic)
		end
		-- a green banker's lamp at each desk
		local lb = facing * CFrame.new(5.6, 3.9, 0.7)
		Kit.cylY(m, "LampBase", 0.2, 0.9, lb * CFrame.new(0, 0.1, 0), C.Champagne, M.Metal, { decor = true })
		Kit.decor(m, "LampStem", V(0.12, 1.1, 0.12), lb * CFrame.new(0, 0.7, 0), C.Champagne, M.Metal)
		local shade = Kit.cylX(m, "LampShade", 1.6, 0.6, lb * CFrame.new(0, 1.35, 0), Color3.fromRGB(30, 74, 52), M.Glass, { decor = true, transp = 0.1 })
		Kit.spot(shade, Enum.NormalId.Bottom, C.WarmLight, 1.2, 8, 90)
		-- walnut slat wall behind the desk
		local wx = side * 32.6
		for z = 72, 102, 1.25 do
			Kit.decor(m, "Slat", V(0.5, 16, 0.6), V(wx - side * 0.2, 8, z), C.Walnut, M.Wood)
		end
		local wash = Kit.decor(m, "SlatWash", V(0.4, 0.4, 30), V(wx - side * 1.2, 16.6, 87), C.NearBlack, M.Metal)
		Kit.surfaceLight(wash, Enum.NormalId.Bottom, C.WarmLight, 1.8, 18, 60)
		Kit.surfaceLight(wash, Enum.NormalId.Top, C.WarmLight, 0.8, 12, 60)
	end
	desk(-1, "BIDDER REGISTRATION", "PADDLES  ·  ACCOUNTS")
	desk(1, "COLLECTIONS & CLAIMS", "PICK-UP  ·  VALUATIONS")

	-- Planters with olive trees either side of the hall entrance
	local function tree(pos: Vector3)
		local m = Kit.model(lobby, "Planter")
		Kit.cylY(m, "Pot", 3.2, 4.2, pos + V(0, 1.6, 0), C.Graphite, M.Concrete)
		Kit.cylY(m, "Soil", 0.2, 3.8, pos + V(0, 3.15, 0), Color3.fromRGB(36, 28, 22), M.Ground, { decor = true })
		Kit.decor(m, "Trunk", V(0.5, 6, 0.5), CFrame.new(pos + V(0, 6, 0)) * CFrame.Angles(0, 0, math.rad(6)), Color3.fromRGB(70, 58, 44), M.Wood)
		for i, off in { V(0, 9.5, 0), V(1.3, 8.4, 0.6), V(-1.1, 8.7, -0.8), V(0.3, 10.6, 0.9) } do
			Kit.ball(m, "Leaves", 3.4 - i * 0.3, pos + off, Color3.fromRGB(78, 92, 62), M.Grass, { decor = true, shadow = true })
		end
	end
	tree(V(-14, 0, 70))
	tree(V(14, 0, 70))

	-- Benches
	for _, x in { -11, 11 } do
		local m = Kit.model(lobby, "Bench")
		Kit.box(m, "Frame", V(3, 0.4, 9), V(x, 1.2, 94), C.Walnut, M.Wood)
		for i = -1, 1 do
			Kit.decor(m, "Cushion", V(2.8, 0.6, 2.85), V(x, 1.7, 94 + i * 2.95), Color3.fromRGB(92, 60, 42), M.Leather)
		end
		for _, dz in { -4, 4 } do
			Kit.decor(m, "Leg", V(2.6, 1, 0.3), V(x, 0.5, 94 + dz), C.NearBlack, M.Metal)
		end
	end

	lobby.Parent = root
	return lobby
end
