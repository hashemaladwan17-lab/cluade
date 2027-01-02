--!strict
-- How a soldier's legs move. Nothing here is recorded: a foot is set down on the ground and stays on that very spot until
-- it is lifted for the next step, so nobody slides, whichever way and however fast he goes, on a slope or up the stairs.
-- His hips turn toward where he is going while his chest keeps facing the enemy. Pure maths, tested outside Roblox.
local Gait = {}

local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local PI = math.pi
local BALL, HEEL = 0.6, 0.27 -- of the foot, studs ahead of and behind the ankle
local SIDE = 0.33 -- hip joints, from the middle

-- One body's measures, standing upright: HumanoidRootPart's middle, hip joints and ankles over the ground; and a leg's length
export type Build = { Stand: number, Hip: number, Ankle: number, Reach: number }
export type Foot = {
	Goal: Vector3, -- where he wants it
	Up: Vector3, -- square to the ground there
	Yaw: number,
	At: Vector3, -- where the sole stands, or comes down: the goal, a little behind when that jumps
	From: Vector3, -- where it was lifted
	Off: number, -- and its pitch then
	Late: number, -- how much of its time in the air had gone when it was lifted, setting off
	Swing: number?, -- 0 to 1 on its way to the next spot, nil while it stands
	Sole: Vector3, -- right now
	Way: number,
	Pitch: number, -- heel up, or toes up below 0
}
export type Walk = {
	Left: Foot,
	Right: Foot,
	Phase: number, -- 0 to 1: once round is a step with each foot, the right one comes down at 0
	Speed: number,
	Moving: boolean,
	Placed: boolean,
	Turn: number, -- of the hips, toward where he is going
	Steep: number, -- of the ground ahead: short steps up a stair or a hillside
	Drop: number, -- studs the hips are lower, so that both feet reach the ground
	Hips: CFrame, -- what this adds to the hips and to the chest
	Chest: CFrame,
	Landed: Vector3?, -- a foot came down here just now
}
export type Floor = (Vector3) -> (number?, Vector3?) -- height and slope of the ground near a point

local function foot(): Foot
	return { Goal = V(), At = V(), Up = V(0, 1, 0), Yaw = 0, From = V(), Off = 0, Late = 0, Swing = nil, Sole = V(), Way = 0, Pitch = 0 }
end
function Gait.new(): Walk
	return { Left = foot(), Right = foot(), Phase = 0, Speed = 0, Moving = false, Placed = false, Turn = 0, Steep = 0, Drop = 0, Hips = CF(), Chest = CF(), Landed = nil }
end

-- From the joints of a body (Motor6Ds, or anything with the same C0 and C1). `rest`: where its hips are standing upright.
function Gait.build(joints: { [string]: any }, rest: Vector3, stand: number, foot: number): Build
	local h, k, a = joints.LeftHip, joints.LeftKnee, joints.LeftAnkle
	return {
		Stand = stand,
		Hip = stand + rest.Y - joints.Root.C1.Position.Y + h.C0.Position.Y,
		Ankle = foot / 2 + a.C1.Position.Y,
		Reach = (k.C0.Position - h.C1.Position).Magnitude + (a.C0.Position - k.C1.Position).Magnitude,
	}
end

function Gait.stride(speed: number): number -- studs from one step to the next
	return 1.6 + speed * 0.25
end

local function wrap(a: number): number
	return (a + PI) % (2 * PI) - PI
end
local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function ahead(yaw: number): Vector3
	return V(-math.sin(yaw), 0, -math.cos(yaw))
end

-- The ankle joint above a foot, turned as the foot is: it rolls over its ball, or over its heel when the toes are up.
function Gait.ankle(f: Foot, b: Build): CFrame
	local right = ahead(f.Way):Cross(f.Up).Unit
	local front = f.Up:Cross(right)
	local pivot = if f.Pitch > 0 then BALL else -HEEL
	return CFrame.fromMatrix(f.Sole + front * pivot, right, f.Up, -front) * A(-f.Pitch, 0, 0) * CF(0, b.Ankle, pivot)
end

