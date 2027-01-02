--!strict
-- What headquarters does for the men at the front. The leader of a squad asks, and it sends an air strike, supplies by
-- parachute, a surveillance aircraft or a smoke screen; for an army that no player leads it decides for itself. It also
-- listens to the army's radar. WorldBuilder builds the radar stations, each player's machine turns their antennas.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.War.Config)
local Models = require(ReplicatedStorage.War.Models)
local Rules = require(ReplicatedStorage.War.Rules)
local Wing = require(ReplicatedStorage.War.Wing)
local Calendar = require(script.Parent.Calendar)
local Campaign = require(script.Parent.Campaign)
local Combat = require(script.Parent.Combat)
local Net = require(script.Parent.Net)
local Posts = require(script.Parent.Posts)
local Soldiers = require(script.Parent.Soldiers)
local Squads = require(script.Parent.Squads)
local Support = require(script.Parent.Support)
local Tanks = require(script.Parent.Tanks)

type Unit = Soldiers.Unit
type Tank = Tanks.Tank
type Order = { Team: string, At: Vector3, Look: Vector3, By: Unit? } -- Look: from him to the place, level. By: nobody, when headquarters decided

local V = Vector3.new
local FLAT = V(1, 0, 1)
local Command = {}
local battle = Net.Battle
local readyAt: { [string]: number } = {} -- by what and army

local function sign(team: string): number -- east or west, the way that army fights
	return if team == "Red" then 1 else -1
end
local function ground(x: number, z: number): Vector3?
	local hit = workspace:Raycast(V(x, 300, z), V(0, -500, 0), Combat.Cover)
	return if hit then hit.Position else nil
end

----------------------------------------------------------------------------------------------------
-- What it sends
----------------------------------------------------------------------------------------------------
-- An aircraft that is over the place when the time is up, and flies on until it is out of sight. each: asked on the way,
-- with how far past the place it is.
local function pass(o: Order, what: string, way: Vector3, each: (Tank, number) -> ())
	local q, s = Config.Requests[what], Config.Sorties
	local kind = q.Plane :: string
	local speed, high = s.Speed[kind], o.At.Y + s.High
	local far = math.min(speed * q.Delay, 1650)
	task.delay(q.Delay - far / speed, Tanks.send, o.Team, kind, o.Team .. what, CFrame.lookAlong(V(o.At.X, high, o.At.Z) - way * far, way), speed, function(tank: Tank): Wing.Ask?
		local at, v = tank.Body.Position, tank.Body.AssemblyLinearVelocity.Magnitude
		local past = (at - o.At):Dot(way)
		if past > s.Out then
			return nil
		end
		each(tank, past)
		local yaw, pitch = Wing.along(at, o.At, way, high)
		return { Yaw = yaw, Pitch = pitch, Gas = math.clamp((speed / tank.Spec.Speed) ^ 2 + (speed - v) * 0.05, 0, 1), Brake = false }
	end)
end

-- Which way the fighter runs in: across its army's way, and from over the valley, never from beyond its edge.
function Command.slant(team: string, at: Vector3): Vector3
	local a = Config.Strike.Slant
	return V(sign(team) * math.cos(a), 0, (if at.Z < 0 then -1 else 1) * math.sin(a))
end

local send: { [string]: (Order) -> () } = {}
function send.Strike(o)
	local c, b = Config.Strike, Config.Shells.Bomb
	local way, left = Command.slant(o.Team, o.At), c.Bombs
	pass(o, "Strike", way, function(tank)
		local v, by = tank.Body.AssemblyLinearVelocity, o.By or tank.Crew
		local lands = (Wing.falls(tank.Body.Position, v, o.At.Y) - o.At):Dot(way)
		if left > 0 and by and lands >= ((c.Bombs + 1) / 2 - left) * c.Apart then
			left -= 1
			Support.shoot(by, "Bomb", tank.Body.CFrame * V(if left % 2 == 0 then 4 else -4, -tank.Body.Size.Y / 2 - 2, 0), v.Unit, { Velocity = v.Magnitude, Drop = b.Drop, Range = b.Range, Radius = b.Radius, Damage = b.Damage, Size = b.Size }, { tank.Model })
		end
	end)
end

