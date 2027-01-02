--!strict
-- What the hands do at a gun: a new magazine, shells one by one, the bolt, the pump. Pure maths in the gun's own space
-- (barrel along -Z, the grip at 0), for the arms in front of your eyes and for every other soldier; tests/hands.luau
-- checks it outside Roblox.
local Hands = {}
local V = Vector3.new

export type Gun = {
	Fore: Vector3, -- where the left hand carries it
	Mag: Vector3, -- the middle of its magazine, or of the port the shells go in by
	Handle: Vector3?, -- what the bolt is pulled by, or the catch that lets it go
	Right: boolean?, -- and the right hand does that, not the left
	Back: number, -- how far the bolt goes back
	Tap: boolean?, -- one tap on the catch is enough
	Shells: boolean?, -- no magazine
}
export type Work = {
	Move: Vector3, Turn: CFrame, -- where the gun goes meanwhile, as the eye sees it, and how it is turned about its grip
	Left: Vector3, Right: Vector3, -- what the hands hold; the right one is at the grip with 0, 0, 0
	Over: number, -- 0 to 1: how much the working hand lies on top instead of underneath
	Mag: Vector3?, -- how far the magazine is out; nil when nobody can see one
	Bolt: number, -- how far back it is, 0 to 1
	Lift: number, -- and how far up its handle is turned, 0 to 1
	Holds: boolean?, -- a shell in the left hand
}

-- action: its line in Config.Action. mag: where its magazine is, if it has one.
function Hands.gun(action: { Handle: Vector3?, Port: Vector3?, Right: boolean?, Tap: boolean?, Back: number, Shells: boolean? }, fore: Vector3, mag: Vector3?): Gun
	return { Fore = fore, Mag = action.Port or mag or fore - V(0, 0.3, 0), Handle = action.Handle, Right = action.Right, Tap = action.Tap, Back = action.Back, Shells = action.Shells }
end

local POUCH = V(-0.5, -1.75, 0.55) -- on his belt, left
local function ease(t: number): number
	return t * t * (3 - 2 * t)
