-- Builds the battle maps from code: `lune run tools/build_maps` writes place/Maps.rbxm (used by the
-- Rojo project) and, for tools/preview, a plain list of parts. Each map is drawn for the Red half and
-- copied turned 180 degrees for Blue, so neither side ever has the better ground.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local Instance, CFrame, Vector3, Color3, Enum = roblox.Instance, roblox.CFrame, roblox.Vector3, roblox.Color3, roblox.Enum
local v, rgb = Vector3.new, Color3.fromRGB
local M = Enum.Material

local maps = Instance.new("Folder")
maps.Name = "Maps"
local dump = {}

local TURN = CFrame.Angles(0, math.pi, 0)
local TEAM = { Red = rgb(214, 62, 56), Blue = rgb(44, 118, 226) }

local function newMap(name: string, title: string)
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("Title", title)
	local folders = {}
	for _, n in { "Geometry", "Decor", "Spawns", "Flags" } do
		local f = Instance.new("Folder")
		f.Name = n
		f.Parent = model
		folders[n] = f
	end
	model.Parent = maps
	local list = {}
	dump[name] = list
	local K = {}

	local function put(size, cf, color, material, opt)
		local p = Instance.new(if opt.wedge then "WedgePart" else "Part")
		p.Name = opt.name or (if opt.breakable then "Breakable" else "Block") -- Breakable parts are blown away by explosions
		p.Anchored = true
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material or M.SmoothPlastic
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		if opt.shape then
			p.Shape = opt.shape
		end
		p.Transparency = opt.alpha or 0
		if opt.ghost then -- scenery you can walk and shoot through
			p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		end
		p.CastShadow = opt.alpha ~= 1 and not opt.noShadow
		p.Parent = folders[opt.folder or (if opt.ghost then "Decor" else "Geometry")]
		if (opt.alpha or 0) < 1 then
			local kind = if opt.wedge then "wedge" elseif opt.shape == Enum.PartType.Cylinder then "cyl" elseif opt.shape == Enum.PartType.Ball then "ball" else "box"
			table.insert(list, { k = kind, s = { size.X, size.Y, size.Z }, c = { cf:GetComponents() }, h = { color.R, color.G, color.B }, a = opt.alpha or 0, n = material == M.Neon })
		end
		return p
	end

	-- one part, plus its Blue twin unless opt.once
	function K.box(size, cf, color, material, opt)
		opt = opt or {}
		if typeof(cf) == "Vector3" then
			cf = CFrame.new(cf)
		end
		put(size, cf, if opt.team then TEAM.Red else color, material, opt)
		if not opt.once then
			put(size, TURN * cf, if opt.team then TEAM.Blue else color, material, opt)
		end
	end
	function K.cyl(radius, height, pos, color, material, opt)
		opt = table.clone(opt or {})
		opt.shape = Enum.PartType.Cylinder
		K.box(v(height, radius * 2, radius * 2), CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2), color, material, opt)
	end
	function K.ball(d, pos, color, material, opt)
		opt = table.clone(opt or {})
		opt.shape = Enum.PartType.Ball
		K.box(v(d, d, d), pos, color, material, opt)
	end

	function K.at(x, z, deg)
		return CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(deg or 0), 0)
	end

	-- wall along local X, centred on `cf` (y = 0 at its foot). holes = { {centre, width, bottom, top} }
	function K.wall(cf, length, height, thick, color, material, holes, opt)
		local x = -length / 2
		table.sort(holes, function(a, b)
			return a[1] < b[1]
		end)
		local function seg(x0, x1, y0, y1)
			if x1 - x0 > 0.05 and y1 - y0 > 0.05 then
				K.box(v(x1 - x0, y1 - y0, thick), cf * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, 0), color, material, opt)
			end
		end
		for _, h in holes do
			local a, b = h[1] - h[2] / 2, h[1] + h[2] / 2
			seg(x, a, 0, height)
			seg(a, b, 0, h[3])
			seg(a, b, h[4], height)
			x = b
		end
		seg(x, length / 2, 0, height)
	end

	-- a building you can fight through: doors front and back, windows, a flat roof and a ramp up to it
	function K.house(cf, w, d, h, color, trim, opt)
		opt = opt or {}
		local once = { once = opt.once }
		local door, win = { 0, 7, 0, 9 }, nil
		K.box(v(w, 0.4, d), cf * CFrame.new(0, 0.2, 0), rgb(150, 142, 130), M.Concrete, once)
		win = w / 2 - 6
		local windows = if w > 24 then { door, { -win, 5, 3.6, 8 }, { win, 5, 3.6, 8 } } else { door }
		K.wall(cf * CFrame.new(0, 0, d / 2), w, h, 1, color, M.Concrete, table.clone(windows), once)
		K.wall(cf * CFrame.new(0, 0, -d / 2), w, h, 1, color, M.Concrete, table.clone(windows), once)
		for _, s in { -1, 1 } do
			K.wall(cf * CFrame.new(s * (w / 2 - 0.5), 0, 0) * CFrame.Angles(0, math.pi / 2, 0), d - 1, h, 1, color, M.Concrete, { { 0, 6, 3.6, 8 } }, once)
		end
		K.box(v(w + 1, 1, d + 1), cf * CFrame.new(0, h + 0.5, 0), trim, M.Concrete, once)
		for _, s in { -1, 1 } do -- roof edge, open on the ramp side
			K.box(v(w + 1, 2.6, 0.8), cf * CFrame.new(0, h + 2.3, s * (d / 2 + 0.1)), color, M.Concrete, once)
		end
		K.box(v(0.8, 2.6, d - 1), cf * CFrame.new(-w / 2 - 0.1, h + 2.3, 0), color, M.Concrete, once)
		if opt.ramp ~= false then
			local run = h * 1.5
			local len = math.sqrt(run * run + (h + 1) * (h + 1))
			K.box(v(len + 0.6, 0.8, 6), cf * CFrame.new(w / 2 + 0.5 + run / 2, (h + 1) / 2 - 0.35, 0) * CFrame.Angles(0, 0, -math.atan2(h + 1, run)), rgb(140, 104, 66), M.WoodPlanks, once)
		end
		K.box(v(8, 0.5, 1.6), cf * CFrame.new(0, 9.4, d / 2 + 0.9), trim, M.SmoothPlastic, once)
		K.box(v(8, 0.5, 1.6), cf * CFrame.new(0, 9.4, -d / 2 - 0.9), trim, M.SmoothPlastic, once)
	end

	function K.sandbags(cf, length, opt)
		opt = opt or {}
		local n = math.max(1, math.floor(length / 3))
		for row = 0, 2 do
			for i = 1, n - row % 2 do
				local x = (i - (n - row % 2 + 1) / 2) * 3
				K.box(v(2.9, 1.15, 2), cf * CFrame.new(x, 0.58 + row * 1.1, 0) * CFrame.Angles(0, math.rad((i * 37 + row * 53) % 9 - 4), 0), rgb(196 - row * 6, 170 - row * 6, 122), M.Fabric, { once = opt.once, breakable = true })
			end
		end
	end
	function K.crate(cf, s, color, opt)
		s = s or 5
		opt = table.clone(opt or {})
		opt.breakable = true
		K.box(v(s, s, s), cf * CFrame.new(0, s / 2, 0), color or rgb(164, 116, 66), M.WoodPlanks, opt)
		for _, y in { 0.35, s - 0.35 } do
			K.box(v(s + 0.3, 0.7, s + 0.3), cf * CFrame.new(0, y, 0), rgb(112, 76, 42), M.Wood, opt)
		end
	end
	function K.container(cf, color, opt)
		K.box(v(20, 9, 8.4), cf * CFrame.new(0, 4.5, 0), color, M.Metal, opt)
		for i = -4, 4 do
			K.box(v(0.5, 8, 8.8), cf * CFrame.new(i * 2.2, 4.5, 0), color:Lerp(rgb(0, 0, 0), 0.16), M.Metal, opt)
		end
	end
	function K.barrel(x, z, color, opt)
		K.cyl(1.5, 4, v(x, 2, z), color, M.Metal, opt)
		K.cyl(1.6, 0.4, v(x, 2.6, z), rgb(240, 240, 240), M.Metal, opt)
	end
	-- a knocked-out tank: the big landmark cover
	function K.tank(cf, body, opt)
		local dark = body:Lerp(rgb(0, 0, 0), 0.45)
		for _, s in { -1, 1 } do
			K.box(v(18, 3.4, 3), cf * CFrame.new(0, 1.9, s * 4.6), dark, M.Metal, opt)
			for i = -2, 2 do
				K.box(v(2.8, 2.8, 0.4), cf * CFrame.new(i * 3.3, 1.8, s * 6.2), rgb(60, 60, 60), M.Metal, opt)
			end
		end
		K.box(v(17, 3, 7), cf * CFrame.new(0, 3.6, 0), body, M.Metal, opt)
		K.box(v(8, 3, 6.4), cf * CFrame.new(-1, 6.5, 0) * CFrame.Angles(0, 0.35, 0), body, M.Metal, opt)
		K.box(v(12, 1, 1), cf * CFrame.new(-1, 6.7, 0) * CFrame.Angles(0, 0.35, -0.06) * CFrame.new(9, 0, 0), dark, M.Metal, opt)
		K.box(v(2.4, 0.6, 2.4), cf * CFrame.new(-2.6, 8.2, 0.6), dark, M.Metal, opt)
	end
	function K.tower(cf, color)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				K.box(v(1.2, 16, 1.2), cf * CFrame.new(sx * 5, 8, sz * 5), rgb(120, 84, 50), M.Wood)
			end
		end
		K.box(v(13, 1, 13), cf * CFrame.new(0, 15.5, 0), rgb(150, 110, 68), M.WoodPlanks)
		for _, s in { -1, 1 } do
			K.box(v(13, 3, 0.7), cf * CFrame.new(0, 17.5, s * 6.2), color, M.WoodPlanks)
		end
		K.box(v(0.7, 3, 13), cf * CFrame.new(-6.2, 17.5, 0), color, M.WoodPlanks)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				K.box(v(0.8, 9, 0.8), cf * CFrame.new(sx * 5.6, 20.5, sz * 5.6), rgb(120, 84, 50), M.Wood)
			end
		end
		K.box(v(15, 0.8, 15), cf * CFrame.new(0, 25, 0), color, M.Metal)
		K.box(v(29, 0.8, 5), cf * CFrame.new(18, 7.65, 0) * CFrame.Angles(0, 0, -math.atan2(16, 24)), rgb(140, 104, 66), M.WoodPlanks)
	end

	-- ground, soft border walls (invisible, tall) and a ring of hills behind them
	function K.arena(lx, lz, ground, material, hill, hillMaterial)
		K.box(v(lx + 240, 4, lz + 240), v(0, -2, 0), ground, material, { once = true, name = "Ground" })
		for _, s in { { v(lx + 4, 80, 2), v(0, 40, lz / 2 + 1) }, { v(2, 80, lz + 4), v(lx / 2 + 1, 40, 0) } } do
			K.box(s[1], s[2], ground, material, { alpha = 1, name = "Border" })
		end
		for i = 0, 17 do
			local a = i / 18 * math.pi
			local r = 1 + (i * 7 % 5) * 0.05
			local size = 50 + (i * 31 % 30)
			local pos = v(math.cos(a) * (lx / 2 + 62) * r, size * 0.1, math.sin(a) * (lz / 2 + 62) * r)
			K.box(v(size, size * 0.8, size), CFrame.new(pos) * CFrame.Angles(0.3, i * 1.3, 0.25), hill:Lerp(rgb(255, 255, 255), (i % 3) * 0.07), hillMaterial, { ghost = true })
		end
		local wallColor = hill:Lerp(rgb(255, 255, 255), 0.15)
		for x = -lx / 2, lx / 2 - 1, 17 do
			local h = 7 + (math.abs(x) * 13 % 6)
			K.box(v(17.5, h, 6), CFrame.new(x + 8.5, h / 2 - 1, lz / 2 + 3) * CFrame.Angles(0, (x % 5) * 0.03, 0), wallColor, hillMaterial)
		end
		for z = -lz / 2, lz / 2 - 1, 17 do
			local h = 8 + (math.abs(z) * 11 % 6)
			K.box(v(6, h, 17.5), CFrame.new(lx / 2 + 3, h / 2 - 1, z + 8.5), wallColor, hillMaterial)
		end
	end

	-- each team's home: a walled yard at the end of the map with three ways out
	function K.base(x, wall)
		K.box(v(44, 0.3, 96), v(-x, 0.1, 0), wall, M.Concrete)
		K.wall(CFrame.new(-x + 24, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), 104, 13, 2, wall, M.Concrete, { { -34, 12, 0, 13 }, { 0, 14, 0, 13 }, { 34, 12, 0, 13 } })
		for _, z in { -17, 17 } do -- blast walls so nobody shoots straight into the spawn
			K.box(v(2, 11, 18), v(-x + 13, 5.5, z * 2), wall, M.Concrete)
		end
		K.box(v(2, 11, 20), v(-x + 13, 5.5, 0), wall, M.Concrete)
		K.box(v(2.3, 3, 104), v(-x + 24, 14, 0), wall, M.SmoothPlastic, { team = true })
		for i = -3, 4 do
			K.box(v(5, 0.2, 5), CFrame.new(-x - 8, 0.35, i * 10 - 5) * CFrame.Angles(0, -math.pi / 2, 0), wall, M.SmoothPlastic, { team = true, alpha = 0.35, folder = "Spawns", name = "Spawn" })
		end
		for _, z in { -46, 46 } do
			K.cyl(0.4, 34, v(-x + 24, 17, z), rgb(220, 220, 226), M.Metal)
			K.box(v(12, 7, 0.3), v(-x + 30, 30, z), wall, M.Fabric, { team = true, ghost = true })
		end
	end
	function K.flag(id, x, z)
		local p = put(v(4, 1, 4), CFrame.new(x, 0.5, z), rgb(236, 236, 240), M.Concrete, { folder = "Flags", name = id })
		p.CanQuery = false
	end
	function K.finish()
		for _, p in folders.Spawns:GetChildren() do
			p:SetAttribute("Team", if p.CFrame.Position.X < 0 then "Red" else "Blue")
			p.CanCollide = false
			p.CanQuery = false
		end
	end
	return K
