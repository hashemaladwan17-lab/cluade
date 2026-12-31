-- `lune run tests/vehicles <Assets.rbxmx>`: puts every vehicle together, from the asset file and as a stand-in, and checks
-- where its guns, seats and eyes end up. No Roblox needed.
local fs, luau, process = require("@lune/fs"), require("@lune/luau"), require("@lune/process")
local rbx = require("@lune/roblox")
local v3, n, missing = rbx.Vector3.new, 0, {}
local function ok(v, what)
	n += 1
	if not v then
		missing[#missing + 1] = what
	end
end

-- what lune leaves out of Roblox: bounding boxes and welds that hold
local function box(root)
	local lo, hi = v3(math.huge, math.huge, math.huge), v3(-math.huge, -math.huge, -math.huge)
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") then
			local c, s = p.CFrame, p.Size / 2
			local r = v3(math.abs(c.RightVector.X) * s.X + math.abs(c.UpVector.X) * s.Y + math.abs(c.LookVector.X) * s.Z, math.abs(c.RightVector.Y) * s.X + math.abs(c.UpVector.Y) * s.Y + math.abs(c.LookVector.Y) * s.Z, math.abs(c.RightVector.Z) * s.X + math.abs(c.UpVector.Z) * s.Y + math.abs(c.LookVector.Z) * s.Z)
			lo, hi = lo:Min(c.Position - r), hi:Max(c.Position + r)
		end
	end
	return lo, hi
end
rbx.implementMethod("Model", "GetBoundingBox", function(m) local lo, hi = box(m) return rbx.CFrame.new((lo + hi) / 2), hi - lo end)
rbx.implementMethod("Model", "GetPivot", function() return rbx.CFrame.identity end)
rbx.implementMethod("Model", "PivotTo", function() end)
rbx.implementMethod("BasePart", "GetMass", function(p) return p.Size.X * p.Size.Y * p.Size.Z end)

local function load(path, extra)
	local env = { Color3 = rbx.Color3, UDim2 = rbx.UDim2, Vector2 = rbx.Vector2, NumberRange = rbx.NumberRange, NumberSequence = rbx.NumberSequence, ColorSequence = rbx.ColorSequence, PhysicalProperties = rbx.PhysicalProperties, Enum = rbx.Enum, Vector3 = rbx.Vector3, CFrame = rbx.CFrame, Instance = rbx.Instance, typeof = typeof }
	for k, v in extra or {} do env[k] = v end
	return luau.load(fs.readFile(path), { debugName = path, environment = env })()
end
local Config = load("src/shared/Config.luau")
local Drive = load("src/shared/Drive.luau", { require = function() return Config end, script = { Parent = {} } })
local assets = if process.args[1] then rbx.deserializeModel(fs.readFile(process.args[1]))[1] else nil

for _, from in { assets or false, false } do
	local war = { Config = Config, Drive = Drive }
	local storage = { War = war, FindFirstChild = function() return from or nil end }
	local Rig = load("src/server/Rig.luau", { game = { GetService = function() return storage end }, require = function(m) return m end })
	for kind, spec in Config.Vehicles do
		for _, team in { "Red", "Blue" } do
			local what = `{kind} {team}{if from then "" else ", stand-in"}: `
			local rig = Rig.build(team, kind, rbx.CFrame.identity)
			local body = rig.Body
			for _, role in spec.Crew do
				ok(rig.Seats[role], what .. "no seat for the " .. role)
			end
			ok(rig.Mounts.Turret, what .. "no gun that works")
			for name in spec.Mounts do
				if not rig.Mounts[name] then
					print(what .. "has no " .. name .. " gun yet")
				end
			end
			for name, m in rig.Mounts do
				local read = Drive.mounting(rig.Model, name)
				ok(read and read.Reach == m.Reach and (read.On ~= nil) == (m.On ~= nil), what .. name .. " can't be read from the model")
				ok(math.abs(m.Pivot.X - m.Ring.X) < 0.3, `{what}{name} sits {m.Pivot.X - m.Ring.X} beside the axis it turns on`)
				ok(m.Reach > 2, `{what}{name}: a barrel of {m.Reach}`)
			end
			-- in or on the vehicle, and those inside are inside
			local lo, hi = box(rig.Model)
			for role, seat in rig.Seats do
				local p = seat.CFrame.Position
				ok(p.X > lo.X and p.X < hi.X and p.Z > lo.Z and p.Z < hi.Z and p.Y > lo.Y and p.Y < hi.Y, `{what}the {role} sits at {p}`)
				ok(spec.Tracks == false or p.Y + 4.2 < hi.Y, `{what}the head of the {role} is at {p.Y + 4.2}, the roof at {hi.Y}`)
			end
			if spec.Tracks then
				-- nothing of the vehicle right in front of the glasses
				local turret = rig.Mounts.Turret
				local hatch = rig.Model:GetAttribute("Hatch")
				for view, eye in { Slit = Config.Eyes.Slit, Sight = turret.Pivot + Config.Eyes.Sight, Scope = hatch + Config.Eyes.Scope, Hatch = hatch + Config.Eyes.Hatch } do
					for _, p in rig.Model:GetDescendants() do
						if p:IsA("BasePart") and p.Transparency < 1 then
							for ahead = 0, 6, 0.5 do
								local at = p.CFrame:PointToObjectSpace((body.CFrame * rbx.CFrame.new(eye)).Position + v3(0, 0, -ahead))
								local s = p.Size / 2
								if math.abs(at.X) < s.X and math.abs(at.Y) < s.Y and math.abs(at.Z) < s.Z then
									print(`{what}{view} looks into the box of {p.Name} {ahead} ahead (a box is more than the mesh in it)`)
									break
								end
							end
						end
					end
				end
			end
		end
	end
end
for _, what in missing do print("FAULT", what) end
print(n .. " checks on the vehicles, " .. #missing .. " faults")
if #missing > 0 then process.exit(1) end
