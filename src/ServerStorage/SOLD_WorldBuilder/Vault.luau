-- The MEGA VAULT (docs/V4_PLAN.md section 2) on the east lawn, between the plaza and the cross lane.
-- Model tagged SOLD_Vault: Door (Model, pivot at its centre, the client swings it), PromptPart, Stage, Sign.
-- Frame: origin = centre of the facade foot, LookVector = out (south, toward the cross lane and spawn),
-- local +Z runs into the building, local +Y up. World footprint (plinth + ramp): x 28..72, z 28..66.

return function(Kit, root)
	local C, M = Kit.C, Kit.M
	local GOLD = Color3.fromRGB(255, 196, 46)
	local BLACK, DARK = C.NearBlack, C.Charcoal
	local model = Kit.model(root, "Vault")
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	Kit.tag(model, "SOLD_Vault")

	local O = Vector3.new(50, 0, 52)
	local vf = CFrame.lookAt(O, O + Vector3.new(0, 0, 1))
	local function vt(x: number, y: number, z: number): CFrame
		return vf * CFrame.new(x, y, z)
	end
	local DC = 13.5 -- door centre height; opening is 12 x 12 around it (y 7.5..19.5)

	-- plinth (top 2), gold edge, ramp up from the lawn
	Kit.box(model, "Plinth", Vector3.new(44, 2, 32), vt(0, 1, 8), DARK, M.Slate)
	Kit.decor(model, "PlinthTrim", Vector3.new(44.2, 0.5, 32.2), vt(0, 1.6, 8), GOLD, M.Foil)
	Kit.wedge(model, "Ramp", Vector3.new(44, 2, 6), vt(0, 1, -11), DARK, M.Slate)
	Kit.decor(model, "RampStripe", Vector3.new(10, 0.1, 6.4), vt(0, 1.05, -11) * CFrame.Angles(-math.atan2(2, 6), 0, 0), C.Tomato, M.Fabric)

	-- body: front wall around the square opening, solid masses around a gold treasure chamber (x +-9, z 2..15, y 2..22)
	Kit.box(model, "Front", Vector3.new(12, 26, 2), vt(12, 15, 1), BLACK, M.SmoothPlastic)
	Kit.box(model, "Front", Vector3.new(12, 26, 2), vt(-12, 15, 1), BLACK, M.SmoothPlastic)
	Kit.box(model, "Front", Vector3.new(12, 8.5, 2), vt(0, 23.75, 1), BLACK, M.SmoothPlastic)
	Kit.box(model, "Front", Vector3.new(12, 5.5, 2), vt(0, 4.75, 1), BLACK, M.SmoothPlastic)
	Kit.box(model, "Mass", Vector3.new(9, 26, 20), vt(13.5, 15, 12), BLACK, M.SmoothPlastic)
	Kit.box(model, "Mass", Vector3.new(9, 26, 20), vt(-13.5, 15, 12), BLACK, M.SmoothPlastic)
	Kit.box(model, "Mass", Vector3.new(18, 26, 7), vt(0, 15, 18.5), BLACK, M.SmoothPlastic)
	Kit.box(model, "Mass", Vector3.new(18, 6, 13), vt(0, 25, 8.5), BLACK, M.SmoothPlastic)
	Kit.decor(model, "BaseBand", Vector3.new(36.4, 0.6, 22.4), vt(0, 2.3, 11), GOLD, M.Foil)
	Kit.decor(model, "Cornice", Vector3.new(37.2, 1.4, 23.2), vt(0, 27.6, 11), GOLD, M.Foil, { shadow = true })
	for _, x in { -17.4, -14.5, 14.5, 17.4 } do
		Kit.decor(model, "Pilaster", Vector3.new(if math.abs(x) > 16 then 1.2 else 2, 25, 1), vt(x, 15, -0.5), GOLD, M.Foil)
	end

	-- chamber: gold walls, glowing ceiling strip, stacks of gold bars, the Stage
	for _, s in { -1, 1 } do
		Kit.decor(model, "ChamberWall", Vector3.new(0.2, 20, 13), vt(s * 8.9, 12, 8.5), GOLD, M.Foil)
	end
	Kit.decor(model, "ChamberWall", Vector3.new(18, 20, 0.2), vt(0, 12, 14.9), GOLD, M.Foil)
	Kit.decor(model, "ChamberFloor", Vector3.new(18, 0.2, 13), vt(0, 2.1, 8.5), BLACK, M.Marble)
	local strip = Kit.decor(model, "ChamberLamp", Vector3.new(10, 0.2, 2), vt(0, 21.9, 8.5), C.Lemon, M.Neon)
	Kit.point(strip, C.WarmLight, 2.5, 24)
	for _, s in { -1, 1 } do
		for layer, n in { 3, 2, 1 } do
			for k = 1, n do
				local z = 13.8 - (k - 1 + (3 - n) / 2) * 1.3
				Kit.decor(model, "GoldBar", Vector3.new(2.4, 0.9, 1.2), vt(s * 7, 2.2 + 0.45 + (layer - 1) * 0.9, z), GOLD, M.Foil)
			end
		end
	end
	Kit.cylY(model, "StagePlinth", 5.2, 10, vt(0, 2 + 2.6, 8.5), GOLD, M.Foil)
	Kit.cylY(model, "StageRing", 0.3, 10.6, vt(0, 7.0, 8.5), C.Lemon, M.Neon, { decor = true })
	-- Stage: plain upright box so Position + Size.Y / 2 is the top (7.2, just under the opening); items float above it
	local stage = Kit.box(model, "Stage", Vector3.new(10, 0.4, 10), vt(0, 7.0, 8.5), nil, nil, { transp = 1, collide = false, query = false, shadow = false })
	stage.CanTouch = false
	local bar = Kit.box(model, "Barrier", Vector3.new(12, 12, 1), vt(0, DC, 1), nil, nil, { transp = 1, collide = true, query = false, shadow = false })
	bar.CanTouch = false

	-- the round door: a Model of anchored parts, pivot at its centre, thin axis = local Z (face normal)
	local door = Kit.model(model, "Door")
	local dcf = vt(0, DC, -0.9)
	local function dt(x: number, y: number, z: number, rz: number?): CFrame
		return dcf * CFrame.new(x, y, z) * CFrame.Angles(0, 0, rz or 0)
	end
	local alongZ = CFrame.Angles(0, math.pi / 2, 0) -- cylinders run along X; turn them to face out
	Kit.cylX(door, "Disc", 1.6, 18, dt(0, 0, 0) * alongZ, GOLD, M.Foil, { decor = true, shadow = true })
	Kit.cylX(door, "Plate", 0.2, 14, dt(0, 0, -0.9) * alongZ, BLACK, M.SmoothPlastic, { decor = true, shadow = true })
	Kit.cylX(door, "Hub", 1, 5, dt(0, 0, -1.4) * alongZ, GOLD, M.Foil, { decor = true, shadow = true })
	for i = 0, 2 do
		Kit.decor(door, "Spoke", Vector3.new(11, 0.8, 0.6), dt(0, 0, -1.7, i * math.pi / 3), GOLD, M.Foil, { shadow = true })
	end
	for i = 0, 5 do
		local a = i * math.pi / 3
		Kit.ball(door, "Knob", 1.4, dt(math.cos(a) * 5.5, math.sin(a) * 5.5, -1.7).Position, GOLD, M.Foil, { decor = true, shadow = true })
	end
	for i = 0, 11 do
		local a = i * math.pi / 6
		Kit.ball(door, "Bolt", 0.9, dt(math.cos(a) * 8, math.sin(a) * 8, -0.8).Position, C.Lemon, M.Metal, { decor = true, shadow = true })
	end
	door.WorldPivot = dcf

	-- gold ring round the door, marquee bulbs outside it, hinge blocks on the door's -X side
	for i = 0, 23 do
		Kit.decor(model, "Ring", Vector3.new(2.8, 1.6, 0.8), vt(0, DC, -0.4) * CFrame.Angles(0, 0, i * math.pi / 12) * CFrame.new(0, 10, 0), GOLD, M.Foil, { shadow = true })
	end
	for i = 0, 15 do
		local a = i * math.pi / 8
		if math.sin(a) > -0.7 then -- skip the bottom bulbs: they would sink into the plinth
			Kit.ball(model, "Bulb", 0.9, vt(math.cos(a) * 11.5, DC + math.sin(a) * 11.5, -0.5).Position, C.Lemon, M.Neon, { decor = true })
		end
	end
	for _, y in { -5, 5 } do
		Kit.decor(model, "Hinge", Vector3.new(1.6, 2.4, 1.6), vt(-9.6, DC + y, -1), DARK, M.Metal, { shadow = true })
	end

	-- MEGA VAULT sign on the roof edge, readable from the cross lane (front) and the plaza (back)
	local sign = Kit.box(model, "Sign", Vector3.new(34, 7, 1.2), vt(0, 32.4, 0.6), BLACK, M.SmoothPlastic)
	sign.CastShadow = false
	Kit.decor(model, "SignFrame", Vector3.new(35.6, 8.6, 1), vt(0, 32.4, 1.4), GOLD, M.Foil, { shadow = true })
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		Kit.text(Kit.gui(sign, face, 20, true, "SignGui"), { text = "MEGA VAULT", font = Kit.F.Fun, color = GOLD, scaled = true, size = UDim2.fromScale(0.92, 0.8), pos = UDim2.fromScale(0.04, 0.1) })
	end
	for _, y in { 28.5, 36.3 } do
		for k = 0, 14 do
			Kit.ball(model, "Bulb", 0.8, vt(-16.8 + k * 2.4, y, 0).Position, C.Lemon, M.Neon, { decor = true })
		end
	end

	-- giant coin standing on the sign, two gold beacons on the roof
	local coin = Kit.cylX(model, "Coin", 1.5, 12, vt(0, 43.1, 2) * alongZ, GOLD, M.Foil, { decor = true, shadow = true })
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		Kit.text(Kit.gui(coin, face, 20, true, "Mark"), { text = "$", font = Kit.F.Fun, color = C.Tangerine, scaled = true, size = UDim2.fromScale(0.6, 0.7), pos = UDim2.fromScale(0.2, 0.15) })
	end
	Kit.cylX(model, "CoinRim", 1.2, 12.8, vt(0, 43.1, 2) * alongZ, C.Tangerine, M.SmoothPlastic, { decor = true })
	for _, s in { -1, 1 } do
		Kit.cylY(model, "BeaconPole", 10, 1.6, vt(s * 15, 33.3, 16), GOLD, M.Foil, { decor = true, shadow = true })
		local ball = Kit.ball(model, "Beacon", 4, vt(s * 15, 40, 16).Position, C.Sunflower, M.Neon, { decor = true })
		Kit.point(ball, C.Sunflower, 2, 30)
	end

	-- floodlights on the plinth corners aimed at the facade
	for _, s in { -1, 1 } do
		local p = vt(s * 19, 2.7, -6).Position
		local flood = Kit.decor(model, "Flood", Vector3.new(1.6, 1.2, 1.6), CFrame.lookAt(p, vt(s * 8, 24, 0).Position), DARK, M.Metal, { shadow = true })
		Kit.spot(flood, Enum.NormalId.Front, C.WarmLight, 3, 40, 40)
	end

	-- where the ProximityPrompt goes: in front of the door, invisible, no collision
	local prompt = Kit.box(model, "PromptPart", Vector3.new(6, 6, 2), vt(0, 5, -3), nil, nil, { transp = 1, collide = false, query = false, shadow = false })
	prompt.CanTouch = false
	model.WorldPivot = vf
end
