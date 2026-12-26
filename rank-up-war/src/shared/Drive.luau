--!strict
-- How a tank moves. Whoever owns its physics (the driver's machine, or the server for a bot crew) calls
-- this every step: six probes under the tracks find the ground, and the hull rides along it.
local Config = require(script.Parent.Config)

export type State = { Speed: number, Yaw: number? }
local Drive = {}
local V = Vector3.new

function Drive.step(body: BasePart, state: State, throttle: number, steer: number, dt: number, params: RaycastParams)
	local move, turn = body:FindFirstChild("Move") :: LinearVelocity?, body:FindFirstChild("Turn") :: AlignOrientation?
	if not (move and turn) then
		return
	end
	local t = Config.Tank
	local cf = body.CFrame
	local look = cf.LookVector
	local heading = math.atan2(-look.X, -look.Z)
	local change = t.Accel * dt
	state.Speed += math.clamp(throttle * (if throttle < 0 then t.Speed * 0.5 else t.Speed) - state.Speed, -change * 2, change)
	local yaw = (state.Yaw or heading) - steer * t.Turn * dt * (if throttle < 0 then -1 else 1)
	local lag = (yaw - heading + math.pi) % (2 * math.pi) - math.pi
	yaw = heading + math.clamp(lag, -0.3, 0.3) -- never winds up while the hull is held by a wall
	state.Yaw = yaw

	local halfW, halfL = body.Size.X * 0.42, body.Size.Z * 0.42
	local h: { { number } } = {}
	for i, z in { -halfL, 0, halfL } do
		h[i] = {}
		for j, x in { -halfW, halfW } do
			local from = cf * V(x, 1, z)
			local hit = workspace:Raycast(from, V(0, -16, 0), params)
			h[i][j] = if hit then hit.Position.Y else from.Y - 1 - t.Ride - 2
		end
	end
	local front, mid, back = (h[1][1] + h[1][2]) / 2, (h[2][1] + h[2][2]) / 2, (h[3][1] + h[3][2]) / 2
	local left, right = (h[1][1] + h[2][1] + h[3][1]) / 3, (h[1][2] + h[2][2] + h[3][2]) / 3
	local pitch = math.clamp(math.atan2(front - back, halfL * 2), -0.6, 0.6)
	local roll = math.clamp(math.atan2(right - left, halfW * 2), -0.45, 0.45)
	turn.CFrame = CFrame.fromOrientation(pitch, yaw, roll)
	local ride = math.max(mid, (front + back) / 2) + t.Ride -- long enough to bridge a trench
	move.VectorVelocity = look * V(1, 0, 1) * state.Speed + V(0, math.clamp((ride - cf.Y) * 7, -45, 22), 0)
end

-- Hull-space yaw and pitch that point the barrel from its pivot at a spot in the world.
function Drive.aimAt(body: BasePart, pivot: Vector3, target: Vector3): (number, number)
	local d = body.CFrame:VectorToObjectSpace(target - body.CFrame * pivot)
	local flat = math.sqrt(d.X * d.X + d.Z * d.Z)
	return math.atan2(-d.X, -d.Z), math.clamp(math.atan2(d.Y, math.max(flat, 0.01)), Config.Tank.Low, Config.Tank.High)
end

-- Turn `from` toward `to` by at most `step`, the short way round.
function Drive.turnTo(from: number, to: number, step: number): number
	local gap = (to - from + math.pi) % (2 * math.pi) - math.pi
	return from + math.clamp(gap, -step, step)
end

return Drive
