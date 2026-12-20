-- The auction floor: stage, turntable lot, lectern, display wall, bid podiums, seating, pendants.
-- Everything is arranged around the turntable at STAGE_CENTER so it reads from any seat.

return function(Kit, root: Instance)
	local C, M, F = Kit.C, Kit.M, Kit.F
	local V = Vector3.new
	local floor = Kit.model(nil, "AuctionFloor")
	local CENTER = V(0, 0, -42) -- turntable axis / seating arcs centre
	local STAGE_Y = 3

	---------------------------------------------------------------- STAGE
	local stage = Kit.model(floor, "Stage")
	Kit.box(stage, "Deck", V(72, STAGE_Y, 22), V(0, STAGE_Y / 2, -53), C.NearBlack, M.SmoothPlastic)
	Kit.decor(stage, "DeckTop", V(72, 0.15, 22), V(0, STAGE_Y + 0.075, -53), C.Walnut, M.WoodPlanks)
	Kit.decor(stage, "DeckEdge", V(72, 0.3, 0.3), V(0, STAGE_Y - 0.1, -42.1), C.Champagne, M.Metal)
	-- semicircular apron
	Kit.cylY(stage, "Apron", STAGE_Y - 0.3, 44, V(0, (STAGE_Y - 0.3) / 2, CENTER.Z), C.NearBlack, M.SmoothPlastic)
	Kit.cylY(stage, "ApronTrim", 0.2, 44.3, V(0, STAGE_Y - 0.2, CENTER.Z), C.Champagne, M.Metal, { decor = true, collide = true })
	Kit.cylY(stage, "ApronTop", 0.12, 43.6, V(0, STAGE_Y - 0.04, CENTER.Z), C.Walnut, M.WoodPlanks, { decor = true })
	local toe = Kit.cylY(stage, "ApronToeGlow", 0.25, 44.6, V(0, 0.15, CENTER.Z), C.WarmLight, M.Neon, { decor = true })
	toe.Transparency = 0.7
	-- side steps
	for _, side in { -1, 1 } do
		for i = 1, 3 do
			Kit.box(stage, "Step", V(8, i, 1.6), V(side * 30, i / 2, -42 + 0.8 + (3 - i) * 1.6), C.NearBlack, M.SmoothPlastic)
			Kit.decor(stage, "StepNose", V(8, 0.15, 0.2), V(side * 30, i - 0.05, -42 + 1.55 + (3 - i) * 1.6), C.Champagne, M.Metal)
		end
	end
	-- velvet drapes framing the display
	for _, side in { -1, 1 } do
		for i = 0, 3 do
			Kit.decor(stage, "Drape", V(1.4, 34, 1.2), V(side * (34 + i * 1.1), STAGE_Y + 17, -62.6 + (i % 2) * 0.5), Color3.fromRGB(30, 22, 22), M.Fabric)
		end
	end

	---------------------------------------------------------------- TURNTABLE + LOT
	local tt = Kit.model(stage, "Turntable")
	Kit.cylY(tt, "Plinth", 1.4, 13, V(0, STAGE_Y + 0.7, CENTER.Z - 2), C.NearBlack, M.Marble)
	Kit.cylY(tt, "PlinthRing", 0.18, 13.3, V(0, STAGE_Y + 1.35, CENTER.Z - 2), C.Champagne, M.Metal, { decor = true })
	local spin = Kit.model(tt, "Spinner")
	Kit.tag(spin, "SOLD_Spin")
	spin:SetAttribute("DegPerSec", 8)
	-- the client rotates this model about its pivot, so the pivot must sit on the turntable axis
	spin.WorldPivot = CFrame.new(0, STAGE_Y + 1.4, CENTER.Z - 2)
	local topY = STAGE_Y + 1.4
	Kit.cylY(spin, "Disc", 0.3, 11.5, V(0, topY + 0.15, CENTER.Z - 2), C.Ivory, M.Marble, { decor = true, collide = true, query = true })
	-- The featured lot: a locked steamer trunk.
	local lot = Kit.model(spin, "FeaturedLot")
	local tz = CENTER.Z - 2
	local by = topY + 0.3
	Kit.decor(lot, "Body", V(6, 3, 3.4), V(0, by + 1.5, tz), Color3.fromRGB(74, 50, 34), M.Wood, { shadow = true })
	Kit.decor(lot, "Lid", V(6.1, 0.9, 3.5), V(0, by + 3.4, tz), Color3.fromRGB(66, 44, 30), M.Wood, { shadow = true })
	Kit.cylX(lot, "LidCurve", 6.1, 3.5, CFrame.new(0, by + 3.85, tz), Color3.fromRGB(66, 44, 30), M.Wood, { decor = true })
	for _, x in { -2.2, 2.2 } do
		Kit.decor(lot, "Strap", V(0.5, 3.2, 3.55), V(x, by + 1.65, tz), C.Leather, M.Leather)
		Kit.cylX(lot, "StrapTop", 0.5, 3.65, CFrame.new(x, by + 3.85, tz), C.Leather, M.Leather, { decor = true })
	end
	for _, x in { -3, 3 } do
		for _, z in { -1.7, 1.7 } do
			Kit.decor(lot, "Corner", V(0.4, 0.6, 0.4), V(x, by + 0.3, tz + z), C.Bronze, M.Metal)
			Kit.decor(lot, "Corner", V(0.4, 0.6, 0.4), V(x, by + 3.1, tz + z), C.Bronze, M.Metal)
		end
	end
	Kit.decor(lot, "Band", V(6.15, 0.25, 3.55), V(0, by + 2.95, tz), C.Bronze, M.Metal)
	Kit.decor(lot, "Lock", V(0.9, 1.1, 0.3), V(0, by + 2.75, tz + 1.82), C.Champagne, M.Metal)
	Kit.decor(lot, "LockFace", V(0.9, 1.1, 0.3), V(0, by + 2.75, tz - 1.82), C.Champagne, M.Metal)
	local tag = Kit.decor(lot, "LotTag", V(0.9, 1.3, 0.05), CFrame.new(1.2, by + 2.2, tz + 1.86) * CFrame.Angles(0, 0, math.rad(12)), C.Parchment, M.SmoothPlastic)
	local tg = Kit.gui(tag, Enum.NormalId.Back, 60, false)
	Kit.text(tg, { text = "07", font = F.Mono, color = C.NearBlack, scaled = true, size = UDim2.fromScale(0.8, 0.5), pos = UDim2.fromScale(0.1, 0.25) })

	---------------------------------------------------------------- LECTERN
	local lect = Kit.model(stage, "Lectern")
	local lpos = V(15, STAGE_Y, -31)
	local lcf = CFrame.lookAt(lpos, V(4, STAGE_Y, 10))
	Kit.box(lect, "Body", V(4.2, 4.2, 2.6), lcf * CFrame.new(0, 2.1, 0), C.Walnut, M.Wood)
	Kit.decor(lect, "Plinth", V(4.6, 0.4, 3), lcf * CFrame.new(0, 0.2, 0), C.NearBlack, M.SmoothPlastic)
	Kit.decor(lect, "Desk", V(4.6, 0.3, 3), lcf * CFrame.new(0, 4.35, 0.2) * CFrame.Angles(math.rad(-12), 0, 0), C.NearBlack, M.Leather)
	local plate = Kit.decor(lect, "Crest", V(3, 1.4, 0.1), lcf * CFrame.new(0, 2.8, -1.36), C.NearBlack, M.Metal)
	local pg = Kit.gui(plate, Enum.NormalId.Front, 60, true)
	Kit.text(pg, { text = "SOLD<font color=\"#C9AA6E\">!</font>", rich = true, font = F.Serif, color = C.Ivory, scaled = true, size = UDim2.fromScale(0.9, 0.8), pos = UDim2.fromScale(0.05, 0.1) })
	Kit.decor(lect, "CrestFrame", V(3.2, 1.6, 0.05), lcf * CFrame.new(0, 2.8, -1.32), C.Champagne, M.Metal)
	-- gavel + block
	Kit.cylY(lect, "Block", 0.25, 1.1, lcf * CFrame.new(1.2, 4.62, 0.4), C.Walnut, M.Wood, { decor = true })
	Kit.cylX(lect, "GavelHead", 1.1, 0.5, lcf * CFrame.new(1.2, 4.95, 0.4) * CFrame.Angles(0, math.rad(90), 0), C.Walnut, M.Wood, { decor = true })
	Kit.cylX(lect, "GavelHandle", 1.6, 0.16, lcf * CFrame.new(0.4, 4.95, 0.4), C.Bronze, M.Wood, { decor = true })
	-- reading lamp
	Kit.decor(lect, "LampArm", V(0.12, 0.12, 1.4), lcf * CFrame.new(-1.4, 4.9, 0.3) * CFrame.Angles(math.rad(-30), 0, 0), C.Champagne, M.Metal)
	local lamp = Kit.decor(lect, "LampShade", V(0.9, 0.3, 0.5), lcf * CFrame.new(-1.4, 5.4, -0.1), Color3.fromRGB(40, 70, 50), M.Glass)
	Kit.spot(lamp, Enum.NormalId.Bottom, C.SoftLight, 1.2, 6, 80)

	---------------------------------------------------------------- DISPLAYS
	local displays = Kit.model(floor, "Displays")
	local function bind(label: TextLabel, key: string)
		label:SetAttribute("Bind", key)
		return label
	end

	-- Main display wall: 64 x 24 studs, rendered at 20 px/stud (1280 x 480 px).
	local mainPos = V(0, STAGE_Y + 18, -63.3)
	local mainCf = CFrame.lookAt(mainPos, mainPos + V(0, 0, 1))
	Kit.decor(displays, "MainBezel", V(66, 26, 0.6), mainCf * CFrame.new(0, 0, 0.4), C.DarkBronze, M.Metal)
	local screen = Kit.decor(displays, "MainScreen", V(64, 24, 0.4), mainCf, C.NearBlack, M.SmoothPlastic)
	Kit.surfaceLight(screen, Enum.NormalId.Front, Color3.fromRGB(255, 236, 210), 0.35, 26, 90)
	local g = Kit.gui(screen, Enum.NormalId.Front, 20, true, "AuctionDisplay")
	Kit.tag(g, "SOLD_Display")
	local bg = Kit.frame(g, { name = "Bg", color = C.NearBlack })
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(Color3.fromRGB(26, 24, 24), Color3.fromRGB(10, 10, 12))
	grad.Rotation = 90
	grad.Parent = bg
	-- top bar
	Kit.text(g, { text = "SOLD<font color=\"#C9AA6E\">!</font>  AUCTION HOUSE", rich = true, font = F.SansBold, textSize = 28, align = Enum.TextXAlignment.Left, size = UDim2.new(0.5, 0, 0, 40), pos = UDim2.fromOffset(48, 26), color = C.Ivory })
	local pill = Kit.frame(g, { name = "PhasePill", size = UDim2.fromOffset(260, 44), pos = UDim2.new(1, -48, 0, 24), anchor = Vector2.new(1, 0), color = C.Signal, corner = 22, z = 2 })
	bind(Kit.text(pill, { name = "Phase", text = "PREVIEW OPEN", font = F.SansBold, textSize = 22, color = C.Ivory, z = 3 }), "Phase")
	Kit.frame(g, { name = "Rule", size = UDim2.new(1, -96, 0, 2), pos = UDim2.fromOffset(48, 86), color = C.Champagne, transp = 0.5 })
	-- left: lot
	bind(Kit.text(g, { name = "LotMeta", text = "LOT 001  ·  STORAGE UNITS  ·  UNIT 07", font = F.Mono, textSize = 26, color = C.Champagne, align = Enum.TextXAlignment.Left, size = UDim2.new(0.62, 0, 0, 34), pos = UDim2.fromOffset(48, 116) }), "LotMeta")
	bind(Kit.text(g, { name = "LotTitle", text = "The Locked Steamer Trunk", font = F.Serif, textSize = 92, color = C.Ivory, align = Enum.TextXAlignment.Left, valign = Enum.TextYAlignment.Top, wrap = true, size = UDim2.new(0.6, 0, 0, 200), pos = UDim2.fromOffset(46, 158) }), "LotTitle")
	bind(Kit.text(g, { name = "LotBlurb", text = "Sealed since 1962. Contents unknown. Inspect it in the B-Wing before bidding opens.", font = F.SansLight, textSize = 26, color = C.Parchment, align = Enum.TextXAlignment.Left, valign = Enum.TextYAlignment.Top, wrap = true, size = UDim2.new(0.56, 0, 0, 70), pos = UDim2.fromOffset(48, 372) }), "LotBlurb")
	-- right: bid panel
	local panel = Kit.frame(g, { name = "BidPanel", size = UDim2.fromOffset(420, 330), pos = UDim2.new(1, -48, 0, 112), anchor = Vector2.new(1, 0), color = Color3.fromRGB(22, 21, 21), corner = 18, stroke = C.Champagne, strokeTransp = 0.6, z = 2 })
	bind(Kit.text(panel, { name = "BidLabel", text = "OPENING BID", font = F.Mono, textSize = 22, color = C.Parchment, align = Enum.TextXAlignment.Left, size = UDim2.new(1, -48, 0, 28), pos = UDim2.fromOffset(24, 20), z = 3 }), "BidLabel")
	bind(Kit.text(panel, { name = "Bid", text = "$1,200", font = F.SansBold, textSize = 84, color = C.Ivory, align = Enum.TextXAlignment.Left, size = UDim2.new(1, -48, 0, 96), pos = UDim2.fromOffset(22, 48), z = 3 }), "Bid")
	bind(Kit.text(panel, { name = "Bidder", text = "No bids yet", font = F.Sans, textSize = 26, color = C.Champagne, align = Enum.TextXAlignment.Left, size = UDim2.new(1, -48, 0, 32), pos = UDim2.fromOffset(24, 146), z = 3 }), "Bidder")
	Kit.frame(panel, { name = "Rule", size = UDim2.new(1, -48, 0, 2), pos = UDim2.fromOffset(24, 196), color = C.Champagne, transp = 0.7, z = 3 })
	bind(Kit.text(panel, { name = "CountLabel", text = "BIDDING OPENS IN", font = F.Mono, textSize = 22, color = C.Parchment, align = Enum.TextXAlignment.Left, size = UDim2.new(1, -48, 0, 28), pos = UDim2.fromOffset(24, 214), z = 3 }), "CountLabel")
	bind(Kit.text(panel, { name = "Countdown", text = "01:30", font = F.Mono, textSize = 70, color = C.Ivory, align = Enum.TextXAlignment.Left, size = UDim2.new(1, -48, 0, 72), pos = UDim2.fromOffset(20, 244), z = 3 }), "Countdown")

	-- Side screens, angled to the audience: phase + countdown, readable from the back rows.
	for _, side in { -1, 1 } do
		local pos = V(side * 46, STAGE_Y + 16, -58)
		local cf = CFrame.lookAt(pos, V(0, pos.Y, 24))
		Kit.decor(displays, "SideBezel", V(15, 23, 0.6), cf * CFrame.new(0, 0, 0.4), C.DarkBronze, M.Metal)
		Kit.decor(displays, "SideMount", V(1, 6, 1), cf * CFrame.new(0, -13, 0.6), C.Steel, M.Metal)
		Kit.box(displays, "SidePedestal", V(4, STAGE_Y + 2.5, 3), V(pos.X, (STAGE_Y + 2.5) / 2, pos.Z + 0.6), C.NearBlack, M.SmoothPlastic)
		local s = Kit.decor(displays, "SideScreen", V(14, 22, 0.4), cf, C.NearBlack, M.SmoothPlastic)
		local sg = Kit.gui(s, Enum.NormalId.Front, 20, true, "AuctionDisplay")
		Kit.tag(sg, "SOLD_Display")
		Kit.frame(sg, { name = "Bg", color = Color3.fromRGB(16, 15, 16) })
		Kit.text(sg, { text = "SOLD<font color=\"#C9AA6E\">!</font>", rich = true, font = F.Serif, textSize = 64, size = UDim2.new(1, 0, 0, 80), pos = UDim2.fromOffset(0, 24) })
		local sp = Kit.frame(sg, { name = "PhasePill", size = UDim2.fromOffset(220, 40), pos = UDim2.new(0.5, 0, 0, 118), anchor = Vector2.new(0.5, 0), color = C.Signal, corner = 20, z = 2 })
		bind(Kit.text(sp, { name = "Phase", text = "PREVIEW OPEN", font = F.SansBold, textSize = 20, z = 3 }), "Phase")
		bind(Kit.text(sg, { name = "CountLabel", text = "BIDDING OPENS IN", font = F.Mono, textSize = 20, color = C.Parchment, size = UDim2.new(1, 0, 0, 28), pos = UDim2.fromOffset(0, 190) }), "CountLabel")
		bind(Kit.text(sg, { name = "Countdown", text = "01:30", font = F.Mono, textSize = 76, size = UDim2.new(1, 0, 0, 84), pos = UDim2.fromOffset(0, 220) }), "Countdown")
		Kit.frame(sg, { name = "Rule", size = UDim2.new(0.7, 0, 0, 2), pos = UDim2.new(0.15, 0, 0, 320), color = C.Champagne, transp = 0.6 })
		bind(Kit.text(sg, { name = "BidLabel", text = "OPENING BID", font = F.Mono, textSize = 20, color = C.Parchment, size = UDim2.new(1, 0, 0, 28), pos = UDim2.fromOffset(0, 340) }), "BidLabel")
		bind(Kit.text(sg, { name = "Bid", text = "$1,200", font = F.SansBold, textSize = 52, size = UDim2.new(1, 0, 0, 60), pos = UDim2.fromOffset(0, 370) }), "Bid")
	end

	---------------------------------------------------------------- STAGE LIGHTING RIG
	local rig = Kit.model(floor, "StageRig")
	local rigY, rigZ = 31, -30
	Kit.decor(rig, "Bar", V(64, 0.8, 0.8), V(0, rigY, rigZ), C.Steel, M.Metal)
	for _, x in { -24, 24 } do
		Kit.decor(rig, "Drop", V(0.4, 6, 0.4), V(x, rigY + 3, rigZ), C.Steel, M.Metal)
	end
	local function can(x: number, target: Vector3, brightness: number, angle: number, range: number, shadows: boolean)
		local pos = V(x, rigY - 1, rigZ)
		local body = Kit.decor(rig, "Can", V(1.3, 1.3, 2.4), CFrame.lookAt(pos, target), C.NearBlack, M.Metal)
		Kit.decor(rig, "Lens", V(1, 1, 0.1), CFrame.lookAt(pos, target) * CFrame.new(0, 0, -1.25), C.SoftLight, M.Neon, { transp = 0.3 })
		Kit.spot(body, Enum.NormalId.Front, C.SoftLight, brightness, range, angle, shadows)
	end
	local lotTarget = V(0, STAGE_Y + 2.5, CENTER.Z - 2)
	can(0, lotTarget, 10, 18, 45, true)
	can(-10, lotTarget, 3.5, 26, 45, false)
	can(10, lotTarget, 3.5, 26, 45, false)
	-- low rim light from behind the turntable so the lot's silhouette separates from the screen
	local rim = Kit.decor(rig, "RimLight", V(1, 0.6, 1), V(0, STAGE_Y + 0.4, CENTER.Z - 10), C.NearBlack, M.Metal)
	Kit.spot(rim, Enum.NormalId.Back, C.WarmLight, 2.2, 14, 50)
	can(20, V(15, STAGE_Y + 4, -31), 3, 26, 40, false)
	can(-22, V(-12, STAGE_Y, -48), 1.2, 60, 45, false)

	---------------------------------------------------------------- THE RING (bidding area)
	local ring = Kit.model(floor, "BiddingRing")
	Kit.cylY(ring, "Carpet", 0.06, 68, V(0, 0.03, CENTER.Z), Color3.fromRGB(34, 30, 30), M.Carpet, { decor = true })
	Kit.cylY(ring, "CarpetEdge", 0.05, 69, V(0, 0.025, CENTER.Z), C.Champagne, M.Metal, { decor = true })
	for i, deg in { -48, -36, -24, -12, 12, 24, 36, 48 } do
		local p, look = Kit.onArc(CENTER, 30, deg)
		local pod = Kit.model(ring, string.format("BidPodium%02d", i))
		pod:SetAttribute("Index", i)
		Kit.tag(pod, "SOLD_BidPodium")
		local base = look * CFrame.new(0, 0, 0)
		Kit.box(pod, "Body", V(2.6, 3.4, 1.8), base * CFrame.new(0, 1.7, 0), C.Walnut, M.Wood)
		Kit.decor(pod, "Top", V(2.9, 0.2, 2.1), base * CFrame.new(0, 3.5, 0), C.NearBlack, M.Leather)
		Kit.decor(pod, "Kick", V(2.8, 0.4, 2), base * CFrame.new(0, 0.2, 0), C.NearBlack, M.SmoothPlastic)
		local light = Kit.decor(pod, "BidLight", V(2.7, 0.18, 0.18), base * CFrame.new(0, 3.3, -1), C.Champagne, M.Neon, { transp = 0.35 })
		light:SetAttribute("Index", i)
		Kit.tag(light, "SOLD_BidLight")
		local numPlate = Kit.decor(pod, "Number", V(1.6, 1.1, 0.05), base * CFrame.new(0, 2.2, -0.93), C.NearBlack, M.Metal)
		local ng = Kit.gui(numPlate, Enum.NormalId.Front, 50, true)
		Kit.text(ng, { text = string.format("%02d", i), font = F.Mono, color = C.Champagne, scaled = true, size = UDim2.fromScale(0.8, 0.7), pos = UDim2.fromScale(0.1, 0.15) })
		-- where the bidder stands
		local spot = Kit.decor(pod, "StandMark", V(3, 0.04, 3), base * CFrame.new(0, 0.07, 3), C.Champagne, M.Metal, { transp = 0.75 })
		spot.Name = "StandMark"
	end

	---------------------------------------------------------------- SEATING
	local seats = Kit.model(floor, "Seating")
	local leather = Color3.fromRGB(110, 72, 48)
	local frame = Color3.fromRGB(28, 28, 30)
	local function chair(cf: CFrame)
		local m = Kit.model(seats, "Chair")
		Kit.box(m, "Seat", V(2.4, 0.5, 2.2), cf * CFrame.new(0, 1.7, 0), leather, M.Leather, { shadow = false })
		Kit.decor(m, "Back", V(2.4, 2.4, 0.4), cf * CFrame.new(0, 3.1, 1.1) * CFrame.Angles(math.rad(-8), 0, 0), leather, M.Leather)
		Kit.decor(m, "Frame", V(2.2, 1.45, 1.8), cf * CFrame.new(0, 0.72, 0.1), frame, M.Metal)
		Kit.decor(m, "Rail", V(2.5, 0.15, 0.15), cf * CFrame.new(0, 4.3, 1.3), C.Champagne, M.Metal)
	end
	local seatCount = 0
	for row = 0, 5 do
		local r = 40 + row * 5
		local stepDeg = math.deg(3.3 / r)
		local span = 36
		local deg = -span
		while deg <= span do
			local p, look = Kit.onArc(CENTER, r, deg)
			local x = p.X
			-- centre aisle and two radial aisles
			local aisle = math.abs(x) < 3.2 or math.abs(math.abs(deg) - 21) * math.pi / 180 * r < 2.2
			if not aisle then
				chair(look)
				seatCount += 1
			end
			deg += stepDeg
		end
	end
	seats:SetAttribute("SeatCount", seatCount)

	-- Standing gallery rail behind the last row.
	local rail = Kit.model(floor, "StandingRail")
	local rr = 74
	local prev: Vector3? = nil
	for deg = -40, 40, 5 do
		local p = Kit.onArc(CENTER, rr, deg)
		if math.abs(p.X) > 4 then
			Kit.cylY(rail, "Post", 3.6, 0.3, V(p.X, 1.8, p.Z), C.Champagne, M.Metal, { decor = true, collide = true })
		end
		if prev and math.abs(p.X) > 4 and math.abs(prev.X) > 4 and math.sign(p.X) == math.sign(prev.X) then
			local a, b = V(prev.X, 3.6, prev.Z), V(p.X, 3.6, p.Z)
			Kit.box(rail, "Rail", V(0.35, 0.35, (b - a).Magnitude + 0.3), CFrame.lookAt((a + b) / 2, b), C.Champagne, M.Metal, { shadow = false })
		end
		prev = p
	end
	-- cocktail tables in the standing gallery
	for _, pos in { V(-40, 0, 44), V(-22, 0, 50), V(22, 0, 50), V(40, 0, 44), V(-50, 0, 30), V(50, 0, 30) } do
		local t = Kit.model(rail, "HighTable")
		Kit.cylY(t, "Base", 0.3, 2.4, pos + V(0, 0.15, 0), C.NearBlack, M.Metal)
		Kit.cylY(t, "Stem", 3.6, 0.35, pos + V(0, 2, 0), C.Champagne, M.Metal, { decor = true, collide = true })
		Kit.cylY(t, "Top", 0.2, 3, pos + V(0, 3.9, 0), C.NearBlack, M.Marble)
	end

	---------------------------------------------------------------- GOLD WAYFINDING INLAY (lobby -> ring)
	local inlay = Kit.model(floor, "Inlay")
	for _, x in { -3.2, 3.2 } do
		Kit.decor(inlay, "Line", V(0.35, 0.04, 70), V(x, 0.07, 30), C.Champagne, M.Metal)
	end
	Kit.decor(inlay, "Runner", V(6, 0.05, 70), V(0, 0.06, 30), Color3.fromRGB(28, 24, 24), M.Carpet)

	---------------------------------------------------------------- PENDANTS
	local pend = Kit.model(floor, "Pendants")
	for _, z in { -8, 24, 52 } do
		for _, x in { -42, -16, 16, 42 } do
			-- the row nearest the stage keeps only the outer lamps so sightlines to the display stay clear
			if z == -8 and math.abs(x) < 20 then
				continue
			end
			local y = 25
			Kit.decor(pend, "Cable", V(0.12, 37 - y, 0.12), V(x, (37 + y) / 2, z), C.NearBlack, M.Metal)
			Kit.cylY(pend, "Shade", 2.4, 5, V(x, y, z), C.DarkBronze, M.Metal, { decor = true })
			Kit.cylY(pend, "ShadeLip", 0.2, 5.2, V(x, y - 1.2, z), C.Champagne, M.Metal, { decor = true })
			local glow = Kit.cylY(pend, "Diffuser", 0.1, 4.2, V(x, y - 1.36, z), C.SoftLight, M.Neon, { decor = true })
			glow.Transparency = 0.25
			Kit.spot(glow, Enum.NormalId.Bottom, C.WarmLight, 3, 42, 80)
		end
	end

	---------------------------------------------------------------- BANNERS
	local ban = Kit.model(floor, "Banners")
	for _, z in { -16, 16, 48 } do
		for _, side in { -1, 1 } do
			local pos = V(side * 62.6, 26, z)
			local cf = CFrame.lookAt(pos, V(0, 26, z))
			Kit.decor(ban, "Pole", V(7, 0.3, 0.3), cf * CFrame.new(0, 8.2, 0), C.Champagne, M.Metal)
			local b = Kit.decor(ban, "Banner", V(6, 16, 0.1), cf, Color3.fromRGB(26, 24, 26), M.Fabric)
			local bgui = Kit.gui(b, Enum.NormalId.Front, 20, false)
			Kit.text(bgui, { text = "SOLD<font color=\"#C9AA6E\">!</font>", rich = true, font = F.Serif, textSize = 46, size = UDim2.new(1, 0, 0, 60), pos = UDim2.fromOffset(0, 40) })
			Kit.frame(bgui, { size = UDim2.new(0, 40, 0, 2), pos = UDim2.new(0.5, -20, 0, 112), color = C.Champagne })
			Kit.text(bgui, { text = "AUCTION\nHOUSE", font = F.Sans, textSize = 14, color = C.Parchment, size = UDim2.new(1, 0, 0, 40), pos = UDim2.fromOffset(0, 126) })
			Kit.text(bgui, { text = "EST. 2026", font = F.Mono, textSize = 12, color = C.Champagne, size = UDim2.new(1, 0, 0, 20), pos = UDim2.new(0, 0, 1, -50) })
		end
	end

	floor.Parent = root
	return floor
end
