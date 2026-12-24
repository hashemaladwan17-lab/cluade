--!strict
-- Dresses R15 characters: the Ninth Banner cloak and greatsword, rogue mages, the rival knight and the demon.
-- Everything is massless parts welded to the body, so no uploaded assets are needed.

local Players = game:GetService("Players")

local Rig = {}

local v3, at, rgb = Vector3.new, CFrame.new, Color3.fromRGB
local M = Enum.Material
local INK, IRON, BONE, GOLD, BLOOD = rgb(18, 17, 23), rgb(52, 54, 64), rgb(214, 204, 186), rgb(196, 158, 86), rgb(255, 34, 48)

local function turn(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

local function add(parent: Instance, to: BasePart, offset: CFrame, size: Vector3, color: Color3, material: Enum.Material?, class: string?): BasePart
	local p = Instance.new((class or "Part") :: any) :: BasePart
	p.Size, p.Color, p.Material = size, color, material or M.SmoothPlastic
	p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, true
	p.CFrame = to.CFrame * offset
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = to, p, offset
	weld.Parent = p
	p.Parent = parent
	return p
end

local function group(character: Model, name: string): Model
	local old = character:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local g = Instance.new("Model")
	g.Name = name
	g.Parent = character
	return g
end

local function limb(character: Model, name: string): BasePart
	return character:WaitForChild(name, 10) :: BasePart
end

-- A cloak in three hinged sheets. The client swings the welds named Sway.
local function cloak(g: Instance, torso: BasePart, color: Color3, trim: Color3, length: number)
	add(g, torso, at(0, 0.62, 0.05), v3(2.5, 0.5, 1.5), color, M.Fabric)
	add(g, torso, at(0, 0.88, 0.05), v3(1.9, 0.18, 1.3), trim, M.Fabric)
	for _, s in { -1, 1 } do
		add(g, torso, at(s * 1.15, 0.5, 0) * turn(0, 0, -s * 22), v3(1, 0.55, 1.45), color, M.Fabric)
	end
	local hinge, y = torso, 0.7
	for i = 1, 3 do
		local sheet = add(g, hinge, at(0, y, if i == 1 then 0.62 else 0) * turn(-7, 0, 0) * at(0, -length / 6, 0), v3(2.1 + i * 0.2, length / 3 + 0.06, 0.12), color, M.Fabric)
		if i == 3 then
			add(g, sheet, at(0, -length / 6 + 0.08, 0), v3(2.75, 0.14, 0.16), trim, M.Fabric)
		end
		(sheet:FindFirstChildOfClass("Weld") :: Weld).Name = "Sway"
		hinge, y = sheet, -length / 6
	end
end

-- The Ninth Banner's mark: a ring broken by a blade.
local function mark(g: Instance, torso: BasePart, color: Color3)
	for i = 0, 6 do
		local a = 35 + i * 48
		add(g, torso, at(0, 0.1, -0.62) * turn(0, 0, a) * at(0, 0.34, 0), v3(0.28, 0.09, 0.06), color, M.Metal)
	end
	add(g, torso, at(0, 0.1, -0.64), v3(0.1, 0.95, 0.06), color, M.Metal)
end

local function trail(blade: BasePart, from: number, to: number, a: Color3, b: Color3)
	local p, q = Instance.new("Attachment"), Instance.new("Attachment")
	p.Position, q.Position = v3(0, 0, from), v3(0, 0, to)
	p.Parent, q.Parent = blade, blade
	local t = Instance.new("Trail")
	t.Name = "Edge"
	t.Attachment0, t.Attachment1 = p, q
	t.Color = ColorSequence.new(a, b)
	t.Transparency = NumberSequence.new(0.15, 1)
	t.Lifetime, t.LightEmission, t.FaceCamera, t.Enabled = 0.2, 0.6, false, false
	t.Parent = blade
end

-- A slab of dead iron, longer than its owner. The blade points along the hand's -Z.
local function greatsword(character: Model, form: boolean)
	local hand = limb(character, "RightHand")
	local g = group(character, "Greatsword")
	local long, wide = if form then 9.4 else 7, if form then 2 else 1.55
	local steel = if form then INK else IRON
	add(g, hand, at(0, -0.1, 0.35), v3(0.28, 0.3, 2.1), rgb(66, 40, 34), M.Fabric)
	add(g, hand, at(0, -0.1, 1.5), v3(0.5, 0.5, 0.35), IRON, M.Metal)
	add(g, hand, at(0, -0.1, -0.85), v3(0.5, wide + 0.9, 0.4), rgb(34, 33, 40), M.Metal)
	local blade = add(g, hand, at(0, -0.1, -1 - long / 2), v3(0.26, wide, long), steel, M.CorrodedMetal)
	add(g, hand, at(0, -0.1 - wide * 0.36, -1 - long / 2), v3(0.12, wide * 0.44, long), if form then BLOOD else rgb(150, 152, 162), if form then M.Neon else M.Metal)
	local tip = add(g, hand, at(0, -0.1, -1 - long - 0.7) * turn(-90, 0, 0), v3(0.26, 1.4, wide), steel, M.CorrodedMetal, "WedgePart")
	tip.Name = "Tip"
	for i = 1, 5 do -- glowing seam, brighter once the demon wakes
		add(g, hand, at(0, 0.12, -1 - long * (i - 0.4) / 5) * turn(i * 37 % 50 - 25, 0, 0), v3(0.3, 0.09, long / 6.5), BLOOD, if form then M.Neon else M.Metal)
	end
	trail(blade, long / 2, -long / 2 - 1, if form then BLOOD else Color3.new(1, 1, 1), if form then rgb(70, 0, 12) else rgb(150, 170, 210))
end

local function outline(character: Model, color: Color3)
	local h = Instance.new("Highlight")
	h.Name = "Ink"
	h.FillTransparency = 1
	h.OutlineColor = color
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = character
end

local function horns(g: Instance, head: BasePart, color: Color3, length: number)
	for _, s in { -1, 1 } do
		local cf = at(s * 0.42, 0.42, -0.12) * turn(-10, 0, -s * 48)
		for i = 1, 4 do
			local w = 0.36 - i * 0.065
			cf *= at(0, length / 8, 0)
			add(g, head, cf, v3(w, length / 4 + 0.06, w), if i == 4 then BLOOD else color, if i == 4 then M.Neon else M.Slate)
			cf *= at(0, length / 8, 0) * turn(-9, 0, s * 17)
		end
	end
end

local function wings(g: Instance, torso: BasePart, span: number)
	for _, s in { -1, 1 } do
		local base = at(s * 0.5, 0.5, 0.6) * turn(0, -s * 25, 0)
		add(g, torso, base * turn(0, 0, -s * 50) * at(0, span * 0.28, 0), v3(0.28, span * 0.56, 0.28), INK, M.Slate)
		local joint = base * turn(0, 0, -s * 50) * at(0, span * 0.56, 0)
		for i = 1, 4 do -- torn blades of shadow hanging from the arm of the wing
			local reach = span * (0.95 - i * 0.13)
			local cf = joint * turn(0, 0, -s * (62 + i * 24)) * at(0, reach / 2, 0)
			add(g, torso, cf, v3(span * 0.15, reach, 0.1), if i % 2 == 0 then rgb(46, 8, 16) else INK, M.Slate)
			add(g, torso, cf * at(0, 0, -0.07), v3(0.07, reach * 0.9, 0.04), BLOOD, M.Neon)
		end
	end
end

local function embers(to: BasePart, rate: number, size: number)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Shadow"
	e.Color = ColorSequence.new(rgb(255, 40, 54), rgb(20, 0, 6))
	e.LightEmission = 0.3
	e.Rate, e.Lifetime, e.Speed = rate, NumberRange.new(0.5, 1.1), NumberRange.new(2, 6)
	e.SpreadAngle, e.Acceleration = Vector2.new(60, 60), v3(0, 9, 0)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	e.Parent = to
end

-- A drawn face on a plate that covers the avatar's own.
local function face(g: Instance, head: BasePart, iris: Color3)
	add(g, head, at(0, -0.04, -0.56), v3(1.1, 1.06, 0.16), head.Color)
	for _, s in { -1, 1 } do
		add(g, head, at(s * 0.27, 0.02, -0.645), v3(0.32, 0.3, 0.02), rgb(240, 236, 232))
		add(g, head, at(s * 0.24, 0.02, -0.655), v3(0.17, 0.3, 0.02), iris, M.Neon)
		add(g, head, at(s * 0.24, 0.02, -0.665), v3(0.07, 0.16, 0.02), INK)
		add(g, head, at(s * 0.28, 0.19, -0.67) * turn(0, 0, s * 14), v3(0.42, 0.1, 0.04), INK) -- lash
		add(g, head, at(s * 0.3, 0.33, -0.67) * turn(0, 0, s * 20), v3(0.38, 0.07, 0.04), INK) -- brow
	end
	add(g, head, at(0.04, -0.34, -0.65) * turn(0, 0, 6), v3(0.26, 0.045, 0.03), rgb(70, 30, 30))
end

-- Hair as a crown of spikes. Each: side, up, back, pitch, roll, length.
local SPIKES = {
	{ -0.5, 0.45, -0.52, 150, -14, 0.75 }, { -0.2, 0.5, -0.6, 156, -8, 0.8 }, { 0.12, 0.5, -0.6, 156, 10, 0.65 }, { 0.46, 0.45, -0.52, 150, 18, 0.85 },
	{ -0.45, 0.6, -0.2, -14, 34, 1 }, { 0, 0.68, -0.25, -26, 4, 1 }, { 0.45, 0.6, -0.2, -14, -34, 1.05 },
	{ -0.55, 0.45, 0.25, 30, 56, 1.15 }, { -0.2, 0.62, 0.25, 34, 16, 1.25 }, { 0.22, 0.62, 0.25, 34, -18, 1.2 }, { 0.55, 0.45, 0.25, 30, -56, 1.1 },
	{ -0.4, 0.1, 0.6, 84, 26, 1.05 }, { 0, 0.25, 0.62, 74, 0, 1.25 }, { 0.4, 0.1, 0.6, 84, -26, 1.05 },
	{ -0.2, -0.25, 0.6, 122, 10, 0.8 }, { 0.22, -0.25, 0.6, 122, -10, 0.8 },
}
local function spikes(g: Instance, head: BasePart, color: Color3, streak: Color3)
	add(g, head, at(0, 0.36, 0.08), v3(1.36, 0.72, 1.32), color)
	add(g, head, at(0, -0.1, 0.42), v3(1.34, 0.9, 0.62), color)
	for i, s in SPIKES do
		local cf = at(s[1], s[2], s[3]) * turn(s[4], 0, s[5])
		local shade = if i == 3 or i == 6 then streak else color
		add(g, head, cf * at(0, s[6] * 0.25, 0), v3(0.46, s[6] * 0.5, 0.34), shade)
		add(g, head, cf * at(0, s[6] * 0.68, 0) * turn(0, 90, 0), v3(0.34, s[6] * 0.5, 0.42), shade, nil, "WedgePart")
	end
end

-- The Ninth Banner's uniform replaces whatever the avatar was wearing; only the skin colour stays.
-- shortcut: unusual avatar heads may poke through the face plate, load a fixed body if it shows.
local function strip(character: Model)
	for _, d in character:GetDescendants() do
		if d:IsA("Accessory") or d:IsA("Clothing") or d:IsA("ShirtGraphic") or d:IsA("CharacterMesh") or d:IsA("SurfaceAppearance") then
			d:Destroy()
		elseif d:IsA("MeshPart") and d.Name ~= "Head" then
			d.TextureID = ""
		end
	end
end

local CLOTH, WRAP, SASH = rgb(44, 42, 54), rgb(206, 194, 174), rgb(158, 24, 38)
local function paint(model: Model, names: { string }, color: Color3)
	for _, name in names do
		limb(model, name).Color = color
	end
end
local LEGS = { "RightUpperLeg", "LeftUpperLeg", "RightLowerLeg", "LeftLowerLeg", "RightFoot", "LeftFoot" }
local TOP = { "UpperTorso", "LowerTorso", "RightUpperArm", "LeftUpperArm", "RightLowerArm", "LeftLowerArm" }

function Rig.knight(character: Model)
	strip(character)
	local torso, hips, head = limb(character, "UpperTorso"), limb(character, "LowerTorso"), limb(character, "Head")
	paint(character, LEGS, rgb(58, 54, 68))
	paint(character, TOP, CLOTH)
	local g = group(character, "Mantle")
	cloak(g, torso, INK, GOLD, 4)
	mark(g, torso, GOLD)
	face(g, head, BLOOD)
	spikes(g, head, rgb(38, 34, 48), SASH)
	-- Crimson scarf with two tails that stream over the cloak
	add(g, torso, at(0, 0.98, -0.02), v3(1.7, 0.42, 1.5), SASH, M.Fabric)
	for _, s in { -1, 1 } do
		local tail = add(g, torso, at(s * 0.42, 0.9, 0.86) * turn(-16, 0, s * 8) * at(0, -1.2, 0), v3(0.5, 2.5, 0.1), SASH, M.Fabric)
		;(tail:FindFirstChildOfClass("Weld") :: Weld).Name = "Sway"
	end
	add(g, hips, at(0, 0.12, 0), v3(2.12, 0.34, 1.14), rgb(78, 50, 36), M.Leather)
	add(g, hips, at(0, 0.12, -0.6), v3(0.5, 0.42, 0.1), GOLD, M.Metal)
	for _, side in { "Right", "Left" } do
		local arm, shin, foot = limb(character, side .. "LowerArm"), limb(character, side .. "LowerLeg"), limb(character, side .. "Foot")
		for i = -1, 1 do -- wrapped forearms
			add(g, arm, at(0, i * 0.32, 0) * turn(0, 0, 8), v3(arm.Size.X * 1.08, 0.27, arm.Size.Z * 1.08), WRAP, M.Fabric)
		end
		add(g, shin, at(0, -0.12, 0), v3(shin.Size.X * 1.1, shin.Size.Y * 0.8, shin.Size.Z * 1.12), rgb(78, 50, 36), M.Leather)
		add(g, foot, at(0, 0, -0.12), v3(foot.Size.X * 1.1, 0.4, foot.Size.Z * 1.25), rgb(50, 34, 28), M.Leather)
	end
	greatsword(character, false)
	outline(character, Color3.new(0, 0, 0))
end

-- The demon inside: horns, wings and a longer blade while it lasts.
function Rig.form(character: Model, on: boolean)
	greatsword(character, on)
	local g = group(character, "Form")
	local ink = character:FindFirstChild("Ink") :: Highlight?
	if ink then
		ink.OutlineColor = if on then BLOOD else Color3.new(0, 0, 0)
	end
	if not on then
		g:Destroy()
		return
	end
	local torso, head = limb(character, "UpperTorso"), limb(character, "Head")
	horns(g, head, BONE, 2.8)
	wings(g, torso, 6)
	for _, side in { "Right", "Left" } do
		for _, name in { "UpperArm", "LowerArm" } do
			local arm = limb(character, side .. name)
			add(g, arm, at(), arm.Size * 1.12, INK, M.Slate)
			add(g, arm, at(0, 0, -arm.Size.Z * 0.57) * turn(0, 0, 18), v3(0.1, arm.Size.Y * 0.9, 0.06), BLOOD, M.Neon)
		end
	end
	local heart = add(g, torso, at(), v3(0.4, 0.4, 0.4), BLOOD)
	heart.Transparency = 1
	embers(heart, 60, 1.1)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = BLOOD, 18, 3
	light.Parent = heart
end

local function body(skin: Color3): Model
	local d = Instance.new("HumanoidDescription")
	for _, name in { "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" } do
		(d :: any)[name] = skin
	end
	local model = Players:CreateHumanoidModelFromDescriptionAsync(d, Enum.HumanoidRigType.R15)
	local animate = model:FindFirstChild("Animate")
	if animate then
		animate:Destroy() -- the client poses these
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	return model
end

-- A hooded rogue mage. The mask and eyes hide the default face.
function Rig.mage(element: { main: Color3, light: Color3, dark: Color3 }): Model
	local model = body(rgb(196, 160, 134))
	local cloth = rgb(38, 34, 44)
	paint(model, LEGS, rgb(26, 24, 30))
	paint(model, TOP, cloth)
	local g = group(model, "Outfit")
	local torso, hips, head = limb(model, "UpperTorso"), limb(model, "LowerTorso"), limb(model, "Head")
	cloak(g, torso, element.dark:Lerp(INK, 0.45), element.main, 4.2)
	add(g, torso, at(0, -0.1, -0.55), v3(0.5, 1.5, 0.1), element.dark, M.Fabric)
	for i, z in { -0.5, 0.5 } do -- split robe
		add(g, hips, at(0, -1.05, z) * turn(if i == 1 then 8 else -8, 0, 0), v3(1.9, 1.9, 0.12), cloth, M.Fabric)
	end
	add(g, head, at(0, 0.12, 0.16), v3(1.5, 1.45, 1.35), cloth, M.Fabric)
	add(g, head, at(0, 0.88, 0.1) * turn(24, 0, 0), v3(1.3, 0.5, 1.35), cloth, M.Fabric)
	add(g, head, at(0, 0, -0.56), v3(1.08, 0.95, 0.16), rgb(10, 9, 13))
	for _, s in { -1, 1 } do
		add(g, head, at(s * 0.24, 0.1, -0.66) * turn(0, 0, s * 14), v3(0.26, 0.09, 0.05), element.light, M.Neon)
	end
	outline(model, Color3.new(0, 0, 0))
	return model
end

-- Cassian Vale of the Sunspire Guard: everything the player is told they cannot be.
function Rig.rival(): Model
	local model = body(rgb(226, 190, 160))
	paint(model, LEGS, rgb(222, 218, 210))
	paint(model, TOP, rgb(236, 232, 224))
	local g = group(model, "Outfit")
	local torso, head = limb(model, "UpperTorso"), limb(model, "Head")
	cloak(g, torso, rgb(232, 226, 212), GOLD, 4.4)
	add(g, torso, at(0, -0.05, -0.56), v3(1.5, 1.3, 0.14), GOLD, M.Metal)
	for _, s in { -1, 1 } do
		add(g, torso, at(s * 1.2, 0.72, 0), v3(1.1, 0.4, 1.3), GOLD, M.Metal)
	end
	face(g, head, rgb(90, 170, 255))
	spikes(g, head, rgb(214, 196, 150), rgb(238, 226, 190))
	outline(model, Color3.new(0, 0, 0))
	return model
end

function Rig.demon(scale: number): Model
	local model = body(rgb(24, 20, 27))
	local g = group(model, "Outfit")
	local torso, head = limb(model, "UpperTorso"), limb(model, "Head")
	add(g, torso, at(0, 0.35, -0.1), v3(2.7, 1.3, 1.5), INK, M.Slate)
	add(g, torso, at(0, 0.7, 0.35) * turn(-20, 0, 0), v3(3, 0.8, 1.2), INK, M.Slate)
	for _, s in { -1, 1 } do
		for i = 1, 3 do -- ribs of light
			add(g, torso, at(s * 0.5, 0.75 - i * 0.38, -0.88) * turn(0, 0, s * 24), v3(0.8, 0.09, 0.06), BLOOD, M.Neon)
		end
		for i = 1, 3 do -- shoulder spikes
			add(g, torso, at(s * (1.1 + i * 0.22), 0.95 + i * 0.1, 0.2) * turn(-15, 0, -s * (14 + i * 15)), v3(0.26, 1.3 - i * 0.2, 0.26), BONE, M.Slate)
		end
		add(g, head, at(s * 0.27, 0.1, -0.66) * turn(0, 0, s * 20), v3(0.36, 0.13, 0.06), BLOOD, M.Neon)
		local side = if s == 1 then "Right" else "Left"
		local hand = limb(model, side .. "Hand")
		for i = -1, 1 do
			add(g, hand, at(i * 0.25, -0.6, -0.15) * turn(18, 0, i * 9), v3(0.14, 1.1, 0.16), BONE, M.Slate)
		end
		local arm = limb(model, side .. "LowerArm")
		add(g, arm, at(), arm.Size * 1.35, INK, M.Slate)
		add(g, arm, at(0, 0, -arm.Size.Z * 0.7), v3(0.1, arm.Size.Y, 0.05), BLOOD, M.Neon)
	end
	add(g, head, at(0, 0, -0.1), v3(1.28, 1.22, 1.1), INK, M.Slate)
	for i = -2, 2 do -- teeth
		add(g, head, at(i * 0.17, -0.34, -0.67), v3(0.09, 0.24, 0.07), BONE)
	end
	horns(g, head, BONE, 2.8)
	wings(g, torso, 5.4)
	embers(torso, 30, 0.9)
	outline(model, BLOOD)
	model:ScaleTo(scale)
	return model
end

return Rig
