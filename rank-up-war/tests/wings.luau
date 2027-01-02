-- `lune run tests/wings`: the planes, flown without Roblox: take off, climb, turn, stall, glide, land and stand still.
local fs, luau = require("@lune/fs"), require("@lune/luau")
local rbx = require("@lune/roblox")
local v3, n = rbx.Vector3.new, 0
local function ok(v, what)
	n += 1
	assert(v, what)
end
local function load(path, extra)
	local env = { Color3 = rbx.Color3, NumberRange = rbx.NumberRange, NumberSequence = rbx.NumberSequence, ColorSequence = rbx.ColorSequence, UDim2 = rbx.UDim2, Vector2 = rbx.Vector2, Enum = rbx.Enum, Vector3 = rbx.Vector3, CFrame = rbx.CFrame, Instance = rbx.Instance, typeof = typeof }
	for k, v in extra or {} do env[k] = v end
	return luau.load(fs.readFile(path), { debugName = path, environment = env })()
end
local Config = load("src/shared/Config.luau")
local Wing = load("src/shared/Wing.luau", { require = function(m) return m end, script = { Parent = { Config = Config, Fly = {} } } })
local field = Config.Field

for kind, t in Config.Vehicles do
	local w = t.Wing
	if not w or t.Called then continue end -- the one that headquarters flies has no wheels; see tests/command
	local floor = field.Y
	-- flies it for so many seconds; ask says what for, each sees every step
	local function fly(s, at, seconds, ask, each)
		for i = 1, seconds * 60 do
			local v = Wing.fly(t, s, ask(s, at, i / 60), at, at.Y - t.Ride - floor, 1, 1 / 60)
			at += v / 60
			if each and each(s, at, v, i / 60) then break end
		end
		return at
	end
	local start = v3(-field.Long / 2 + 40, floor + t.Ride, 0)
	local function up(s, at) return { Yaw = -math.pi / 2, Pitch = if s.Speed and s.Speed > w.Stall * 1.15 then 0.25 else 0, Gas = 1 } end
	local s, lift, over = Wing.new(), nil, nil
	s.Yaw = -math.pi / 2
	fly(s, start, 60, up, function(_, at)
		lift = lift or (at.Y > start.Y + 2 and at.X - start.X)
		over = over or (at.Y > start.Y + 170 and at.X - start.X)
		return over
	end)
	ok(lift and lift < field.Long * 0.72, `{kind}: needs {lift} of a runway of {field.Long}`)
	ok(over and over < -field.X - 840 + field.Long / 2 - 40, `{kind}: has to clear the hills, but is over them only after {over} studs`)
	print(kind, "lifts off after", lift // 1, "and is 170 up after", over // 1)

	local function flying(speed, pitch) local q = Wing.new() q.Speed, q.Pitch, q.Gas = speed, pitch or 0, 1 return q end
	s = flying(w.Stall * 1.5)
	local fast = 0
	fly(s, v3(0, 400, 0), 40, function() return { Yaw = 0, Pitch = 0, Gas = 1 } end, function(q) fast = math.max(fast, q.Speed) end)
	ok(fast > t.Speed * 0.9 and fast <= t.Speed + 1, `{kind}: gets to {fast} of {t.Speed}`)
	s = flying(t.Speed * 0.8)
	local took
	fly(s, v3(0, 400, 0), 40, function() return { Yaw = math.pi - 0.01, Pitch = 0, Gas = 1 } end, function(q, _, _, now)
		took = if math.abs(q.Yaw - math.pi) < 0.15 then now else nil
		return took
	end)
	ok(took and took > 1.5 and took < 12, `{kind}: turns round in {took}`)
	ok(s.Speed > w.Stall, `{kind}: and keeps flying, at {s.Speed}`)
	print(kind, "turns round in", took, "s")
	-- as steep as it gets: it runs out of speed, falls, and catches itself
	s = flying(t.Speed * 0.6, 0)
	local low, worst = 999, 999
	local high = fly(s, v3(0, 500, 0), 60, function(_, _, now) return { Yaw = 0, Pitch = if now < 14 then 1.5 else 0.1, Gas = if now < 14 then 0 else 1 } end, function(q, at, _, now)
		worst = math.min(worst, q.Speed)
		if now > 14 then low = math.min(low, at.Y) end
	end)
	ok(worst < w.Stall, `{kind}: stalls when it is held up too long, slowest {worst}`)
	ok(s.Speed > w.Stall and high.Y > 20, `{kind}: and comes out of it, at {high}`)
	-- it stays under the ceiling and inside the sky
	s = flying(t.Speed * 0.8)
	local top, far = 0, 0
	fly(s, v3(0, 800, 0), 120, function() return { Yaw = -math.pi / 2, Pitch = 0.5, Gas = 1 } end, function(_, at) top, far = math.max(top, at.Y), math.max(far, at.X) end)
	ok(top < Config.Airspace.Ceiling + 40, `{kind}: climbs to {top}`)
	ok(far < Config.Airspace.HalfX + 700, `{kind}: gets as far as {far}`)
	-- comes in from where a bot turns onto it
	for _, off in { 0, 60, -120 } do
		s = flying(w.Stall * 1.6)
		s.Yaw = -math.pi / 2
		local touch, sink, line = nil, 0, 0
		local began = v3(-field.Long / 2 + 30, floor, 0)
		local last = fly(s, began + v3(-1150, 165, off), 120, function(q, at) return Wing.land(t, at, q.Speed, began, rbx.Vector3.xAxis) end, function(q, at, v)
			if not touch and at.Y < floor + t.Ride + 0.7 then touch, line = at.X - began.X, at.Z end
			if not touch then sink = -v.Y end
			return touch and q.Speed < 0.5
		end)
		ok(touch and touch > -40 and touch < 330, `{kind}: touches down {touch} studs along the runway`)
		ok(sink < 14, `{kind}: and not too hard, {sink}`)
		ok(math.abs(line) < 10 and math.abs(last.Z) < 14, `{kind}: in the middle of it, {line} and {last.Z}`)
		ok(last.X - began.X < field.Long - 60, `{kind}: and stands before its end, at {last.X - began.X}`)
		print(kind, "from", off, "beside it: touches at", touch // 1, "sinking", sink, "stands at", (last.X - began.X) // 1)
	end
end
print("ok " .. n .. " checks on the planes")
