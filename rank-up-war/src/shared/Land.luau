--!strict
-- The shape of the land: the valley as it lies before anything is dug into it (WorldBuilder), and the country beyond its
-- hills, which only planes see (drawn by client Far; for the server it is the ground they can crash into).
local Config = require(script.Parent.Config)

local Land = { Edge = 120 } -- mountains past the playable edge that are still real terrain
local HX, HZ = Config.World.HalfX, Config.World.HalfZ
local noise = math.noise

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
local function wild(x: number, z: number): number
	return 15 * noise(x / 300 + 7.3, z / 300 + 1.7) + 6 * noise(x / 110 + 3.1, z / 110 + 9.2) + 1.6 * noise(x / 34, z / 34 + 4.4)
end
function Land.natural(x: number, z: number): number
	local h = 14 + (wild(x, z) + wild(-x, -z)) / 2 * 1.5
	local e = math.max(math.abs(x) - HX, math.abs(z) - HZ)
	local ridge = smooth(-70, Land.Edge, e)
	return h + ridge * (78 + 34 * noise(x / 70 + 0.5, z / 70 + 0.5) + 9 * noise(x / 30, z / 30))
end

-- The stream leaves the valley at both ends through a gap in the hills and runs into a lake.
Land.Lake = { Z = 1680, Radius = 210 }
function Land.river(z: number): number -- where it is
	local out = math.max(0, math.abs(z) - HZ - Land.Edge)
	return (-60 + 70 * math.sin(out / 190) * smooth(0, 300, out)) * (if z < 0 then 1 else -1)
end

-- Beyond the valley: the hills come down to rolling country, level where an airfield lies, and far off mountains close it.
function Land.far(x: number, z: number): number
	local f, e = Config.Field, math.max(math.abs(x) - HX, math.abs(z) - HZ)
	local plain = 10 + 24 * noise(x / 620 + 3.7, z / 620 + 8.1) + 8 * noise(x / 190 + 1.3, z / 190 + 5.9)
	local rim = smooth(0, 1000, math.max(math.abs(x) - 4050, math.abs(z) - 2350))
	plain += rim * (210 + 190 * noise(x / 430 + 2.2, z / 430 + 6.6) + 60 * noise(x / 150, z / 150))
	local long = if math.abs(z) - HZ > math.abs(x) - HX then 620 else 430
	local h = plain + (Land.natural(x, z) - plain) * (1 - smooth(Land.Edge, Land.Edge + long, e))
	if math.abs(z) > HZ + Land.Edge - 1 and math.abs(z) < 2200 and math.abs(x) < 700 then
		local bank, lake = Land.natural(0, 0), Land.Lake
		local d = if math.abs(z) < lake.Z then math.abs(x - Land.river(z)) else math.huge
		d = math.min(d, math.sqrt((x - Land.river(lake.Z * math.sign(z))) ^ 2 + (math.abs(z) - lake.Z) ^ 2) - lake.Radius + 30)
		local bed = bank - 15 * (1 - smooth(14, 44, d))
		h = bed + (h - bed) * smooth(30, 150, d)
	end
	local dx, dz = math.max(0, math.abs(math.abs(x) + f.X) - f.HalfX), math.max(0, math.abs(z - f.Z) - f.HalfZ)
	return h + (f.Y - h) * (1 - smooth(0, 320, math.sqrt(dx * dx + dz * dz)))
end

return Land
