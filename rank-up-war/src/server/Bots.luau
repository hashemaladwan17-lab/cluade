--!strict
-- Bot soldiers keep battles full while the game is small. They are always labelled BOT.
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)
local Rules = require(ReplicatedStorage.War.Rules)
local Combat = require(script.Parent.Combat)
local Net = require(script.Parent.Net)
local Soldiers = require(script.Parent.Soldiers)

type Soldier = Soldiers.Soldier

local Bots = {}

local NAMES = { "Ace", "Bolt", "Cobra", "Dozer", "Echo", "Flint", "Ghost", "Hawk", "Iron", "Jinx", "Kodiak", "Lucky", "Maverick", "Nova", "Onyx", "Piston", "Quake", "Rook", "Sarge", "Tango", "Viper", "Wolf" }
local GUNS = { "Ranger", "Ranger", "Buzz", "Breacher", "Hammer", "Scout" }
local SIGHT = 130
local nextName = math.random(#NAMES)

local ANIMS = { Run = "rbxassetid://507767714", Idle = "rbxassetid://507766388", Hold = "rbxassetid://507768375" } :: { [string]: string }

local function animate(s: Soldier): (moving: boolean) -> ()
	local animator = (s.Hum :: Humanoid):FindFirstChildOfClass("Animator") or Instance.new("Animator", s.Hum)
	local tracks: { [string]: AnimationTrack } = {}
	for name, id in ANIMS do
		local a = Instance.new("Animation")
		a.AnimationId = id
		local ok, track = pcall(function()
			return (animator :: Animator):LoadAnimation(a)
		end)
		if ok then
			track.Looped = true
			track.Priority = if name == "Hold" then Enum.AnimationPriority.Action else Enum.AnimationPriority.Movement
			tracks[name] = track
		end
	end
	if tracks.Hold then
		tracks.Hold:Play()
	end
	local was: boolean? = nil
	return function(moving)
		if moving ~= was then
			was = moving
			local on, off = if moving then tracks.Run else tracks.Idle, if moving then tracks.Idle else tracks.Run
			if off then
				off:Stop(0.15)
			end
			if on then
				on:Play(0.15)
			end
		end
	end
end

local function nearestEnemy(s: Soldier): Soldier?
	local eye = (s.Head :: BasePart).Position
	local near: { { S: Soldier, D: number } } = {}
	for _, other in Soldiers.All do
		if other.Alive and other.Team ~= s.Team and other.Root and not Soldiers.isSafe(other) then
			local d = (other.Root.Position - eye).Magnitude
			if d < SIGHT then
				table.insert(near, { S = other, D = d })
			end
		end
	end
	table.sort(near, function(a: any, b: any)
		return a.D < b.D
	end)
	for i = 1, math.min(3, #near) do
		if Combat.clear(eye, (near[i].S.Root :: BasePart).Position) then
			return near[i].S
		end
	end
	return nil
end

-- Mostly the closest flag we don't hold; sometimes any flag, so they spread out.
local function pickGoal(s: Soldier): Vector3?
	local map = workspace:FindFirstChild("Map")
	local flags = map and map:FindFirstChild("Flags")
	local best, bestScore = nil, math.huge
	for _, f in if flags then flags:GetChildren() else {} do
		if f:IsA("BasePart") then
			local score = (f.Position - (s.Root :: BasePart).Position).Magnitude + math.random(0, 90)
			if Net.Battle:GetAttribute("Owner" .. f.Name) == s.Team then
				score += 130
			end
			if score < bestScore then
				best, bestScore = f.Position, score
			end
		end
	end
	if best then
		local a, r = math.random() * math.pi * 2, math.random(3, 14)
		return best + Vector3.new(math.cos(a) * r, 2, math.sin(a) * r)
	end
	return nil
end

local function life(s: Soldier)
	local hum, root, head = s.Hum :: Humanoid, s.Root :: BasePart, s.Head :: BasePart
	local gun = Config.Weapons[s.Primary]
	local move = animate(s)
	local path = PathfindingService:CreatePath({ AgentRadius = 2.4, AgentHeight = 5.5, AgentCanJump = true, WaypointSpacing = 6 })
	local points: { PathWaypoint } = {}
	local at = 1
	local goalAt, lookAt, shootAt = 0, 0, os.clock() + 1
	local burst = 0
	local target: Soldier? = nil
	local seenSince = 0
	local lastPos, stuckAt = root.Position, os.clock()
	hum.WalkSpeed = Config.Move.Walk * gun.Speed + math.random(-1, 2)

	while s.Alive and s.Root == root and not s.Removed do
		local now = os.clock()
		if not Soldiers.Live then
			hum:MoveTo(root.Position)
			move(false)
			task.wait(0.3)
			continue
		end

		if now >= lookAt then
			lookAt = now + 0.3 + math.random() * 0.2
			local seen = nearestEnemy(s)
			if seen ~= target then
				target, seenSince = seen, now
			end
		end

		-- walk
		if now >= goalAt or at > #points then
			goalAt = now + math.random(6, 11)
			local goal = pickGoal(s)
			if goal then
				local ok = pcall(function()
					path:ComputeAsync(root.Position, goal)
				end)
				if ok and path.Status == Enum.PathStatus.Success then
					points, at = path:GetWaypoints(), 2
				else
					points, at = {}, 1
					hum:MoveTo(goal)
					goalAt = now + 2
				end
			end
		end
		local point = points[at]
		if point then
			local flat = (point.Position - root.Position) * Vector3.new(1, 0, 1)
			if flat.Magnitude < 3.5 then
				at += 1
				point = points[at]
			end
			if point then
				hum:MoveTo(point.Position)
				if point.Action == Enum.PathWaypointAction.Jump then
					hum.Jump = true
				end
			end
		end
		if (root.Position - lastPos).Magnitude > 2 then
			lastPos, stuckAt = root.Position, now
		elseif now - stuckAt > 2 then
			hum.Jump = true
			goalAt, stuckAt = 0, now
		end
		move((root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > 2)

		-- shoot: short bursts, slow to react, worse at range, so people win most fair fights
		local foe = target
		if foe and foe.Alive and foe.Root then
			hum.AutoRotate = false
			local p = foe.Root.Position
			root.CFrame = CFrame.lookAt(root.Position, Vector3.new(p.X, root.Position.Y, p.Z))
			if now >= shootAt and now - seenSince > 0.55 and not Soldiers.isSafe(s) then
				if burst <= 0 then
					burst = if gun.Auto then math.random(3, 6) else 1
				end
				burst -= 1
				shootAt = now + (if burst > 0 then math.max(0.1, 60 / gun.Rpm) else 0.7 + math.random() * 0.9)
				local distance = (p - head.Position).Magnitude
				local chance = math.clamp(0.5 - distance / 300, 0.08, 0.45)
				if foe.Root.AssemblyLinearVelocity.Magnitude > 20 then
					chance *= 0.6 -- sprinting and sliding really do help
				end
				local hit = distance <= gun.MaxRange and math.random() < chance and Combat.clear(head.Position, p)
				local miss = Vector3.new(math.random(-30, 30), math.random(-15, 20), math.random(-30, 30)) / 10
				Net.others(nil, Net.Shot, s.Model, if hit then p else p + miss, s.Primary)
				if hit then
					local amount = Rules.damage(gun, distance, false) * math.max(1, gun.Pellets * 0.6)
					Soldiers.hurt(foe, s, amount * (if foe.Player then 0.65 else 1), s.Primary, false)
				end
			end
		else
			hum.AutoRotate = true
		end
		task.wait(0.1)
	end
end

local running: { [Soldier]: Model } = {}

local function count(team: string, humans: boolean): number
	local n = 0
	for _, s in Soldiers.All do
		if s.Team == team and (s.Player ~= nil) == humans then
			n += 1
		end
	end
	return n
end
Bots.count = count

-- Keep each side at TeamSize fighters. Call when people join, leave or switch.
function Bots.fill()
	for team in Config.Teams do
		local want = math.max(0, Config.Match.TeamSize - count(team, true))
		local have = count(team, false)
		for _ = have + 1, want do
			nextName = nextName % #NAMES + 1
			local s = Soldiers.new(nil, "BOT " .. NAMES[nextName], team)
			s.Primary = GUNS[math.random(#GUNS)]
			s.Skin = Config.SkinOrder[math.random(3)]
			if Soldiers.Live then
				task.spawn(Soldiers.spawn, s)
			end
		end
		for _ = want + 1, have do
			for _, s in Soldiers.All do
				if s.Team == team and not s.Player then
					Soldiers.remove(s)
					break
				end
			end
		end
	end
end

-- Give every freshly spawned bot body a brain.
task.spawn(function()
	while true do
		task.wait(0.25)
		for _, s in Soldiers.All do
			if not s.Player and s.Alive and s.Model and running[s] ~= s.Model then
				running[s] = s.Model
				task.spawn(life, s)
			end
		end
		for s in running do
			if s.Removed then
				running[s] = nil
			end
		end
	end
end)

return Bots
