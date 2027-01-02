-- `lune run tests/hands`: reloading, working the bolt and the pump, for every gun there is. No hand may jump, each starts
-- and ends where it holds the gun, the magazine and the bolt are back in place at the end, and every sound comes once.
local fs, luau = require("@lune/fs"), require("@lune/luau")
local rbx = require("@lune/roblox")
local function load(path: string, ...: any): any
	return luau.load(fs.readFile(path), {
		debugName = path,
		environment = {
			Vector3 = rbx.Vector3, CFrame = setmetatable({ identity = rbx.CFrame.new() }, { __index = rbx.CFrame }) :: any,
			Color3 = rbx.Color3, Enum = rbx.Enum, Vector2 = rbx.Vector2, NumberRange = rbx.NumberRange, ColorSequence = rbx.ColorSequence, UDim2 = rbx.UDim2,
		},
	})(...)
end
local Config, Hands = load("src/shared/Config.luau"), load("src/shared/Hands.luau")
local V = rbx.Vector3.new
local n = 0
local function ok(v: any, what: string)
	n += 1
	assert(v, what)
end
local function near(a: any, b: any): boolean
	return (a - b).Magnitude < 1e-3
end

-- what: for messages. long: seconds it takes. at: share of the time -> Hands.Work
local function smooth(what: string, gun: any, long: number, at: (number) -> any)
	local first, last, steps = at(0), nil :: any, math.ceil(long * 60)
	ok(near(first.Left, gun.Fore) and near(first.Right, V(0, 0, 0)), what .. ": starts with a hand off the gun")
	for i = 0, steps do
		local w = at(i / steps)
		if last then
			local dt = long / steps
			ok((w.Left - last.Left).Magnitude < 14 * dt, `{what}: the left hand jumps at {i / steps}: {(w.Left - last.Left).Magnitude / dt} studs/s`)
			ok((w.Right - last.Right).Magnitude < 9 * dt, `{what}: the right hand jumps at {i / steps}`)
			ok((w.Move - last.Move).Magnitude < 4 * dt, `{what}: the gun jumps at {i / steps}`)
			ok((w.Turn.LookVector - last.Turn.LookVector).Magnitude < 6 * dt and (w.Turn.UpVector - last.Turn.UpVector).Magnitude < 6 * dt, `{what}: the gun whirls at {i / steps}`)
			ok(math.abs(w.Over - last.Over) < 12 * dt, `{what}: a wrist snaps over at {i / steps}`)
		end
		ok(w.Bolt >= 0 and w.Bolt <= 1 and w.Lift >= 0 and w.Lift <= 1 and w.Over >= 0 and w.Over <= 1, what .. ": out of bounds")
		ok(w.Right.Magnitude < 1.5, what .. ": the right hand goes too far")
		last = w
	end
	ok(near(last.Left, gun.Fore) and near(last.Right, V(0, 0, 0)), what .. ": ends with a hand off the gun")
	ok(last.Bolt == 0 and last.Lift == 0 and last.Over < 1e-3, what .. ": the bolt stays open")
	ok(not last.Mag or near(last.Mag, V(0, 0, 0)), what .. ": the magazine isn't in")
	ok(near(last.Move, V(0, 0, 0)) and near(last.Turn.LookVector, V(0, 0, -1)), what .. ": the gun stays tilted")
end

local guns = 0
for id, action in Config.Action do
	local w = Config.Weapons[id]
	ok(w, id .. " is no weapon")
	guns += 1
	local gun = Hands.gun(action, V(0, 0.1, -1.2), V(0, -0.1, -0.5))
	for _, empty in { true, false } do
		for shells = 1, if action.Shells then w.Mag else 1 do
			local what = `{id}{if empty then ", empty" else ""}{if action.Shells then ", " .. shells .. " shells" else ""}`
			smooth(what, gun, w.Reload, function(t)
				return Hands.reload(gun, t, empty, shells)
			end)
			local before = 0
			for _, s in Hands.sounds(gun, empty, shells) do
				ok(s[1] > before and s[1] < 1, what .. ": sounds out of order")
				ok(Config.Sounds[s[2]], what .. ": no sound " .. s[2])
				before = s[1]
			end
		end
	end
	if w.Works then
		smooth(id .. " between shots", gun, 60 / w.Rpm, function(t)
			return Hands.cycle(gun, t)
		end)
	end
end
for id, w in Config.Weapons do
	ok(w.Class == "Vehicle" or Config.Action[id], id .. " has no line in Config.Action")
end
print(`ok {n} checks, {guns} guns`)