-- Moves both feet on by `dt`. `root`: his HumanoidRootPart. `low`: 0 to 1, into a crouch, which has his hips `down` studs.
function Gait.walk(g: Walk, b: Build, dt: number, root: CFrame, vel: Vector3, low: number, down: number, floor: Floor)
	local look, under = root.LookVector, root.Position - V(0, b.Stand, 0)
	local yaw = math.atan2(-look.X, -look.Z)
	local speed = math.sqrt(vel.X * vel.X + vel.Z * vel.Z)
	local moving = speed > 0.8
	g.Speed += (speed - g.Speed) * (if moving and not g.Moving then 1 else math.min(1, dt * 10))
	g.Landed = nil
	local pace = math.max(g.Speed, 1)
	local run = math.clamp((pace - 12) / 8, 0, 1) * (1 - low)

	-- the hips go with the way he is walking, backwards too, and with his feet when he stands
	local heading, back, turn = yaw, false, 0
	if moving then
		heading = math.atan2(-vel.X, -vel.Z)
		turn = wrap(heading - yaw)
		back = math.abs(turn) > 1.8
		turn = math.clamp(if back then wrap(turn + PI) else turn, -1.3, 1.3) * 0.7
	elseif g.Placed then
		turn = math.clamp((wrap(g.Left.Way - yaw) + wrap(g.Right.Way - yaw)) / 2, -1, 1) * 0.5
	end
	g.Turn += (turn - g.Turn) * math.min(1, dt * 8)
	local facing = yaw + g.Turn
	local front = ahead(facing)
	local right = V(-front.Z, 0, front.X)
	local wide = (if moving then 0.34 - 0.14 * run else 0.42) + 0.08 * low

	local high = under.Y + b.Hip - down - 1.5 + 1.1 * low -- no foot goes up to his hips
	local function ground(f: Foot, at: Vector3)
		local y, up = floor(at)
		f.Goal = if y then V(at.X, math.clamp(y, under.Y - 2.6, under.Y + 2.6), at.Z) else at
		f.Up = if up and up.Y > 0.6 then up else V(0, 1, 0)
	end
	-- where a foot stands when he does: the left one forward, the right one back and turned out, as behind a rifle
	local function rest(f: Foot)
		local own = f == g.Right
		local at = ahead(yaw)
		f.Yaw = yaw + (if own then -0.38 else 0.1)
		ground(f, under + V(-at.Z, 0, at.X) * (if own then wide else -wide) + at * (if own then -0.38 else 0.42))
	end
	local feet = { g.Right, g.Left }
	if not g.Placed or (g.Right.Sole - under).Magnitude > 6 or (g.Left.Sole - under).Magnitude > 6 then
		for _, f in feet do
			rest(f)
			f.Swing, f.At, f.Sole, f.Way, f.Pitch = nil, f.Goal, f.Goal, f.Yaw, 0
		end
		g.Placed, g.Moving, g.Drop = true, false, 0
	end

	local function lift(f: Foot, late: number)
		f.From, f.Off, f.Late, f.Swing = f.Sole, f.Pitch, late, late
	end
	-- on the way from where it was lifted to where it comes down. Clear: studs over the ground. Kick: how far the heel comes up.
	local function carry(f: Foot, s: number, clear: number, kick: number, lands: number)
		f.Swing = s
		s = (s - f.Late) / (1 - f.Late)
		local on = smooth(s ^ (1 + 0.2 * run)) -- running, the leg stays folded behind him for longer
		local soon = math.min(1, dt * 4 / (1.02 - s))
		f.At = if s < 0.05 then f.Goal else f.At:Lerp(f.Goal, soon)
		local rise = f.At.Y - f.From.Y
		local y = f.From.Y + rise * (if rise > 0 then smooth(s * 1.8) else smooth(s * 1.25 - 0.25)) + clear / (1 + math.abs(rise)) * math.sin(PI * s ^ 0.85)
		f.Sole = V(f.From.X + (f.At.X - f.From.X) * on, math.min(y, high), f.From.Z + (f.At.Z - f.From.Z) * on)
		f.Way += wrap(f.Yaw - f.Way) * soon
		f.Pitch = math.min(f.Off + (lands - f.Off) * smooth(s * 1.2) + kick * math.sin(PI * math.min(1, s * 1.4)), 1.4)
	end

	local bob, sway, twist, lean = 0, 0, 0, 0
	if moving then
		local dir = V(vel.X, 0, vel.Z) / speed
		local short = 1 / (1 + 0.9 * g.Steep)
		local stride = Gait.stride(pace) * (1 - 0.3 * low) * short
		local reach = (2.5 + 0.05 * pace) * (1 - 0.12 * low) * short -- studs he passes over a foot that stands
		local stands = math.clamp(reach / (2 * stride), 0.2, 0.64) -- and for what part of the time
		local cycle = 2 * stride / pace
		local lead = reach * (0.46 - 0.06 * run) -- how far ahead of him a foot comes down
		local lands = if back then 0.3 else -0.24 * (1 - 0.7 * run)
		local heel = (0.6 + 0.35 * run) * (if back then 0.35 else 1) * (1 - 0.3 * low)
		if not g.Moving then -- off with the foot that is further behind, and with the other one when he has passed over it
			local first = if g.Right.Swing or not g.Left.Swing and (g.Right.Sole - g.Left.Sole):Dot(dir) <= 0 then 0 else 0.5
			local other = if first == 0 then g.Left else g.Right
			local still = math.clamp(((other.Sole - under):Dot(dir) + reach - lead) / (2 * stride), 0, stands)
			g.Phase = (math.clamp(stands - still + 0.5, stands, stands + 0.6 * (1 - stands)) + first) % 1
			for i, f in feet do
				if f ~= other then
					lift(f, ((g.Phase + (i - 1) * 0.5) % 1 - stands) / (1 - stands))
				end
			end
		else
			g.Phase = (g.Phase + dt / cycle) % 1
		end
		for i, f in feet do
			local p = (g.Phase + (i - 1) * 0.5) % 1
			local s = (p - stands) / (1 - stands)
			if s >= 0 and (f.Swing or s < 0.5) then
				if not f.Swing then
					lift(f, 0)
				end
				local out = right * (if i == 1 then wide else -wide)
				f.Yaw = facing + (if i == 1 then -0.09 else 0.09)
				if s < 0.6 then -- after that he has made up his mind, or the foot would dither over the edge of a step
					ground(f, under + out + dir * (lead + speed * (1 - s) * (1 - stands) * cycle))
				end
				g.Steep += (math.min(1, math.abs(f.Goal.Y - under.Y) / 2) - g.Steep) * math.min(1, dt * 5)
				carry(f, s, (0.24 + 0.55 * run) * (1 - 0.3 * low), if back then 0 else 0.75 * run, lands)
			else
				if f.Swing then
					f.Swing, f.Sole, f.Way = nil, f.At, f.Yaw
					g.Landed = f.At
				end
				local q = p / stands
				f.Pitch = if s >= 0 then f.Pitch elseif q < 0.2 then f.Pitch * (1 - q / 0.2) else heel * smooth((q - 0.5) / 0.5)
			end
		end
		bob = 0.13 * run * math.cos(4 * PI * (g.Phase - (stands + 0.5) / 2)) -- in the air between two steps
		sway = math.cos(2 * PI * (g.Phase - stands / 2)) -- over the foot that stands
		twist = (0.09 + 0.07 * run) * math.cos(2 * PI * g.Phase) * (if back then -1 else 1) -- with the foot that is in front
		lean = (0.03 + 0.2 * run) * dir:Dot(look)
	else
		local swings = g.Left.Swing or g.Right.Swing
		local worst, most = nil :: Foot?, 1
		for _, f in feet do
			if f.Swing or not swings then
				local up, turned = f.Up, f.Yaw
				rest(f)
				if f.Swing then
					if g.Moving then -- he stops in the middle of a step
						lift(f, math.min(f.Swing, 0.5))
						f.At = f.Goal
					end
					local s = math.min(1, f.Swing + dt / 0.3)
					carry(f, s, 0.2, 0, 0)
					if s == 1 then
						f.Swing, g.Landed = nil, if g.Moving then f.At else nil
					end
				else -- a small step when he has turned or was pushed away from where he stands
					local off = ((f.Goal - f.At) * V(1, 0, 1)).Magnitude / 0.55 + math.abs(wrap(f.Yaw - turned)) / 0.9
					f.Up, f.Yaw, f.Pitch = up, turned, f.Pitch * math.max(0, 1 - dt * 12)
					if off > most then
						worst, most = f, off
					end
				end
			end
		end
		if worst then
			lift(worst, 0)
		end
	end
	g.Moving = moving

	-- a foot he is too far from comes along, and the hips go as low as the legs need
	local longest, height = b.Reach * 0.985, math.huge
	for i, f in feet do
		if not f.Swing then
			local hip = under + right * (if i == 1 then SIDE else -SIDE)
			local off = (f.Sole - hip) * V(1, 0, 1)
			if off.Magnitude > 2.3 then
				f.Sole = hip + off.Unit * 2.3 + V(0, f.Sole.Y - hip.Y, 0)
				f.At = f.Sole
			end
			local ankle = Gait.ankle(f, b).Position
			local far = ((ankle - hip) * V(1, 0, 1)).Magnitude
			height = math.min(height, ankle.Y + math.sqrt(math.max(0.3, longest * longest - far * far)))
		end
	end
	local drop = math.clamp(under.Y + b.Hip - down - height, if moving then 0.05 + 0.08 * run else 0, 0.95)
	g.Drop += (drop - g.Drop) * math.min(1, dt * 16)
	g.Hips = CF(0.05 * sway * (1 - run), bob - g.Drop, 0) * A(0, g.Turn + twist, 0) * A(0, 0, 0.035 * sway)
	g.Chest = g.Hips.Rotation:Inverse() * A(-lean, -0.6 * twist * run, 0)
