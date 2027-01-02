--!strict
-- How a helicopter flies. As with Drive, whoever owns its physics (the pilot's machine, or the server for a bot) calls
-- this every step. He says where to, the machine does the rest: it leans into its way, hovers when nobody asks for
-- anything, and sets itself down gently. What it can't do is see a wall coming.
local Config = require(script.Parent.Config)
local Land = require(script.Parent.Land)

export type State = { Speed: Vector3?, Yaw: number?, Lean: Vector3 }
-- Way: where to, level, as a share of its top speed; Up: -1 to 1; Yaw: where its nose should point
export type Ask = { Way: Vector3, Up: number, Yaw: number }
local Fly = {}
local V = Vector3.new

local PROBES = { V(0, 0, 0), V(-3, 0, -9), V(3, 0, -9), V(-3, 0, 6), V(3, 0, 6) } -- where it stands on the ground

-- How high it is over whatever is below it: 0 when it stands.
function Fly.over(body: BasePart, params: RaycastParams): number
	local t = Config.Vehicles[((body.Parent :: Instance):GetAttribute("Kind") :: string)]
	local turn = CFrame.Angles(0, Fly.heading(body.CFrame), 0)
	local best = 999
	for _, p in PROBES do
		local hit = workspace:Raycast(body.Position + turn * p, V(0, -400, 0), params)
		best = if hit then math.min(best, hit.Distance - t.Ride) else best
	end
	return if best < 999 then best else body.Position.Y - Land.far(body.Position.X, body.Position.Z) - t.Ride -- far out, or not loaded yet
end

function Fly.heading(cf: CFrame): number
	return math.atan2(-cf.LookVector.X, -cf.LookVector.Z)
end

-- How far the rotor has run up, 0 to 1. The server writes when it was started.
function Fly.power(vehicle: Instance): number
	local since = vehicle:GetAttribute("Started") :: number?
	return if since then math.clamp((workspace:GetServerTimeNow() - since) / Config.Air.Start, 0, 1) else 0
end

-- The speed it goes for. Pure, so that the tests can fly it.
function Fly.want(t: Config.Vehicle, air: Config.Air, at: Vector3, ask: Ask, over: number, engine: boolean): Vector3
	local way = if ask.Way.Magnitude > 1 then ask.Way.Unit else ask.Way
	local flat = way * t.Speed * (if engine then 1 else 0.6)
	local up = ask.Up * (if ask.Up > 0 then air.Climb else air.Sink)
	if not engine then
		up = math.min(up, 0) - air.Sink * 0.55 -- the rotor still turns in the wind and brakes its fall
	end
	up = math.clamp(up, -2.5 - math.max(0, over) * 0.75, (air.Ceiling - at.Y) * 0.8) -- a cushion over the ground, and no higher than the hills hide the end of the world
	local function inside(speed: number, x: number, half: number): number
		return math.clamp(speed, (-half - x) * 0.5, (half - x) * 0.5)
	end
	return V(inside(flat.X, at.X, Config.World.HalfX - 20), up, inside(flat.Z, at.Z, Config.World.HalfZ - 20))
end

-- For a bot: what to ask for to come to a spot and stop over it, and then go down. high: the top of what is in the way.
function Fly.toward(t: Config.Vehicle, at: Vector3, goal: Vector3, high: number, yaw: number): Ask
	local way = (goal - at) * V(1, 0, 1)
	local far = way.Magnitude
	if far < 5 then
		return { Way = way / t.Speed * 0.6, Up = -1, Yaw = yaw }
	end
	return {
		Way = if at.Y - high > 22 then way.Unit * math.min(1, math.sqrt(2 * t.Accel * 0.55 * far) / t.Speed) else Vector3.zero, -- up first
		Up = math.clamp((high + 42 - at.Y) / 8, -1, 1),
		Yaw = if far > 25 then math.atan2(-way.X, -way.Z) else yaw,
	}
end

function Fly.step(body: BasePart, state: State, ask: Ask, dt: number, params: RaycastParams)
	local move, turn = body:FindFirstChild("Move") :: LinearVelocity?, body:FindFirstChild("Turn") :: AlignOrientation?
	local vehicle = body.Parent :: Instance
	local t = Config.Vehicles[(vehicle:GetAttribute("Kind") :: string?) or ""]
	local air = t and t.Air
	if not (move and turn and air) then
		return
	end
	local real, over = body.AssemblyLinearVelocity, Fly.over(body, params)
	local speed, yaw = state.Speed or real, state.Yaw or Fly.heading(body.CFrame)
	if (speed - real).Magnitude > 14 then
		speed = real -- something stopped it
	end
	local stands = over < 0.6 and ask.Up <= 0
	if stands or Fly.power(vehicle) < 1 and over < 2 then
		state.Speed, state.Yaw, state.Lean = Vector3.zero, yaw, Vector3.zero
		move.VectorVelocity = V(0, math.clamp(-over * 5, -4, 4), 0)
		turn.CFrame = CFrame.Angles(0, yaw, 0)
		return
	end
	local engine, tail = vehicle:GetAttribute("Engine") ~= 0, vehicle:GetAttribute("Tail") ~= 0
	local want = Fly.want(t, air, body.Position, ask, over, engine)
	local change = (want - speed) * V(1, 0, 1)
	local most = t.Accel * dt
	speed += if change.Magnitude > most then change.Unit * most else change
	speed += V(0, math.clamp(want.Y - speed.Y, -air.Lift * dt, air.Lift * dt), 0)
	local rate = math.clamp(((ask.Yaw - yaw + math.pi) % (2 * math.pi) - math.pi) * 2.5, -t.Turn, t.Turn)
	if not tail then
		rate = air.Spin -- nothing holds it against the rotor any more
	end
	yaw += rate * dt
	-- it leans toward where it is being pushed, and into a turn
	local nose = CFrame.Angles(0, yaw, 0)
	local along, push = nose:VectorToObjectSpace(speed) / t.Speed, nose:VectorToObjectSpace(change) / t.Speed
	local lean = V(along.Z * 0.14 + math.clamp(push.Z, -1, 1) * 0.24, 0, -along.X * 0.12 - math.clamp(push.X, -1, 1) * 0.26 - rate * along.Z * 0.3)
	state.Lean += (lean - state.Lean) * math.min(1, dt * 2.5)
	state.Speed, state.Yaw = speed, yaw
	move.VectorVelocity = speed
	turn.CFrame = CFrame.fromOrientation(state.Lean.X, yaw, state.Lean.Z)
end

return Fly
