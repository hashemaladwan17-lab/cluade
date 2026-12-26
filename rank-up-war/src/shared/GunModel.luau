--!strict
-- Guns built from parts, so skins are just colours. The barrel points along -Z, the grip is the origin.
-- Used by the soldiers' hands (Tool), the first-person view and the shop previews.
local Config = require(script.Parent.Config)

type Piece = { any } -- { size, position, colour slot, shape? }
local v = Vector3.new

local PIECES: { [string]: { Piece } } = {
	Ranger = {
		{ v(0.3, 0.42, 1.9), v(0, 0.32, -0.5), 1 }, { v(0.26, 0.5, 0.9), v(0, 0.2, 0.8), 2 }, { v(0.3, 0.3, 1), v(0, 0.36, -1.7), 2 },
		{ v(0.14, 0.14, 1.1), v(0, 0.4, -2.5), 3 }, { v(0.2, 0.8, 0.32), v(0, -0.3, -0.75), 3 }, { v(0.12, 0.2, 0.7), v(0, 0.64, -0.5), 3 },
	},
	Buzz = {
		{ v(0.32, 0.46, 1.3), v(0, 0.3, -0.35), 1 }, { v(0.16, 0.16, 0.6), v(0, 0.36, -1.2), 3 }, { v(0.18, 1, 0.26), v(0, -0.35, -0.6), 2 },
		{ v(0.1, 0.3, 0.7), v(0, 0.32, 0.6), 3 }, { v(0.12, 0.16, 0.3), v(0, 0.6, -0.5), 2 },
	},
	Breacher = {
		{ v(0.32, 0.44, 1.3), v(0, 0.3, -0.2), 1 }, { v(0.2, 0.2, 2), v(0, 0.42, -1.7), 3 }, { v(0.3, 0.26, 0.8), v(0, 0.18, -1.5), 2 },
		{ v(0.28, 0.5, 1), v(0, 0.14, 0.85), 2 },
	},
	Scout = {
		{ v(0.28, 0.4, 2), v(0, 0.3, -0.5), 1 }, { v(0.26, 0.5, 1), v(0, 0.18, 0.9), 2 }, { v(0.13, 0.13, 1.7), v(0, 0.36, -2.3), 3 },
		{ v(0.2, 0.55, 0.36), v(0, -0.18, -0.7), 3 }, { v(0.22, 0.22, 1), v(0, 0.68, -0.5), 3 }, { v(0.24, 0.24, 0.06), v(0, 0.68, -1.02), 2 },
	},
	Hammer = {
		{ v(0.42, 0.56, 1.9), v(0, 0.3, -0.5), 1 }, { v(0.6, 0.6, 0.7), v(0.1, -0.2, -0.8), 2 }, { v(0.2, 0.2, 1.7), v(0, 0.4, -2.2), 3 },
		{ v(0.3, 0.5, 1), v(0, 0.2, 0.9), 2 }, { v(0.12, 0.7, 0.12), v(0.2, -0.05, -2.5), 3 }, { v(0.12, 0.7, 0.12), v(-0.2, -0.05, -2.5), 3 },
	},
	Longshot = {
		{ v(0.32, 0.42, 2.3), v(0, 0.28, -0.6), 1 }, { v(0.3, 0.56, 1.2), v(0, 0.14, 1.1), 1 }, { v(0.15, 0.15, 2.4), v(0, 0.36, -2.9), 3 },
		{ v(0.24, 0.24, 0.3), v(0, 0.36, -4.1), 3 }, { v(0.28, 0.28, 1.4), v(0, 0.72, -0.5), 3 }, { v(0.34, 0.34, 0.2), v(0, 0.72, -1.2), 2 },
		{ v(0.22, 0.4, 0.4), v(0, -0.05, -0.8), 2 },
	},
	Sidekick = {
		{ v(0.24, 0.28, 1), v(0, 0.32, -0.35), 1 }, { v(0.22, 0.6, 0.3), v(0, -0.05, 0), 2 }, { v(0.12, 0.12, 0.2), v(0, 0.32, -0.92), 3 },
	},
	Thumper = {
		{ v(0.6, 0.6, 3), v(0, 0.5, -0.4), 1 }, { v(0.76, 0.76, 0.4), v(0, 0.5, -1.9), 3 }, { v(0.7, 0.7, 0.5), v(0, 0.5, 1.1), 3 },
		{ v(0.2, 0.6, 0.26), v(0, 0, 0), 2 }, { v(0.5, 0.5, 0.5), v(0, 0.5, -2.2), 2 },
	},
}

local GunModel = {}

-- container: where the parts go (a Tool or a Model). Returns the Handle; it has a "Muzzle" attachment.
function GunModel.fill(container: Instance, weaponId: string, skinId: string): BasePart
	local skin = Config.Skins[skinId] or Config.Skins.Standard
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = v(0.2, 0.55, 0.28)
	handle.Color = skin.Colors[3]
	handle.CanCollide, handle.CanQuery, handle.CanTouch, handle.Massless = false, false, false, true
	handle.Parent = container
	local tip = 0
	for _, piece in PIECES[weaponId] or PIECES.Ranger do
		local p = Instance.new("Part")
		p.Name = "Piece"
		p.Size = piece[1]
		p.Color = skin.Colors[piece[3]]
		p.Material = if skin.Glow and piece[3] == 2 then Enum.Material.Neon else skin.Material or Enum.Material.SmoothPlastic
		p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
		p.CastShadow = false
		p.CFrame = handle.CFrame * CFrame.new(piece[2])
		local w = Instance.new("Weld")
		w.Part0, w.Part1, w.C0 = handle, p, CFrame.new(piece[2])
		w.Parent = p
		p.Parent = container
		tip = math.min(tip, piece[2].Z - piece[1].Z / 2)
	end
	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	muzzle.Position = v(0, 0.4, tip)
	muzzle.Parent = handle
	return handle
end

function GunModel.build(weaponId: string, skinId: string): Model
	local model = Instance.new("Model")
	model.Name = weaponId
	model.PrimaryPart = GunModel.fill(model, weaponId, skinId) :: Part
	return model
end

return GunModel
