--!strict
-- Bots fill empty places in both squads. They move by path toward the contested sector and fight from behind something
-- solid there, take cover when fire finds them on the way, and keep shooting at where an enemy went out of sight. They
-- need time to notice you, aim worse at range, on the move and under fire, and shoot in bursts.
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
-- A place to fight from. How: see Bots.cover, or "Prone" in the open. Ahead: outside the sector, toward its enemies. By: who has it. Shut: there
-- was no way to it, don't try again before then. Far: see overlooks.
type Hide = { At: Vector3, How: string, Sector: number, Ahead: boolean, Far: boolean?, By: Unit?, Shut: number }

-- every sector being fought over: who holds it, and whether his enemies are on it
type Goal = { Sector: number, At: Vector3, Owner: string, Hot: boolean }
local Bots = {
	goals = {} :: { Goal },
	ahead = { Red = Vector3.new(1000, 0, 0), Blue = Vector3.new(-1000, 0, 0) } :: { [string]: Vector3 }, -- where each army's enemies come from
}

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

-- How he fights from a spot with something solid close in front of him, as wide as he is: "Crouch" or "Stand" over it, or
-- leaning out to the "Left" or "Right" of it. nil where there is nothing, or nothing he can see past.
local bodies = OverlapParams.new()
bodies.FilterDescendantsInstances, bodies.MaxParts, bodies.RespectCanCollide = { workspace:WaitForChild("Soldiers") }, 1, true
function Bots.cover(spot: Vector3, enemy: Vector3, room: number?): string?
	local way = (enemy - spot).Unit
	local right = Vector3.new(-way.Z, 0, way.X).Unit
	local function open(side: number, up: number, reach: number): boolean
		return workspace:Raycast(spot + right * side + Vector3.new(0, up, 0), way * reach, Combat.Cover) == nil
	end
	local l, r, how = open(-0.7, 2, 6.5), open(0.7, 2, 6.5), nil :: string?
	if not (l or r) then
		how = if open(0, 4, 30) then "Crouch" elseif open(0, 5.3, 30) then "Stand" else nil
	end
	for side = -1, if how or l and r then -2 else 1, 2 do -- his chest behind the corner, his head past it
		if not (if side < 0 then r else l) and not open(side * 0.2, 2, 6.5) and not open(side * 0.2, 4.6, 6.5) and open(side * 1.2, 5, 30) and open(side * 1.2, 3.5, 30) then
			how = if side < 0 then "Left" else "Right"
		end
	end
	return if how and #workspace:GetPartBoundsInRadius(spot + Vector3.new(0, 3, 0), room or 1.1, bodies) == 0 then how else nil -- and there is room for him
end

-- The nearest cover a few steps away with nothing in between, where nobody else is.
function Bots.shelter(from: Vector3, enemy: Vector3, unit: Unit?): (Vector3?, string?)
	local turn = math.random() * math.pi * 2
	for i = 1, 24 do
		local a, r = turn + i * 2.4, 3 + i * 0.6
		local hit = Combat.land(from + Vector3.new(math.cos(a) * r, 3, math.sin(a) * r), 12)
		if hit and hit.Normal.Y > 0.7 and Combat.clear(from, hit.Position + Vector3.new(0, 2.6, 0)) then
			local how = Bots.cover(hit.Position, enemy)
			for _, u in if how then Soldiers.Units else {} do
				if u ~= unit and u.Alive and (u.Root.Position - hit.Position).Magnitude < 5 then
					how = nil
				end
			end
			if how then
				return hit.Position, how
			end
		end
	end
	return nil, nil
end

-- What he would stand on there: the ground, or the lowest floor under a roof. nil on roofs, in walls and on slopes.
local function footing(at: Vector3): Vector3?
	local hit, found = Combat.land(at + Vector3.new(0, 80, 0), 160), nil :: RaycastResult?
	if hit and hit.Instance == workspace.Terrain then
		found = hit
	end
	while hit and hit.Instance ~= workspace.Terrain do
		local floor = Combat.land(hit.Position - Vector3.new(0, 1, 0), 40)
		if floor and hit.Position.Y - floor.Position.Y > 7 then
			found = floor
		end
		hit = floor
	end
	return if found and found.Normal.Y > 0.7 and #workspace:GetPartBoundsInRadius(found.Position + Vector3.new(0, 3, 0), 1.1, bodies) == 0 then found.Position else nil
