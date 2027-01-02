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
rbx.implementMethod("Model", "GetScale", function() return 1 end)
rbx.implementMethod("Model", "ScaleTo", function(m, by) -- around the origin, where every model has its pivot
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Size *= by
		end
		if p:IsA("BasePart") or p:IsA("Attachment") then
			p.CFrame = p.CFrame.Rotation + p.CFrame.Position * by
		end
	end
end)
rbx.implementMethod("BasePart", "GetMass", function(p) return p.Size.X * p.Size.Y * p.Size.Z end)

local function load(path, extra)
	local env = { Color3 = rbx.Color3, UDim2 = rbx.UDim2, UDim = rbx.UDim, Vector2 = rbx.Vector2, NumberRange = rbx.NumberRange, NumberSequence = rbx.NumberSequence, ColorSequence = rbx.ColorSequence, PhysicalProperties = rbx.PhysicalProperties, Enum = rbx.Enum, Vector3 = rbx.Vector3, CFrame = rbx.CFrame, Instance = rbx.Instance, typeof = typeof }
	for k, v in extra or {} do env[k] = v end
	return luau.load(fs.readFile(path), { debugName = path, environment = env })()
end
local Config = load("src/shared/Config.luau")
local Drive = load("src/shared/Drive.luau", { require = function() return Config end, script = { Parent = {} } })
local assets = if process.args[1] then rbx.deserializeModel(fs.readFile(process.args[1]))[1] else nil

-- The models that are only in the asset file, as boxes with its attachments where they were measured. Ground y 0.
local REAL = {
	Carrier = { Hull = v3(10.1, 5.9, 24.8), TurretRing = v3(0, 5.95, -2.93), BarrelPivot = v3(0, 7, -4.15), Muzzle = v3(0, 7, -8.57) },
	Ifv = { Hull = v3(10.8, 5.9, 23), TurretRing = v3(0, 4.68, 3.2), BarrelPivot = v3(0.32, 6.58, -0.2), Muzzle = v3(0.32, 6.58, -12.33), Hatch = v3(1.4, 7.18, 3.85) },
	Lorry = { Hull = v3(8.4, 9.2, 24.9), DriverSeat = v3(-1.23, 5.75, -4.87), Rider1Seat = v3(1.17, 5.75, -4.87) },
	Heli = { Hull = v3(8, 8, 46.2), RotorHub = v3(0, 9.99, -9.32), TailHub = v3(1.02, 11.56, 20.6), LeftRing = v3(-4.85, 3.4, -10.18), LeftPivot = v3(-4.85, 4.61, -10.18), LeftMuzzle = v3(-4.85, 4.61, -13.43), RightRing = v3(4.85, 3.4, -10.18), RightPivot = v3(4.85, 4.61, -10.18), RightMuzzle = v3(4.85, 4.61, -13.43), DriverSeat = v3(-1.41, 3.69, -16.78), GunnerSeat = v3(-2.62, 3.93, -8.63), Gunner2Seat = v3(2.62, 3.93, -8.63) },
	Plane = { Hull = v3(12, 14, 87.8), DriverSeat = v3(-2.3, 6.95, -35.9), Prop1Hub = v3(-25.6, 10.64, -14.85), Prop2Hub = v3(-12.93, 10.14, -14.89), Prop3Hub = v3(12.93, 10.14, -14.89), Prop4Hub = v3(25.6, 10.64, -14.85) },
	Fighter = { Hull = v3(6, 10, 48), DriverSeat = v3(0, 6.65, -11.2), NoseMuzzle = v3(-1.8, 7.3, -10) },
}
local boxes = rbx.Instance.new("Folder")
local lot = rbx.Instance.new("Folder")
lot.Name, lot.Parent = "Vehicles", boxes
for kind, real in REAL do
	for _, army in { "A", "B" } do
		local m = rbx.Instance.new("Model")
		m.Name, m.Parent = kind .. "_" .. army, lot
		local function add(group, size, at)
			local g = rbx.Instance.new("Model")
			g.Name, g.Parent = group, m
			local p = rbx.Instance.new("Part")
			p.Name, p.Size, p.CFrame, p.Transparency, p.Parent = group, size, rbx.CFrame.new(at), 0, g
			return p
		end
		local hull = add("Hull", real.Hull, v3(0, real.Hull.Y / 2, 0))
		for name, at in real do
			if name ~= "Hull" then
				local a = rbx.Instance.new("Attachment")
				a.Name, a.CFrame, a.Parent = name, rbx.CFrame.new(at - hull.CFrame.Position), hull
			end
			local spins = name:match("^(%a+%d?)Hub$")
			if spins then
				add(if spins == "Tail" then "TailRotor" else spins, v3(1, 1, 1), at)
			end
		end
		for _, g in { { "Turret", "Barrel", "TurretRing", "BarrelPivot", "Muzzle" }, { "LeftMount", "LeftGun", "LeftRing", "LeftPivot", "LeftMuzzle" }, { "RightMount", "RightGun", "RightRing", "RightPivot", "RightMuzzle" } } do
			if real[g[3]] then
				add(g[1], v3(1.4, 1, 1.4), real[g[3]] + v3(0, 0.5, 0))
				add(g[2], v3(0.3, 0.3, (real[g[4]] - real[g[5]]).Magnitude + 1), (real[g[4]] + real[g[5]]) / 2 + v3(0, 0, 0.5))
			end
		end
	end