-- The crate under its parachute, and what it is good for once it stands.
local function parachute(o: Order, from: Vector3, speed: Vector3)
	local c, uses = Config.Crate, Config.Crate.Uses
	local model: Model
	model = Support.crate(from, math.random() * math.pi, function(player)
		local unit = Soldiers.forPlayer(player)
		if unit and unit.Alive and Support.Crates[model] and Support.resupply(player, false) then
			unit.Humanoid.Health = math.min(Config.Health.Max, unit.Humanoid.Health + c.Heal)
			if o.By and o.By.Team == unit.Team then
				Support.thanks(o.By.Player, unit)
			end
			uses -= 1
			if uses <= 0 then
				model:Destroy()
			end
		end
	end)
	local body = model.PrimaryPart :: BasePart
	local prompt, label = body:FindFirstChildOfClass("ProximityPrompt") :: ProximityPrompt, body:FindFirstChildOfClass("BillboardGui") :: BillboardGui
	prompt.Enabled, label.Enabled = false, false
	local chute = Soldiers.canopy(Config.Teams[o.Team].Cloth)
	chute:ScaleTo(1.5)
	chute:PivotTo(body.CFrame)
	chute.Parent = model
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			if p ~= body then
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1, w.Parent = body, p, p
				p.Massless = true
			end
			p.Anchored, p.CanCollide = false, false
		end
	end
	local hold, move, turn = Instance.new("Attachment"), Instance.new("LinearVelocity"), Instance.new("AlignOrientation")
	hold.Parent = body
	move.Attachment0, move.MaxForce, move.VectorVelocity, move.Parent = hold, math.huge, speed, body
	turn.Mode, turn.Attachment0, turn.RigidityEnabled, turn.CFrame, turn.Parent = Enum.OrientationAlignmentMode.OneAttachment, hold, true, body.CFrame.Rotation, body
	model.Parent = workspace:FindFirstChild("Supplies")
	body:SetNetworkOwner(nil)
	body.AssemblyLinearVelocity = speed
	local fall = math.max(speed.Y, -c.Sink)
	local half = body.Size.Y / 2
	while model.Parent and body.Position.Y - half - o.At.Y > 0.6 do
		local dt = RunService.Heartbeat:Wait()
		fall = math.max(fall - 60 * dt, -c.Sink)
		move.VectorVelocity = (o.At - body.Position) * FLAT * 1.5 + V(0, fall, 0) -- the air stops it where it is meant to come down
	end
	if not model.Parent then
		return
	end
	for _, thing in { hold, move, turn, chute } :: { Instance } do
		thing:Destroy()
	end
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide = true, true
		end
	end
	body.CFrame = CFrame.new(o.At + V(0, half, 0)) * body.CFrame.Rotation
	prompt.Enabled, label.Enabled = true, true
	Support.Crates[model] = o.At
	model.Destroying:Once(function()
		Support.Crates[model] = nil
	end)
	Posts.tell(o.Team, "The supplies are down. Get to them before the enemy does", true, "Supplies are down at the mark.", 1)
	task.delay(c.Lasts, model.Destroy, model)
end
function send.Drop(o)
	local way, out = V(sign(o.Team), 0, 0), false
	pass(o, "Drop", way, function(tank, past)
		local v = tank.Body.AssemblyLinearVelocity
		if not out and past > -v.Magnitude / 1.5 then
			out = true
			task.spawn(parachute, o, tank.Body.CFrame * V(0, -3, tank.Body.Size.Z / 2 + 4), v)
		end
	end)
end

function send.Uav(o)
	local w, s, way = Config.Watch, Config.Sorties, V(sign(o.Team), 0, 0)
	local speed, high = s.Speed.Uav, o.At.Y + s.High
	local from = V(o.At.X, high, o.At.Z) - way * (speed * Config.Requests.Uav.Delay)
	local since: number?, looked: number = nil, 0
	Tanks.send(o.Team, "Uav", o.Team .. "Uav", CFrame.lookAlong(from, way), speed, function(tank: Tank): Wing.Ask?
		local at, now = tank.Body.Position, os.clock()
		if not since and ((at - o.At) * FLAT).Magnitude < w.Radius * 1.4 then
			since = now
		end
		local yaw, pitch
		if since and now > since + w.Lasts then -- home
			yaw, pitch = Wing.to(at, from, 0.3)
			if (at - from).Magnitude < 250 then
				return nil
			end
		else
			yaw, pitch = Wing.round(at, o.At, w.Radius, high)
			local by = o.By or tank.Crew
			if since and by and now > looked + w.Every then
				looked = now
				Support.look(by, at - V(0, 4, 0), w.Sees, w.Spots)
			end
		end
		return { Yaw = yaw, Pitch = pitch, Gas = 1, Brake = false }
	end)
