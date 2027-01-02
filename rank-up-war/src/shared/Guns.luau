--!strict
-- The guns as they look with everything that is fitted to them: in your own hands, on other soldiers and in the
-- menu. Most parts are taken from the other gun models (a real scope, a real bipod); the rest is built here.
-- The models came with sights that cannot be seen through or that sit off the line of fire, so most guns carry an
-- open red-dot sight instead. The dot itself is drawn by the Hud in the middle of the screen: that is where the
-- round goes, however the gun moves.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent.Config)
local Rules = require(script.Parent.Rules)

local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Color3.fromRGB
local M = Enum.Material

-- Where things go, in studs from the gun's Root: x right, y up, -z to the front.
type Frame = {
	At: Vector3, -- the middle of the glass of a red-dot sight
	Rail: number, -- the surface sights stand on
	Off: { string }, -- the model's own sights, gone once another is fitted
	Keeps: boolean?, -- the sight it comes with is the model's own
	Front: number?, -- where an iron front sight stands
	Step: number?, -- and on what, where that is not as high as the rail
	Post: Vector3?, -- the tip of the front sight that is part of the model and always stays
	Bore: number?, -- how high the barrel is, where the mark in the model has it wrong
	Barrel: number, -- where a muzzle device starts
	Hand: { X: number, Low: number, High: number, Back: number, Front: number }, -- the handguard
	Grip: number, -- how far out a grip goes
	Fore: Vector3?, -- where the left hand goes on the grip it comes with
	Back: number, -- where the stock starts
	Butt: { Y: number, High: number, Z: number }, -- and its end
	Own: { [string]: { string } }, -- slot -> parts of the model that are replaced there
}
local PRECISION_BIPOD = { "Bipod Base", "Right Bipod Spring", "Right Bipod Leg", "Left Bipod Leg" }
local FRAMES: { [string]: Frame } = {
	Rifle = { At = V(0, 0.7, -0.25), Rail = 0.51, Off = { "MBUS Unfolded" }, Post = V(0, 0.64, -1.59), Barrel = -2.14, Hand = { X = 0.12, Low = 0.26, High = 0.52, Back = -0.76, Front = -1.47 }, Grip = -1.15, Back = 0.03, Butt = { Y = 0.2, High = 0.4, Z = 0.91 }, Own = { Muzzle = { "MuzzlePart" }, Guard = { "Handguard", "HandguardPart" }, Stock = { "Meshes/Aero Precision M4E1_M4E1.007 (1)", "Tube" } } },
	Battle = { At = V(0, 0.79, -0.2), Rail = 0.634, Off = { "Rear Sight", "Rear Sight Base", "Front Sight" }, Front = -1.6, Barrel = -2.3, Hand = { X = 0.11, Low = 0.32, High = 0.62, Back = -0.95, Front = -1.6 }, Grip = -1.25, Back = 0.25, Butt = { Y = 0.2, High = 0.46, Z = 1.11 }, Own = { Stock = { "Stock" } } },
	Smg = { At = V(0, 0.8, -0.35), Rail = 0.63, Off = { "Rear Sight" }, Post = V(0, 0.665, -1.3), Barrel = -1.44, Hand = { X = 0.1, Low = 0.3, High = 0.56, Back = -0.92, Front = -1.34 }, Grip = -1.19, Fore = V(0, 0.1, -1.19), Back = 0.18, Butt = { Y = 0.3, High = 0.4, Z = 1.2 }, Own = { Grip = { "ForegripPart" }, Stock = { "Stock" } } },
	Compact = { At = V(0, 0.61, -0.2), Rail = 0.445, Off = {}, Front = -1.2, Barrel = -1.4, Hand = { X = 0.08, Low = 0.21, High = 0.46, Back = -0.77, Front = -1.24 }, Grip = -1.0, Back = 0.08, Butt = { Y = 0.11, High = 0.34, Z = 0.98 }, Own = { Muzzle = { "Compensator" }, Guard = { "Handguard" }, Stock = { "Stock" } } },
	Lmg = { At = V(0, 0.8, -0.15), Rail = 0.595, Off = { "Trijicon TA01NSN", "Trijicon ACOG Riser Mount", "Union" }, Front = -1.35, Step = 0.525, Barrel = -2.4, Hand = { X = 0.1, Low = 0.15, High = 0.5, Back = -0.8, Front = -1.4 }, Grip = -1.1, Back = 0.3, Butt = { Y = 0.2, High = 0.4, Z = 1.23 }, Own = { Grip = { "BipodPoint" } } },
	LightLmg = { At = V(0, 0.67, -0.25), Rail = 0.48, Off = {}, Front = -1.5, Bore = 0.333, Barrel = -2.92, Hand = { X = 0.055, Low = 0.25, High = 0.45, Back = -1, Front = -1.55 }, Grip = -1.3, Back = 0.11, Butt = { Y = 0.13, High = 0.36, Z = 0.95 }, Own = { Grip = { "Bipod Pivot Base", "Right Bipod", "Left Bipod" }, Stock = { "Stock" } } },
	Shotgun = { At = V(0, 0.48, -0.45), Rail = 0.3, Off = {}, Front = -2.45, Barrel = -2.55, Hand = { X = 0.035, Low = 0.08, High = 0.28, Back = -2, Front = -2.45 }, Grip = -1.62, Back = 0.2, Butt = { Y = -0.17, High = 0.38, Z = 1 }, Own = {} },
	AutoShotgun = { At = V(0, 0.75, -0.3), Rail = 0.62, Off = { "Post" }, Front = -1.9, Step = 0.604, Bore = 0.396, Barrel = -2.35, Hand = { X = 0.085, Low = 0.24, High = 0.5, Back = -1.2, Front = -1.9 }, Grip = -1.4, Fore = V(0, 0, -1.68), Back = 0.11, Butt = { Y = 0.05, High = 0.44, Z = 1.08 }, Own = { Grip = { "handle2_low" }, Stock = { "b_low" } } },
	Dmr = { At = V(0, 0.61, -0.35), Rail = 0.443, Off = { "Optic", "Rear Scope Cap", "Front Scope Cap", "Lens", "AimMesh" }, Keeps = true, Front = -1.7, Bore = 0.32, Barrel = -2.58, Hand = { X = 0.13, Low = 0.2, High = 0.44, Back = -0.7, Front = -1.85 }, Grip = -1.11, Back = 0.1, Butt = { Y = 0.09, High = 0.42, Z = 1.05 }, Own = { Grip = { "Bipod Base", "Left Bipod Spring", "Left Bipod Fot", "Left Bipod Extend", "Left Bipod Leg", "Right Bipod Spring", "Right Bipod Foot", "Right Bipod Extend", "Right Bipod Leg" }, Guard = { "SR-25 Handguard", "Handguard Rail Covers", "Frong Sling Swivel" } } },
	HeavyDmr = { At = V(0, 0.55, -0.4), Rail = 0.33, Off = { "Optic", "AimMesh" }, Keeps = true, Front = -1.75, Step = 0.354, Bore = 0.258, Barrel = -3.02, Hand = { X = 0.065, Low = 0.19, High = 0.36, Back = -0.94, Front = -1.81 }, Grip = -1.35, Back = 0.03, Butt = { Y = 0.05, High = 0.36, Z = 0.79 }, Own = { Guard = { "Handguard" }, Stock = { "Stock" } } },
	Sniper = { At = V(0, 0.45, -0.55), Rail = 0.25, Off = { "Scope Details", "Base", "Part" }, Keeps = true, Front = -2.7, Barrel = -2.95, Hand = { X = 0.08, Low = 0.05, High = 0.16, Back = -1, Front = -1.75 }, Grip = -1.6, Back = 0.2, Butt = { Y = -0.14, High = 0.42, Z = 1 }, Own = {} },
	Precision = { At = V(0, 0.57, -0.25), Rail = 0.41, Off = { "Optic" }, Keeps = true, Front = -1.5, Step = 0.434, Barrel = -2.18, Hand = { X = 0.09, Low = 0.22, High = 0.41, Back = -0.61, Front = -1.5 }, Grip = -1.05, Back = 0.11, Butt = { Y = 0.12, High = 0.4, Z = 0.95 }, Own = { Muzzle = { "Suppressor" }, Grip = PRECISION_BIPOD, Stock = { "Stock" } } },
	Pistol = { At = V(0, 0.38, -0.02), Rail = 0.29, Off = {}, Keeps = true, Front = -0.6, Barrel = -0.69, Hand = { X = 0.05, Low = 0.13, High = 0.2, Back = -0.3, Front = -0.7 }, Grip = -0.1, Back = 0.1, Butt = { Y = 0, High = 0.3, Z = 0.1 }, Own = {} },
}
local DARK, STEEL, POLYMER = rgb(26, 27, 29), rgb(44, 45, 48), rgb(34, 35, 36)

