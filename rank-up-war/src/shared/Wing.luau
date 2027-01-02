--!strict
-- How a plane flies. Like Fly for the helicopter: whoever owns its physics calls this every step and says where the nose
-- should go and how much power it gets; the rest is speed. Too slow and it falls, in a steep turn or a climb it loses speed.
local Config = require(script.Parent.Config)
local Fly = require(script.Parent.Fly)

export type State = { Speed: number?, Yaw: number, Pitch: number, Bank: number, Gas: number }
export type Ask = { Yaw: number, Pitch: number, Gas: number, Brake: boolean } -- Gas: 0 to 1
local Wing = {}
local V = Vector3.new
local GRAVITY, LEVEL = 20, 0.05 -- what a climb costs; and how far the nose has to come up to leave the ground

function Wing.new(): State
	return { Speed = nil, Yaw = 0, Pitch = 0, Bank = 0, Gas = 0 }
end
local function short(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end
function Wing.look(yaw: number, pitch: number): Vector3
	return V(-math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch))
end

-- One step of the flight itself, without an engine around it, so that the tests can fly it. Returns where it goes.
function Wing.fly(t: Config.Vehicle, s: State, ask: Ask, at: Vector3, over: number, power: number, dt: number): Vector3
	local w, sky = t.Wing :: Config.Wing, Config.Airspace
	local speed = s.Speed or 0
	s.Gas += math.clamp(ask.Gas - s.Gas, -0.8 * dt, 0.8 * dt)
	local yaw, pitch = ask.Yaw, math.min(ask.Pitch, (sky.Ceiling - at.Y) / 250)
	if math.abs(at.X) > sky.HalfX or math.abs(at.Z) > sky.HalfZ then
		yaw = math.atan2(at.X, at.Z) -- back to where the war is
	end
	local push = t.Accel * s.Gas * power
	local drag = t.Accel * (speed / t.Speed) ^ 2
	if over < 0.7 and (speed < w.Stall * 1.05 or pitch < LEVEL) then -- on its wheels
		local rate = math.clamp(short(yaw - s.Yaw) * 2, -1, 1) * math.min(1, speed / 12) * math.clamp(1.25 - speed / w.Stall, 0.12, 1)
		s.Yaw += rate * dt
		s.Pitch -= s.Pitch * math.min(1, dt * 4)
		s.Bank -= s.Bank * math.min(1, dt * 4)
		local slow = 2 + (if ask.Brake then w.Brake else 0)
		speed = math.max(0, speed + (push - drag - slow) * dt)
		s.Speed = speed
		return Wing.look(s.Yaw, 0) * speed + V(0, math.clamp(-over * 5, -6, 6), 0)
	end
	local grip = math.clamp(speed / w.Stall - 0.4, 0.1, 1) -- what the rudders do at this speed
	local stalled = math.clamp(1 - speed / w.Stall, 0, 1)
	if stalled > 0 then
		pitch = math.min(pitch, -0.9 * stalled)
	end
	local most = t.Turn * grip
	local turn = math.clamp(short(yaw - s.Yaw) * 2.2, -most, most)
	local lift = math.clamp((math.clamp(pitch, -w.Steep, w.Steep) - s.Pitch) * 2.6, -most * 0.8, most * 0.8)
	s.Yaw += turn * dt
	s.Pitch += lift * dt
	s.Bank += math.clamp((turn / t.Turn * w.Lean - s.Bank) * 3, -w.Roll, w.Roll) * dt
	local load = (math.abs(turn) + math.abs(lift)) / t.Turn
	s.Speed = math.max(0, speed + (push - drag * (1 + 0.5 * load) - GRAVITY * math.sin(s.Pitch) - (if ask.Brake then w.Brake * 0.5 else 0)) * dt)
	return Wing.look(s.Yaw, s.Pitch) * (s.Speed :: number) - V(0, 45 * stalled, 0)
end

-- Points the nose at a spot.
function Wing.to(at: Vector3, goal: Vector3, steep: number): (number, number)
	local way = goal - at
	return math.atan2(-way.X, -way.Z), math.clamp(math.atan2(way.Y, (way * V(1, 0, 1)).Magnitude), -steep, steep)
end

-- Along a level line over a spot, or round one the way the sun goes: where the nose belongs. high: over the sea.
function Wing.along(at: Vector3, goal: Vector3, way: Vector3, high: number): (number, number)
	local on = goal + way * ((at - goal):Dot(way) + 400)
	return Wing.to(at, V(on.X, high, on.Z), 0.3)
end
function Wing.round(at: Vector3, goal: Vector3, radius: number, high: number): (number, number)
	local a = math.atan2(at.Z - goal.Z, at.X - goal.X) + 0.6
	return Wing.to(at, V(goal.X + math.cos(a) * radius, high, goal.Z + math.sin(a) * radius), 0.3)
end
-- Where a bomb hits ground of that height when it is let go here at this speed.
function Wing.falls(at: Vector3, v: Vector3, floor: number): Vector3
	local drop = Config.Shells.Bomb.Drop
	local time = (v.Y + math.sqrt(math.max(0, v.Y * v.Y + 2 * drop * (at.Y - floor)))) / drop
	return V(at.X + v.X * time, floor, at.Z + v.Z * time)
end

-- Coming in: down a shallow line that ends where the runway begins, then along its middle until it stands.
function Wing.land(t: Config.Vehicle, at: Vector3, speed: number, start: Vector3, way: Vector3): Ask
	local w = t.Wing :: Config.Wing
	local along = (at - start):Dot(way)
	local ahead = along + 150
	local yaw, pitch = Wing.to(at, start + way * ahead + V(0, math.max(0, -ahead) * 0.13 + t.Ride, 0), 0.3)
	if at.Y - start.Y - t.Ride < 9 then
		pitch = -0.035 -- holds it off, so that the wheels touch softly
	end
	local want = w.Stall * (if along < -500 then 1.5 elseif along < 0 then 1.22 else 0)
	return { Yaw = yaw, Pitch = pitch, Gas = math.clamp(0.35 + (want - speed) * 0.06, 0, 1), Brake = along > 0 or speed > want + 12 }
end

function Wing.step(body: BasePart, state: State, ask: Ask, dt: number, params: RaycastParams)
	local move, turn = body:FindFirstChild("Move") :: LinearVelocity?, body:FindFirstChild("Turn") :: AlignOrientation?
	local vehicle = body.Parent :: Instance
	local t = Config.Vehicles[(vehicle:GetAttribute("Kind") :: string?) or ""]
	if not (move and turn and t and t.Wing) then
		return
	end
	local real = body.AssemblyLinearVelocity
	if not state.Speed then -- he has only just taken it over
		local look = body.CFrame.LookVector
		state.Yaw, state.Pitch, state.Bank = Fly.heading(body.CFrame), math.asin(math.clamp(look.Y, -1, 1)), 0
		state.Speed, state.Gas = real.Magnitude, if real.Magnitude > 40 then 0.7 else 0
	elseif state.Speed - real.Magnitude > 20 then
		state.Speed = real.Magnitude -- something stopped it
	end
	local power = if vehicle:GetAttribute("Engine") == 0 then 0 else Fly.power(vehicle)
	move.VectorVelocity = Wing.fly(t, state, ask, body.Position, Fly.over(body, params), power, dt)
	turn.CFrame = CFrame.fromOrientation(state.Pitch, state.Yaw, state.Bank)
end

return Wing