end
for _, from in { assets or false, boxes } do
	local war = { Config = Config, Drive = Drive, Guns = { plain = function() return nil end } }
	local storage = { War = war, FindFirstChild = function() return from or nil end }
	local function there(kind, team) return from and from.Vehicles:FindFirstChild(`{kind}_{Config.Teams[team].Gear}`) end
	local place = { game = { GetService = function() return storage end }, script = { Parent = war }, require = function(m) return m end }
	war.Cockpit = load("src/server/Cockpit.luau", place)
	local Rig = load("src/server/Rig.luau", place)
	for kind, spec in Config.Vehicles do
		for _, team in { "Red", "Blue" } do
			local what = `{kind} {team}{if from ~= boxes then "" else ", stand-in"}: `
			if not there(kind, team) and not table.find({ "Tank", "Truck", "Nest", "Flak" }, kind) then
				print(what .. "has no model yet")
				continue
			end
			local rig = Rig.build(team, kind, rbx.CFrame.identity)
			local body = rig.Body
			for _, role in spec.Crew do
				ok(rig.Seats[role], what .. "no seat for the " .. role)
				local ways = 0
				for _, door in rig.Doors do
					ways += if table.find(door.Roles, role) then 1 else 0
				end
				ok(ways == (if Config.Crew[role].Rides and spec.Hold.Sides then 2 else 1), `{what}{ways} doors lead to the {role}`)
				local eye = if spec.Open or Config.Crew[role].Rides then role .. "Eye" else "Eye"
				ok(rig.Model:FindFirstChild(eye), what .. "no eyes for the " .. role)
			end
			ok(next(rig.Mounts) or not next(spec.Mounts), what .. "no gun that works")
			for name in spec.Mounts do
				if not rig.Mounts[name] then
					print(what .. "has no " .. name .. " gun yet")
				end
			end
			for name, m in rig.Mounts do
				local read = Drive.mounting(rig.Model, name)
				ok(read and read.Reach == m.Reach and (read.On ~= nil) == (m.On ~= nil), what .. name .. " can't be read from the model")
				ok(math.abs(m.Pivot.X - m.Ring.X) < 0.4, `{what}{name} sits {m.Pivot.X - m.Ring.X} beside the axis it turns on`)
				ok(m.Reach > 2, `{what}{name}: a barrel of {m.Reach}`)
				if spec.Open and not spec.Mounts[name].Stiff then
					local gunner = rig.Seats[spec.Mounts[name].By].CFrame.Position
					for side, x in { Right = 1, Left = -1 } do
						local hand = (body.CFrame * rbx.CFrame.new(m.Pivot + rig.Model:GetAttribute(name .. side))).Position
						local far = (hand - gunner - v3(x, 3.1, 0)).Magnitude -- his shoulder
						ok(far < 2.8, `{what}{name}: his {side} hand is {far} studs off at {hand - gunner}`)
					end
				end
			end
			for side, x in { Right = 1, Left = -1 } do
				local hand = rig.Model:GetAttribute("Driver" .. side)
				if hand then
					local far = (body.CFrame:PointToWorldSpace(hand) - rig.Seats.Driver.CFrame.Position - v3(x, 3.1, 0)).Magnitude
					ok(far < 2.8, `{what}the driver's {side} hand is {far} studs off`)
				end
			end
			for i = 1, if kind == "Plane" then 4 else 0 do
				ok(rig.Model:FindFirstChild(`Prop{i}Root`) and body:FindFirstChild(`Prop{i}Spin`), `{what}propeller {i} does not turn`)
			end
			-- in or on the vehicle, and those inside are inside
			local lo, hi = box(rig.Model)
			for role, seat in rig.Seats do
				local p = seat.CFrame.Position
				ok(p.X > lo.X and p.X < hi.X and p.Z > lo.Z and p.Z < hi.Z and p.Y > lo.Y and p.Y < hi.Y, `{what}the {role} sits at {p}`)
				ok(spec.Open or p.Y + 4.2 < hi.Y, `{what}the head of the {role} is at {p.Y + 4.2}, the roof at {hi.Y}`)
			end
			for a, one in rig.Seats do
				for b, other in rig.Seats do
					ok(a == b or (one.CFrame.Position - other.CFrame.Position).Magnitude > 1.5, `{what}{a} and {b} sit on each other`)
				end
			end
			if not spec.Open then
				-- nothing of the vehicle right in front of the glasses
				local turret = rig.Mounts.Turret
				local hatch = rig.Model:GetAttribute("Hatch")
				for view, eye in { Slit = spec.Slit, Sight = turret.Pivot + spec.Mounts.Turret.Eye, Scope = if hatch then hatch + v3(0, Config.Lookout, 0) else nil } do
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