end

function send.Screen(o)
	local w, side = Config.Wall, V(-o.Look.Z, 0, o.Look.X)
	task.delay(Config.Requests.Screen.Delay, function()
		for i = 1, w.Shells do
			local p = o.At + side * (i - (w.Shells + 1) / 2) * w.Apart
			local floor = ground(p.X, p.Z)
			if floor and Combat.Live then
				Net.Fx:FireAllClients("Shell", floor)
				task.delay(1.3, function()
					Net.Fx:FireAllClients("Blast", { At = floor, Size = 0.35 })
					Combat.smoke(floor + V(0, w.Radius * 0.4, 0), w.Radius, w.Lasts)
				end)
			end
			task.wait(0.3)
		end
	end)
end

----------------------------------------------------------------------------------------------------
-- Who gets it
----------------------------------------------------------------------------------------------------
-- Why the army can't have that now; nil when it can.
local function refused(team: string, kind: string): string?
	local q, wait, cost = Config.Requests[kind], (readyAt[kind .. team] or 0) - os.clock(), Calendar.cost(kind)
	local name = q.Name:sub(1, 1) .. q.Name:sub(2):lower()
	if q.Plane and not Models.hasVehicle(team, q.Plane) then
		return "Your army has no aircraft for that"
	elseif wait > 0 then
		return ("%s: ready again in %d s"):format(name, math.ceil(wait))
	elseif q.Plane and Config.Weather[(battle:GetAttribute("Weather") or "Clear") :: string].Grounded then
		return name .. ": nothing flies in this weather"
	elseif Campaign.Stock[team] < cost then
		return ("%s takes %d supplies, your army has %d"):format(name, cost, Campaign.Stock[team] // 1)
	end
	return nil
end

-- Why not there; nil when it can go there. Yields nothing, changes nothing.
function Command.bad(team: string, kind: string, at: Vector3, from: Vector3?): string?
	local q, w = Config.Requests[kind], Config.World
	if math.abs(at.X) > w.HalfX - 20 or math.abs(at.Z) > w.HalfZ - 20 then
		return "That is outside the valley"
	elseif from and (at - from).Magnitude < q.Near then
		return ("Too close to you. %d metres at least"):format(q.Near * 0.28)
	elseif kind == "Strike" and Support.spared(at, team) then
		return "Not on the tents where they deploy"
	end
	return nil
end

local function begin(kind: string, o: Order)
	local q, every = Config.Requests[kind], Calendar.back(kind, Config.Requests[kind].Every)
	Campaign.Stock[o.Team] -= Calendar.cost(kind)
	readyAt[kind .. o.Team] = os.clock() + every
	battle:SetAttribute("Ready" .. kind .. o.Team, workspace:GetServerTimeNow() + every)
	Posts.tell(o.Team, q.Coming:format(q.Delay), true, q.Say, 2)
	send[kind](o)
end

local askedAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
function Command.request(player: Player, unit: Unit, kind: unknown, dir: unknown)
	if type(kind) ~= "string" or not Config.Requests[kind] or os.clock() < (askedAt[player] or 0) then
		return
	end
	askedAt[player] = os.clock() + 0.5
	local function no(text: string)
		Net.Fx:FireClient(player, "Toast", { Text = text })
	end
	if not Squads.leads(player) then
		return no("Headquarters only takes that from the leader of a squad")
	end
	local why = refused(unit.Team, kind)
	local hit = if why then nil else Support.aimed(unit, dir, Config.Artillery.Range)
	local at = hit and (ground(hit.Position.X, hit.Position.Z) or hit.Position) -- below what flies there, too
	if why or not at then
		return no(why or "Look at the ground where you want it")
	end
	why = Command.bad(unit.Team, kind, at, unit.Root.Position)
	if not why and kind == "Drop" then
		local open = Tanks.landing(at, V(22, 30, 22))
		at, why = open or at, if open then nil else "No open ground there for a parachute"
	end
	if why then
		return no(why)
	end
	local look = (at - unit.Root.Position) * FLAT
	begin(kind, { Team = unit.Team, At = at, Look = if look.Magnitude > 1 then look.Unit else V(sign(unit.Team), 0, 0), By = unit })
	Soldiers.sign(unit, "Point")
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("Side") == unit.Team then
			Net.Fx:FireClient(p, "Call", { Kind = kind, By = unit.Name, At = at, Squad = unit.Squad })
		end
	end
end

----------------------------------------------------------------------------------------------------
-- For an army without players: now and then, and only from what it can spare
----------------------------------------------------------------------------------------------------
local nextAt: { [string]: number } = { Red = os.clock() + 90, Blue = os.clock() + 90 }

-- Where enough of the enemy's men stand together in sight, and none of its own near them.
local function crowd(team: string): Vector3?
	local s, seen = Config.Staff, {}
	for _, u in Soldiers.Units do
		if u.Alive and u.Team ~= team and u.Seen and u.Seen.Until > os.clock() and u.Seen.By.Team == team and not u.Riding then
			table.insert(seen, u.Root.Position)
		end
	end
	local at = Rules.crowd(seen, s.Within, s.Crowd)
	if at then
		for _, u in Soldiers.Units do
			if u.Alive and u.Team == team and ((u.Root.Position - at) * FLAT).Magnitude < 90 then
				return nil
			end
		end
	end
	return at
end

local function decide(team: string)
	local s = Config.Staff
	if os.clock() < nextAt[team] or ((battle:GetAttribute("Players" .. team) or 0) :: number) > 0 then
		return
	end
	local function can(kind: string): boolean
		return refused(team, kind) == nil and Campaign.Stock[team] >= Calendar.cost(kind) + s.Keeps
	end
	local at, kind = nil :: Vector3?, "Strike"
	if can("Strike") then
		at = crowd(team)
	end
	if not at and can("Uav") then
		at, kind = Tanks.objective, "Uav"
	end
	if at then
		at = ground(at.X, at.Z) or at
		if not Command.bad(team, kind, at :: Vector3) then
			nextAt[team] = os.clock() + s.Gap
			begin(kind, { Team = team, At = at :: Vector3, Look = V(sign(team), 0, 0) })
		end
	end
end

----------------------------------------------------------------------------------------------------
-- The radar
----------------------------------------------------------------------------------------------------
type Station = { Team: string, At: Vector3, Panel: BasePart, Health: number, Mend: number, Charged: boolean, Colors: { [BasePart]: Color3 }, Smoke: { Instance } }
local stations: { [string]: Station } = {}
local warnedAt: { [string]: number } = {}

local function show(s: Station)
	local up = s.Health > 0
	Tanks.Radar[s.Team] = up
	battle:SetAttribute("Radar" .. s.Team, up)
	for _, e in s.Smoke do
		(e :: any).Enabled = not up
	end
	for p, color in s.Colors do
		p.Color = if up then color else color:Lerp(Color3.fromRGB(18, 16, 14), 0.78)
	end
end

local function repaired(s: Station, by: Unit?)
	s.Health = Config.Radar.Health
	show(s)
	Posts.tell(s.Team, (if by then by.Name .. " repaired" else "Engineers have repaired") .. " the radar. The flak guns see again", true, "The radar is working again.", 1)
	if by and by.Player then
		Posts.reward(by.Player, "RADAR REPAIRED")
	end
end

local function hurt(s: Station, amount: number, by: Unit)
	if s.Health <= 0 or by.Team == s.Team then
		return
	end
	s.Health -= amount
	if s.Health > 0 then
		return
	end
	s.Mend = os.clock() + Config.Radar.Mend
	show(s)
	Posts.tell(s.Team, "The radar at headquarters was destroyed. Enemy aircraft come without warning until it is repaired", false, "We have lost the radar. Watch the sky.", 3)
	Posts.tell(by.Team, by.Name .. " destroyed the enemy's radar. His flak guns are half blind", true, "Their radar is down. The sky is ours for a while.", 2)
	if by.Player and by.Player.Parent then
		Posts.reward(by.Player, "RADAR DESTROYED")
	end
end

local function blow(s: Station, by: Unit)
	local r = Config.Radar
	s.Charged = true
	if by.Player then
		Net.Fx:FireClient(by.Player, "Toast", { Text = ("Charge set. Get away, %d seconds"):format(r.Fuse), Good = true })
	end
	task.wait(r.Fuse)
	s.Charged = false
	if s.Health > 0 then
		Combat.blast(s.Panel.Position, Config.Post.Radius, Config.Post.Damage, by, "Charge", 1.6)
	end
end

local function works(s: Station, unit: Unit): string? -- what this soldier could do there now
	if not (unit.Alive and Combat.Live) or unit.Riding or (unit.Root.Position - s.Panel.Position).Magnitude > Config.Radar.Reach + 6 then
		return nil
	end
	return if unit.Team == s.Team then (if s.Health <= 0 then "Repair" else nil) elseif s.Health > 0 and not s.Charged then "Blow" else nil
end

-- Everything of the enemy's that it has in sight goes on the army's maps.
local function scan(s: Station)
	local r, news = Config.Radar, nil :: Tank?
	for _, tank in Tanks.All do
		if tank.Team ~= s.Team and tank.Health > 0 and not tank.Spec.Fixed then
			local p, flies = tank.Body.Position, tank.Spec.Air ~= nil
			local floor = if flies then ground(p.X, p.Z) else nil
			if if flies then p.Y - (if floor then floor.Y else Config.Field.Y) > r.High else tank.Body.AssemblyLinearVelocity.Magnitude > r.Moves and ((p - s.At) * FLAT).Magnitude < r.Ground then
				tank.Model:SetAttribute("Seen", math.max((tank.Model:GetAttribute("Seen") or 0) :: number, workspace:GetServerTimeNow() + r.Every + 1))
				if flies and not tank.Model:GetAttribute("Found") and math.abs(p.X) < Config.World.HalfX * 2.4 then
					tank.Model:SetAttribute("Found", true)
					news = tank
				end
			end
		end
	end
	if news and os.clock() > (warnedAt[s.Team] or 0) then
		warnedAt[s.Team] = os.clock() + r.Warn
		Posts.tell(s.Team, "Radar: enemy " .. news.Spec.Name:lower() .. " coming in. It is on your maps", false, "Radar contact. Enemy aircraft coming in.", 2)
	end
end

function Command.start(map: Instance)
	for _, model in map:GetChildren() do
		if model.Name ~= "Radar" or not model:IsA("Model") then
			continue
		end
		local hub, panel = model.PrimaryPart :: BasePart, model:FindFirstChild("Panel") :: BasePart
		local team = if hub.Position.X < 0 then "Red" else "Blue"
		local colors, smoke = {}, {}
		for _, d in model:GetDescendants() do
			if d:IsA("ParticleEmitter") or d:IsA("Light") then
				table.insert(smoke, d)
			elseif d:IsA("BasePart") and d.Transparency < 1 then
				colors[d] = d.Color
			end
		end
		local s: Station = { Team = team, At = hub.Position, Panel = panel, Health = Config.Radar.Health, Mend = 0, Charged = false, Colors = colors, Smoke = smoke }
		stations[team] = s
		battle:SetAttribute("RadarAt" .. team, hub.Position)
		for what, name in { Blow = "Blow up", Repair = "Repair" } :: { [string]: string } do -- each player's machine shows him the one that is his
			local p = Support.prompt(panel, name, "Radar", (Config.Radar :: any)[what], Config.Radar.Reach)
			p.Name, p.Enabled = what, false
			p.Triggered:Connect(function(player: Player)
				local unit = Soldiers.forPlayer(player)
				if unit and works(s, unit) == what then
					if what == "Blow" then
						blow(s, unit)
					else
						repaired(s, unit)
					end
				end
			end)
		end
		show(s)
	end
	local before = Combat.onBlast
	Combat.onBlast = function(at, by, weapon)
		before(at, by, weapon)
		for _, s in stations do
			local off = (at - s.At) * FLAT
			if off.Magnitude < 16 and at.Y < s.At.Y + 10 then
				hurt(s, Config.Radar.Hurt[weapon] or 0, by)
			end
		end
	end
end

-- Runs for as long as the server does.
function Command.run()
	local thought = os.clock()
	while Combat.Live do
		task.wait(Config.Radar.Every)
		for _, s in stations do
			if s.Health > 0 then
				scan(s)
			elseif os.clock() > s.Mend then
				repaired(s, nil)
			end
		end
		if os.clock() > thought + Config.Staff.Think then
			thought = os.clock()
			for team in Config.Teams do
				decide(team)
			end
		end
	end
end

return Command
