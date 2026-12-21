--!strict
-- Loot containers: where they go inside a unit (pure `plan`, tested by SelfTest),
-- the chunky cartoon models themselves (`build`), and their lid/flap animation (`open`).
--
-- Interior local space: X = width, Y = up (floor at -Size.Y/2), Z = depth.
-- Interior's LookVector (-Z) points out to the door, so the door side is z = -Size.Z/2.
-- Every container's front also faces -Z (the door), so safes and labels face the crowd.

local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage").SOLD.Shared
local Config = require(Shared.Config)
local Items = require(Shared.Items)
local Loot = require(script.Parent.Loot)

export type Slot = {
	Kind: string,
	X: number, -- local centre of the footprint
	Z: number,
	Y: number, -- height of the container's bottom above the floor (0 unless stacked)
	Yaw: number, -- radians
	Size: Vector3, -- W, H, D before yaw
	Base: number?, -- index of the slot this one sits on
}

-- W, H, D per kind (studs)
local SIZES: { [string]: Vector3 } = {
	Box = Vector3.new(3.0, 2.4, 2.6),
	Tote = Vector3.new(3.2, 2.0, 2.3),
	Crate = Vector3.new(3.4, 3.0, 3.4),
	Sheet = Vector3.new(4.0, 4.4, 3.4),
	Trunk = Vector3.new(3.8, 2.6, 2.3),
	Safe = Vector3.new(2.8, 3.2, 2.8),
}
local CAN_TOP = { Box = true, Tote = true }
local CAN_BASE = { Box = true, Tote = true, Crate = true, Trunk = true }

local CELL = 4.6 -- minimum grid cell
local MARGIN = 0.5 -- gap to side/back walls
local FRONT_CLEAR = 4.5 -- walk-in space behind the door
local MAX_YAW = math.rad(12)

local Containers = {}
Containers.Sizes = SIZES

local function aabb(size: Vector3, yaw: number): (number, number)
	local c, s = math.abs(math.cos(yaw)), math.abs(math.sin(yaw))
	return size.X * c + size.Z * s, size.X * s + size.Z * c
end

