--!strict
-- How a tank or a truck moves. Whoever owns its physics (the driver's machine, or the server for a bot crew) calls
-- this every step: probes under and ahead of each track find the ground, and the hull rests on the high spots.
local Config = require(script.Parent.Config)

export type State = { Speed: number, Yaw: number? }
local Drive = {}
local V = Vector3.new

local terrainOnly: RaycastParams? = nil
local function onlyTerrain(): RaycastParams
	local p = terrainOnly
	if not p then
		p = RaycastParams.new()
		p.FilterType, p.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { workspace.Terrain }
		p.IgnoreWater = true
		terrainOnly = p
	end
	return p :: RaycastParams
end

-- A track is stiff: it lies on the two high spots either side of its middle and spans what is between,
-- so a trench is crossed and not nosed into. Gives the height at the middle and the climb toward the front.
Drive.Probes = { -17, -13.5, -9.6, -6, -2, 2, 6, 9.6, 12 } -- along a tank's hull, the front is minus; shorter hulls scale it
function Drive.rest(h: { number }): (number, number)
	local best, climb = -math.huge, 0
	for i, a in Drive.Probes do
		for j, b in Drive.Probes do
			if a < 0 and b > 0 then
				local slope = (h[i] - h[j]) / (b - a)
				local middle = h[j] + slope * b
				if middle > best then
					best, climb = middle, slope
				end
			end
		end
	end
	return best, climb
end

-- How well a vehicle still moves: not at all on a broken track, and badly with a broken engine.
function Drive.able(vehicle: Instance): number
	return if vehicle:GetAttribute("TrackL") == 0 or vehicle:GetAttribute("TrackR") == 0 then 0 elseif vehicle:GetAttribute("Engine") == 0 then 0.35 else 1
end

function Drive.nimble(vehicle: Instance): number -- and how fast its turret still turns
	return if vehicle:GetAttribute("Turret") == 0 then 0.25 else 1
end

function Drive.step(body: BasePart, state: State, throttle: number, steer: number, dt: number, params: RaycastParams)
	local move, turn = body:FindFirstChild("Move") :: LinearVelocity?, body:FindFirstChild("Turn") :: AlignOrientation?
	if not (move and turn) then
		return
	end
	local vehicle = body.Parent :: Instance
	local t = Config.Vehicles[(vehicle:GetAttribute("Kind") :: string?) or "Tank"]
	local cf = body.CFrame
	local look = cf.LookVector
	local heading = math.atan2(-look.X, -look.Z)
	local change = t.Accel * dt
	local able = Drive.able(vehicle)
	local top = t.Speed * able
	state.Speed += math.clamp(throttle * (if throttle < 0 then top * 0.5 else top) - state.Speed, -change * 2, change)
	local yaw = (state.Yaw or heading) - steer * t.Turn * dt * (if not t.Tracks then math.clamp(state.Speed / 14, -1, 1) elseif throttle < 0 then -able else able) -- wheels only turn it while it rolls
	local lag = (yaw - heading + math.pi) % (2 * math.pi) - math.pi
	yaw = heading + math.clamp(lag, -0.3, 0.3) -- never winds up while the hull is held by a wall
	state.Yaw = yaw

	local halfW, long = body.Size.X * 0.42, body.Size.Z / Config.Tank.Body.Z
	local earth = onlyTerrain()
	local height, slope = {}, {}
	for side, x in { -halfW, halfW } do
		local h = {}
		for i, z in Drive.Probes do
			local from = cf * V(x, 1, z * long)
			local hit = workspace:Raycast(from + V(0, 7, 0), V(0, -24, 0), earth)
			h[i] = if hit then hit.Position.Y else from.Y - 17
			if math.abs(z) < 10 then -- floors, bridges, sandbags; what stands ahead is for the hull to bump into
				local on = workspace:Raycast(from, V(0, -16, 0), params)
				h[i] = if on then math.max(h[i], on.Position.Y) else h[i]
			end
		end
		height[side], slope[side] = Drive.rest(h)
	end
	local pitch = math.clamp(math.atan((slope[1] + slope[2]) / 2 / long), -0.6, 0.6)
	local roll = math.clamp(math.atan2(height[2] - height[1], halfW * 2), -0.45, 0.45)
	turn.CFrame = CFrame.fromOrientation(pitch, yaw, roll)
	local ride = (height[1] + height[2]) / 2 + t.Ride
	move.VectorVelocity = look * V(1, 0, 1) * state.Speed + V(0, math.clamp((ride - cf.Y) * 7, -45, 22), 0)
end

Drive.Order = { "Turret", "Roof", "Left", "Right", "Nose" } -- the mounts there are: what is carried comes after what carries it

-- A gun on a vehicle, in hull space: the axis it swings round, the pivot it tips on, and how far out the muzzle is.
-- One that sits on a turret is carried round by it. The server writes these on the model, everybody reads them there.
export type Mounting = { Ring: Vector3, Pivot: Vector3, Reach: number, On: Mounting? }
function Drive.mounting(model: Instance, name: string): Mounting?
	local ring, pivot, reach = model:GetAttribute(name .. "Ring"), model:GetAttribute(name .. "Pivot"), model:GetAttribute(name .. "Reach")
	if typeof(ring) ~= "Vector3" or typeof(pivot) ~= "Vector3" or type(reach) ~= "number" then
		return nil
	end
	local on = Config.Vehicles[model:GetAttribute("Kind") :: string].Mounts[name].On
	return { Ring = ring, Pivot = pivot, Reach = reach, On = if on then Drive.mounting(model, on) else nil }
end
-- A spot that turns with a turret, when that points to `yaw`.
function Drive.carried(on: Mounting?, spot: Vector3, yaw: number): Vector3
	return if on then on.Ring + CFrame.Angles(0, yaw, 0) * (spot - on.Ring) else spot
end
-- At the pivot, looking down the barrel. under: the yaw of the turret it sits on.
function Drive.gun(hull: CFrame, m: Mounting, yaw: number, pitch: number, under: number): CFrame
	return hull * CFrame.new(Drive.carried(m.On, m.Ring, under)) * CFrame.Angles(0, yaw, 0) * CFrame.new(m.Pivot - m.Ring) * CFrame.Angles(pitch, 0, 0)
end
-- Its machine gun's muzzle.
function Drive.mouth(m: Mounting, spec: { Coax: Vector3? }): CFrame
	return CFrame.new(spec.Coax or V(0, 0, -m.Reach))
end
-- On the axis at the barrel's height: aim from here and the barrel lines up.
function Drive.axis(m: Mounting, under: number): Vector3
	local ring = Drive.carried(m.On, m.Ring, under)
	return V(ring.X, m.Pivot.Y, ring.Z)
end

-- How far a gun in a door can turn: the yaw it can have that comes nearest to this one.
function Drive.within(yaw: number, spec: { Arc: { number }? }): number
	local arc = spec.Arc
	return if arc then arc[1] + math.clamp((yaw - arc[1] + math.pi) % (2 * math.pi) - math.pi, -arc[2], arc[2]) else yaw
end
-- Hull-space yaw and pitch that point the barrel from its pivot at a spot in the world, as far as the mount allows.
function Drive.aimAt(body: BasePart, pivot: Vector3, target: Vector3, spec: { Low: number, High: number, Arc: { number }? }): (number, number)
	local d = body.CFrame:VectorToObjectSpace(target - body.CFrame * pivot)
	local flat = math.sqrt(d.X * d.X + d.Z * d.Z)
	return Drive.within(math.atan2(-d.X, -d.Z), spec), math.clamp(math.atan2(d.Y, math.max(flat, 0.01)), spec.Low, spec.High)
end

-- Turn `from` toward `to` by at most `step`, the short way round.
function Drive.turnTo(from: number, to: number, step: number): number
	local gap = (to - from + math.pi) % (2 * math.pi) - math.pi
	return from + math.clamp(gap, -step, step)
end

return Drive
