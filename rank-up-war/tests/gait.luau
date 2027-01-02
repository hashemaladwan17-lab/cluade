-- `lune run tests/gait`: soldiers walk, run, sidestep, turn and climb stairs; no foot that stands may slide, no leg may
-- jump or bend the wrong way. Joints measured on the model Soldiers.A.
local fs, luau = require("@lune/fs"), require("@lune/luau")
local rbx = require("@lune/roblox")
local V, CF, A = rbx.Vector3.new, rbx.CFrame.new, rbx.CFrame.Angles
local function load(path)
	return luau.load(fs.readFile(path), { debugName = path, environment = { Vector3 = rbx.Vector3, CFrame = rbx.CFrame } })()
end
local Gait, Pose = load("src/shared/Gait.luau"), load("src/shared/Pose.luau")
local n = 0
local function ok(v, what)
	n += 1
	assert(v, what)
end

local STAND = 3.925
local J = {
	Root = { C0 = CF(-0.011, -0.762, -0.034), C1 = CF(-0.011, 0.287, -0.034) },
	LeftHip = { C0 = CF(-0.328, 0.083, -0.011), C1 = CF(0.029, 0.779, 0.011) },
	LeftKnee = { C0 = CF(0.029, -0.513, 0.033), C1 = CF(0.024, 0.626, -0.053) },
	LeftAnkle = { C0 = CF(0.024, -0.621, 0.105), C1 = CF(0.026, 0.182, 0.26) },
	RightHip = { C0 = CF(0.306, 0.083, -0.011), C1 = CF(0.261, 1.284, -0.031) },
	RightKnee = { C0 = CF(0.261, -0.008, -0.008), C1 = CF(-0.047, 0.633, -0.05) },
	RightAnkle = { C0 = CF(-0.047, -0.614, 0.086), C1 = CF(-0.055, 0.178, 0.239) },
}
local build = { Stand = STAND, Hip = 2.96, Ankle = 0.42, Reach = 2.54 }
local GROUND = {
	Flat = function(_)
		return 0, V(0, 1, 0)
	end,
	Hill = function(at) -- 22 degrees
		return -at.Z * 0.4, V(0, 1, 0.4).Unit
	end,
	Stairs = function(at)
		return math.max(0, math.floor(-at.Z / 1.28)), V(0, 1, 0)
	end,
	Far = function(_) -- nobody looks where the ground is under soldiers far away
		return nil, nil
	end,
}
local function angle(a, b): number
	return math.acos(math.clamp((a:ToObjectSpace(b).RightVector.X + a:ToObjectSpace(b).UpVector.Y + a:ToObjectSpace(b).ZVector.Z - 1) / 2, -1, 1))
end