end

local function limb(at: Vector3, dir: Vector3, side: Vector3): CFrame
	return CFrame.fromMatrix(at, side, -dir, side:Cross(-dir))
end
local function rest(top: Vector3, bottom: Vector3): CFrame
	local dir = (bottom - top).Unit
	return limb(top, dir, dir:Cross(V(0, 0, -1)).Unit)
end

-- The axis the knee over a foot turns about, to his right: between the foot's and the hips'.
function Gait.knee(f: Foot, hips: CFrame): Vector3
	return hips.RightVector + V(math.cos(f.Way), 0, -math.sin(f.Way))
end

-- Hip, knee and ankle (Motor6Ds, or anything with the same C0 and C1) turned so that the ankle is at `ankle` and the knee
-- turns about `knee`. `hips`: the LowerTorso. What is out of reach stays out of reach.
function Gait.leg(h: any, k: any, a: any, hips: CFrame, ankle: CFrame, knee: Vector3): (CFrame, CFrame, CFrame)
	local goal = hips:ToObjectSpace(ankle)
	local from = h.C0.Position
	local thigh, shin = (k.C0.Position - h.C1.Position).Magnitude, (a.C0.Position - k.C1.Position).Magnitude
	local line = goal.Position - from
	local d = math.clamp(line.Magnitude, math.abs(thigh - shin) + 0.1, (thigh + shin) * 0.99)
	local down = line.Unit
	local axis = hips:VectorToObjectSpace(knee)
	local side = (axis - down * axis:Dot(down)).Unit
	local along = (thigh * thigh - shin * shin + d * d) / (2 * d)
	local bend = from + down * along + side:Cross(down) * math.sqrt(math.max(0, thigh * thigh - along * along))
	local heel = from + down * d
	local upper = limb(from, (bend - from).Unit, side) * rest(h.C1.Position, k.C0.Position):Inverse()
	local lower = limb(bend, (heel - bend).Unit, side) * rest(k.C1.Position, a.C0.Position):Inverse()
	return h.C0:Inverse() * upper * h.C1, k.C0:Inverse() * upper:Inverse() * lower * k.C1, a.C0:Inverse() * lower:Inverse() * CF(heel) * goal.Rotation
end

return Gait
