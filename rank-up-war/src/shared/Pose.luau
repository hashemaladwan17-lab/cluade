--!strict
-- Standing, crouching, lying down and leaning. The server puts the hips and the chest here, so that a soldier
-- behind cover really is behind it; every client eases them there and bends the limbs to match.
local Pose = {
	-- Eye: how far your own view drops. Speed: see Config.Move. Quiet: how loud your steps are.
	-- Steady: recoil, sway and spread. Seen: how far off bots notice you while you hold your fire.
	Kinds = {
		Stand = { Eye = 0, Quiet = 1, Steady = 1, Seen = 1 },
		Crouch = { Eye = 1.35, Quiet = 0.3, Steady = 0.75, Seen = 0.7 },
		Prone = { Eye = 3.95, Quiet = 0.15, Steady = 0.5, Seen = 0.35 },
	} :: { [string]: { Eye: number, Quiet: number, Steady: number, Seen: number } },
	Lean = 1.15, -- studs your eye moves to the side
	Roll = math.rad(9), -- and how far your view tilts
	Back = 2, -- lying down, the hips are this far behind the eye
	-- What an arm can say. At: where the wrist goes, from the shoulder, straight ahead being -Z. Way: where the fingers
	-- point. Edge: where the side of the little finger looks. Elbow: to which side it sticks out. Round: studs the hand
	-- circles. Own: where the wrist goes in his own view, from the eye.
	Signs = {
		Salute = { Arm = "Right", Lasts = 2.2, At = Vector3.new(0.3, 0.7, -0.65), Way = Vector3.new(-0.72, 0.62, -0.1), Edge = Vector3.new(0.3, 0.45, -0.85), Elbow = Vector3.new(1, -0.15, -0.1), Round = 0, Own = Vector3.new(0.34, 0.04, -0.62) },
		Point = { Arm = "Left", Lasts = 1.6, At = Vector3.new(0.1, 0.05, -1.42), Way = Vector3.new(0.05, 0, -1), Edge = Vector3.new(-1, 0.2, 0), Elbow = Vector3.new(-0.6, -1, 0), Round = 0, Own = Vector3.new(-0.2, -0.3, -1.5) },
		Fist = { Arm = "Left", Lasts = 2, At = Vector3.new(-0.62, 0.7, -0.3), Way = Vector3.new(0, 1, 0), Edge = Vector3.new(-1, 0, 0.2), Elbow = Vector3.new(-1, -0.6, 0), Round = 0, Own = Vector3.new(-0.5, -0.1, -0.95) },
		Rally = { Arm = "Left", Lasts = 2.2, At = Vector3.new(-0.15, 1.3, -0.15), Way = Vector3.new(0, 1, -0.1), Edge = Vector3.new(-1, 0, 0.2), Elbow = Vector3.new(-1, 0, 0.2), Round = 0.25, Own = Vector3.new(-0.42, 0.12, -0.95) },
	} :: { [string]: { Arm: string, Lasts: number, At: Vector3, Way: Vector3, Edge: Vector3, Elbow: Vector3, Round: number, Own: Vector3 } },
}

local CF, A, rad = CFrame.new, CFrame.Angles, math.rad

-- `root` and `waist` are the joints of an upright body: hips on HumanoidRootPart, chest on hips. `lean`: -1 left .. 1 right.
-- `stand`: height of HumanoidRootPart's middle over the ground. `rise`: how much higher the ground under the
-- hips is than under the eye. `slope`: radians, uphill ahead. The last two only matter lying down.
function Pose.joints(kind: string, lean: number, root: CFrame, hips: CFrame, waist: CFrame, stand: number, rise: number, slope: number): (CFrame, CFrame)
	if kind == "Prone" then
		return CF(0, 0.62 - stand + rise, Pose.Back) * A(rad(-88) + slope, 0, 0) * hips, waist * A(rad(22), 0, 0)
	end
	local down = if kind == "Crouch" then CF(0, -(stand - 0.97) * 0.42, 0) * A(rad(-12), 0, 0) else CFrame.identity
	return root * CF(lean * 0.2, 0, 0) * A(0, 0, rad(-7) * lean) * down, waist * A(0, 0, rad(-22) * lean)
end

