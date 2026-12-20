-- Collectors' Gallery / Showroom (x -112..-66, z -8..52): a dark museum room.
-- Six lit glass cases (four house pieces, two reserved for player discoveries in Stage 3),
-- three framed works on the west wall, a central ottoman.

return function(Kit, root: Instance)
	local C, M, F = Kit.C, Kit.M, Kit.F
	local V = Vector3.new
	local S = Kit.model(nil, "Showroom")
	local CEIL = 24

	local function plaque(parent, cf: CFrame, title: string, sub: string)
		local p = Kit.decor(parent, "Plaque", V(3, 1, 0.06), cf, C.DarkBronze, M.Metal)
		local g = Kit.gui(p, Enum.NormalId.Front, 80, false)
		Kit.text(g, { text = title, font = F.Serif, color = C.Ivory, textSize = 30, size = UDim2.new(1, 0, 0.55, 0), pos = UDim2.fromScale(0, 0.05) })
		Kit.text(g, { text = sub, font = F.Mono, color = C.Champagne, textSize = 16, size = UDim2.new(1, 0, 0.35, 0), pos = UDim2.fromScale(0, 0.6) })
	end

	-- builders for the house pieces (pos = top centre of the plinth)
	local pieces = {}
	pieces.Watch = function(m, p: Vector3)
		Kit.decor(m, "Cushion", V(1.8, 0.4, 1.4), p + V(0, 0.2, 0), Color3.fromRGB(60, 24, 28), M.Fabric)
		local face = CFrame.new(p + V(0, 1.25, 0)) * CFrame.Angles(math.rad(-20), math.rad(90), 0)
		Kit.cylX(m, "Case", 0.3, 1.5, face, C.Champagne, M.Metal, { decor = true })
		Kit.cylX(m, "Dial", 0.32, 1.25, face, C.Ivory, M.SmoothPlastic, { decor = true })
		Kit.decor(m, "Crown", V(0.2, 0.3, 0.2), p + V(0, 2.1, -0.25), C.Champagne, M.Metal)
		Kit.decor(m, "Chain", V(0.08, 0.08, 1.4), CFrame.new(p + V(0.5, 0.45, 0.2)) * CFrame.Angles(0, math.rad(30), 0), C.Champagne, M.Metal)
	end
	pieces.Vase = function(m, p: Vector3)
		Kit.cylY(m, "Foot", 0.3, 0.9, p + V(0, 0.15, 0), C.Ivory, M.Marble, { decor = true })
		Kit.ball(m, "Belly", 1.8, p + V(0, 1.2, 0), C.Ivory, M.Marble, { decor = true, shadow = true })
		Kit.cylY(m, "Band", 0.25, 1.75, p + V(0, 1.35, 0), Color3.fromRGB(40, 66, 110), M.SmoothPlastic, { decor = true })
		Kit.cylY(m, "Neck", 1.2, 0.6, p + V(0, 2.5, 0), C.Ivory, M.Marble, { decor = true })
		Kit.cylY(m, "Lip", 0.2, 0.9, p + V(0, 3.1, 0), C.Ivory, M.Marble, { decor = true })
	end
	pieces.Camera = function(m, p: Vector3)
		Kit.decor(m, "Body", V(1.8, 1.1, 0.8), p + V(0, 0.55, 0), Color3.fromRGB(24, 24, 24), M.Leather)
		Kit.decor(m, "Top", V(1.8, 0.25, 0.8), p + V(0, 1.2, 0), Color3.fromRGB(180, 180, 176), M.Metal)
		Kit.cylX(m, "Lens", 0.8, 0.75, CFrame.new(p + V(0, 0.55, -0.6)) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(30, 30, 30), M.Metal, { decor = true })
		Kit.cylX(m, "Glass", 0.05, 0.55, CFrame.new(p + V(0, 0.55, -1.02)) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(60, 80, 110), M.Glass, { decor = true })
		Kit.decor(m, "Prism", V(0.6, 0.4, 0.6), p + V(0, 1.5, 0), Color3.fromRGB(180, 180, 176), M.Metal)
	end
	pieces.Globe = function(m, p: Vector3)
		Kit.cylY(m, "Stand", 0.2, 1.2, p + V(0, 0.1, 0), C.Walnut, M.Wood, { decor = true })
		Kit.decor(m, "Post", V(0.15, 1, 0.15), p + V(0, 0.7, 0), C.Champagne, M.Metal)
		local globe = Kit.ball(m, "Globe", 1.9, p + V(0, 2.1, 0), Color3.fromRGB(176, 150, 104), M.SmoothPlastic, { decor = true, shadow = true })
		Kit.tag(globe, "SOLD_Spin")
		globe:SetAttribute("DegPerSec", 6)
		Kit.cylX(m, "Meridian", 0.1, 2.3, CFrame.new(p + V(0, 2.1, 0)) * CFrame.Angles(0, math.rad(90), math.rad(23)), C.Champagne, M.Metal, { decor = true, transp = 0 })
	end

	local cases = {
		{ pos = V(-96, 0, 8), piece = "Watch", title = "Railway Pocket Watch", sub = "FOUND · STORAGE UNIT · 1998" },
		{ pos = V(-82, 0, 8), piece = "Vase", title = "Cobalt-Band Vase", sub = "FOUND · ESTATE ATTIC · 2004" },
		{ pos = V(-96, 0, 24), piece = "Camera", title = "Rangefinder Camera", sub = "FOUND · STORAGE UNIT · 2011" },
		{ pos = V(-82, 0, 24), piece = "Globe", title = "Brass Meridian Globe", sub = "FOUND · SHIP'S HOLD · 1987" },
		{ pos = V(-96, 0, 40), piece = nil, title = "Reserved", sub = "FOR YOUR DISCOVERIES" },
		{ pos = V(-82, 0, 40), piece = nil, title = "Reserved", sub = "FOR YOUR DISCOVERIES" },
	}
	for i, c in cases do
		local m = Kit.model(S, string.format("Case%02d", i))
		Kit.tag(m, "SOLD_DisplayCase")
		m:SetAttribute("Reserved", c.piece == nil)
		local p = c.pos
		Kit.box(m, "Plinth", V(4, 3.6, 4), p + V(0, 1.8, 0), Color3.fromRGB(20, 20, 22), M.SmoothPlastic)
		Kit.decor(m, "PlinthCap", V(4.2, 0.15, 4.2), p + V(0, 3.675, 0), C.Champagne, M.Metal)
		Kit.decor(m, "Glass", V(3.6, 3.6, 3.6), p + V(0, 5.55, 0), Color3.fromRGB(200, 210, 215), M.Glass, { transp = 0.88, refl = 0.15 })
		local cap = Kit.decor(m, "GlassCap", V(3.8, 0.2, 3.8), p + V(0, 7.45, 0), C.DarkBronze, M.Metal)
		-- slim bronze corner posts define the vitrine; a soft light inside makes it glow
		for _, cx in { -1.78, 1.78 } do
			for _, cz in { -1.78, 1.78 } do
				Kit.decor(m, "Post", V(0.12, 3.6, 0.12), p + V(cx, 5.55, cz), C.Champagne, M.Metal)
			end
		end
		Kit.point(cap, C.SoftLight, if c.piece then 0.9 else 0.4, 5)
		local top = p + V(0, 3.75, 0)
		if c.piece then
			pieces[c.piece](m, top)
		else
			Kit.decor(m, "EmptyMark", V(1.6, 0.03, 1.6), top + V(0, 0.02, 0), C.Champagne, M.Metal, { transp = 0.6 })
		end
		-- plaques on two faces
		plaque(m, CFrame.lookAt(p + V(0, 2.4, 2.04), p + V(0, 2.4, 10)), c.title, c.sub)
		plaque(m, CFrame.lookAt(p + V(0, 2.4, -2.04), p + V(0, 2.4, -10)), c.title, c.sub)
		-- ceiling can spot
		Kit.decor(m, "CanRod", V(0.1, CEIL - 17, 0.1), p + V(0, (CEIL + 17) / 2, 0), C.NearBlack, M.Metal)
		local can = Kit.decor(m, "CeilingCan", V(1.2, 1.4, 1.2), p + V(0, 16.6, 0), C.NearBlack, M.Metal)
		Kit.spot(can, Enum.NormalId.Bottom, C.SoftLight, if c.piece then 5 else 2.4, 22, 24, c.piece ~= nil)
	end

	-- West wall: three framed works with picture lights
	local art = {
		{ z = 6, a = Color3.fromRGB(30, 40, 60), b = Color3.fromRGB(170, 140, 90), rot = 60 },
		{ z = 22, a = Color3.fromRGB(90, 40, 30), b = Color3.fromRGB(230, 210, 170), rot = 135 },
		{ z = 38, a = Color3.fromRGB(26, 50, 40), b = Color3.fromRGB(180, 170, 120), rot = 20 },
	}
	for _, a in art do
		local cf = CFrame.lookAt(V(-111.75, 10, a.z), V(-100, 10, a.z))
		Kit.decor(S, "Frame", V(9.6, 7.6, 0.3), cf * CFrame.new(0, 0, 0.1), C.Champagne, M.Metal)
		local canvas = Kit.decor(S, "Canvas", V(8.6, 6.6, 0.2), cf * CFrame.new(0, 0, -0.1), C.NearBlack, M.Fabric)
		local g = Kit.gui(canvas, Enum.NormalId.Front, 20, false)
		g.LightInfluence = 0.5
		local f = Kit.frame(g, { color = Color3.new(1, 1, 1) })
		local gr = Instance.new("UIGradient")
		gr.Color = ColorSequence.new(a.a, a.b)
		gr.Rotation = a.rot
		gr.Parent = f
		local pl = Kit.decor(S, "PictureLight", V(0.6, 0.3, 3.6), V(-111.3, 14.4, a.z), C.Champagne, M.Metal)
		Kit.spot(pl, Enum.NormalId.Bottom, C.WarmLight, 2.6, 10, 70)
		plaque(S, CFrame.lookAt(V(-111.85, 5, a.z + 6), V(-100, 5, a.z + 6)), "Untitled", "HOUSE COLLECTION")
	end

	-- Central ottoman
	Kit.box(S, "Ottoman", V(4, 1.6, 10), V(-89, 0.8, 16), Color3.fromRGB(96, 60, 40), M.Leather)
	Kit.decor(S, "OttomanBase", V(3.6, 0.3, 9.6), V(-89, 0.15, 16), C.NearBlack, M.Metal)

	-- Room title on the north wall
	local tcf = CFrame.lookAt(V(-89, 15, -7.7), V(-89, 15, 10))
	local title = Kit.decor(S, "Title", V(26, 5, 0.1), tcf, C.NearBlack, M.SmoothPlastic, { transp = 1 })
	local tg = Kit.gui(title, Enum.NormalId.Front, 20, true)
	Kit.text(tg, { text = "The House Collection", font = F.Serif, textSize = 62, size = UDim2.new(1, 0, 0, 66), pos = UDim2.fromOffset(0, 4) })
	Kit.text(tg, { text = "DISCOVERIES FROM PAST LOTS", font = F.Mono, textSize = 18, color = C.Champagne, size = UDim2.new(1, 0, 0, 24), pos = UDim2.fromOffset(0, 70) })

	-- low general wash from a hidden ceiling panel, so walls and floor read between the spots
	local wash = Kit.decor(S, "CeilingWash", V(30, 0.1, 44), V(-89, CEIL - 0.1, 22), C.NearBlack, M.SmoothPlastic, { transp = 1 })
	Kit.surfaceLight(wash, Enum.NormalId.Bottom, C.WarmLight, 0.7, 30, 90)

	-- faint perimeter cove so the room never reads as a black void
	for _, w in { { V(-89, CEIL - 1, -7.6), V(44, 0.3, 0.4) }, { V(-89, CEIL - 1, 51.6), V(44, 0.3, 0.4) } } do
		local cove = Kit.decor(S, "Cove", w[2], w[1], C.NearBlack, M.Metal)
		Kit.surfaceLight(cove, Enum.NormalId.Bottom, C.WarmLight, 1.3, 22, 70)
	end

	S.Parent = root
	return S
end
