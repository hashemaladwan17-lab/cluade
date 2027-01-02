--!strict
-- What keeps a squad in the fight besides its rifles: picking up the fallen, supply crates, FPV drones
-- and artillery. Crates and bodies use ProximityPrompts, so touch and gamepads work without extra code.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)
local Rules = require(ReplicatedStorage.War.Rules)
local Calendar = require(script.Parent.Calendar)
local Campaign = require(script.Parent.Campaign)
local Combat = require(script.Parent.Combat)
local Net = require(script.Parent.Net)
local Posts = require(script.Parent.Posts)
local Progress = require(script.Parent.Progress)
local Soldiers = require(script.Parent.Soldiers)
local Watch = require(script.Parent.Watch)

type Unit = Soldiers.Unit
type Flight = { Unit: Unit, Player: Player, Model: Model, Body: BasePart, Since: number }

local V = Vector3.new
local Support = {
	-- Match puts the soldier back in its place in the team; nil when that place is gone
	back = (function(): Unit?
		return nil
	end) :: (Unit, CFrame) -> Unit?,
	gadgets = {} :: { [string]: (Unit, Player, Vector3) -> boolean }, -- what the T key does; false when it could not be done
	Crates = {} :: { [Model]: Vector3 }, -- those that came by parachute, see Command: vehicles load up beside them too
}