-- Somebody at work without a gun, `t` seconds on. Right and Left: where his hands are in the space of his
-- HumanoidRootPart, with the fingers along -Z (palms: the right one looks to his left, the left one up). Look: how his
-- head is turned. `met`: somebody stands in front of him.
export type Busy = { Right: CFrame, Left: CFrame, Look: CFrame }
local EAR = A(0, rad(90), 0) * A(rad(80), 0, 0) -- the left hand, fingers up, with its palm at the ear
local function spell(t: number, every: number, lasts: number): number -- 0, and for a while 1
	local at = t % every
	return math.clamp(math.min(at, lasts - at) * 1.6, 0, 1)
end
Pose.Work = {
	Armourer = function(t: number, met: boolean?) -- wipes down the rifle on his counter, and rests his hands on it for whoever comes
		local wipe = if met then 0 else math.sin(t * 2.1) * 0.24 * (1 - spell(t, 11, 4))
		return { Right = CF(0.5 + wipe, -0.3, -1.25) * A(rad(-20), rad(25), rad(70)), Left = CF(-0.62, -0.32, -1.15) * A(rad(-15), rad(-20), rad(150)), Look = A(rad(if met then 4 else -16), rad(if met then 0 else -8), 0) }
	end,
	Operator = function(t: number) -- the handset at his ear, the other hand on the table, and on the dial when he tunes it
		local dial = spell(t, 9, 3.4)
		return { Right = CF(0.5, 0.1, -1.1):Lerp(CF(0.62, 0.45, -1.5) * A(0, 0, math.sin(t * 3) * 0.5), dial), Left = CF(-0.5, 1.2, -0.12) * EAR, Look = A(rad(-10 - 6 * dial), rad(-12 * dial), rad(7)) }
	end,
	Mechanic = function(t: number) -- with a clipboard, ticking things off
		local write = 1 - spell(t, 8, 3)
		return { Right = CF(0.14 + math.sin(t * 9) * 0.03 * write, 0.12, -0.86) * A(rad(-35), rad(50), rad(20)), Left = CF(-0.16, -0.06, -0.8) * A(rad(20), rad(-10), 0), Look = A(rad(-20 * write), rad(14 * (1 - write)), 0) }
	end,
	Bench = function(t: number) -- turns a spanner, stops, looks at it
		local turn = math.sin(t * 2.6) * (1 - spell(t, 10, 3))
		return { Right = CF(0.42 + turn * 0.14, -0.5 + math.abs(turn) * 0.1, -1.05) * A(rad(-25), rad(20), turn * 0.5), Left = CF(-0.4, -0.55, -1.05) * A(rad(-20), rad(-25), rad(120)), Look = A(rad(-22), 0, 0) }
	end,
	Inspect = function(t: number) -- on one knee beside a vehicle, both hands on it
		return { Right = CF(0.45, 0.35 + math.sin(t * 2.4) * 0.22, -1.1) * A(rad(20), 0, 0), Left = CF(-0.45, 0.1, -1.1) * A(rad(20), 0, rad(-60)), Look = A(rad(8 * math.sin(t * 0.7)), rad(20 * math.sin(t * 0.5)), 0) }
	end,
	Warm = function(t: number) -- holds his hands to the fire, rubs them now and then
		local rub = spell(t, 12, 3.5)
		local slide = math.sin(t * 7) * 0.08 * rub
		return { Right = (CF(0.34, 0.02, -1.1) * A(rad(28), 0, rad(-60))):Lerp(CF(0.09, 0.1, -0.85 + slide) * A(rad(20), rad(30), 0), rub), Left = (CF(-0.34, 0.02, -1.1) * A(rad(28), 0, rad(-60))):Lerp(CF(-0.09, 0.1, -0.85 - slide) * A(rad(20), rad(-30), rad(-90)), rub), Look = A(rad(-16 + 4 * math.sin(t * 0.6)), rad(18 * math.sin(t * 0.23)), 0) }
	end,
	Drink = function(t: number) -- a mug in his right hand
		local sip = spell(t + 5, 14, 3)
		return { Right = (CF(0.34, -0.25, -0.85) * A(0, rad(20), 0)):Lerp(CF(0.2, 1, -0.72) * A(rad(50), rad(40), 0), sip), Left = CF(-0.5, -0.72, -0.9) * A(rad(-10), 0, rad(180)), Look = A(rad(-10 + 22 * sip), rad(-22 * math.sin(t * 0.31) * (1 - sip)), 0) }
	end,
} :: { [string]: (t: number, met: boolean) -> Busy }

return Pose
