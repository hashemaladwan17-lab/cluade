--!strict
-- Turns client requests into damage. The client says "I shot from here and hit that soldier there";
-- every part of that is checked against what the server knows before anyone loses health.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.War.Config)
local Rules = require(ReplicatedStorage.War.Rules)
local Net = require(script.Parent.Net)
local Progress = require(script.Parent.Progress)
local Soldiers = require(script.Parent.Soldiers)

type Soldier = Soldiers.Soldier

local Combat = {}

local effects = Instance.new("Folder")
effects.Name = "Projectiles"
effects.Parent = workspace

local mapOnly = RaycastParams.new()
mapOnly.FilterType = Enum.RaycastFilterType.Include
function Combat.setMap(map: Model)
	mapOnly.FilterDescendantsInstances = { map }
end

-- Nothing but air between two points?
function Combat.clear(from: Vector3, to: Vector3): boolean
	local hit = workspace:Raycast(from, to - from, mapOnly)
	return hit == nil or (hit.Position - to).Magnitude < 1.5
end

function Combat.explode(pos: Vector3, radius: number, damage: number, by: Soldier, kind: string)
	Net.Fx:FireAllClients("Boom", { At = pos, Radius = radius })
	for _, s in table.clone(Soldiers.All) do
		if s.Alive and s.Root and s.Team ~= by.Team then
			local amount = Rules.blast(damage, radius, (s.Root.Position - pos).Magnitude)
			if amount > 0 then
				if not Combat.clear(pos + Vector3.new(0, 1, 0), s.Root.Position) then
					amount *= 0.3
				end
				Soldiers.hurt(s, by, amount, kind, false)
			end
		end
	end
	local map = workspace:FindFirstChild("Map")
	if map then
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { map }
		for _, p in workspace:GetPartBoundsInRadius(pos, radius * 0.6, params) do
			if p.Name == "Breakable" then
				p:Destroy() -- cover is destructible; the next battle clones a fresh map
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Guns
----------------------------------------------------------------------------------------------------
local function heldGun(s: Soldier, slot: unknown): string?
	if slot == "Primary" then
		return s.Primary
	elseif slot == "Sidekick" then
		return "Sidekick"
	end
	return nil
end

local function finishReload(s: Soldier, id: string)
	local at = s.ReloadAt[id]
	if at and os.clock() >= at then
		s.ReloadAt[id] = nil
		s.Ammo[id] = Config.Weapons[id].Mag
	end
end

local function fire(s: Soldier, slot: unknown, origin: unknown, ends: unknown, hits: unknown)
	local id = heldGun(s, slot)
	if not (id and s.Head and Rules.finite(origin) and type(ends) == "table" and type(hits) == "table") then
		return
	end
	local w = Config.Weapons[id]
	finishReload(s, id)
	if s.Ammo[id] <= 0 then
		return
	end
	local now = os.clock()
	local ok
	ok, s.Tokens.N = Rules.spend(s.Tokens.N, now - s.Tokens.T, w.Rpm / 60 * 1.1, math.max(2, w.Rpm / 60 * 0.35), 1)
	s.Tokens.T = now
	if not ok then
		return
	end
	s.Ammo[id] -= 1
	s.ReloadAt[id] = nil
	s.Safe = false
	local from = origin :: Vector3
	if (from - (s.Head :: BasePart).Position).Magnitude > 9 then
		return
	end
	if s.Player then
		Progress.funnel(s.Player, 2, "FirstShot")
	end
	local first = (ends :: { unknown })[1]
	if Rules.finite(first) then
		Net.others(s.Player, Net.Shot, s.Model, first, id)
	end
	for i = 1, w.Pellets do
		local hit = (hits :: { any })[i]
		if type(hit) ~= "table" then
			continue -- that pellet missed
		end
		local victim = typeof(hit.Model) == "Instance" and Soldiers.ByModel[hit.Model]
		if victim and victim.Root and Rules.finite(hit.At) then
			local at = hit.At :: Vector3
			local distance = (at - from).Magnitude
			-- 13 studs = a sprinting target seen ~half a second late, plus body size
			if (at - victim.Root.Position).Magnitude <= 13 and distance <= w.MaxRange and Combat.clear(from, at) then
				local head = hit.Head == true
				Soldiers.hurt(victim, s, Rules.damage(w, distance, head), id, head)
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Abilities, unlocked by battle rank
----------------------------------------------------------------------------------------------------
local abilities: { [string]: (Soldier, Vector3) -> boolean } = {}

local function aimDir(s: Soldier, target: Vector3): Vector3
	local d = target - (s.Head :: BasePart).Position
	return if d.Magnitude > 0.1 then d.Unit else (s.Head :: BasePart).CFrame.LookVector
end

function abilities.Grenade(s, target)
	local a = Config.Abilities.Grenade
	local dir = aimDir(s, target)
	local g = Instance.new("Part")
	g.Name = "Grenade"
	g.Shape = Enum.PartType.Ball
	g.Size = Vector3.new(1.1, 1.1, 1.1)
	g.Color = Color3.fromRGB(66, 92, 52)
	g.CanQuery = false
	g.CustomPhysicalProperties = PhysicalProperties.new(2, 0.6, 0.35)
	g.CFrame = CFrame.new((s.Head :: BasePart).Position + dir * 2)
	local trail0, trail1 = Instance.new("Attachment"), Instance.new("Attachment")
	trail0.Position, trail1.Position = Vector3.new(0, 0.3, 0), Vector3.new(0, -0.3, 0)
	trail0.Parent, trail1.Parent = g, g
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = trail0, trail1
	trail.Color = ColorSequence.new(Config.Teams[s.Team].Color)
	trail.Lifetime = 0.35
	trail.Parent = g
	g.Parent = effects
	g:SetNetworkOwner(nil)
	g.AssemblyLinearVelocity = dir * 85 + Vector3.new(0, 24, 0)
	task.delay(a.Fuse, function()
		if g.Parent then
			local pos = g.Position
			g:Destroy()
			Combat.explode(pos, a.Radius, a.Damage, s, "Grenade")
		end
	end)
	return true
