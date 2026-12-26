--!strict
-- The guns as their owner sees them. The models came with sights that cannot be seen through or that
-- sit off the line of fire, so most carry this open red-dot sight instead. The dot itself is drawn by
-- the Hud in the middle of the screen: that is where the round goes, however the gun moves.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local V, CF = Vector3.new, CFrame.new

-- Studs from the gun's Root. At: middle of the glass. Rail: the surface it stands on. Off: parts of the
-- model it replaces.
type Fit = { At: Vector3, Rail: number, Off: { string } }
local FITS: { [string]: Fit } = {
	Rifle = { At = V(0, 0.7, -0.25), Rail = 0.51, Off = { "MBUS Unfolded" } },
	Battle = { At = V(0, 0.82, -0.2), Rail = 0.66, Off = { "Rear Sight", "Rear Sight Base", "Front Sight" } },
	Smg = { At = V(0, 0.8, -0.35), Rail = 0.63, Off = { "Rear Sight" } },
	Compact = { At = V(0, 0.68, -0.2), Rail = 0.49, Off = {} },
	Lmg = { At = V(0, 0.8, -0.15), Rail = 0.65, Off = { "Trijicon TA01NSN", "Trijicon ACOG Riser Mount", "Union" } },
	LightLmg = { At = V(0, 0.7, -0.25), Rail = 0.5, Off = {} },
	Shotgun = { At = V(0, 0.48, -0.45), Rail = 0.3, Off = {} },
	AutoShotgun = { At = V(0, 0.79, -0.3), Rail = 0.62, Off = { "Post" } },
}
local WIDE, HIGH, THIN, DEEP = 0.15, 0.115, 0.012, 0.05 -- the glass, and the frame round it

local Sights = { Fits = FITS }

function Sights.fit(gun: Model, id: string)
	local fit, root, sight = FITS[id], gun.PrimaryPart, gun:FindFirstChild("Sight", true)
	if not (fit and root and sight and sight:IsA("Attachment")) then
		return
	end
	for _, p in gun:GetDescendants() do
		if p:IsA("BasePart") and table.find(fit.Off, p.Name) then
			p:Destroy()
		end
	end
	local middle = root.CFrame * CF(fit.At)
	sight.CFrame = (sight.Parent :: BasePart).CFrame:ToObjectSpace(middle)
	local optic = Instance.new("Model")
	optic.Name = "RedDot" -- some guns have a scope of their own called Optic
	local function part(size: Vector3, at: CFrame): Part
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Size, p.CFrame, p.Color, p.Material = size, middle * at, Color3.fromRGB(26, 27, 29), Enum.Material.Metal
		p.Parent = optic
		return p
	end
	local side, top, cut = WIDE / 2 + THIN / 2, HIGH / 2 + THIN / 2, 0.028
	for _, x in { -1, 1 } do
		part(V(THIN, HIGH - cut + THIN, DEEP), CF(x * side, -cut / 2, 0))
		part(V(cut * 1.45, THIN, DEEP), CF(x * (side - cut / 2), top - cut / 2, 0) * CFrame.Angles(0, 0, -x * math.pi / 4))
	end
	part(V(WIDE - cut * 2 + THIN * 2, THIN, DEEP), CF(0, top, 0))
	local foot = fit.At.Y - HIGH / 2 - fit.Rail -- from the glass down to the rail, and a little into the gun
	part(V(WIDE + THIN * 2, 0.045, 0.24), CF(0, -HIGH / 2 - 0.0225, -0.05))
	part(V(WIDE * 0.5, foot + 0.06, 0.2), CF(0, -HIGH / 2 - (foot + 0.06) / 2, -0.05))
	part(V(WIDE * 0.75, 0.03, 0.16), CF(0, -HIGH / 2 - foot + 0.015, -0.05))
	part(V(0.02, 0.026, 0.026), CF(WIDE / 2 + THIN + 0.008, -HIGH / 2 - 0.0225, -0.1))
	part(V(0.02, 0.026, 0.026), CF(WIDE / 2 + THIN + 0.008, -HIGH / 2 - 0.0225, -0.03))
	local glass = part(V(WIDE, HIGH, 0.004), CF(0, 0, -0.01))
	glass.Material, glass.Color, glass.Transparency = Enum.Material.SmoothPlastic, Color3.fromRGB(150, 190, 200), 0.93
	optic.Parent = gun
end

local made: { [string]: Model } = {}
function Sights.gun(id: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local guns = assets and assets:FindFirstChild("Guns")
	local source = guns and guns:FindFirstChild(id)
	if not made[id] and source and source:IsA("Model") then
		local gun = source:Clone()
		Sights.fit(gun, id)
		made[id] = gun
	end
	return made[id]
end

return Sights