end

-- Every place to fight from in a sector, by sector, owner and army: in the sector itself, and for those who hold it also
-- where its enemies come from. Looked for once, every 1.5 studs, over some seconds.
local hides: { [string]: { [boolean]: { Hide } } } = {} -- [true]: those ahead
local overlooks: { [string]: { Hide } } = {} -- behind a sector, 45 to 95 metres off, for marksmen: with a view of it
function Bots.scout(goal: Goal)
	for team, foe in Bots.ahead do
		local key = goal.Sector .. goal.Owner .. team
		if hides[key] then
			continue
		end
		local lists: { [boolean]: { Hide } } = { [true] = {}, [false] = {} }
		hides[key] = lists
		task.spawn(function()
			task.wait(3) -- the defences change hands first
			local inner, looked = Config.Match.CaptureRadius - 4, 0
			local outer = if team == goal.Owner then 100 else inner
			local out = ((foe - goal.At) * Vector3.new(1, 0, 1)).Unit
			for x = -outer, outer, 1.5 do
				for z = -outer, outer, 1.5 do
					local off = Vector3.new(x, 0, z)
					local far = off.Magnitude
					if far < inner or far < outer and off:Dot(out) > far * 0.5 then
						looked += 1
						if looked % 100 == 0 then
							task.wait()
						end
						local at = footing(goal.At + off)
						local how = if at then Bots.cover(at, foe, 2.2) else nil -- paths keep 2 studs away from walls
						if at and how then
							table.insert(lists[far >= inner], { At = at, How = how, Sector = goal.Sector, Ahead = far >= inner, By = nil, Shut = 0 })
						end
					end
				end
			end
			local seen: { Vector3 } = {} -- men standing about the sector
			for i = 0, 8 do
				local at = footing(goal.At + CFrame.Angles(0, i * 2.4, 0) * Vector3.new(0, 0, 12 * math.sqrt(i)))
				if at then
					table.insert(seen, at + Vector3.new(0, 4, 0))
				end
			end
			local list: { Hide } = {}
			for i = 1, 1500 do
				if i % 20 == 0 then
					task.wait()
				end
				local off = CFrame.Angles(0, (math.random() - 0.5) * 2, 0) * -out * (160 + math.random() * 180)
				local at = if math.abs(goal.At.X + off.X) < Config.World.HalfX - 20 and math.abs(goal.At.Z + off.Z) < Config.World.HalfZ - 20 then footing(goal.At + off) else nil
				local how = if at then Bots.cover(at, goal.At, 2.2) or "Prone" else nil -- lying in the open he is hard to see that far off
				if at and how then
					local eye, n = at + Vector3.new(0, if how == "Prone" then 0.8 elseif how == "Crouch" then 4 else 5.3, 0), 0
					for _, p in seen do
						n += if workspace:Raycast(eye, p - eye, Combat.Cover) then 0 else 1
					end
					if n >= 3 then
						table.insert(list, { At = at, How = how, Sector = goal.Sector, Ahead = true, Far = true, By = nil, Shut = 0 })
					end
				end
			end
			overlooks[key] = list
		end)
	end
end

