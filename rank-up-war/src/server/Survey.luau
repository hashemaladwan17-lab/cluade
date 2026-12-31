--!strict
-- One photograph of the battlefield from straight above, taken when the server starts and sent to every
-- player. All the maps on screen are drawn from it (client Chart), so they always match the ground.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)
local Combat = require(script.Parent.Combat)

local LEAVES = Color3.fromRGB(46, 58, 34)
local SUN = Vector3.new(-0.55, 0.7, -0.45).Unit

-- Two bytes a pixel, 5-6-5 bits of red, green and blue; rows run west to east from the north edge.
return function(): buffer
	local step = Config.World.Pixel
	local wide, tall = 2 * Config.World.HalfX // step, 2 * Config.World.HalfZ // step
	local out = buffer.create(wide * tall * 2)
	local function set(ix: number, iz: number, c: Color3, light: number)
		if ix >= 0 and iz >= 0 and ix < wide and iz < tall then
			local r, g, b = math.clamp(c.R * light, 0, 1), math.clamp(c.G * light, 0, 1), math.clamp(c.B * light, 0, 1)
			buffer.writeu16(out, (iz * wide + ix) * 2, bit32.bor(bit32.lshift(r * 31 // 1, 11), bit32.lshift(g * 63 // 1, 5), b * 31 // 1))
		end
	end
	local colors: { [Enum.Material]: Color3 } = { [Enum.Material.Water] = Color3.fromRGB(62, 82, 88) }
	local rays = RaycastParams.new() -- Combat.Cover looks through water
	rays.FilterDescendantsInstances = Combat.Cover.FilterDescendantsInstances
	for iz = 0, tall - 1 do
		for ix = 0, wide - 1 do
			local from = Vector3.new((ix + 0.5) * step - Config.World.HalfX, 300, (iz + 0.5) * step - Config.World.HalfZ)
			local hit = workspace:Raycast(from, Vector3.new(0, -500, 0), rays)
			if hit then
				local color = hit.Instance.Color
				if hit.Instance == workspace.Terrain then
					color = colors[hit.Material] or workspace.Terrain:GetMaterialColor(hit.Material)
					colors[hit.Material] = color
				end
				set(ix, iz, color, 0.3 + 0.75 * math.max(0, hit.Normal:Dot(SUN)))
			end
		end
		if iz % 8 == 7 then
			task.wait()
		end
	end
	-- leaves are not solid, so the rays fall through them
	local map = workspace:FindFirstChild("Map")
	for _, m in if map then map:GetDescendants() else {} do
		if m:IsA("Model") and (m.Name:find("^Pine") or m.Name:find("^Tree") or m.Name:find("^Bush")) then
			local cf, size = m:GetBoundingBox()
			local r = math.max(1, math.min(size.X, size.Z) * 0.42 / step)
			local cx, cz = (cf.X + Config.World.HalfX) / step, (cf.Z + Config.World.HalfZ) / step
			for iz = math.floor(cz - r), math.ceil(cz + r) do
				for ix = math.floor(cx - r), math.ceil(cx + r) do
					local dx, dz = (ix + 0.5 - cx) / r, (iz + 0.5 - cz) / r
					if dx * dx + dz * dz <= 1 then
						set(ix, iz, LEAVES, 1 - 0.45 * (dx + dz) * 0.7)
					end
				end
			end
		end
	end
	return out
end
