--!strict
-- Bots fill empty places in both squads. They move by path from cover to cover toward the contested
-- sector, need time to notice you, aim worse at range and under fire, and shoot in bursts.
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)
local Pose = require(ReplicatedStorage.War.Pose)
local Rules = require(ReplicatedStorage.War.Rules)
local Combat = require(script.Parent.Combat)
local Posts = require(script.Parent.Posts)
local Sky = require(script.Parent.Sky)
local Soldiers = require(script.Parent.Soldiers)
local Squads = require(script.Parent.Squads)
local Support = require(script.Parent.Support)
local Tanks = require(script.Parent.Tanks)

type Unit = Soldiers.Unit

-- every sector being fought over: who holds it, and whether his enemies are on it
local Bots = { goals = {} :: { { At: Vector3, Owner: string, Hot: boolean } } }

local NAMES = { "Kovac", "Hale", "Orlov", "Mercer", "Dragan", "Pike", "Sorin", "Walsh", "Petrov", "Reyes", "Novak", "Briggs", "Stoica", "Tanner", "Milan", "Grant", "Vasil", "Cole", "Anton", "Decker", "Ilya", "Marsh", "Lazar", "Quinn" }

function Bots.name(n: number): string
	return "[BOT] " .. NAMES[(n - 1) % #NAMES + 1]
end

local SIGHT = 380

local function seeEnemy(unit: Unit): Unit?
	local best, bestAt = nil, SIGHT * Sky.Sight
	local eye = unit.Head.Position
	local facing = unit.Root.CFrame.LookVector
	local near: { { U: Unit, D: number } } = {}
	for _, other in Soldiers.Units do
		if other.Alive and other.Team ~= unit.Team and not Soldiers.inside(other) then
			local to = other.Head.Position - eye
			local d = to.Magnitude
			-- outside the field of view only close enemies are heard, and one who keeps low and quiet is hard to spot
			local kind = Pose.Kinds[other.Pose]
			local quiet = os.clock() - other.Loud > 3 or d > SIGHT * other.Heard -- a suppressed shot gives him away only near by
			local reach = if Soldiers.lit(other) then math.max(bestAt, SIGHT * Config.Lit) else bestAt * (if quiet then kind.Seen else 1)
			if d < reach and (d < (if quiet then 45 * kind.Quiet else 45 * other.Heard) or to.Unit:Dot(facing) > 0.25) then
				table.insert(near, { U = other, D = d })
			end
		end
	end
	table.sort(near, function(a: any, b: any)
		return a.D < b.D
	end)
	for i = 1, math.min(4, #near) do
		if Combat.clear(eye, near[i].U.Head.Position) and not Combat.smoked(eye, near[i].U.Head.Position) then
			best, bestAt = near[i].U, near[i].D
			break
		end
	end
	return best
end

-- Somewhere to fight from, near the sector, on open ground or a floor.
local function pickSpot(unit: Unit): Vector3?
	local told = Squads.order(unit)
	if told then
		local a, r = math.random() * math.pi * 2, 4 + math.random() * (if told.Hold then 8 elseif told.Who then 12 else 16)
		local hit = Combat.land(told.At + Vector3.new(math.cos(a) * r, 40, math.sin(a) * r), 120)
		return if hit and hit.Normal.Y > 0.7 then hit.Position else told.At
	end
	local best, bestAt: number = nil, math.huge
	for _, g in Bots.goals do -- the nearest work: a point to take or save, now and then one to guard
		local score = (g.At - unit.Root.Position).Magnitude + math.random() * 300 + (if g.Owner == unit.Team and not g.Hot then 450 else 0)
		if score < bestAt then
			best, bestAt = g, score
		end
	end
	if not best then
		return nil
	end
	local a, r = math.random() * math.pi * 2, 8 + math.random() * (Config.Match.CaptureRadius - 6)
	local from = best.At + Vector3.new(math.cos(a) * r, 80, math.sin(a) * r)
	local hit = Combat.land(from, 160)
	return if hit and hit.Normal.Y > 0.7 then hit.Position else nil
end

-- When the front moves every bot wants a new route at once; they get one each tenth of a second.
local nextRoute = 0

function Bots.run(unit: Unit)
	unit.Humanoid.AutoRotate = false
	local anchor = unit.Root:FindFirstChildOfClass("Attachment") or Instance.new("Attachment")
	anchor.Parent = unit.Root
	local turn = unit.Root:FindFirstChildOfClass("AlignOrientation") or Instance.new("AlignOrientation")
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.Attachment0 = anchor
	turn.MaxTorque, turn.Responsiveness = 1e6, 18
	turn.CFrame = unit.Root.CFrame.Rotation * anchor.CFrame.Rotation
	turn.Enabled = true
	turn.Parent = unit.Root

	local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 6, AgentCanJump = true, WaypointSpacing = 9, Costs = { Water = 5 } })
	local points: { PathWaypoint } = {}
	local at, goal, holdUntil, stuckFor, lastPos = 1, nil :: Vector3?, 0, 0, unit.Root.Position
	local moved = false -- the front has moved on: keep walking until there is a new route
	local target: Unit?, noticed = nil, 0
	local errand: Squads.Errand?, kneeling, asked = nil, 0, 0 -- somebody it is going to help, since when it has been at it, and when it last looked for one
	local post: number?, place, done = nil, CFrame.identity, 0 -- a command post it is going to blow up or repair, and when the work is done
	local rocketAt = os.clock() + 5
	local skill = 0.7 + math.random() * 0.7 -- aim error multiplier
	local rest, pinned = "Stand", false -- how it waits, and whether fire has it on the ground

	local function face(dir: Vector3)
		local flat = Vector3.new(dir.X, 0, dir.Z)
		if flat.Magnitude > 0.05 then
			turn.CFrame = CFrame.lookAlong(Vector3.zero, flat.Unit) * anchor.CFrame.Rotation
		end
	end

	-- legs
	task.spawn(function()
		while unit.Alive do
			local pos = unit.Root.Position
			local stand = unit.Post
			if stand then -- a guard stays where he was put
				local off = (stand.Position - pos) * Vector3.new(1, 0, 1)
				unit.Humanoid:Move(if off.Magnitude > 2 then off.Unit else Vector3.zero)
				Soldiers.pose(unit, if Combat.pressed(unit) > 0.5 then "Crouch" else "Stand", 0)
				if not target then
					face(if off.Magnitude > 2 then off else stand.LookVector)
				end
				task.wait(0.2)
				continue
			end
			if target and errand then
				errand, kneeling, goal, holdUntil = nil, 0, nil, 0
			elseif not target and os.clock() > asked then
				asked = os.clock() + 0.3 + math.random() * 0.2
				local new, old = Squads.errand(unit), errand
				local same = if new and old then new.For == old.For and (new.At - old.At).Magnitude < 12 else new == old
				if not same then
					kneeling, goal, holdUntil = 0, nil, 0
				end
				errand = new
			end
			local job = errand
			if job and (job.At - pos).Magnitude < job.Reach then
				unit.Humanoid:Move(Vector3.zero)
				Soldiers.pose(unit, "Crouch", 0)
				face(job.At - pos)
				if kneeling == 0 then
					kneeling = os.clock()
				elseif os.clock() - kneeling > job.Time then
					kneeling, errand, asked = 0, nil, 0
					job.Do()
				end
				task.wait(0.12)
				continue
			end
			local site = post
			if site and done > 0 and os.clock() > done then
				if Combat.pressed(unit) < 0.6 then -- others cover him; only close fire keeps him from it
					task.spawn(Posts.use, site, unit)
				end
				post, done, holdUntil = nil, 0, 0
			end
			if (moved or not goal) and os.clock() > math.max(holdUntil, nextRoute) then
				nextRoute, moved = os.clock() + 0.1, false
				post, done = nil, 0
				if not job and not Squads.order(unit) then
					post, place = Posts.job(unit, Squads.post(unit))
				end
				local spot = if job then job.At elseif post then place.Position else pickSpot(unit)
				if spot then
					local ok = pcall(path.ComputeAsync, path, pos, spot)
					if ok and path.Status == Enum.PathStatus.Success then
						points, at, goal = path:GetWaypoints(), 2, spot
					else
						-- no path (a ditch, a blocked door): walk straight for a moment, then try again
						points, at, goal = { PathWaypoint.new(pos:Lerp(spot, math.min(1, 25 / math.max(1, (spot - pos).Magnitude))), Enum.PathWaypointAction.Walk) }, 1, spot
					end
				end
			end
			local point = goal and points[at]
			local pressed = Combat.pressed(unit)
			pinned = not point and (pressed > 0.6 or pinned and pressed > 0)
			Soldiers.pose(unit, if point then "Stand" elseif pinned then "Prone" else rest, 0)
			if point then
				local to = (point.Position - pos) * Vector3.new(1, 0, 1)
				if to.Magnitude < 3.2 then
					at += 1
					if not points[at] then
						local told = Squads.order(unit)
						goal, holdUntil = nil, os.clock() + (if job then 0 elseif told and told.Who then 1.5 elseif told and told.Hold then 12 else 3) + math.random() * (if told and told.Who or job then 1 else 8)
						unit.Humanoid:Move(Vector3.zero)
						rest = if math.random() < 0.6 then "Crouch" else "Stand"
						local work = if site then Posts.work(site, unit) else nil
						if work then
							done = os.clock() + work
							holdUntil, rest = done, "Crouch"
							face(-place.LookVector)
						else
							post = nil
						end
					end
				else
					rest = "Stand"
					unit.Humanoid.WalkSpeed = if target then Config.Move.Walk * 0.75 else Config.Move.Run * 0.82
					unit.Humanoid:Move(to.Unit)
					if point.Action == Enum.PathWaypointAction.Jump then
						unit.Humanoid.Jump = true
					end
					if not target then
						face(to)
					end
				end
				stuckFor = if (pos - lastPos).Magnitude < 0.35 then stuckFor + 0.12 else 0
				lastPos = pos
				if stuckFor > 1.2 then
					unit.Humanoid.Jump = true
					goal, stuckFor, holdUntil = nil, 0, 0
				end
			end
			local going = goal
			if going and not job and not post then
				local told = Squads.order(unit)
				local far = if told then (going - told.At).Magnitude * (if told.Who then 2.5 else 1) else math.huge -- one he follows he stays closer to
				for _, g in if told then {} else Bots.goals do
					far = math.min(far, (going - g.At).Magnitude)
				end
				if far > Config.Match.CaptureRadius * 1.6 then
					moved = true
				end
			end
			task.wait(0.12)
		end
	end)

	-- eyes and trigger
	while unit.Alive do
		local slot = unit.Slots[unit.Slot]
		local w = Rules.weapon(Config, slot.Code)
		if slot.Mag == 0 then
			slot.Spare = math.max(slot.Spare, w.Mag) -- bots don't run dry
			Combat.reload(unit)
		end
		local armour = if rocketAt < os.clock() and unit.Setup.Gadget == "Launcher" then Tanks.target(unit) else nil
		if armour then
			rocketAt = os.clock() + 14 + math.random() * 10
			local to = armour.Position - unit.Head.Position
			face(to)
			task.wait(1.2) -- shoulder it; time for the crew to notice
			if unit.Alive and armour.Parent then
				local d = armour.Position - unit.Head.Position
				local lead = armour.AssemblyLinearVelocity * (d.Magnitude / Config.Rocket.Velocity) + Vector3.new(0, 0.5 * Config.Rocket.Drop * (d.Magnitude / Config.Rocket.Velocity) ^ 2, 0)
				local miss = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * d.Magnitude * 0.05
				Support.rocket(unit, (d + lead + miss).Unit)
			end
		end
		local seen = if Combat.Live then seeEnemy(unit) else nil
		if seen ~= target then
			target, noticed = seen, os.clock()
		end
		if target then
			local eye = unit.Head.Position
			local torso = target.Model:FindFirstChild("UpperTorso") :: BasePart
			local aim = torso.Position - eye
			local d = aim.Magnitude
			face(aim)
			unit.Model:SetAttribute("Pitch", math.asin(math.clamp(aim.Y / d, -1, 1)))
			local pressed = Combat.pressed(unit)
			local react = 0.45 + d / 500 + skill * 0.3 + pressed * 0.4
			if os.clock() - noticed > react then
				if d > 45 and d < 120 and unit.Frags > 0 and math.random() < 0.04 then
					Combat.throwFrag(unit, eye + aim.Unit * 2, aim.Unit * math.min(75, d * 0.62) + Vector3.new(0, 30, 0))
				end
				local burst = if w.Auto then math.random(2, if d < 90 then 6 else 3) else 1
				for shot = 1, burst do
					if not (unit.Alive and target.Alive) then
						break
					end
					local settle = math.max(0.45, 1.5 - (os.clock() - noticed) * 0.25)
					local moving = 1 + target.Root.AssemblyLinearVelocity.Magnitude / 22
					local err = math.rad(1.15 * skill * settle * moving * (1 + pressed) + shot * 0.12)
					local lead = target.Root.AssemblyLinearVelocity * (d / w.Velocity)
					local dir = CFrame.lookAlong(Vector3.zero, (torso.Position + lead - eye).Unit) * CFrame.Angles((math.random() - 0.5) * 2 * err, (math.random() - 0.5) * 2 * err, 0)
					Combat.botFire(unit, dir.LookVector)
					task.wait(60 / w.Rpm)
				end
				task.wait(0.25 + math.random() * 0.6)
			end
		else
			local nest = if Combat.Live then Tanks.nest(unit) else nil
			local aim = if nest then nest.Position - unit.Head.Position else Vector3.zAxis
			unit.Model:SetAttribute("Pitch", math.asin(aim.Unit.Y))
			if nest then -- a machine gun has them pinned: keep the man behind it busy
				face(aim)
				for _ = 1, if w.Auto then math.random(2, 4) else 1 do
					local err = math.rad(1.3 * skill * (1 + Combat.pressed(unit)))
					Combat.botFire(unit, (CFrame.lookAlong(Vector3.zero, aim.Unit) * CFrame.Angles((math.random() - 0.5) * 2 * err, (math.random() - 0.5) * 2 * err, 0)).LookVector)
					task.wait(60 / w.Rpm)
				end
				task.wait(0.4 + math.random() * 0.8)
			end
		end
		task.wait(0.2 + math.random() * 0.1)
	end
end

return Bots