-- Somewhere to fight from where he is needed, with cover if there is any.
function Bots.spot(unit: Unit, enemy: Vector3): (Vector3?, string?, Hide?)
	local told, pos = Squads.order(unit), unit.Root.Position
	local middle: Vector3, least, more
	if told then
		middle, least, more = told.At, 4, if told.Hold then 8 elseif told.Who then 12 else 16
	else
		local goal: Goal?, goalAt = nil, math.huge
		for _, g in Bots.goals do -- the nearest work: a point to take or save, now and then one to guard
			local score = (g.At - pos).Magnitude + math.random() * 300 + (if g.Owner == unit.Team and not g.Hot then 450 else 0)
			if score < goalAt then
				goal, goalAt = g, score
			end
		end
		if not goal then
			return nil, nil, nil
		end
		local ahead = goal.Owner == unit.Team and not goal.Hot and math.random() < 0.6 -- most of those who hold it wait for the enemy in front of it
		local key = goal.Sector .. goal.Owner .. unit.Team
		local lists, far = hides[key], overlooks[key]
		local list: { Hide } = if far and #far > 0 and (unit.Fighter == "Sniper" or unit.Fighter == "Dmr" and math.random() < 0.5) then far elseif lists then lists[ahead and #lists[true] > 0] else {}
		for _ = 1, if #list > 0 then 4 else 0 do
			local best: Hide?, bestAt = nil, math.huge
			for _ = 1, 8 do
				local h = list[math.random(#list)]
				local d = (h.At - pos).Magnitude + math.random() * 60
				if d < bestAt and os.clock() > h.Shut and (h.By == nil or h.By == unit or not h.By.Alive) then
					best, bestAt = h, d
				end
			end
			local how = if not best then nil elseif best.How == "Prone" then best.How else Bots.cover(best.At, if best.Far then goal.At else enemy) -- it may be gone by now, or the enemy is somewhere else
			if best and how then
				return best.At, how, best
			end
		end
		middle, least, more = goal.At, 8, Config.Match.CaptureRadius - 12
	end
	local spare: Vector3? = nil
	for _ = 1, 9 do
		local a, r = math.random() * math.pi * 2, least + math.random() * more
		local at = footing(middle + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
		if at then
			local how = Bots.cover(at, enemy)
			if how then
				return at, how, nil
			end
			spare = spare or at
		end
	end
	return spare or (if told then told.At else nil), nil, nil
end

-- When the next bot of each army may throw a grenade, so that they don't all do it at once.
local nextLob: { [string]: number } = {}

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
	local mine: Hide?, how: string?, lean, glance = nil, nil, 0, 0 -- the place it fights from, how, to which side it leans out there, and when it looks round next
	local since = 0 -- when it got there
	local lost, ducked, duckAt = false, false, 0 -- whether there was no way to the last spot, whether it is only taking cover on its way, and when it may again
	local last: Vector3?, lastAt, still = nil, -100, 0 -- where it last saw an enemy, when, and until when it shoots at that place
	local watch = false -- its eyes are on such a place, not on its way
	local hidden: any = nil -- the fallen soldier it has thrown smoke for
	local scared = 0 -- when it runs from a grenade it has just seen

	local function take(place: Hide?)
		if mine and mine.By == unit then
			mine.By = nil
		end
		mine = place
		if place then
			place.By = unit
		end
	end
	local function enemy(): Vector3
		return if last and os.clock() - lastAt < 20 then last else Bots.ahead[unit.Team]
	end

	local function face(dir: Vector3)
		local flat = Vector3.new(dir.X, 0, dir.Z)
		if flat.Magnitude > 0.05 then
			turn.CFrame = CFrame.lookAlong(Vector3.zero, flat.Unit) * anchor.CFrame.Rotation
		end
	end

	local function lob(place: Vector3) -- a grenade, when that is neither too near nor too far
		local eye = unit.Head.Position
		local d = (place - eye).Magnitude
		local off = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * d * 0.15
		local throw = if d > 40 and unit.Frags > 0 and os.clock() > (nextLob[unit.Team] or 0) then Rules.lob(eye, place + off, Config.Gravity, 68) else nil
		if throw and Combat.clear(eye, eye + throw.Unit * 14) then
			nextLob[unit.Team] = os.clock() + 8 + math.random() * 8
			Combat.throwFrag(unit, eye + throw.Unit * 2, throw)
		end
	end

	-- legs
	task.spawn(function()
		while unit.Alive do
			local pos = unit.Root.Position
			local bang = Combat.grenade(unit)
			scared = if not bang then 0 elseif scared == 0 then os.clock() + 0.3 + math.random() * 0.6 else scared
			if bang and os.clock() > scared then -- everybody runs from it, and who can't throws himself down
				local from = ((pos - bang) * Vector3.new(1, 0, 1)).Unit
				local away: Vector3? = nil
				for i = 0, if from == from then 6 else -1 do -- straight away from it, or as nearly as he can
					local way = CFrame.Angles(0, math.ceil(i / 2) * (if i % 2 == 0 then 0.5 else -0.5), 0) * from
					if Combat.clear(pos, pos + way * 14) then
						away = way
						break
					end
				end
				Soldiers.pose(unit, if away then "Stand" else "Prone", 0)
				unit.Humanoid.WalkSpeed = Config.Move.Run * 0.9
				unit.Humanoid:Move(away or Vector3.zero)
				goal, holdUntil, lean = nil, os.clock() + 0.5, 0
				take(nil)
				task.wait(0.12)
				continue
			end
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
			if job and hidden ~= job.For and unit.Setup.Gadget == "Smoke" and unit.Gadget > 0 and not job.For.Alive then
				local eye = unit.Head.Position
				local throw = Rules.lob(eye, job.At + (enemy() - job.At).Unit * 12, Config.Gravity, 70)
				if throw and Combat.clear(eye, eye + throw.Unit * 14) then -- a medic works behind smoke
					hidden = job.For
					unit.Gadget -= 1
					Combat.throwSmoke(eye + throw.Unit * 1.5, throw)
				end
			end
			if target and how and not goal and os.clock() - since < (if ducked then 8 else 20) then -- nobody leaves good cover in the middle of a fight
				holdUntil = math.max(holdUntil, os.clock() + 1)
			end
			if (moved or not goal) and os.clock() > math.max(holdUntil, nextRoute) then
				nextRoute, moved, ducked = os.clock() + 0.1, false, false
				post, done = nil, 0
				local told = Squads.order(unit)
				if not (job or told) then
					post, place = Posts.job(unit, Squads.post(unit))
				end
				local spot: Vector3?, hide: Hide? = nil, nil
				if job or post then
					spot, how = if job then job.At else place.Position, nil
				else
					spot, how, hide = Bots.spot(unit, enemy())
				end
				take(hide)
				if spot then
					local ok = pcall(path.ComputeAsync, path, pos, spot)
					if ok and path.Status == Enum.PathStatus.Success then
						points, at, goal, lost = path:GetWaypoints(), 2, spot, false
						-- with enemies about he goes from cover to cover, 20 to 40 studs at a run each time
						for i = if os.clock() - lastAt < 12 and not (job or post or told and told.Who) then math.min(#points - 2, 5) else 0, 3, -1 do
							local near, kind = Bots.shelter(points[i].Position + Vector3.new(0, 4, 0), enemy(), unit)
							if near then
								points = table.move(points, 1, i, 1, {})
								points[i + 1] = PathWaypoint.new(near, Enum.PathWaypointAction.Walk)
								goal, how, ducked, holdUntil, duckAt = near, kind, true, os.clock() + 5, os.clock() + 10
								take(nil)
								break
							end
						end
					elseif not (lost or job or post) then
						lost = true -- try another
						if hide then
							hide.Shut = os.clock() + 120
						end
					else
						lost = false
						-- no path (a ditch, a blocked door): walk straight for a moment, then try again
						points, at, goal = { PathWaypoint.new(pos:Lerp(spot, math.min(1, 25 / math.max(1, (spot - pos).Magnitude))), Enum.PathWaypointAction.Walk) }, 1, spot
					end
				end
			end
			local pressed = Combat.pressed(unit)
			local busy = os.clock() < unit.BusyUntil -- changing magazines
			if goal and not (job or post) and os.clock() > duckAt and (target or pressed > 0.35 or busy and os.clock() - lastAt < 8) then
				duckAt = os.clock() + 2
				local told = Squads.order(unit)
				local near, kind = nil :: Vector3?, nil :: string?
				if not (told and told.Who) then -- one he follows he stays with
					near, kind = Bots.shelter(pos, enemy(), unit)
				end
				if near then
					points, at, goal, how, ducked = { PathWaypoint.new(near, Enum.PathWaypointAction.Walk) }, 1, near, kind, true
					holdUntil, duckAt = os.clock() + 4, os.clock() + 10 + math.random() * 6 -- time to get there, and time to get on
					take(nil)
				elseif pressed > 0.7 then -- nothing to hide behind: into the grass
					goal, holdUntil, duckAt, lean, glance = nil, os.clock() + 2 + math.random() * 1.5, os.clock() + 8 + math.random() * 4, 0, 0
					unit.Humanoid:Move(Vector3.zero)
				end
			end
			local point = goal and points[at]
			pinned = not point and lean == 0 and (pressed > 0.6 or pinned and pressed > 0)
			Soldiers.pose(unit, if point then "Stand" elseif pinned then "Prone" elseif busy then "Crouch" else rest, if point or busy or pressed > 0.5 then 0 else lean)
			if not (point or target or watch) and done == 0 and os.clock() > glance then
				glance = os.clock() + 2 + math.random() * 3
				face(CFrame.Angles(0, (math.random() - 0.5) * (if lean == 0 then 1.4 else 0.4), 0) * (enemy() - pos))
			end
			if point then
				local to = (point.Position - pos) * Vector3.new(1, 0, 1)
				local final = how and not points[at + 1] -- right behind the wall, not somewhere near it
				if to.Magnitude < (if final then (if stuckFor > 0.5 then 3 else 0.6) else 3.2) then
					at += 1
					if not points[at] then
						local told, m = Squads.order(unit), mine
						goal, holdUntil = nil, os.clock() + (if job then 0 elseif told and told.Who then 1.5 elseif ducked then 4 elseif m and m.Far then 25 elseif told and told.Hold or m and m.Ahead then 12 else 3) + math.random() * (if told and told.Who or job then 1 elseif ducked then 5 else 8)
						unit.Humanoid:Move(Vector3.zero)
						rest = if how == "Prone" then how elseif how == "Crouch" or not how and math.random() < 0.6 then "Crouch" else "Stand"
						since, lean, glance = os.clock(), if how == "Left" then -1 elseif how == "Right" then 1 else 0, 0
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
					unit.Humanoid.WalkSpeed = if final and to.Magnitude < 5 then math.max(4, to.Magnitude * 3) elseif target and not ducked then Config.Move.Walk * 0.75 else Config.Move.Run * 0.82
					unit.Humanoid:Move(to.Unit)
					if point.Action == Enum.PathWaypointAction.Jump then
						unit.Humanoid.Jump = true
					end
					if not (target or watch) then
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
				local m = mine
				local sector = if m then m.Sector else nil
				for _, g in if told then {} else Bots.goals do
					far = if g.Sector == sector then 0 else math.min(far, (going - g.At).Magnitude)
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
		if slot.Mag == 0 or not target and slot.Mag < w.Mag * 0.4 and os.clock() > still then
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
			if target and not seen and target.Alive then -- he is still there somewhere
				still = os.clock() + 2 + math.random() * 4
			end
			target, noticed = seen, os.clock()
		end
		if target then
			local eye = unit.Head.Position
			local torso = target.Model:FindFirstChild("UpperTorso") :: BasePart
			local aim = torso.Position - eye
			local d = aim.Magnitude
			last, lastAt, watch = torso.Position, os.clock(), false
			face(aim)
			unit.Model:SetAttribute("Pitch", math.asin(math.clamp(aim.Y / d, -1, 1)))
			local pressed = Combat.pressed(unit)
			local react = 0.45 + d / 500 + skill * 0.3 + pressed * 0.4
			if os.clock() - noticed > react then
				if target.Root.AssemblyLinearVelocity.Magnitude < 4 and math.random() < 0.05 then
					lob(torso.Position)
				end
				local burst = if w.Auto then math.random(2, if d < 90 then 6 else 3) else 1
				for shot = 1, burst do
					if not (unit.Alive and target.Alive) then
						break
					end
					local settle = math.max(0.45, 1.5 - (os.clock() - noticed) * 0.25)
					local moving = 1 + target.Root.AssemblyLinearVelocity.Magnitude / 22 + unit.Root.AssemblyLinearVelocity.Magnitude / 30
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
			local there = if nest then nest.Position elseif Combat.Live and os.clock() < still then last else nil
			local aim = if there then there - unit.Head.Position else Vector3.zAxis
			unit.Model:SetAttribute("Pitch", math.asin(aim.Unit.Y))
			watch = there ~= nil
			if there then -- a machine gun has them pinned, or an enemy went into hiding there: keep him busy
				face(aim)
				if not nest and math.random() < 0.15 then
					lob(there)
				end
				if nest or w.Auto and not workspace:Raycast(unit.Head.Position, aim.Unit * math.min(12, aim.Magnitude), Combat.Cover) then
					for _ = 1, if w.Auto then math.random(2, if w.Mag >= 60 then 8 else 4) else 1 do
						local err = math.rad((if nest then 1.3 else 1.8) * skill * (1 + Combat.pressed(unit)))
						Combat.botFire(unit, (CFrame.lookAlong(Vector3.zero, aim.Unit) * CFrame.Angles((math.random() - 0.5) * 2 * err, (math.random() - 0.5) * 2 * err, 0)).LookVector)
						task.wait(60 / w.Rpm)
					end
				end
				task.wait(0.4 + math.random() * 0.8)
			end
		end
		task.wait(0.2 + math.random() * 0.1)
	end
end

return Bots