end

----------------------------------------------------------------------------------------------------
do -- DUST TOWN: sunny desert town, streets and rooftops
	local K = newMap("DustTown", "DUST TOWN")
	local at = K.at
	K.arena(330, 190, rgb(226, 190, 134), M.Sand, rgb(206, 142, 92), M.Sandstone)
	K.base(140, rgb(214, 196, 164))
	K.flag("A", -62, 46)
	K.flag("B", 0, 0)
	K.flag("C", 62, -46)
	-- roads
	K.box(v(230, 0.12, 20), v(0, 0.06, 0), rgb(150, 140, 128), M.Concrete, { once = true })
	K.box(v(16, 0.1, 150), v(-62, 0.05, 0), rgb(160, 148, 132), M.Concrete)
	for x = -100, 100, 20 do
		K.box(v(8, 0.05, 0.8), v(x, 0.14, 0), rgb(250, 240, 210), M.SmoothPlastic, { once = true })
	end
	-- the town square: a walled plaza with a dry fountain around flag B
	for i = 0, 3 do
		K.sandbags(at(0, 0, i * 90 + 45) * CFrame.new(0, 0, 21), 12, { once = true })
	end
	K.tank(at(-17, 27, 20), rgb(116, 122, 78))
	K.box(v(3, 16, 3), v(-24, 8, -24), rgb(236, 220, 190), M.Sandstone)
	K.box(v(5, 1.4, 5), v(-24, 16.5, -24), rgb(56, 150, 170), M.SmoothPlastic)
	-- houses, painted so callouts are easy ("orange house", "green house")
	K.house(at(-38, -46, 0), 30, 24, 13, rgb(244, 164, 96), rgb(190, 92, 56))
	K.house(at(-90, 28, 90), 28, 22, 13, rgb(150, 206, 176), rgb(62, 132, 120))
	K.house(at(-88, -58, 180), 26, 22, 13, rgb(250, 226, 150), rgb(206, 140, 52))
	K.house(at(-30, 68, 180), 30, 20, 13, rgb(238, 150, 140), rgb(170, 66, 70))
	-- flag A/C yard
	K.sandbags(at(-48, 38, 60), 12)
	K.sandbags(at(-70, 60, 10), 12)
	K.crate(at(-56, 60, 12))
	K.crate(at(-51, 62, 40), 4)
	K.crate(at(-55, 60.5, 25) * CFrame.new(0, 5, 0), 3.6)
	-- lanes
	K.container(at(-70, -14, 0), rgb(222, 90, 60))
	K.container(at(-104, -22, 90), rgb(56, 140, 190))
	K.crate(at(-46, -12, 15), 5)
	K.crate(at(-40, 14, 30), 5)
	K.crate(at(-96, 6, 10), 5)
	K.crate(at(-14, -40, 20), 5)
	K.sandbags(at(-30, 0, 90), 12)
	K.sandbags(at(-84, 0, 90), 9)
	K.sandbags(at(-12, -62, 0), 12)
	K.sandbags(at(-62, -30, 0), 9)
	K.sandbags(at(-2, 52, 90), 12)
	K.barrel(-34, 24, rgb(214, 60, 50))
	K.barrel(-37, 26, rgb(60, 130, 200))
	K.barrel(-72, 78, rgb(214, 60, 50))
	K.barrel(-58, -76, rgb(230, 180, 50))
	-- palms
	for _, p in { { -50, 82 }, { -108, 74 }, { -66, -80 }, { -14, 84 }, { -108, -84 }, { -10, -78 } } do
		K.cyl(0.8, 18, v(p[1], 9, p[2]), rgb(150, 106, 66), M.Wood)
		for i = 0, 5 do
			K.box(v(10, 0.5, 2.6), at(p[1], p[2], i * 60) * CFrame.new(4.4, 18, 0) * CFrame.Angles(0, 0, -0.35), rgb(72, 160, 78), M.Grass, { ghost = true })
		end
	end
	-- market awnings over the side street
	for i, z in { -68, -56, 72 } do
		K.box(v(9, 0.5, 8), CFrame.new(-60, 9, z) * CFrame.Angles(0, 0, 0.14), if i % 2 == 0 then rgb(238, 82, 70) else rgb(60, 170, 200), M.Fabric)
		for _, s in { -1, 1 } do
			K.cyl(0.25, 9, v(-60 + s * 4, 4.5, z + 3.6), rgb(110, 80, 54), M.Wood)
		end
	end
	K.finish()