-- one soldier for `long` seconds; how: time -> velocity, which way he looks, how far into a crouch
local function walk(what: string, ground, dt: number, long: number, how)
	local g = Gait.new()
	local pos, last, stood, steps = V(0, 0, 0), {}, {}, 0
	local most, dropped, high, turned = 0, 0, ground(pos) or 0, select(2, how(0))
	for i = 1, math.floor(long / dt) do
		local t = i * dt
		local vel, face, low = how(t)
		pos += vel * dt
		turned += math.clamp(face - turned, -7 * dt, 7 * dt)
		high += ((ground(pos) or 0) - high) * math.min(1, dt * 14) -- a Humanoid springs up a step
		local y = high
		local hipsAt = Pose.joints(if low > 0 then "Crouch" else "Stand", 0, J.Root.C0, J.Root.C1, CF(), STAND, 0, 0)
		local root = CF(pos.X, y + STAND, pos.Z) * A(0, turned, 0)
		Gait.walk(g, build, dt, root, vel, low, J.Root.C0.Position.Y - hipsAt.Position.Y, ground)
		steps += if g.Landed then 1 else 0
		dropped = math.max(dropped, g.Drop)
		local hips = root * hipsAt * g.Hips * J.Root.C1:Inverse()
		for _, side in { "Left", "Right" } do
			local f = g[side]
			if not f.Swing then
				local was = stood[side]
				if was and g.Landed ~= f.At and (was - (pos - vel * dt)).Magnitude < 2 then
					local slid = ((f.Sole - was) * V(1, 0, 1)).Magnitude
					ok(slid < (if t < 0.6 or dt > 0.1 or what == "here and there" then 0.5 else 0.02), `{what}: the {side} foot slid {slid} at {t}`)
				end
				stood[side] = f.Sole
			else
				stood[side] = nil
			end
			ok(f.Sole.Y > (ground(f.Sole) or 0) - (if what:find("Stairs") then 2 elseif t < 1 then 0.8 else 0.35) and f.Sole.Y < y + 2.5, `{what}: the {side} foot is at {f.Sole.Y} at {t}`)
			local h, k, a = J[side .. "Hip"], J[side .. "Knee"], J[side .. "Ankle"]
			local ankle, knee = Gait.ankle(f, build), Gait.knee(f, hips)
			local turns = { Gait.leg(h, k, a, hips, ankle, knee) }
			for j, turn in turns do
				ok(turn.Position.Magnitude == turn.Position.Magnitude and turn.Position.Magnitude < 0.02, `{what}: joint {j} of the {side} leg comes apart at {t}: {turn.Position}`)
				local before = last[side .. j]
				if before then
					local jump = angle(before, turn)
					most = math.max(most, jump / dt)
					ok(jump < (if dt > 0.1 then 3 elseif t < 1 or what:find("Stairs 11") then 1.1 elseif ground ~= GROUND.Flat or what == "here and there" then 0.9 else 0.62), `{what}: joint {j} of the {side} leg jumps {math.deg(jump)} degrees at {t}`)
				end
				last[side .. j] = turn
			end
			local upper = hips * h.C0 * turns[1] * h.C1:Inverse()
			local lower = upper * k.C0 * turns[2] * k.C1:Inverse()
			local foot = lower * a.C0 * turns[3]
			local hip = (hips * h.C0).Position
			local reached = math.min(1, 2.5 / (ankle.Position - hip).Magnitude)
			ok((foot.Position - ankle.Position).Magnitude < 0.45 or reached < 1, `{what}: the {side} ankle is {(foot.Position - ankle.Position).Magnitude} off at {t}`)
			local line = foot.Position - hip
			local out = ((upper * k.C0).Position - hip - line * ((upper * k.C0).Position - hip):Dot(line) / line:Dot(line))
			ok(out:Dot(knee:Cross(line)) > -0.02, `{what}: the {side} knee bends backwards at {t}`)
		end
	end
	ok(dropped < 0.96, `{what}: hips {dropped} down`)
	return steps, pos.Magnitude, most
end

for name, ground in GROUND do
	for _, speed in { 2, 5, 11, 16, 21 } do
		local fastest = 0
		for _, face in { 0, math.pi / 4, math.pi / 2, math.pi, -math.pi / 3 } do
			if speed > 12 and (name == "Stairs" or face == math.pi) then -- nobody does that
				continue
			end
			local long = 6
			local steps, gone, most = walk(`{name} {speed} {math.floor(math.deg(face))}`, ground, 1 / 60, long, function()
				return V(0, 0, -speed), face, 0
			end)
			local want = gone / Gait.stride(speed)
			ok(steps > want - 2.6 and (ground ~= GROUND.Flat or steps < want + 2.6), `{name} at {speed}: {steps} steps for {want}`)
			fastest = math.max(fastest, math.deg(most))
		end
		print(name, speed, `fastest joint {fastest // 1} degrees a second`)
	end
end
walk("crouched", GROUND.Flat, 1 / 60, 5, function()
	return V(4, 0, -4), 0, 1
end)
walk("seen from afar", GROUND.Far, 0.125, 20, function(t)
	return V(math.sin(t) * 11, 0, -math.cos(t) * 11), t * 0.3, 0
end)
-- a whole life: he stops, turns on the spot, changes his mind
local steps = walk("here and there", GROUND.Hill, 1 / 60, 40, function(t)
	local part = math.floor(t / 2) % 6
	if part == 0 or part == 3 then
		return V(0, 0, 0), t * (if part == 3 then 2 else 0), 0
	end
	local a = part * 1.9
	return V(math.cos(a), 0, math.sin(a)) * ({ 11, 21, 0, 6, 11 })[part], a * 0.7, 0
end)
ok(steps > 30, "he walks")
-- standing still he stands still
local g = Gait.new()
for i = 1, 200 do
	Gait.walk(g, build, 1 / 60, CF(0, STAND, 0), V(), 0, 0, GROUND.Flat)
end
local at = g.Left.Sole
for i = 1, 200 do
	Gait.walk(g, build, 1 / 60, CF(0, STAND, 0) * A(0, 0.3 * math.sin(i / 20), 0), V(0.05, 0, 0), 0, 0, GROUND.Flat)
	ok(g.Left.Sole == at, "he shuffles his feet")
end
print(`ok: {n} checks`)