-- Decide count, kinds and positions. Grid cells with jitter guarantee no overlaps; the middle column
-- stays free as an aisle (except the back row) so the winner can reach every prompt.
-- size: a Config.Sizes key (count range, kind weights, safe cap); nil = Medium.
function Containers.plan(interior: Vector3, rng: Random, size: string?): { Slot }
	local sz = Config.Sizes[size or "Medium"] or Config.Sizes.Medium
	local usableW = interior.X - 2 * MARGIN
	-- small units are shallow: a shorter walk-in strip still leaves two rows of cells
	local usableD = interior.Z - math.min(FRONT_CLEAR, interior.Z * 0.28) - MARGIN
	local cols = math.max(1, math.floor(usableW / CELL))
	local rows = math.max(1, math.floor(usableD / CELL))
	local cw, cd = usableW / cols, usableD / rows
	local aisle = if cols >= 3 then (cols + 1) // 2 else nil

	-- cells sorted back row first (row 1 = back wall, +Z)
	local cells: { { X: number, Z: number, Row: number } } = {}
	for row = 1, rows do
		local rowCells = {}
		for col = 1, cols do
			if col == aisle and row < rows then
				continue
			end
			table.insert(rowCells, {
				X = -interior.X / 2 + MARGIN + (col - 0.5) * cw,
				Z = interior.Z / 2 - MARGIN - (row - 0.5) * cd,
				Row = row,
			})
		end
		rng:Shuffle(rowCells)
		for _, c in rowCells do
			table.insert(cells, c)
		end
	end

	local count = rng:NextInteger(sz.Containers.Min, sz.Containers.Max)
	local kinds: { string } = {}
	local safes = 0
	for i = 1, count do
		-- beyond the grid's capacity, only stackable kinds
		local k = if i > #cells then (if rng:NextNumber() < 0.6 then "Box" else "Tote") else Loot.pickKind(rng, safes < sz.MaxSafes, sz.KindMult)
		safes += if k == "Safe" then 1 else 0
		table.insert(kinds, k)
	end
	-- tall things to the back looks natural and keeps sight lines from the door
	table.sort(kinds, function(a, b)
		return SIZES[a].Y > SIZES[b].Y
	end)

	local slots: { Slot } = {}
	local tops: { string } = {}
	for _, k in kinds do
		local wantsTop = CAN_TOP[k] and rng:NextNumber() < 0.25
		if #slots >= #cells or wantsTop then
			table.insert(tops, k)
			continue
		end
		local cell = cells[#slots + 1]
		local s = 0.9 + rng:NextNumber() * 0.15
		local size = SIZES[k] * s
		local yaw = (rng:NextNumber() * 2 - 1) * MAX_YAW
		local ax, az = aabb(size, yaw)
		if ax > cw - 0.2 or az > cd - 0.2 then
			yaw = 0
			ax, az = size.X, size.Z
		end
		if ax > cw - 0.2 or az > cd - 0.2 then
			local f = math.min((cw - 0.2) / ax, (cd - 0.2) / az)
			size = Vector3.new(size.X * f, size.Y, size.Z * f)
			ax, az = size.X, size.Z
		end
		table.insert(slots, {
			Kind = k,
			X = cell.X + (rng:NextNumber() - 0.5) * (cw - ax - 0.1),
			Z = cell.Z + (rng:NextNumber() - 0.5) * (cd - az - 0.1),
			Y = 0,
			Yaw = yaw,
			Size = size,
			Base = nil,
		})
	end

	-- stack the tops onto free stackable bases (same yaw and centre, smaller footprint => inside the base)
	local used: { [number]: boolean } = {}
	for _, k in tops do
		local placed = false
		for i, base in slots do
			if not used[i] and base.Base == nil and CAN_BASE[base.Kind] and base.Size.Y + SIZES[k].Y < interior.Y - 0.5 then
				local own = SIZES[k] * (0.85 + rng:NextNumber() * 0.1)
				local size = Vector3.new(math.min(own.X, base.Size.X * 0.92), own.Y, math.min(own.Z, base.Size.Z * 0.92))
				used[i] = true
				table.insert(slots, { Kind = k, X = base.X, Z = base.Z, Y = base.Size.Y, Yaw = base.Yaw, Size = size, Base = i })
				placed = true
				break
			end
		end
		if not placed and #slots < #cells then
			-- nothing to sit on: use a free floor cell instead
			local cell = cells[#slots + 1]
			table.insert(slots, { Kind = k, X = cell.X, Z = cell.Z, Y = 0, Yaw = 0, Size = SIZES[k], Base = nil })
		end
	end
	return slots
end

----------------------------------------------------------------------------------------------------
-- Model building
----------------------------------------------------------------------------------------------------

type Opener = { Target: Model, To: CFrame, Fade: boolean }
local openers: { [Model]: { Opener } } = setmetatable({}, { __mode = "k" }) :: any

local function material(name: string, fallback: Enum.Material): Enum.Material
	-- newer materials (Cardboard, Leather, Plastic...) may not exist on every client build
	local ok, m = pcall(function()
		return (Enum.Material :: any)[name]
	end)
	return if ok and m then m else fallback
end
local CARDBOARD = material("Cardboard", Enum.Material.SmoothPlastic)
local LEATHER = material("Leather", Enum.Material.SmoothPlastic)
local PLASTIC = material("Plastic", Enum.Material.SmoothPlastic)

local rgb = Color3.fromRGB

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, solid: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.Anchored = true
	p.CanCollide = solid == true
	p.CanQuery = solid == true
	p.CanTouch = false
	p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function sub(parent: Instance, name: string, pivot: CFrame): Model
	local m = Instance.new("Model")
	m.Name = name
	m.WorldPivot = pivot
	m.Parent = parent
	return m
end

local function cyl(p: Part): Part
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function pick<T>(rng: Random, list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

-- Each builder gets the model, the world CFrame of the bottom-centre (front = -Z), size and rng.
-- It returns the solid body part (prompt host) and its openers.
type Builder = (Model, CFrame, Vector3, Random) -> (BasePart, { Opener })
local builders: { [string]: Builder } = {}

builders.Box = function(m: Model, o: CFrame, s: Vector3, rng: Random): (BasePart, { Opener })
	local w, h, d = s.X, s.Y, s.Z
	local bodyH = h - 0.15
	local tone = rng:NextNumber() * 0.12
	local brown = rgb(196, 150, 96):Lerp(rgb(150, 105, 60), tone)
	local tape = rgb(232, 204, 150)
	local body = part(m, "Body", Vector3.new(w, bodyH, d), o * CFrame.new(0, bodyH / 2, 0), brown, CARDBOARD, true)
	part(m, "TapeFront", Vector3.new(0.6, bodyH * 0.35, 0.04), o * CFrame.new(0, bodyH * 0.825, -d / 2 - 0.02), tape, PLASTIC)
	part(m, "TapeBack", Vector3.new(0.6, bodyH * 0.35, 0.04), o * CFrame.new(0, bodyH * 0.825, d / 2 + 0.02), tape, PLASTIC)
	part(m, "Label", Vector3.new(w * 0.32, bodyH * 0.22, 0.04), o * CFrame.new(-w * 0.22, bodyH * 0.4, -d / 2 - 0.02), rgb(250, 250, 245), Enum.Material.SmoothPlastic)
	local ops: { Opener } = {}
	for _, side in { -1, 1 } do
		-- flap hinged on the outer top edge, lying inward; opens by flipping outward
		local hinge = o * CFrame.new(side * w / 2, bodyH, 0)
		local flap = sub(m, "Flap", hinge)
		local inward = -side
		part(flap, "Flap", Vector3.new(w / 2, 0.15, d), hinge * CFrame.new(inward * w / 4, 0.075, 0), brown:Lerp(Color3.new(1, 1, 1), 0.06), CARDBOARD)
		part(flap, "Tape", Vector3.new(0.3, 0.04, d + 0.04), hinge * CFrame.new(inward * (w / 2 - 0.15), 0.17, 0), tape, PLASTIC)
		table.insert(ops, { Target = flap, To = hinge * CFrame.Angles(0, 0, inward * math.rad(115)), Fade = false })
	end
	return body, ops
end

builders.Crate = function(m: Model, o: CFrame, s: Vector3, rng: Random): (BasePart, { Opener })
	local w, h, d = s.X, s.Y, s.Z
	local bodyH = h - 0.25
	local dark, light, mid = rgb(110, 72, 40), rgb(214, 160, 98), rgb(165, 112, 62)
	local body = part(m, "Body", Vector3.new(w - 0.3, bodyH - 0.1, d - 0.3), o * CFrame.new(0, bodyH / 2, 0), dark, Enum.Material.Wood, true)
	for i = 1, 3 do
		local y = bodyH * (i - 0.5) / 3
		local sh = bodyH * 0.24
		part(m, "Slat", Vector3.new(w - 0.1, sh, 0.22), o * CFrame.new(0, y, -d / 2 + 0.11), light, Enum.Material.Wood)
		part(m, "Slat", Vector3.new(w - 0.1, sh, 0.22), o * CFrame.new(0, y, d / 2 - 0.11), light, Enum.Material.Wood)
		part(m, "Slat", Vector3.new(0.22, sh, d - 0.1), o * CFrame.new(-w / 2 + 0.11, y, 0), light, Enum.Material.Wood)
		part(m, "Slat", Vector3.new(0.22, sh, d - 0.1), o * CFrame.new(w / 2 - 0.11, y, 0), light, Enum.Material.Wood)
	end
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			part(m, "Post", Vector3.new(0.4, bodyH, 0.4), o * CFrame.new(x * (w / 2 - 0.15), bodyH / 2, z * (d / 2 - 0.15)), mid, Enum.Material.Wood)
		end
	end
	-- lid hinged at the back top edge
	local hinge = o * CFrame.new(0, bodyH, d / 2)
	local lid = sub(m, "Lid", hinge)
	part(lid, "Lid", Vector3.new(w + 0.1, 0.25, d + 0.1), hinge * CFrame.new(0, 0.125, -d / 2), light, Enum.Material.Wood)
	for _, z in { -0.3, 0.3 } do
		part(lid, "Batten", Vector3.new(w * 0.9, 0.14, 0.4), hinge * CFrame.new(0, 0.32, -d / 2 + z * d), mid, Enum.Material.Wood)
	end
	return body, { { Target = lid, To = hinge * CFrame.Angles(math.rad(105), 0, 0), Fade = false } }
end

builders.Tote = function(m: Model, o: CFrame, s: Vector3, rng: Random): (BasePart, { Opener })
	local w, h, d = s.X, s.Y, s.Z
	local bodyH = h - 0.3
	local lidColor = pick(rng, { rgb(235, 64, 52), rgb(40, 132, 240), rgb(60, 190, 90), rgb(250, 200, 40), rgb(160, 90, 230) })
	local body = part(m, "Body", Vector3.new(w - 0.1, bodyH, d - 0.1), o * CFrame.new(0, bodyH / 2, 0), rgb(222, 228, 236), PLASTIC, true)
	body.Transparency = 0.08
	part(m, "Rim", Vector3.new(w + 0.1, 0.2, d + 0.1), o * CFrame.new(0, bodyH - 0.1, 0), rgb(196, 204, 214), PLASTIC)
	for _, x in { -1, 1 } do
		part(m, "Handle", Vector3.new(0.16, 0.3, d * 0.4), o * CFrame.new(x * (w / 2 + 0.03), bodyH - 0.45, 0), rgb(150, 158, 170), PLASTIC)
	end
	local hinge = o * CFrame.new(0, bodyH, d / 2 + 0.1)
	local lid = sub(m, "Lid", hinge)
	part(lid, "Lid", Vector3.new(w + 0.2, 0.2, d + 0.2), hinge * CFrame.new(0, 0.1, -d / 2 - 0.1), lidColor, PLASTIC)
	part(lid, "Raised", Vector3.new(w * 0.7, 0.12, d * 0.65), hinge * CFrame.new(0, 0.26, -d / 2 - 0.1), lidColor:Lerp(Color3.new(1, 1, 1), 0.15), PLASTIC)
	return body, { { Target = lid, To = hinge * CFrame.Angles(math.rad(110), 0, 0), Fade = false } }
end

builders.Sheet = function(m: Model, o: CFrame, s: Vector3, rng: Random): (BasePart, { Opener })
	local w, h, d = s.X, s.Y, s.Z
	-- the furniture underneath (seen once the sheet is pulled off)
	local fw, fh, fd = w * 0.88, h * 0.86, d * 0.85
	local body = part(m, "Body", Vector3.new(fw, fh, fd), o * CFrame.new(0, fh / 2, 0), rgb(120, 78, 46), Enum.Material.Wood, true)
	for i = 1, 3 do
		part(m, "Drawer", Vector3.new(fw * 0.84, fh * 0.22, 0.1), o * CFrame.new(0, fh * (i - 0.5) / 3.2 + 0.1, -fd / 2 - 0.05), rgb(166, 112, 66), Enum.Material.Wood)
	end
	-- the dust sheet: a block with a rounded top, a flared hem and a couple of folds
	local cloth, hem = rgb(240, 232, 214), rgb(224, 214, 192)
	local pivot = o
	local cover = sub(m, "Cover", pivot)
	local r = d * 0.48
	local blockH = h - r
	part(cover, "Drape", Vector3.new(w, blockH, d), o * CFrame.new(0, blockH / 2, 0), cloth, Enum.Material.Fabric)
	cyl(part(cover, "Top", Vector3.new(w - 0.05, r * 2, r * 2), o * CFrame.new(0, blockH, 0), cloth, Enum.Material.Fabric))
	part(cover, "Hem", Vector3.new(w + 0.3, 0.5, d + 0.3), o * CFrame.new(0, 0.25, 0), hem, Enum.Material.Fabric)
	for _, x in { -0.25, 0.3 } do
		part(cover, "Fold", Vector3.new(0.16, blockH * 0.8, 0.4), o * CFrame.new(x * w, blockH * 0.45, -d / 2 - 0.05), hem, Enum.Material.Fabric)
	end
	return body, { { Target = cover, To = pivot * CFrame.new(0.6, 3.2, 0) * CFrame.Angles(0, 0.4, 0.3), Fade = true } }
end

builders.Trunk = function(m: Model, o: CFrame, s: Vector3, rng: Random): (BasePart, { Opener })
	local w, h, d = s.X, s.Y, s.Z
	local r = d / 2
	local bodyH = h - r
	local color = pick(rng, { rgb(52, 96, 170), rgb(160, 48, 52), rgb(40, 128, 96), rgb(120, 70, 150) })
	local brass = rgb(232, 182, 72)
	local body = part(m, "Body", Vector3.new(w, bodyH, d), o * CFrame.new(0, bodyH / 2, 0), color, LEATHER, true)
	for _, x in { -0.3, 0.3 } do
		part(m, "Band", Vector3.new(0.3, bodyH, 0.06), o * CFrame.new(x * w, bodyH / 2, -d / 2 - 0.03), brass, Enum.Material.Metal)
		part(m, "Band", Vector3.new(0.3, bodyH, 0.06), o * CFrame.new(x * w, bodyH / 2, d / 2 + 0.03), brass, Enum.Material.Metal)
	end
	for _, x in { -1, 1 } do
		for _, y in { 0.17, bodyH - 0.17 } do
			part(m, "Corner", Vector3.new(0.36, 0.36, 0.36), o * CFrame.new(x * (w / 2 - 0.12), y, -d / 2 + 0.12), brass, Enum.Material.Metal)
		end
	end
	part(m, "Latch", Vector3.new(0.5, 0.55, 0.12), o * CFrame.new(0, bodyH - 0.25, -d / 2 - 0.06), brass, Enum.Material.Metal)
	-- domed lid: a cylinder half-sunk into the body, hinged at the back top edge
	local hinge = o * CFrame.new(0, bodyH, r)
	local lid = sub(m, "Lid", hinge)
	cyl(part(lid, "Lid", Vector3.new(w, d, d), o * CFrame.new(0, bodyH, 0), color:Lerp(Color3.new(0, 0, 0), 0.08), LEATHER))
	for _, x in { -0.3, 0.3 } do
		cyl(part(lid, "LidBand", Vector3.new(0.3, d + 0.1, d + 0.1), o * CFrame.new(x * w, bodyH, 0), brass, Enum.Material.Metal))
	end
	return body, { { Target = lid, To = hinge * CFrame.Angles(math.rad(100), 0, 0), Fade = false } }
end

builders.Safe = function(m: Model, o: CFrame, s: Vector3, rng: Random): (BasePart, { Opener })
	local w, h, d = s.X, s.Y, s.Z
	local feet = 0.3
	local bodyH = h - feet
	local steel = pick(rng, { rgb(62, 92, 82), rgb(58, 64, 76), rgb(120, 40, 44) })
	local gold = rgb(236, 186, 64)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			part(m, "Foot", Vector3.new(0.4, feet, 0.4), o * CFrame.new(x * (w / 2 - 0.3), feet / 2, z * (d / 2 - 0.3)), rgb(30, 30, 34), Enum.Material.Metal)
		end
	end
	local body = part(m, "Body", Vector3.new(w, bodyH, d), o * CFrame.new(0, feet + bodyH / 2, 0), steel, Enum.Material.Metal, true)
	part(m, "Plate", Vector3.new(w * 0.45, 0.28, 0.05), o * CFrame.new(0, feet + bodyH - 0.25, -d / 2 - 0.025), gold, Enum.Material.Metal)
	-- door on the front, hinged on its left edge, swings outward
	local dw, dh = w * 0.8, bodyH * 0.72
	local dy = feet + bodyH * 0.45
	local hinge = o * CFrame.new(-dw / 2, dy, -d / 2 - 0.1)
	local door = sub(m, "Door", hinge)
	local face = steel:Lerp(Color3.new(1, 1, 1), 0.25)
	part(door, "Door", Vector3.new(dw, dh, 0.2), hinge * CFrame.new(dw / 2, 0, 0), face, Enum.Material.Metal)
	local dialCF = hinge * CFrame.new(dw * 0.4, dh * 0.12, -0.15) * CFrame.Angles(0, math.rad(90), 0)
	cyl(part(door, "Dial", Vector3.new(0.14, 0.9, 0.9), dialCF, rgb(214, 214, 220), Enum.Material.Metal))
	cyl(part(door, "Knob", Vector3.new(0.3, 0.3, 0.3), dialCF * CFrame.new(-0.15, 0, 0), gold, Enum.Material.Metal))
	part(door, "Handle", Vector3.new(0.7, 0.14, 0.14), hinge * CFrame.new(dw * 0.75, -dh * 0.25, -0.2), rgb(214, 214, 220), Enum.Material.Metal)
	return body, { { Target = door, To = hinge * CFrame.Angles(0, math.rad(105), 0), Fade = false } }
end

-- Build the container for a planned slot inside the given Interior part. Returns the Model
-- (tagged SOLD_Container, prompt disabled until Opening).
function Containers.build(slot: Slot, interior: BasePart, unitId: string, index: number, rng: Random, parent: Instance): Model
	local origin = interior.CFrame
		* CFrame.new(slot.X, -interior.Size.Y / 2 + slot.Y, slot.Z)
		* CFrame.Angles(0, slot.Yaw, 0)
	local m = Instance.new("Model")
	m.Name = string.format("%s_%d", slot.Kind, index)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	m:SetAttribute("UnitId", unitId)
	m:SetAttribute("Kind", slot.Kind)
	m:SetAttribute("Opened", false)
	local body, ops = builders[slot.Kind](m, origin, slot.Size, rng)
	m.PrimaryPart = body
	m.WorldPivot = origin
	openers[m] = ops

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "OpenPrompt"
	prompt.ActionText = "Open"
	prompt.ObjectText = Items.Containers[slot.Kind].Name
	prompt.HoldDuration = 0.4
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = Config.Containers.PromptDistance
	prompt.Enabled = false
	prompt.Parent = body

	CollectionService:AddTag(m, "SOLD_Container")
	m.Parent = parent
	return m
end

-- Animate the lid/flaps/sheet open, mark Opened and remove the prompt. Non-yielding.
function Containers.open(m: Model)
	m:SetAttribute("Opened", true)
	local body = m.PrimaryPart
	local prompt = body and body:FindFirstChild("OpenPrompt")
	if prompt then
		prompt:Destroy()
	end
	for _, op in openers[m] or {} do
		local target = op.Target
		local v = Instance.new("CFrameValue")
		v.Value = target:GetPivot()
		v.Changed:Connect(function(cf)
			if target.Parent then
				target:PivotTo(cf)
			end
		end)
		local info = TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		local tw = TweenService:Create(v, info, { Value = op.To })
		tw.Completed:Once(function()
			v:Destroy()
			if op.Fade then
				target:Destroy()
			end
		end)
		if op.Fade then
			for _, d in target:GetDescendants() do
				if d:IsA("BasePart") then
					TweenService:Create(d, TweenInfo.new(0.6), { Transparency = 1 }):Play()
				end
			end
		end
		tw:Play()
	end
	openers[m] = nil
end

function Containers.setPromptsEnabled(list: { Model }, enabled: boolean)
	for _, m in list do
		local body = m.PrimaryPart
		local prompt = body and body:FindFirstChild("OpenPrompt") :: ProximityPrompt?
		if prompt then
			prompt.Enabled = enabled
		end
	end
end

return Containers
