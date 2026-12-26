--!strict
-- Bends a two-part arm so the hand lands exactly on a point. Pure maths: used for the arms in first
-- person and for every other soldier, and tested outside Roblox.
local Arms = {}

local function frame(at: Vector3, dir: Vector3, up: Vector3): CFrame
	local right = dir:Cross(up).Unit
	return CFrame.fromMatrix(at, right, right:Cross(dir), -dir)
end

-- Place a limb whose own joint line runs top -> bottom so that it starts at `from` and points along
-- `dir`, with its back (local +Z, the elbow side) turned toward `back`.
function Arms.lay(top: Vector3, bottom: Vector3, from: Vector3, dir: Vector3, back: Vector3): CFrame
	return frame(from, dir, back) * frame(top, (bottom - top).Unit, Vector3.new(0, 0, 1)):Inverse()
end

-- Returns the elbow, and the shoulder moved forward if the hand would otherwise be out of reach.
function Arms.bend(shoulder: Vector3, hand: Vector3, upper: number, lower: number, pole: Vector3): (Vector3, Vector3)
	local reach = (upper + lower) * 0.985
	local to = hand - shoulder
	if to.Magnitude > reach then
		shoulder = hand - to.Unit * reach
		to = hand - shoulder
	end
	local d = math.max(to.Magnitude, math.abs(upper - lower) + 0.05)
	local dir = to.Unit
	local along = math.clamp((upper * upper - lower * lower + d * d) / (2 * d), -upper, upper)
	local out = math.sqrt(math.max(0, upper * upper - along * along))
	return shoulder + dir * along + (pole - dir * pole:Dot(dir)).Unit * out, shoulder
end

return Arms