end
-- Through a list of { when, what }, gently from one to the next.
local function along(keys: { { any } }, t: number): any
	if t <= keys[1][1] then
		return keys[1][2]
	end
	for i = 2, #keys do
		local a, b = keys[i - 1], keys[i]
		if t <= b[1] then
			return a[2] + (b[2] - a[2]) * ease((t - a[1]) / math.max(b[1] - a[1], 1e-4))
		end
	end
	return keys[#keys][2]
end
Hands.along = along
-- Up in front of him and on its side, so that he sees what his left hand does.
local function raise(w: any, amount: number, bump: number)
	w.Move = V(-0.2, 0.2, 0.02) * amount + V(0, 0.035, 0) * bump
	w.Turn = CFrame.Angles(0.3 * amount + bump * 0.03, 0, 0) * CFrame.Angles(0, -0.34 * amount, 0) * CFrame.Angles(0, 0, -0.34 * amount)
end
local function knock(t: number, at: number): number -- a short jolt
	return math.max(0, 1 - math.abs(t - at) / 0.035)
end

-- The moments you hear something: { share of the time, sound }
function Hands.sounds(gun: Gun, empty: boolean, shells: number): { { any } }
	local out: { { any } } = {}
	if gun.Shells then
		for i = 1, shells do
			table.insert(out, { 0.1 + (i - 0.45) * (if empty then 0.68 else 0.8) / shells, "ShellIn" })
		end
		if empty then
			table.insert(out, { 0.85, "Pump" })
		end
	else
		local k = if empty then 0.82 else 1
		out = { { 0.16 * k, "MagOut" }, { 0.66 * k, "MagIn" } }
		if empty then
			table.insert(out, { 0.79, "Bolt" })
		end
	end
	return out
end

-- t: 0 to 1. empty: nothing in the chamber either, so the bolt has to be worked. shells: how many go in, for a gun without a magazine.
function Hands.reload(gun: Gun, t: number, empty: boolean, shells: number): Work
	t = math.clamp(t, 0, 1)
	local fore, under = gun.Fore, gun.Mag - V(0, 0.18, 0)
	local w: Work = { Move = Vector3.zero, Turn = CFrame.identity, Left = fore, Right = Vector3.zero, Over = 0, Mag = Vector3.zero, Bolt = if empty then 1 else 0, Lift = 0 }
	if gun.Shells then
		local from, long = 0.1, if empty then 0.68 else 0.8
		local s = (t - from) / long * shells
		local port, near = gun.Mag - V(0, 0.12, 0), gun.Mag + V(-0.3, -1.15, 0.45)
		if t < from then
			w.Left = along({ { 0, fore }, { from, near } }, t)
		elseif s < shells then
			local c = s % 1
			w.Holds = c < 0.57
			w.Left = along({ { 0, near }, { 0.42, port + V(0, -0.14, 0.12) }, { 0.6, port + V(0, 0.03, -0.1) }, { 1, near } }, c)
		else
			w.Left = along({ { from + long, near }, { from + long + 0.07, fore } }, t)
		end
		local jolt = if t > from and s < shells then knock(s % 1, 0.56) else 0
		raise(w, along({ { 0, 0 }, { from, 1 }, { from + long, 1 }, { from + long + 0.09, 0 } }, t) * 0.8, jolt * 0.5)
		w.Mag = nil
		if empty then
			local back = along({ { 0.8, 0 }, { 0.86, 1 }, { 0.88, 1 }, { 0.94, 0 } }, t)
			w.Left += V(0, 0, gun.Back * back)
			w.Bolt = if t < 0.86 then 1 else back
		end
		return w
	end

	local k = if empty then 0.82 else 1 -- the magazine has to be quicker when the bolt still waits
	local m = t / k
	local out = along({ { 0.13, Vector3.zero }, { 0.17, V(0, -0.1, 0) }, { 0.22, V(0, -0.5, 0.04) }, { 0.36, POUCH - gun.Mag }, { 0.43, POUCH - gun.Mag }, { 0.57, V(-0.03, -0.6, 0.06) }, { 0.63, V(0, -0.26, 0) }, { 0.66, Vector3.zero } }, m)
	local tilt = along({ { 0, 0 }, { 0.12, 1 }, { 0.68, 1 }, { 0.95, 0 } }, m)
	w.Mag = out
	if m < 0.13 then
		w.Left = along({ { 0, fore }, { 0.13, under } }, m)
	elseif m < 0.7 then
		w.Left = under + out
	elseif not empty or gun.Right or not gun.Handle then
		w.Left = along({ { 0.7, under }, { 0.88, fore } }, m)
	end
	local handle = gun.Handle
	if empty then
		local still = if gun.Right then -0.35 elseif gun.Tap then 0.9 else 0.45
		tilt = along({ { 0, 0 }, { 0.1, 1 }, { 0.56, 1 }, { 0.68, still }, { 0.84, still }, { 0.98, 0 } }, t)
		if handle then
			-- where it is locked back the hand finds it there, draws it the last bit and lets go
			local pull = along({ { 0.72, 0 }, { 0.79, 1 }, { 0.81, 1 } }, t) * (if gun.Tap then 0 else gun.Back)
			local reach = along({ { 0.59, 0 }, { 0.71, 1 }, { 0.82, 1 }, { 0.96, 0 } }, t)
			local at = handle + V(if gun.Tap then 0.07 * knock(t, 0.8) else 0, 0, pull)
			if gun.Right then
				w.Right = at * reach
			elseif t >= 0.574 then
				local home: Vector3 = if t < 0.77 then under else fore
				w.Left = home:Lerp(at, reach)
			end
			w.Over = reach
			w.Bolt = if t < 0.815 then 1 else math.max(0, 1 - (t - 0.815) / 0.012)
		else
			w.Bolt = if t < 0.8 then 1 else 0
		end
	end
	raise(w, tilt, knock(m, 0.67) + (if empty then knock(t, 0.82) else 0))
	return w
end

-- Between two shots of a gun whose bolt or pump is worked by hand. t: 0 at the shot, 1 when it can fire again.
function Hands.cycle(gun: Gun, t: number): Work
	t = math.clamp(t, 0, 1)
	local w: Work = { Move = Vector3.zero, Turn = CFrame.identity, Left = gun.Fore, Right = Vector3.zero, Over = 0, Mag = Vector3.zero, Bolt = 0, Lift = 0 }
	if gun.Shells then
		w.Bolt = along({ { 0.24, 0 }, { 0.44, 1 }, { 0.5, 1 }, { 0.68, 0 } }, t)
		w.Left += V(0, 0, gun.Back * w.Bolt)
		w.Move, w.Turn = V(0, 0, 0.05 * w.Bolt), CFrame.Angles(0.05 * w.Bolt, 0, -0.06 * w.Bolt)
	elseif gun.Handle then
		w.Lift = along({ { 0.3, 0 }, { 0.38, 1 }, { 0.68, 1 }, { 0.76, 0 } }, t)
		w.Bolt = along({ { 0.38, 0 }, { 0.52, 1 }, { 0.56, 1 }, { 0.68, 0 } }, t)
		w.Over = along({ { 0.14, 0 }, { 0.28, 1 }, { 0.78, 1 }, { 0.94, 0 } }, t)
		w.Right = (gun.Handle + V(0, 0.14 * w.Lift, gun.Back * w.Bolt)) * w.Over
		w.Move, w.Turn = V(-0.03 * w.Over, -0.04 * w.Over, 0.06 * w.Bolt), CFrame.Angles(0.05 * w.Bolt, 0, 0.14 * w.Over)
	end
	return w
end

return Hands
