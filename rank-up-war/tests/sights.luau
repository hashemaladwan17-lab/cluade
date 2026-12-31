-- `lune run tests/sights <Assets.rbxmx>`: puts every part on every real gun model (they are not in this repository) and
-- checks that it can be built, and that nothing of the gun is in the way between the eye and the target.
local fs, luau, process = require("@lune/fs"), require("@lune/luau"), require("@lune/process")
local rbx = require("@lune/roblox")
local assets = rbx.deserializeModel(fs.readFile(process.args[1]))[1]
local store = { FindFirstChild = function(_, name) return if name == "Assets" then assets else nil end }
local modules = {}
local function load(name: string)
	local env = { Color3 = rbx.Color3, UDim2 = rbx.UDim2, Vector2 = rbx.Vector2, NumberRange = rbx.NumberRange, NumberSequence = rbx.NumberSequence, NumberSequenceKeypoint = rbx.NumberSequenceKeypoint, ColorSequence = rbx.ColorSequence, Enum = rbx.Enum, Vector3 = rbx.Vector3, CFrame = rbx.CFrame, Instance = rbx.Instance, typeof = typeof, game = { GetService = function() return store end }, script = { Parent = { Config = "Config", Rules = "Rules" } }, require = function(what) return modules[what] end }
	modules[name] = luau.load(fs.readFile("src/shared/" .. name .. ".luau"), { debugName = name, environment = env })()
	return modules[name]
end
local Config, Rules, Guns = load("Config"), load("Rules"), load("Guns")

local bad, built = 0, 0
local function complain(text: string)
	bad += 1
	print("  " .. text)
end
local function count(gun): (number, number)
	local n, fitted = 0, 0
	for _, p in gun:GetDescendants() do
		if p:IsA("BasePart") then
			n += 1
			fitted += if p.Name:sub(1, 6) == "Fitted" then 1 else 0
		end
	end
	return n, fitted
end
for id, frame in Guns.Frames do
	local plain = Guns.plain(id)
	local function known(names, what)
		for _, name in names or {} do
			if not plain:FindFirstChild(name, true) then
				complain(`{id} has no part called {name} ({what})`)
			end
		end
	end
	known(frame.Off, "Off")
	for slot, names in frame.Own do
		known(names, slot)
		if not Config.Fit[id][slot] then
			complain(`{id}: {slot} can be taken off but not changed`)
		end
	end
	local worst, who, where = -90, "", ""
	local function look(code: string) -- every part as a box: how far below the line of fire it ends, in degrees
		local gun = Guns.model(code)
		local root = gun.PrimaryPart
		built += 1
		for _, mark in { "Sight", "Muzzle", "Grip", "Foregrip" } do
			if not gun:FindFirstChild(mark, true) and not (mark == "Foregrip" and Config.Weapons[id].Class == "Sidearm") then
				complain(`{code} has no {mark}`)
			end
		end
		local eye = gun:FindFirstChild("Sight", true).CFrame.Position -- on the Root
		for _, p in gun:GetDescendants() do
			-- the front sight of these is part of a larger mesh, which is a box here
			local sight = frame.Post and math.abs(eye.Y - frame.Post.Y) < 1e-4 and (p.Name == "Body" or p.Name == "FrontHandle") or id == "Pistol" and p.Name:sub(1, 5) == "Slide" -- its own sights are on it
			if p:IsA("BasePart") and p ~= root and p.Name ~= "FittedOptic" and not sight then
				local c, s = root.CFrame:Inverse() * p.CFrame, p.Size
				local function reach(axis: string)
					return (math.abs(c.RightVector[axis]) * s.X + math.abs(c.UpVector[axis]) * s.Y + math.abs(c.LookVector[axis]) * s.Z) / 2
				end
				local top, far = c.Y + reach("Y"), eye.Z + 0.85 - (c.Z - reach("Z"))
				if far > 0.1 then
					local angle = math.deg(math.atan2(top - eye.Y, far))
					if angle > worst then
						worst, who, where = angle, p.Name, code
					end
				end
			end
		end
	end
	for _, slot in Config.SlotOrder do
		for i, part in Config.Fit[id][slot] or {} do
			local code = Rules.code(Config, id, { [slot] = part }, 99)
			local gun = Guns.model(code)
			local n, fitted = count(gun)
			if part ~= "" and i > 1 and part ~= "Short" and not (part == "Extended" and id ~= "Shotgun" and id ~= "Sniper") and fitted <= select(2, count(Guns.model(id))) - (if slot == "Optic" then 99 else 0) then
				complain(`{code}: nothing was fitted`)
			end
			if n < 3 then
				complain(`{code}: only {n} parts left`)
			end
			-- together with each sight you look over, not through
			for _, optic in if slot == "Optic" then { part } else Config.Fit[id].Optic do
				local fov = if optic == Config.Fit[id].Optic[1] then Config.Weapons[id].AimFov else Config.Parts[optic].Fov
				if fov >= 30 then
					look((Rules.code(Config, id, { [slot] = part, Optic = optic }, 99)))
				end
			end
		end
	end
	print(("%-12s highest part ahead: %-22s %.1f degrees from the dot   %s"):format(id, who, worst, where))
	if worst > (if Config.Weapons[id].Class == "Sidearm" then -0.4 else -1) then
		complain(id .. " has something in front of the dot")
	end
end
print(built .. " guns built")
assert(bad == 0, bad .. " faults")