end

function abilities.Rocket(s, target)
	local a = Config.Abilities.Rocket
	local dir = aimDir(s, target)
	local pos = (s.Head :: BasePart).Position + dir * 2
	local rocket = Instance.new("Part")
	rocket.Name = "Rocket"
	rocket.Size = Vector3.new(0.6, 0.6, 2.2)
	rocket.Color = Color3.fromRGB(70, 74, 80)
	rocket.Anchored, rocket.CanCollide, rocket.CanQuery, rocket.CanTouch = true, false, false, false
	rocket.CFrame = CFrame.lookAt(pos, pos + dir)
	local fireFx = Instance.new("Fire")
	fireFx.Size, fireFx.Heat = 4, 0
	fireFx.Parent = rocket
	rocket.Parent = effects
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { s.Model :: Instance, effects }
	local flown = 0
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt)
		local step = dir * a.Speed * dt
		local hit = workspace:Raycast(pos, step, params)
		flown += step.Magnitude
		if hit or flown > 500 then
			conn:Disconnect()
			rocket:Destroy()
			if hit then
				Combat.explode(hit.Position + hit.Normal * 0.5, a.Radius, a.Damage, s, "Rocket")
			end
			return
		end
		pos += step
		rocket.CFrame = CFrame.lookAt(pos, pos + dir)
	end)
	return true
end

function abilities.Radar(s)
	for _, mate in Soldiers.All do
		if mate.Player and mate.Team == s.Team then
			Net.Fx:FireClient(mate.Player, "Radar", { By = s.Name, Seconds = Config.Abilities.Radar.Duration })
		end
	end
	return true
end

function abilities.Airstrike(s, target)
	local a = Config.Abilities.Airstrike
	local root = s.Root :: BasePart
	if (target - root.Position).Magnitude > a.MaxRange then
		return false
	end
	local ground = workspace:Raycast(target + Vector3.new(0, 120, 0), Vector3.new(0, -260, 0), mapOnly)
	local centre = if ground then ground.Position else target
	local flat = (centre - root.Position) * Vector3.new(1, 0, 1)
	local along = if flat.Magnitude > 1 then flat.Unit else Vector3.xAxis
	Net.Fx:FireAllClients("Strike", { At = centre, Along = along, Team = s.Team, By = s.Name, Delay = a.Delay })
	task.delay(a.Delay, function()
		for i = 1, a.Bombs do
			if not Soldiers.Live then
				return
			end
			local jitter = Vector3.new(math.random(-6, 6), 0, math.random(-6, 6))
			local p = centre + along * (i - (a.Bombs + 1) / 2) * 9 + jitter
			local down = workspace:Raycast(p + Vector3.new(0, 120, 0), Vector3.new(0, -260, 0), mapOnly)
			Combat.explode(if down then down.Position else p, a.Radius, a.Damage, s, "Airstrike")
			task.wait(0.22)
		end
	end)
	return true
end

local function useAbility(s: Soldier, name: unknown, target: unknown)
	local fn = type(name) == "string" and abilities[name]
	if not fn or not Rules.finite(target) or s.Rank < Config.RankIndex[name :: string] then
		return
	end
	local now = os.clock()
	if now < (s.Ready[name :: string] or 0) then
		return
	end
	if fn(s, target :: Vector3) then
		s.Safe = false
		local cooldown = Config.Abilities[name :: string].Cooldown
		s.Ready[name :: string] = now + cooldown - 0.25 -- the client's timer starts a moment earlier
		if s.Player then
			Net.Fx:FireClient(s.Player, "Cooldown", { Name = name, Seconds = cooldown })
		end
	end
end

----------------------------------------------------------------------------------------------------
Net.Combat.OnServerEvent:Connect(function(player: Player, verb: unknown, a: unknown, b: unknown, c: unknown, d: unknown)
	local s = Soldiers.ByPlayer[player]
	if not (s and s.Alive and s.Root and s.Head and Soldiers.Live) then
		return
	end
	if verb == "Fire" then
		fire(s, a, b, c, d)
	elseif verb == "Reload" then
		local id = heldGun(s, a)
		if id and not s.ReloadAt[id] then
			local time = Config.Weapons[id].Reload * (if s.Rank >= Config.RankIndex.FastReload then 0.7 else 1)
			s.ReloadAt[id] = os.clock() + time * 0.9
		end
	elseif verb == "Swap" then
		local id = if a == "Rocket" and s.Rank >= Config.RankIndex.Rocket then "Thumper" else heldGun(s, a)
		local held = s.Model and s.Model:GetAttribute("Weapon")
		if id and id ~= held and os.clock() >= (s.Ready.Swap or 0) then
			s.Ready.Swap = os.clock() + 0.1
			Soldiers.equip(s, id)
		end
	elseif verb == "Ability" then
		useAbility(s, a, b)
	end
end)

return Combat