function Support.prompt(parent: Instance, action: string, object: string, hold: number, reach: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = action
	p.ActionText, p.ObjectText = action, object
	p.HoldDuration, p.MaxActivationDistance = hold, reach
	p.KeyboardKeyCode, p.GamepadKeyCode = Enum.KeyCode.F, Enum.KeyCode.DPadDown
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

----------------------------------------------------------------------------------------------------
-- The fallen
----------------------------------------------------------------------------------------------------
local function torsoOf(unit: Unit): BasePart
	return (unit.Model:FindFirstChild("UpperTorso") or unit.Root) :: BasePart
end

function Support.revive(unit: Unit, by: Unit): boolean
	if unit.Alive or not (by.Alive and Combat.Live) or by.Team ~= unit.Team or os.clock() > unit.DownUntil then
		return false
	end
	local at = torsoOf(unit).Position
	if (at - by.Root.Position).Magnitude > Config.Revive.Reach + 6 then
		return false
	end
	local floor = workspace:Raycast(at + V(0, 3, 0), V(0, -14, 0), Combat.Cover)
	local stand = (if floor then floor.Position else at) + V(0, 3.2, 0)
	local fresh = Support.back(unit, CFrame.new(stand) * by.Root.CFrame.Rotation)
	if not fresh then
		return false
	end
	unit.DownUntil = 0
	fresh.Humanoid.Health = Config.Revive.Health
	Soldiers.remove(unit)
	if fresh.Player then
		Net.Fx:FireClient(fresh.Player, "Toast", { Text = by.Name .. " got you back on your feet", Good = true })
	end
	if by.Player then
		Progress.count(by.Player, "Revives")
		local paid = Progress.pay(by.Player, Config.Coins.Revive)
		Progress.addXp(by.Player, Config.Xp.Revive)
		Net.Fx:FireClient(by.Player, "Pay", { Text = "REVIVED " .. string.upper(unit.Name), Coins = paid })
	end
	return true
end

-- Returns how long he can still be picked up: not at all when he fell out of the world.
function Support.fell(unit: Unit): number
	if not unit.Root:IsDescendantOf(workspace) or unit.Root.Position.Y < workspace.FallenPartsDestroyHeight + 20 then
		return 0
	end
	if unit.Post then -- another guard takes his place
		return 0
	end
	-- a bot's place is refilled sooner than a player gives up waiting
	local window = if unit.Player then Config.Revive.Window else Config.Match.RespawnTime
	unit.DownUntil = os.clock() + window
	unit.Model:SetAttribute("Down", true)
	local p = Support.prompt(torsoOf(unit), "Revive", unit.Name, Config.Revive.Time, Config.Revive.Reach)
	p.Triggered:Connect(function(player: Player)
		local by = Soldiers.forPlayer(player)
		if by then
			Support.revive(unit, by)
		end
	end)
	task.delay(window, Support.tooLate, unit)
	return window
end

function Support.tooLate(unit: Unit)
	unit.DownUntil = 0
	if Soldiers.Units[unit.Model] ~= unit then
		return -- the body is on its next life
	end
	unit.Model:SetAttribute("Down", nil)
	local p = torsoOf(unit):FindFirstChild("Revive")
	if p then
		p:Destroy()
	end
end

local saver: { [Unit]: Unit } = setmetatable({}, { __mode = "k" }) :: any -- one bot per body

-- A player who called for a medic is worth a longer run.
function Support.call(unit: Unit)
	if not unit.Alive and os.clock() < unit.DownUntil and not unit.Model:GetAttribute("Calling") then
		unit.Model:SetAttribute("Calling", true)
		Posts.tell(unit.Team, unit.Name .. " is down and calling for a medic", true, "Man down. Medic needed.", 1)
	end
end

-- The nearest player this bot could reach in time to help.
function Support.fallen(bot: Unit): Unit?
	local best, bestAt = nil, math.huge
	for _, u in Soldiers.Units do
		local other = saver[u]
		if u.Player and not u.Alive and (other == nil or other == bot or not other.Alive) and u.Team == bot.Team and os.clock() < u.DownUntil - 3 then
			local d = (torsoOf(u).Position - bot.Root.Position).Magnitude
			if d < bestAt and d < (if u.Model:GetAttribute("Calling") then 260 else 90) then
				best, bestAt = u, d
			end
		end
	end
	if best then
		saver[best] = bot
	end
	return best
end

----------------------------------------------------------------------------------------------------
-- Supply crates: two at every sector
----------------------------------------------------------------------------------------------------
local supplied: { [Unit]: number } = setmetatable({}, { __mode = "k" }) :: any

-- keep: what he throws, flies or fires with T is not in there.
function Support.resupply(player: Player, keep: boolean): boolean
	local unit = Soldiers.forPlayer(player)
	if not (unit and unit.Alive) then
		return false
	end
	local wait = (supplied[unit] or 0) - os.clock()
	if wait > 0 then
		Net.Fx:FireClient(player, "Toast", { Text = ("Next resupply in %d s"):format(math.ceil(wait)) })
		return false
	end
	supplied[unit] = os.clock() + Config.Supply.Every
	Soldiers.fill(unit, keep)
	Net.Fx:FireClient(player, "Kit", { Keep = keep })
	return true
end

-- Who gave it to him gets something for it.
function Support.thanks(giver: Player?, taker: Unit)
	if giver and giver ~= taker.Player and giver.Parent then
		Progress.count(giver, "Supplies")
		Progress.addXp(giver, Config.Xp.Supply)
		Net.Fx:FireClient(giver, "Pay", { Text = "RESUPPLIED " .. string.upper(taker.Name), Coins = Progress.pay(giver, Config.Coins.Supply) })
	end
end

-- use: what happens when somebody takes something out of it.
function Support.crate(at: Vector3, yaw: number, use: (Player) -> ()): Model
	local model = Instance.new("Model")
	model.Name = "Supply"
	local function box(size: Vector3, offset: CFrame, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.Size, p.Color, p.Material = size, color, material
		p.CFrame = CFrame.new(at) * CFrame.Angles(0, yaw, 0) * offset
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	local green, steel = Color3.fromRGB(72, 78, 54), Color3.fromRGB(58, 60, 56)
	local main = box(V(5.2, 1.9, 2.4), CFrame.new(0, 0.95, 0), green, Enum.Material.WoodPlanks)
	model.PrimaryPart = main
	box(V(5.4, 0.25, 2.6), CFrame.new(0, 2, 0), green, Enum.Material.Wood)
	for _, x in { -1.9, 1.9 } do
		box(V(0.3, 2.2, 2.7), CFrame.new(x, 1.05, 0), steel, Enum.Material.Metal)
	end
	for i, x in { -1.2, -0.3, 1 } do -- ammunition tins on the lid
		box(V(0.6, 0.85, 1.4), CFrame.new(x, 2.55, 0) * CFrame.Angles(0, (i - 2) * 0.14, 0), green, Enum.Material.Metal)
	end
	local sign = Instance.new("BillboardGui")
	sign.Size, sign.StudsOffset, sign.MaxDistance = UDim2.fromOffset(120, 18), V(0, 3, 0), 170
	sign.AlwaysOnTop, sign.LightInfluence = true, 0
	local text = Instance.new("TextLabel")
	text.Size, text.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	text.Text, text.TextSize, text.Font = "SUPPLIES", 14, Enum.Font.RobotoCondensed
	text.TextColor3, text.TextStrokeTransparency = Color3.fromRGB(222, 222, 212), 0.6
	text.Parent = sign
	sign.Parent = main
	Support.prompt(main, "Resupply", "Supplies", Config.Supply.Time, Config.Supply.Reach).Triggered:Connect(function(player)
		local unit = Soldiers.forPlayer(player)
		if unit and (unit.Root.Position - main.Position).Magnitude < Config.Supply.Reach + 6 then
			use(player)
		end
	end)
	return model
end

function Support.supplies()
	local folder = Instance.new("Folder")
	folder.Name = "Supplies"
	folder.Parent = workspace
	local solid = OverlapParams.new()
	solid.FilterDescendantsInstances = { workspace.Terrain }
	local rng = Random.new(7) -- same places every battle
	for _, s in Config.Sectors do
		for _, side in { -1, 1 } do -- one toward each army
			for _ = 1, 60 do
				local from = V(s.X + side * rng:NextNumber(14, 44), 220, s.Z + rng:NextNumber(-34, 34))
				local hit = Combat.land(from, 400)
				if hit and hit.Instance == workspace.Terrain and hit.Normal.Y > 0.95 and #workspace:GetPartBoundsInBox(CFrame.new(hit.Position + V(0, 3.5, 0)), V(9, 5, 8), solid) == 0 then
					Support.crate(hit.Position, rng:NextNumber(0, math.pi), function(player)
						Support.resupply(player, false)
					end).Parent = folder
					break
				end
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Artillery
----------------------------------------------------------------------------------------------------
-- What he looks at, or what the drone he flies does. dir comes from his machine.
function Support.aimed(unit: Unit, dir: unknown, reach: number): RaycastResult?
	if not Rules.finite(dir) or math.abs((dir :: Vector3).Magnitude - 1) > 0.01 then
		return nil
	end
	local params = RaycastParams.new()
	local drone = Support.drone(unit)
	params.FilterDescendantsInstances = { unit.Model :: Instance, unit.Riding or drone or unit.Model } -- no gaps: a list ends at the first nil
	local from = if drone then drone:GetPivot().Position else unit.Head.Position + V(0, if Soldiers.inside(unit) then 4 else 0, 0) -- through the sights on the roof
	return workspace:Raycast(from, (dir :: Vector3) * reach, params)
end

-- Is that where the other army deploys? Nothing is dropped on men who have only just arrived.
function Support.spared(at: Vector3, team: string): boolean
	local b, sign = Config.Base, if team == "Red" then -1 else 1
	return ((at - V(b.X * sign, at.Y, b.Z * sign)) * V(1, 0, 1)).Magnitude < Config.Strike.Spared
end

-- A tank shell or a rocket: slow enough to see, so the server flies it itself.
type Shot = { Velocity: number, Drop: number, Range: number, Radius: number, Damage: number, Size: number }
function Support.shoot(by: Unit, weapon: string, from: Vector3, dir: Vector3, spec: Shot, ignore: { Instance })
	Net.Fx:FireAllClients("Missile", { Weapon = weapon, From = from, Dir = dir, Speed = spec.Velocity })
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = ignore
	task.spawn(function()
		local at, vel, went = from, dir * spec.Velocity, 0
		while went < spec.Range and Combat.Live do
			local dt = task.wait()
			vel -= V(0, spec.Drop * dt, 0)
			local hit = workspace:Raycast(at, vel * dt, params)
			if hit then
				Combat.blast(hit.Position + hit.Normal * 0.4, spec.Radius, spec.Damage, by, weapon, spec.Size)
				return
			end
			at += vel * dt
			went += vel.Magnitude * dt
		end
	end)
end

function Support.rocket(unit: Unit, dir: Vector3)
	unit.SafeUntil = 0
	unit.BusyUntil = os.clock() + 1.4
	Support.shoot(unit, "Rocket", unit.Head.Position + dir * 3, dir, Config.Rocket, { unit.Model })
end

local gunsReady: { [string]: number } = { Red = 0, Blue = 0 }

function Support.gadgets.Radio(unit, player, dir)
	local a = Config.Artillery
	if os.clock() < gunsReady[unit.Team] then
		Net.Fx:FireClient(player, "Toast", { Text = ("The guns are reloading, %d s"):format(math.ceil(gunsReady[unit.Team] - os.clock())) })
		return false
	end
	local hit = workspace:Raycast(unit.Head.Position, dir * a.Range, Combat.Cover)
	if not hit or hit.Distance < a.Near then
		Net.Fx:FireClient(player, "Toast", { Text = if hit then "Too close to call artillery" else "Look at the ground you want hit" })
		return false
	elseif Support.spared(hit.Position, unit.Team) then
		Net.Fx:FireClient(player, "Toast", { Text = "Not on the tents where they deploy" })
		return false
	end
	if Campaign.Stock[unit.Team] < Calendar.cost("Artillery") then
		Net.Fx:FireClient(player, "Toast", { Text = "The guns are out of shells. Your army has no supplies left" })
		return false
	end
	Campaign.Stock[unit.Team] -= Calendar.cost("Artillery")
	gunsReady[unit.Team] = os.clock() + Calendar.back("Artillery", a.Every)
	Posts.tell(unit.Team, ("%s called artillery. Shells land in %d s"):format(unit.Name, a.Delay), true, "Guns are firing. Keep your heads down.", 2)
	task.delay(a.Delay, function()
		for _ = 1, a.Shells do
			local r, t = a.Scatter * math.sqrt(math.random()), math.random() * math.pi * 2
			-- from above, so a roof takes the shell for whoever is under it
			local lands = workspace:Raycast(V(hit.Position.X + math.cos(t) * r, 260, hit.Position.Z + math.sin(t) * r), V(0, -460, 0), Combat.Cover)
			if lands and Combat.Live then
				Net.Fx:FireAllClients("Shell", lands.Position)
				task.delay(1.3, Combat.blast, lands.Position + V(0, 0.6, 0), a.Radius, a.Damage, unit, "Shell", 1.8)
			end
			task.wait(0.5 + math.random() * 0.9)
		end
	end)
	return true
end
function Support.gadgets.Launcher(unit, _, dir)
	Support.rocket(unit, dir)
	return true
end
function Support.gadgets.Smoke(unit, _, dir)
	unit.BusyUntil = os.clock() + 0.7
	Combat.throwSmoke(unit.Head.Position + dir * 1.5, dir * Config.Frag.Throw + V(0, 14, 0) + unit.Root.AssemblyLinearVelocity * 0.6)
	return true
end

----------------------------------------------------------------------------------------------------
-- Drones, the one with a charge and the one with a better camera: flown by the pilot's own machine, watched and ended
-- by the server
----------------------------------------------------------------------------------------------------
local flights: { [Unit]: Flight } = {}

local function droneModel(armed: boolean): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = "Drone"
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size, body.Color, body.Material = V(0.7, 0.35, 1.3), Color3.fromRGB(34, 35, 36), Enum.Material.SmoothPlastic
	body.Parent = model
	model.PrimaryPart = body
	local function add(size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Shape = shape or Enum.PartType.Block
		p.Size, p.Color, p.Material, p.CFrame = size, color, material, body.CFrame * offset
		p.CanCollide, p.Massless = false, true
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1, w.Parent = body, p, p
		p.Parent = model
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local source = assets and assets:FindFirstChild(if armed then "Drone" else "Scout", true)
	if source and source:IsA("Model") then
		local shell = source:Clone()
		shell:PivotTo(body.CFrame)
		for _, p in shell:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored, p.CanCollide, p.Massless = false, false, true
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1, w.Parent = body, p, p
			end
		end
		body.Transparency = 1
		shell.Parent = model
		return model, body
	end
	local black, olive = Color3.fromRGB(24, 24, 25), Color3.fromRGB(74, 76, 52)
	for _, a in { 45, -45 } do
		add(V(0.16, 0.1, 2.6), CFrame.Angles(0, math.rad(a), 0), black, Enum.Material.SmoothPlastic)
	end
	for _, x in { -0.92, 0.92 } do
		for _, z in { -0.92, 0.92 } do
			add(V(0.3, 0.26, 0.26), CFrame.new(x, 0.16, z) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(90, 92, 94), Enum.Material.Metal, Enum.PartType.Cylinder)
			add(V(0.03, 1.1, 1.1), CFrame.new(x, 0.34, z) * CFrame.Angles(0, 0, math.pi / 2), black, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		end
	end
	add(V(0.5, 0.3, 0.9), CFrame.new(0, 0.32, 0.1), Color3.fromRGB(60, 62, 70), Enum.Material.SmoothPlastic) -- battery
	if armed then
		add(V(1.5, 0.42, 0.42), CFrame.new(0, -0.38, -0.25) * CFrame.Angles(0, math.pi / 2, 0), olive, Enum.Material.Metal, Enum.PartType.Cylinder) -- the charge
	else
		add(V(0.44, 0.44, 0.44), CFrame.new(0, -0.3, -0.42), black, Enum.Material.Glass, Enum.PartType.Ball) -- the camera
	end
	return model, body
end

local function finish(f: Flight)
	if flights[f.Unit] == f then
		flights[f.Unit] = nil
		if f.Player.Parent and f.Unit.Alive then
			f.Player.ReplicationFocus = nil
		end
		f.Model:Destroy()
	end
end

-- The one he flies now.
function Support.drone(unit: Unit): Model?
	return if flights[unit] then flights[unit].Model else nil
end

local function launch(unit: Unit, player: Player, dir: Vector3, armed: boolean): boolean
	if flights[unit] then
		return false
	end
	local d: any = if armed then Config.Drone else Config.Scout
	local flat = (dir * V(1, 0, 1))
	flat = if flat.Magnitude > 0.01 then flat.Unit else unit.Root.CFrame.LookVector
	local from = unit.Head.Position + V(0, 1.2, 0)
	if workspace:Raycast(from, flat * 5 + V(0, 1, 0), Combat.Cover) then
		Net.Fx:FireClient(player, "Toast", { Text = "No room to launch here" })
		return false
	end
	local model, body = droneModel(armed)
	model:PivotTo(CFrame.lookAlong(from + flat * 3.5, flat))
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CollisionGroup = "Fallen"
		end
	end
	local hold = Instance.new("Attachment")
	hold.Name = "Hold"
	hold.Parent = body
	local move = Instance.new("LinearVelocity")
	move.Name = "Move"
	move.Attachment0, move.MaxForce, move.VectorVelocity = hold, 1e6, Vector3.zero
	move.Parent = body
	local turn = Instance.new("AlignOrientation")
	turn.Name = "Turn"
	turn.Mode, turn.Attachment0 = Enum.OrientationAlignmentMode.OneAttachment, hold
	turn.MaxTorque, turn.Responsiveness, turn.CFrame = 1e6, 25, body.CFrame.Rotation
	turn.Parent = body
	local hum = Instance.new("Sound")
	hum.Name = "Hum"
	hum.SoundId, hum.Volume, hum.Looped = Config.Sounds.Drone.Id, Config.Sounds.Drone.Volume, true
	hum.RollOffMinDistance, hum.RollOffMaxDistance = 12, 320
	hum.Parent = body
	model:SetAttribute("Team", unit.Team)
	model:SetAttribute("Pilot", player.UserId)
	model:SetAttribute("Scout", not armed)
	model:SetAttribute("Until", workspace:GetServerTimeNow() + d.Battery)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = workspace:FindFirstChild("Soldiers")
	body:SetNetworkOwner(player)
	hum:Play()
	unit.Model:AddPersistentPlayer(player) -- the pilot's own body must not stream out while the camera is away
	player.ReplicationFocus = body
	local f: Flight = { Unit = unit, Player = player, Model = model, Body = body, Since = os.clock() }
	flights[unit] = f
	task.spawn(function()
		local last, bad = body.Position, 0
		while flights[unit] == f do
			local dt = task.wait(0.25)
			local at = body.Position
			bad = if (at - last).Magnitude > d.Speed * dt * 2.5 + 6 then bad + 1 else 0
			last = at
			if bad >= 3 then
				Watch.note(player, "Moved")
			end
			if not (unit.Alive and Combat.Live and player.Parent and body.Parent) or bad >= 3 or os.clock() - f.Since > d.Battery or (at - unit.Root.Position).Magnitude > d.Range then
				finish(f)
				break
			end
			if not armed then
				Support.look(unit, at, d.Sees, d.Spots)
			end
			for _, u in Soldiers.Units do -- bots who hear it take a shot
				if not u.Player and u.Alive and u.Team ~= unit.Team and math.random() < 0.09 and (u.Head.Position - at).Magnitude < d.Heard and Combat.clear(u.Head.Position, at) then
					Combat.botFire(u, (at - u.Head.Position).Unit)
					if math.random() < d.BotHit then
						Support.downDrone(model, u)
						break
					end
				end
			end
		end
		finish(f)
	end)
	return true
end
function Support.gadgets.Drone(unit, player, dir)
	return launch(unit, player, dir, true)
end
function Support.gadgets.Scout(unit, player, dir)
	return launch(unit, player, dir, false)
end

-- Every enemy and every enemy vehicle in sight of a spot goes on the maps of this soldier's army.
function Support.look(by: Unit, from: Vector3, reach: number, seconds: number)
	for _, u in Soldiers.Units do
		if u.Alive and u.Team ~= by.Team and not Soldiers.inside(u) and (u.Head.Position - from).Magnitude < reach and Combat.clear(from, u.Head.Position) and not Combat.smoked(from, u.Head.Position) then
			Soldiers.spot(u, by, seconds)
		end
	end
	for _, v in (workspace:FindFirstChild("Vehicles") :: Instance):GetChildren() do
		local body = (v :: Model).PrimaryPart
		if body and v:GetAttribute("Side") ~= by.Team and (v:GetAttribute("Health") or 0) :: number > 0 and (body.Position - from).Magnitude < reach * 1.5 and Combat.clear(from, body.Position + V(0, 4, 0), v) then
			v:SetAttribute("Seen", workspace:GetServerTimeNow() + seconds)
		end
	end
end

function Support.downDrone(model: Instance, by: Unit): boolean
	for _, f in flights do
		if f.Model == model and f.Unit.Team ~= by.Team then
			Net.Fx:FireAllClients("Blast", { At = f.Body.Position, Size = 0.4 })
			finish(f)
			if by.Player then
				local paid = Progress.pay(by.Player, Config.Coins.Assist)
				Progress.addXp(by.Player, Config.Xp.Assist)
				Net.Fx:FireClient(by.Player, "Pay", { Text = "DRONE SHOT DOWN", Coins = paid })
			end
			return true
		end
	end
	return false
end
Combat.downDrone = Support.downDrone

function Combat.requests.Detonate(unit, _, at)
	local f = flights[unit]
	if not f or os.clock() - f.Since < 0.5 or f.Model:GetAttribute("Scout") then
		return
	end
	local here = f.Body.Position
	-- the pilot sees it a moment ahead of the server; believe that much and no more
	if Rules.finite(at) and (at - here).Magnitude < Config.Drone.Speed * 0.35 and Combat.clear(here, at) then
		here = at
	end
	finish(f)
	Combat.blast(here, Config.Drone.Radius, Config.Drone.Damage, unit, "Drone", 1.25)
end

function Combat.requests.Recall(unit)
	local f = flights[unit]
	if f then
		finish(f)
	end
end

function Combat.requests.Gadget(unit, player, dir)
	if not Rules.finite(dir) or math.abs(dir.Magnitude - 1) > 0.01 or unit.Gadget <= 0 or os.clock() < unit.BusyUntil then
		return
	end
	local use = Support.gadgets[unit.Setup.Gadget]
	if use and use(unit, player, dir) then
		unit.Gadget -= 1
		unit.SafeUntil = 0
		Net.Fx:FireClient(player, "Gadget", unit.Gadget)
	end
end

return Support
