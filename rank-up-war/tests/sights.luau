-- `lune run tests/sights <Assets.rbxmx>`: fits the red-dot sights to the real gun models (they are not in this
-- repository) and checks that nothing of the gun is in the way between the eye and the target.
local fs, luau, process = require("@lune/fs"), require("@lune/luau"), require("@lune/process")
local rbx = require("@lune/roblox")
local env = { Vector3 = rbx.Vector3, CFrame = rbx.CFrame, Color3 = rbx.Color3, Enum = rbx.Enum, Instance = rbx.Instance, game = { GetService = function() end } }
local Sights = luau.load(fs.readFile("src/client/Sights.luau"), { debugName = "Sights", environment = env })()
local assets = rbx.deserializeModel(fs.readFile(process.args[1]))[1]

local bad = 0
for id, fit in Sights.Fits do
	local gun = assets:FindFirstChild("Guns"):FindFirstChild(id)
	for _, name in fit.Off do
		assert(gun:FindFirstChild(name, true), `{id} has no part called {name}`)
	end
	Sights.fit(gun, id)
	local root = gun.PrimaryPart
	local sight = gun:FindFirstChild("Sight", true)
	local at = root.CFrame:Inverse() * (sight.Parent.CFrame * sight.CFrame)
	assert((at.Position - fit.At).Magnitude < 1e-3, id .. ": Sight is not in the middle of the glass")
	-- every part as a box, seen from the eye 0.85 behind the glass: how far below the line of fire it ends, degrees
	local worst, who = -90, ""
	for _, p in gun:GetDescendants() do
		if p:IsA("BasePart") and p ~= root and not p:FindFirstAncestor("RedDot") then
			local c, s = root.CFrame:Inverse() * p.CFrame, p.Size
			local function reach(axis: string)
				return (math.abs(c.RightVector[axis]) * s.X + math.abs(c.UpVector[axis]) * s.Y + math.abs(c.LookVector[axis]) * s.Z) / 2
			end
			local top, far = c.Y + reach("Y"), fit.At.Z + 0.85 - (c.Z - reach("Z"))
			if far > 0.1 then
				local angle = math.deg(math.atan2(top - fit.At.Y, far))
				if angle > worst then
					worst, who = angle, p.Name
				end
			end
		end
	end
	print(("%-12s highest part ahead: %-22s %.1f degrees from the dot"):format(id, who, worst))
	if worst > -1 then
		bad += 1
	end
end
assert(bad == 0, bad .. " guns have something in front of the dot")