local Guns = { Frames = FRAMES }

local function guns(): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	return assets and assets:FindFirstChild("Guns")
end

-- As the model came.
function Guns.plain(id: string): Model?
	local folder = guns()
	local source = folder and folder:FindFirstChild(id)
	return if source and source:IsA("Model") then source else nil
end

-- Tools for one gun: everything is given in studs from its Root.
type Kit = {
	Slot: string, -- being filled; every part is named after it, as in "FittedOptic"
	bit: (size: Vector3, at: CFrame, color: Color3?, material: Enum.Material?) -> Part,
	rod: (wide: number, back: Vector3, long: number, color: Color3?, material: Enum.Material?) -> Part,
	take: (from: string, names: { string }, point: Vector3, to: Vector3, scale: Vector3?) -> (),
	mark: (name: string, at: CFrame) -> Attachment,
}
local function kitOf(gun: Model, root: BasePart, id: string): Kit
	local kit = { Slot = "" } :: Kit
	function kit.bit(size: Vector3, at: CFrame, color: Color3?, material: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Size, p.CFrame, p.Color, p.Material = size, root.CFrame * at, color or DARK, material or M.Metal
		p.Name = "Fitted" .. kit.Slot
		p.Parent = gun
		return p
	end
	-- a round bar along the barrel, from `back` forward
	function kit.rod(wide: number, back: Vector3, long: number, color: Color3?, material: Enum.Material?): Part
		local p = kit.bit(V(long, wide, wide), CF(back - V(0, 0, long / 2)) * A(0, math.pi / 2, 0), color, material)
		p.Shape = Enum.PartType.Cylinder
		return p
	end
	-- parts of another gun, so that what is at `point` there comes to `to` here
	function kit.take(from: string, names: { string }, point: Vector3, to: Vector3, scale: Vector3?)
		local source = Guns.plain(from)
		local base = source and source.PrimaryPart
		if not (source and base) then
			return
		end
		local s = scale or V(1, 1, 1)
		for _, d in source:GetDescendants() do
			if d:IsA("BasePart") and table.find(names, d.Name) then
				local p, rel = d:Clone(), base.CFrame:ToObjectSpace(d.CFrame)
				for _, c in p:GetChildren() do
					if c:IsA("SurfaceAppearance") then
						if from == "Precision" and id ~= "Precision" and id ~= "Battle" then -- it is sand-coloured, the other guns are not
							c.Color = rgb(72, 74, 80)
						end
					elseif not c:IsA("DataModelMesh") then
						c:Destroy()
					end
				end
				Guns.stretch(p, rel, s)
				p.CFrame = root.CFrame * (rel.Rotation + to + (rel.Position - point) * s)
				p.Name = "Fitted" .. kit.Slot
				p.Parent = gun
			end
		end
	end
	function kit.mark(name: string, at: CFrame): Attachment
		local a = root:FindFirstChild(name)
		local mark = if a and a:IsA("Attachment") then a else Instance.new("Attachment")
		mark.Name, mark.CFrame = name, at
		mark.Parent = root
		return mark
	end
	return kit
end

-- Makes a part longer or wider along the gun's axes, whichever way it lies itself.
function Guns.stretch(p: BasePart, rel: CFrame, s: Vector3)
	local function along(axis: Vector3): number
		local x, y, z = math.abs(axis.X), math.abs(axis.Y), math.abs(axis.Z)
		return if x > y and x > z then s.X elseif y > z then s.Y else s.Z
	end
	p.Size *= V(along(rel.RightVector), along(rel.UpVector), along(rel.LookVector))
end

----------------------------------------------------------------------------------------------------
-- The parts
----------------------------------------------------------------------------------------------------
type Fitter = (k: Kit, f: Frame, bore: Vector3, hand: { [string]: number }, id: string) -> ()
local make: { [string]: Fitter } = {}

local WIDE, HIGH, THIN, DEEP = 0.15, 0.115, 0.012, 0.05 -- the glass of the red dot, and the frame round it
local function window(k: Kit, f: Frame, wide: number, high: number, thin: number, deep: number, long: number)
	local middle = CF(f.At)
	local side, top, cut = wide / 2 + thin / 2, high / 2 + thin / 2, math.min(wide, high) * 0.25
	for _, x in { -1, 1 } do
		k.bit(V(thin, high - cut + thin, deep), middle * CF(x * side, -cut / 2, 0))
		k.bit(V(cut * 1.45, thin, deep), middle * CF(x * (side - cut / 2), top - cut / 2, 0) * A(0, 0, -x * math.pi / 4))
	end
	k.bit(V(wide - cut * 2 + thin * 2, thin, deep), middle * CF(0, top, 0))
	local foot = f.At.Y - high / 2 - f.Rail -- from the glass down to the rail, and a little into the gun
	k.bit(V(wide + thin * 2, 0.045, long), middle * CF(0, -high / 2 - 0.0225, -0.05))
	if foot > 0.09 then -- a riser: two plates with daylight between them, and the bolts through
		for _, x in { -1, 1 } do
			k.bit(V(0.016, foot, long * 0.6), middle * CF(x * wide * 0.27, -high / 2 - foot / 2, -0.05))
		end
		for _, z in { -0.09, -0.01 } do
			k.bit(V(wide * 0.7, 0.028, 0.028), middle * CF(0, -high / 2 - foot * 0.62, z), STEEL)
		end
	else
		k.bit(V(wide * 0.5, foot + 0.06, long * 0.83), middle * CF(0, -high / 2 - (foot + 0.06) / 2, -0.05))
	end
	k.bit(V(wide * 0.75, 0.03, long * 0.67), middle * CF(0, -high / 2 - foot + 0.015, -0.05))
	for _, z in { -0.1, -0.03 } do
		k.bit(V(0.02, 0.026, 0.026), middle * CF(wide / 2 + thin + 0.008, -high / 2 - 0.0225, z))
	end
	local glass = k.bit(V(wide, high, 0.004), middle * CF(0, 0, -0.01), rgb(150, 190, 200), M.SmoothPlastic)
	glass.Transparency = 0.93
	k.mark("Sight", middle)
end
function make.RedDot(k, f, _, _, id)
	if Config.Weapons[id].Class == "Sidearm" then
		window(k, f, 0.095, 0.075, 0.01, 0.035, 0.15)
	else
		window(k, f, WIDE, HIGH, THIN, DEEP, 0.24)
	end
end
function make.Holo(k, f)
	window(k, f, 0.18, 0.13, 0.02, 0.14, 0.36)
	k.bit(V(0.17, 0.06, 0.09), CF(f.At + V(0, -0.075, 0.09)), POLYMER) -- the batteries
end
function make.Irons(k, f)
	local rear = V(0, if f.Post then f.Post.Y else f.At.Y, f.At.Z + 0.1)
	local tall = rear.Y - f.Rail
	k.bit(V(0.12, 0.03, 0.1), CF(0, f.Rail + 0.015, rear.Z))
	for _, x in { -1, 1 } do
		k.bit(V(0.03, tall, 0.03), CF(x * 0.036, f.Rail + tall / 2, rear.Z), STEEL) -- the notch
	end
	if tall > 0.05 then
		k.bit(V(0.05, tall - 0.045, 0.028), CF(0, f.Rail + (tall - 0.045) / 2, rear.Z), STEEL)
	end
	k.mark("Sight", CF(rear))
	if f.Front then
		local foot = f.Step or f.Rail
		tall = rear.Y - foot
		for _, x in { -1, 1 } do -- ears that keep the post from getting knocked
			k.bit(V(0.012, tall + 0.01, 0.05), CF(x * 0.05, foot + tall / 2, f.Front), STEEL)
		end
		k.bit(V(0.11, 0.05, 0.09), CF(0, foot, f.Front), DARK)
		k.bit(V(0.014, tall, 0.014), CF(0, foot + tall / 2, f.Front), STEEL) -- its tip is where the round goes
	end
end
function make.Prism(k, f)
	local z = f.At.Z
	k.take("Lmg", { "Trijicon TA01NSN" }, V(0, 0.58, -0.1), V(0, f.Rail, z))
	k.mark("Sight", CF(0, f.Rail + 0.13, z + 0.29))
end
function make.Scope(k, f)
	local z = f.At.Z
	k.take("Precision", { "Optic" }, V(0, 0.4, -0.47), V(0, f.Rail, z), V(0.82, 0.82, 0.72))
	k.mark("Sight", CF(0, f.Rail + 0.13, z + 0.4))
end
function make.LongScope(k, f)
	local z = f.At.Z
	k.take("Precision", { "Optic" }, V(0, 0.4, -0.47), V(0, f.Rail, z))
	k.mark("Sight", CF(0, f.Rail + 0.15, z + 0.53))
end

function make.FlashHider(k, _, bore)
	k.take("Rifle", { "MuzzlePart" }, V(0, 0.39, -2.12), bore)
	k.mark("Muzzle", CF(bore - V(0, 0, 0.17)))
end
function make.Compensator(k, _, bore, _, id)
	local small = Config.Weapons[id].Class == "Sidearm"
	local s = if small then V(1, 0.75, 0.6) else V(1, 1, 1) -- on a pistol it may not stand higher than the slide
	k.take("Compact", { "Compensator" }, V(0, 0.31, -1.34), if small then bore - V(0, 0.02, 0) else bore, s)
	k.mark("Muzzle", CF(bore - V(0, 0, 0.29 * s.Z)))
end
function make.Brake(k, _, bore)
	k.rod(0.07, bore, 0.3, STEEL)
	for i = 0, 2 do -- plates that turn the gas aside
		k.rod(0.12, bore - V(0, 0, 0.06 + i * 0.085), 0.04, STEEL)
	end
	k.mark("Muzzle", CF(bore - V(0, 0, 0.3)))
end
function make.Suppressor(k, _, bore, _, id)
	local class = Config.Weapons[id].Class
	if class == "Sidearm" then
		local low = bore - V(0, 0.035, 0) -- off-centre, as the real ones for pistols are, so that the sights clear it
		k.rod(0.105, low, 0.52, DARK, M.Metal)
		k.rod(0.115, low, 0.06, STEEL, M.Metal)
		k.mark("Muzzle", CF(bore - V(0, 0, 0.52)))
		return
	end
	local s = if class == "Breacher" then V(1.3, 1.3, 0.62) else V(1.05, 1.05, 0.58)
	k.take("Precision", { "Suppressor" }, V(-0.005, 0.32, -1.67), bore, s)
	k.mark("Muzzle", CF(bore - V(0, 0, 1.18 * s.Z)))
end
function make.Choke(k, _, bore)
	k.rod(0.1, bore, 0.16, STEEL)
	k.rod(0.112, bore - V(0, 0, 0.03), 0.05, DARK)
	k.mark("Muzzle", CF(bore - V(0, 0, 0.16)))
end

function make.Vertical(k, f, _, hand)
	k.take("Smg", { "ForegripPart" }, V(0, 0.3, -1.19), V(0, hand.Low + 0.02, f.Grip))
	k.mark("Foregrip", CF(0, hand.Low - 0.18, f.Grip))
end
function make.Angled(k, f, _, hand)
	local function ramp(size: Vector3, at: CFrame)
		local w = Instance.new("WedgePart")
		w.Anchored, w.CanCollide, w.CanQuery, w.CanTouch, w.CastShadow = true, false, false, false, false
		local p = k.bit(size, at, POLYMER, M.SmoothPlastic) -- for where it goes; a wedge has no other way to get there
		w.Size, w.CFrame, w.Color, w.Material, w.Name = p.Size, p.CFrame, p.Color, p.Material, p.Name
		w.Parent = p.Parent
		p:Destroy()
	end
	local y, z = hand.Low, f.Grip
	k.bit(V(0.1, 0.03, 0.52), CF(0, y - 0.005, z), POLYMER, M.SmoothPlastic)
	ramp(V(0.09, 0.17, 0.36), CF(0, y - 0.1, z - 0.06) * A(0, 0, math.pi)) -- slopes up toward the muzzle
	ramp(V(0.09, 0.17, 0.12), CF(0, y - 0.1, z + 0.18) * A(math.pi, 0, 0))
	k.mark("Foregrip", CF(0, y - 0.08, z))
end
function make.Bipod(k, _, _, hand)
	k.take("Precision", PRECISION_BIPOD, V(0, 0.23, -1.45), V(0, hand.Low + 0.01, hand.Front + 0.14), V(1.25, 1.25, 1))
end

function make.Skeleton(k, f, bore)
	k.take("Compact", { "Stock" }, V(0, 0.31, 0.08), V(0, bore.Y, f.Back))
end
function make.Marksman(k, f, bore)
	k.take("Precision", { "Stock" }, V(0, 0.32, 0.11), V(0, bore.Y, f.Back))
end
function make.Pad(k, f)
	local b = f.Butt
	k.take("Sniper", { "Rubber pad" }, V(0, -0.135, 0.86), V(0, b.Y, b.Z), V(1, b.High / 0.45, 0.8))
end

function make.Slim(k, f, bore, hand)
	local long = f.Hand.Back - f.Hand.Front
	k.take("Precision", { "Handguard" }, V(0, 0.315, -0.61), V(0, bore.Y, f.Hand.Back), V(1, 1, long / 0.98))
	hand.X, hand.Low, hand.High = 0.09, bore.Y - 0.095, bore.Y + 0.095
end
function make.Covers(k, _, _, hand)
	local x, tall, long = hand.X + 0.018, (hand.High - hand.Low) * 0.8, (hand.Back - hand.Front) * 0.85
	k.take("Dmr", { "Handguard Rail Covers" }, V(0, 0.19, -1.05), V(0, hand.Low - 0.018, (hand.Back + hand.Front) / 2), V(x / 0.13, tall / 0.21, long / 0.56))
	hand.X, hand.Low = x, hand.Low - 0.018
end

-- A pistol has room for both under its barrel; on a long gun they sit on either side of the handguard.
function make.Laser(k, f, _, hand, id)
	local at = if Config.Weapons[id].Class == "Sidearm" then V(0, hand.Low - 0.045, f.Hand.Back - 0.09) else V(hand.X + 0.03, (hand.Low + hand.High) / 2 + 0.03, hand.Front + 0.26)
	k.bit(V(0.075, 0.075, 0.19), CF(at), POLYMER, M.SmoothPlastic)
	k.bit(V(0.05, 0.02, 0.14), CF(at + V(0, 0.045, 0.01)), STEEL)
	k.rod(0.045, at + V(0, 0, -0.095), 0.02, STEEL)
	k.rod(0.022, at + V(0, 0, -0.1), 0.02, rgb(255, 40, 30), M.Neon)
	k.mark("LaserPoint", CF(at + V(0, 0, -0.12)))
end
function make.Light(k, f, _, hand, id)
	local small = Config.Weapons[id].Class == "Sidearm"
	local at = if small then V(0, hand.Low - 0.06, f.Hand.Back - 0.2) else V(-hand.X - 0.055, (hand.Low + hand.High) / 2, hand.Front + 0.34)
	local long = if small then 0.17 else 0.3
	k.rod(0.08, at, long, DARK)
	k.rod(0.11, at - V(0, 0, long), 0.09, DARK)
	k.rod(0.09, at - V(0, 0, long + 0.09), 0.004, rgb(214, 222, 226), M.Glass)
	k.bit(V(0.05, 0.07, 0.12), CF(at + V(if small then 0 else 0.045, if small then 0.045 else 0, -long / 2)), STEEL)
	local lamp = Instance.new("SpotLight")
	lamp.Name, lamp.Enabled, lamp.Range, lamp.Angle, lamp.Brightness, lamp.Shadows, lamp.Face, lamp.Color = "Lamp", false, 60, 46, 1.8, true, Enum.NormalId.Front, rgb(255, 250, 236)
	lamp.Parent = k.mark("LightPoint", CF(at - V(0, 0, long + 0.12)))
end

-- Its own magazine made longer or shorter, with the top where it was.
local function mag(gun: Model, root: BasePart, tall: number, wide: number)
	local m = gun:FindFirstChild("Mag", true)
	if m and m:IsA("BasePart") then
		local rel = root.CFrame:ToObjectSpace(m.CFrame)
		local high = math.abs(rel.RightVector.Y) * m.Size.X + math.abs(rel.UpVector.Y) * m.Size.Y + math.abs(rel.LookVector.Y) * m.Size.Z
		Guns.stretch(m, rel, V(wide, tall, 1))
		m.CFrame = root.CFrame * (rel + V(0, high * (1 - tall) / 2, 0))
	end
end
function make.Extended(k, _, bore, _, id)
	if id == "Shotgun" then
		k.rod(0.085, V(0, 0.11, -1.9), 0.56, STEEL) -- a longer tube under the barrel
		k.rod(0.095, V(0, 0.11, -2.43), 0.05, DARK)
		k.bit(V(0.03, bore.Y - 0.11, 0.06), CF(0, (bore.Y + 0.11) / 2, -2.4), STEEL)
	elseif id == "Sniper" then
		k.take("Dmr", { "Mag" }, V(0, 0.3, -0.49), V(0, 0.08, -0.58), V(1.1, 0.75, 1.3))
	end
end

----------------------------------------------------------------------------------------------------
local ORDER = { "Guard", "Optic", "Muzzle", "Grip", "Laser", "Light", "Mag", "Stock" } -- what sits on the handguard has to know which one it is

function Guns.fit(gun: Model, id: string, parts: { [string]: string })
	local f, root = FRAMES[id], gun.PrimaryPart
	if not (f and root) then
		return
	end
	-- where hands, eye and muzzle go is kept on the Root: the part it was on may be taken off
	for _, name in { "Grip", "Foregrip", "Sight", "Muzzle" } do
		local a = gun:FindFirstChild(name, true)
		if a and a:IsA("Attachment") and a.Parent ~= root then
			a.CFrame = root.CFrame:ToObjectSpace((a.Parent :: BasePart).CFrame * a.CFrame)
			a.Parent = root
		end
	end
	local k = kitOf(gun, root, id)
	local muzzle = root:FindFirstChild("Muzzle") :: Attachment
	if f.Bore then
		muzzle.CFrame += V(0, f.Bore - muzzle.CFrame.Y, 0)
	end
	local bore = V(muzzle.CFrame.X, muzzle.CFrame.Y, f.Barrel)
	local hand: { [string]: number } = table.clone(f.Hand) :: any
	local function strip(names: { string }?)
		for _, p in gun:GetDescendants() do
			if names and p:IsA("BasePart") and table.find(names, p.Name) then
				p:Destroy()
			end
		end
	end
	-- first everything that goes, so that nothing just fitted is taken off again
	for slot, list in Config.Fit[id] do
		if slot == "Optic" then
			strip(if parts.Optic ~= list[1] or not f.Keeps then f.Off else nil)
		elseif parts[slot] ~= list[1] and parts[slot] ~= "Pad" and parts[slot] ~= "Covers" then -- those two go onto what is there
			strip(f.Own[slot])
		end
	end
	if f.Fore then
		k.mark("Foregrip", CF(if parts.Grip == Config.Fit[id].Grip[1] then f.Fore else V(0, hand.Low, f.Grip)))
	end
	for _, slot in ORDER do
		local list, part = Config.Fit[id][slot], parts[slot]
		local came = list ~= nil and part == list[1] and (slot ~= "Optic" or f.Keeps == true)
		if list and part ~= "" and not came then
			k.Slot = slot
			make[part](k, f, bore, hand, id)
		end
	end
	if parts.Mag == "Extended" then
		mag(gun, root, 1.36, if id == "Lmg" then 1.12 else 1)
	elseif parts.Mag == "Short" then
		mag(gun, root, 0.68, 1)
	end
	if id == "HeavyDmr" and (parts.Stock == "Skeleton" or parts.Stock == "Marksman") then -- its own stock is also what you hold
		k.take("Compact", { "Pistol Grip" }, Vector3.zero, V(0, -0.02, 0.02))
	end
end
function make.Short() end -- see Guns.fit

-- Where on the gun each slot is, for the weapon bench.
function Guns.points(id: string): { [string]: Vector3 }
	local f = FRAMES[id]
	if not f then
		return {}
	end
	local h, y = f.Hand, (f.Hand.Low + f.Hand.High) / 2
	local gun = Guns.plain(id)
	local m, root = gun and gun:FindFirstChild("Mag", true), gun and gun.PrimaryPart
	return {
		Optic = f.At,
		Muzzle = V(0, y, f.Barrel - 0.1),
		Guard = V(0, h.High, (h.Back + h.Front) / 2),
		Grip = V(0, h.Low, f.Grip),
		Laser = V(h.X, y + 0.05, h.Front + 0.2),
		Light = V(-h.X, y, h.Front + 0.1),
		Mag = if m and root and m:IsA("BasePart") then root.CFrame:PointToObjectSpace(m.Position) - V(0, 0.15, 0) else V(0, h.Low, f.Back - 0.7),
		Stock = V(0, f.Butt.Y, f.Butt.Z - 0.2),
	}
end

local made: { [string]: Model }, count = {}, 0
function Guns.model(code: string): Model?
	if made[code] then
		return made[code]
	end
	local w = Rules.weapon(Config, code)
	local source = Guns.plain(w.Id)
	if not source then
		return nil
	end
	local gun = source:Clone()
	Guns.fit(gun, w.Id, w.Parts)
	if count >= 60 then -- everyone builds his own; what is in use is a clone already
		table.clear(made)
		count = 0
	end
	made[code] = gun
	count += 1
	return gun
end

return Guns
