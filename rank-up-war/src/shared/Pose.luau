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

return Pose