end

----------------------------------------------------------------------------------------------------
do -- FROST BASE: bright snowfield, pine cover, bunkers and watchtowers
	local K = newMap("FrostBase", "FROST BASE")
	local at = K.at
	K.arena(330, 190, rgb(236, 244, 252), M.Snow, rgb(150, 176, 204), M.Glacier)
	K.base(140, rgb(176, 190, 206))
	K.flag("A", -58, -44)
	K.flag("B", 0, 0)
	K.flag("C", 58, 44)
	-- frozen river down the middle, two bridges of cover across it
	K.box(v(26, 0.14, 186), at(0, 0, 12), rgb(150, 214, 246), M.Ice, { once = true })
	-- centre bunker: open ring around flag B
	for i = 0, 3 do
		K.wall(at(0, 0, i * 90) * CFrame.new(0, 0, 20), 26, 9, 2, rgb(128, 142, 160), M.Concrete, { { 0, 10, 0, 9 }, { -9, 4, 3.4, 6.4 }, { 9, 4, 3.4, 6.4 } }, { once = true })
	end
	K.box(v(30, 1, 10), v(0, 9.6, 20), rgb(104, 118, 138), M.Concrete)
	K.sandbags(at(-9, -9, 45), 6)
	-- huts
	K.house(at(-34, 58, 0), 30, 22, 12, rgb(206, 92, 80), rgb(240, 246, 252))
	K.house(at(-90, -52, 90), 28, 22, 12, rgb(92, 142, 184), rgb(240, 246, 252))
	K.house(at(-86, 40, 180), 30, 22, 12, rgb(108, 150, 128), rgb(240, 246, 252))
	K.tower(at(-44, -72, 0), rgb(196, 84, 72))
	-- radar dome behind the hut
	K.ball(20, v(-112, 6, 78), rgb(244, 248, 252), M.SmoothPlastic)
	K.cyl(7, 4, v(-112, 2, 78), rgb(130, 146, 166), M.Metal)
	-- flag yards
	K.sandbags(at(-46, -36, 70), 12)
	K.sandbags(at(-66, -30, 0), 12)
	K.container(at(-62, -64, 0), rgb(240, 150, 52))
	K.crate(at(-46, -54, 20), 5, rgb(112, 146, 118))
	-- mid lanes: snow walls, crates, tank
	K.tank(at(-34, 14, 70), rgb(208, 220, 232))
	K.container(at(-64, 10, 90), rgb(64, 134, 196))
	for _, s in { { -26, -24, 20 }, { -30, 34, -15 }, { -84, -14, 80 }, { -98, 8, 95 }, { -60, 74, 10 }, { -14, -58, 0 }, { -22, -84, 30 } } do
		K.box(v(14, 4.4, 4), at(s[1], s[2], s[3]) * CFrame.new(0, 2, 0), rgb(248, 252, 255), M.Snow, { breakable = true })
		K.box(v(9, 2, 3), at(s[1], s[2], s[3]) * CFrame.new(1, 4.8, 0), rgb(252, 254, 255), M.Snow, { breakable = true })
	end
	K.crate(at(-46, -6, 10), 5, rgb(112, 146, 118))
	K.crate(at(-44, -11, 40), 4, rgb(112, 146, 118))
	K.crate(at(-104, -16, 5), 5, rgb(112, 146, 118))
	K.barrel(-28, -44, rgb(214, 60, 50))
	K.barrel(-31, -46, rgb(240, 150, 52))
	K.barrel(-70, 56, rgb(60, 130, 200))
	-- pines
	for _, p in { { -108, -80 }, { -78, -82 }, { -20, 84 }, { -58, 88 }, { -108, 22 }, { -10, -88 }, { -100, 58 }, { -12, 40 }, { -58, 28 }, { -28, -58 } } do
		K.cyl(1, 6, v(p[1], 3, p[2]), rgb(106, 76, 54), M.Wood)
		for i = 0, 3 do
			local s = 11 - i * 2.6
			K.box(v(s, 3.2, s), at(p[1], p[2], i * 45) * CFrame.new(0, 6.5 + i * 3.4, 0), if i == 3 then rgb(246, 250, 255) else rgb(52, 116 + i * 12, 92), M.Grass, { ghost = i > 0 })
			K.box(v(s * 0.92, 0.5, s * 0.92), at(p[1], p[2], i * 45) * CFrame.new(0, 8.3 + i * 3.4, 0), rgb(248, 252, 255), M.Snow, { ghost = true })
		end
	end
	K.finish()
end

local count = 0
for _, d in maps:GetDescendants() do
	if d:IsA("BasePart") then
		count += 1
	end
end
fs.writeFile("place/Maps.rbxm", roblox.serializeModel({ maps }))
fs.writeFile("/tmp/claude-0/maps.json", serde.encode("json", dump))
print("maps built,", count, "parts")
