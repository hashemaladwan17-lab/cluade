--!strict
-- In a vehicle: what each man of the crew sees and does. The driver drives, the gunner turns the turret and fires, the
-- commander looks round, marks targets and has the gun on the roof. Look where you want the gun and wait for it to get
-- there. Also turns every turret and gun on this machine.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.War.Config)
local Drive = require(ReplicatedStorage.War.Drive)
local Fly = require(ReplicatedStorage.War.Fly)
local Rules = require(ReplicatedStorage.War.Rules)
local Wing = require(ReplicatedStorage.War.Wing)
local Gun = require(script.Parent.Gun)
local Hold = require(script.Parent.Hold)
local Options = require(script.Parent.Options)
local Panel = require(script.Parent.Panel)
local Squad = require(script.Parent.Squad)
local Touch = require(script.Parent.Touch)
local Ui = require(script.Parent.Ui)
local World = require(script.Parent.World)

local me = Players.LocalPlayer
local combat = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Combat") :: RemoteEvent
local vehicles = workspace:WaitForChild("Vehicles")
local V, V2, K = Vector3.new, Vector2.new, Enum.KeyCode

----------------------------------------------------------------------------------------------------
-- Turrets
----------------------------------------------------------------------------------------------------
type Seen = { Mounts: { Turning }, Body: BasePart, Wake: (number) -> (), Rotors: { { Motor: Motor6D, At: CFrame, Kind: string } }, Spun: number, Angle: number, Gear: { BasePart }, Looked: number, Up: boolean } -- Spun: how fast they turn now, 0 to 1. Gear: its wheels, folded away up there
type Turning = { Name: string, On: string?, Swing: number, Yaw: number, Pitch: number, Ring: Motor6D, Barrel: Motor6D, Ring0: CFrame, Barrel0: CFrame }
local turning: { [Instance]: Seen } = {} -- not weak keys: a dropped entry would be read back mid-turn as the rest pose
local mine: { Model: Instance, Mount: string, Yaw: number, Pitch: number }? = nil -- the gun you aim

vehicles.ChildRemoved:Connect(function(m)
	turning[m] = nil
end)
-- Nobody climbs into, or repairs, what belongs to the enemy.
local function doors(model: Instance)
	for _, p in model:GetDescendants() do
		if p:IsA("ProximityPrompt") then
			p.MaxActivationDistance = if model:GetAttribute("Side") == World.side() then (p:GetAttribute("Reach") or 9) :: number else 0
		end
	end
end
me:GetAttributeChangedSignal("Side"):Connect(function()
	for _, model in vehicles:GetChildren() do
		doors(model)
	end
end)
local function find(model: Instance): Seen?
	local body, spec = model:FindFirstChild("Body") :: BasePart?, Config.Vehicles[(model:GetAttribute("Kind") :: string?) or ""]
	if not body or not spec then
		return nil
	end
	local list: { Turning } = {}
	for _, name in Drive.Order do
		if model:GetAttribute(name .. "Reach") then
			local ring, barrel = body:FindFirstChild(name .. "Yaw"), body:FindFirstChild(name .. "Pitch")
			if not (ring and barrel and ring:IsA("Motor6D") and barrel:IsA("Motor6D")) then
				return nil -- not all of it is here yet
			end
			table.insert(list, { Name = name, On = spec.Mounts[name].On, Swing = spec.Mounts[name].Swing, Yaw = (model:GetAttribute(name .. "Yaw") or 0) :: number, Pitch = 0, Ring = ring, Barrel = barrel, Ring0 = ring.C0, Barrel0 = barrel.C0 })
		end
	end
	local rotors = {}
	for _, name in { "Rotor", "TailRotor", "Prop1", "Prop2", "Prop3", "Prop4" } do
		local m = body:FindFirstChild(name .. "Spin") :: Motor6D?
		if m then
			table.insert(rotors, { Motor = m, At = m.C0, Kind = name })
		end
	end
	local gear, wheels = {}, model:FindFirstChild("Gear")
	for _, p in if wheels then wheels:GetDescendants() else {} do
		if p:IsA("BasePart") then
			table.insert(gear, p)
		end
	end
	doors(model)
	return { Mounts = list, Body = body, Wake = if spec.Air and not spec.Wing then World.wash(body) else World.wake(body), Rotors = rotors, Spun = Fly.power(model), Angle = 0, Gear = gear, Looked = 0, Up = false }
end
local others = RaycastParams.new()
others.FilterDescendantsInstances = { vehicles, workspace:WaitForChild("Soldiers") }
local function yawOf(model: Instance, name: string?): number -- as this machine shows it now
	local seen = turning[model]
	for _, t in if seen then seen.Mounts else {} do
		if t.Name == name then
			return t.Yaw
		end
	end
	return 0
end
RunService.PreSimulation:Connect(function(dt)
	for _, model in vehicles:GetChildren() do
		local seen = turning[model] or find(model)
		if not seen then
			continue
		end
		turning[model] = seen
		local spec = Config.Vehicles[model:GetAttribute("Kind") :: string]
		if spec.Air then
			local power = Fly.power(model)
			seen.Spun += math.clamp(power - seen.Spun, -dt / 9, dt / 2) -- runs down slowly
			seen.Angle = (seen.Angle + seen.Spun * seen.Spun * 27 * dt) % (2 * math.pi)
			for _, rotor in seen.Rotors do
				if rotor.Kind == "Rotor" then
					rotor.Motor.C0 = rotor.At * CFrame.Angles(0, seen.Angle, 0)
				elseif rotor.Kind ~= "TailRotor" then
					rotor.Motor.C0 = rotor.At * CFrame.Angles(0, 0, seen.Angle * 2)
				elseif model:GetAttribute("Tail") ~= 0 then
					rotor.Motor.C0 = rotor.At * CFrame.Angles(seen.Angle * 4, 0, 0)
				end
			end
			local motor = seen.Body:FindFirstChild("Motor") :: Sound?
			if motor then
				motor.PlaybackSpeed, motor.Volume = 0.35 + 0.65 * seen.Spun, Config.Sounds[spec.Sound or "Rotor"].Volume * math.max(0.15, seen.Spun)
			end
			seen.Wake(if not spec.Wing then seen.Spun elseif seen.Up then 0 else seen.Body.AssemblyLinearVelocity.Magnitude)
			if spec.Wing and os.clock() > seen.Looked then
				seen.Looked = os.clock() + 0.5
				seen.Up = workspace:Raycast(seen.Body.Position, V(0, -14 - spec.Ride, 0), others) == nil
				for _, p in seen.Gear do
					p.LocalTransparencyModifier = if seen.Up then 1 else 0
				end
			end
		else
			seen.Wake(seen.Body.AssemblyLinearVelocity.Magnitude)
		end
		local own, since = mine, workspace:GetServerTimeNow() - ((model:GetAttribute("Fired") or 0) :: number)
		for _, t in seen.Mounts do
			if own and own.Model == model and own.Mount == t.Name then
				t.Yaw, t.Pitch = own.Yaw, own.Pitch
			else
				t.Yaw = Drive.turnTo(t.Yaw, (model:GetAttribute(t.Name .. "Yaw") or 0) :: number, t.Swing * 1.5 * dt)
				t.Pitch = Drive.turnTo(t.Pitch, (model:GetAttribute(t.Name .. "Pitch") or 0) :: number, dt)
			end
			t.Ring.C0 = t.Ring0 * CFrame.Angles(0, t.Yaw - (if t.On then yawOf(model, t.On) else 0), 0)
			t.Barrel.C0 = t.Barrel0 * CFrame.Angles(t.Pitch, 0, 0) * CFrame.new(0, 0, if t.Name == "Turret" and since > 0 and since < 1.2 then 1.3 * math.exp(-since * 4) else 0) -- the barrel comes back when it fires
		end
	end
end)

----------------------------------------------------------------------------------------------------
-- Your place in one
----------------------------------------------------------------------------------------------------
-- How each view looks: the angle it takes in, and what the right mouse button makes of that.
local VIEWS: { [string]: { Fov: number, Zoom: number? } } = {
	Chase = { Fov = 74 }, -- from behind the vehicle
	Slit = { Fov = 66 }, -- through the driver's glass
	Sight = { Fov = 44, Zoom = 11 }, -- the gunner's, beside the barrel
	Roof = { Fov = 74, Zoom = 24 }, -- over the turret
	Scope = { Fov = 60, Zoom = 12 }, -- the commander's, all the way round
	Hatch = { Fov = 74, Zoom = 38 }, -- his head out of it
	Cab = { Fov = 74, Zoom = 38 }, -- from his own head
	Hold = { Fov = 74, Zoom = 38 }, -- the same, shut in
	Gun = { Fov = 74, Zoom = 24 },
}
local BINDS = { "Fire", "MG", "Down", "Look", "Zoom", "Leave", "Round", "View", "Smoke", "Fix", "Mark", "Seat" }
local shotId = 1e6 -- well clear of the ids of your own gun
local swapping = 0 -- until when you may be between two seats

local function drive(model: Model, h: Humanoid, seat: Instance)
	local spec, role = Config.Vehicles[(model:GetAttribute("Kind") :: string?) or ""], seat.Name
	local body, cam = model:WaitForChild("Body", 5) :: BasePart?, workspace.CurrentCamera
	local rides = Config.Crew[role] ~= nil and Config.Crew[role].Rides
	local views = spec and (if rides then spec.Views.Rider else spec.Views[role])
	if not (spec and body and cam and views) then
		task.wait(0.2)
		return
	end
	local mount: string?, m: Config.Mount?, at: Drive.Mounting? = nil, nil, nil
	for name, s in spec.Mounts do
		if s.By == role then
			at = Drive.mounting(model, name)
			mount, m = if at then name else nil, if at then s else nil
		end
	end
	local steers, main = role == "Driver", mount == "Turret" and next(spec.Shells) ~= nil
	local looking = 1
	local belt = if m then Config.Weapons[m.Gun] else nil -- the machine gun
	local own = if mount then { Model = model :: Instance, Mount = mount, Yaw = (model:GetAttribute(mount .. "Yaw") or 0) :: number, Pitch = (model:GetAttribute(mount .. "Pitch") or 0) :: number } else nil
	mine = own
	local jump = h.JumpHeight
	h.JumpHeight = 0
	Gun.fly(model:GetAttribute("Kind") :: string)
	cam.CameraSubject = (model:FindFirstChild(if spec.Open or rides then role .. "Eye" else "Eye") or body) :: any

	local hold = if table.find(views, "Hold") then Hold.new(model, spec) else nil -- what a passenger sees around him
	local needles: { [string]: { Frame } } = {} -- of the instruments in front of a pilot, where the vehicle has any: see Cockpit
	local sheet = model:FindFirstChild("Dials", true)
	for _, d in if sheet then sheet:GetDescendants() else {} do
		if d:IsA("Frame") and d.Name ~= "Frame" then
			needles[d.Name] = needles[d.Name] or {}
			table.insert(needles[d.Name], d)
		end
	end
	local function needle(name: string, degrees: number)
		for _, arm in needles[name] or {} do
			arm.Rotation = degrees
		end
	end
	local zoom, sentAt, held, nextAt, last = false, 0, false, 0, os.clock()
	local rise, sink, free, course = false, false, false, Fly.heading(body.CFrame) -- the pilot's: up, down, looking about, and where the nose goes
	local pilots = steers and spec.Air ~= nil
	local wings = if steers then spec.Wing else nil
	local falls: Vector3? = nil
	local nose, wing, gas, fallsAt = 0, Wing.new(), 0, 0 -- where a plane's nose goes, how much power it has; where a bomb would come down, as of when
	local around = RaycastParams.new()
	around.CollisionGroup = "Tank" -- what it crushes does not lift it
	around.FilterDescendantsInstances = { vehicles, workspace:WaitForChild("Soldiers"), workspace:FindFirstChild("Fx") :: any }
	around.IgnoreWater = true
	local sight = RaycastParams.new()
	sight.FilterDescendantsInstances = { model, me.Character :: any, workspace:FindFirstChild("Fx") :: any }

	local function num(name: string): number
		return (model:GetAttribute(name) or 0) :: number
	end
	-- The machine gun: your machine flies the round and reports what it hit, as with your own rifle.
	local function shoot(from: CFrame, w: any)
		shotId += 1
		local id = shotId
		local a, r = math.random() * math.pi * 2, math.rad(w.Spread / 2) * math.random()
		local dir = (from.Rotation * CFrame.Angles(r * math.sin(a), r * math.cos(a), 0)).LookVector.Unit
		combat:FireServer("TankShot", id, from.Position, dir)
		World.sound(w.Sound, nil, w.Pitch)
		World.flash(from.Position, dir, true)
		World.jolt(0.1)
		World.round(from.Position, dir, w, model, from.Position, id % 3 == 0, function(hit)
			local who = hit.Instance:FindFirstAncestorOfClass("Model")
			while who and who:GetAttribute("Team") == nil do
				who = who:FindFirstAncestorOfClass("Model")
			end
			if who and who:GetAttribute("Team") ~= World.side() then
				combat:FireServer("TankHit", id, 1, { Part = hit.Instance, At = hit.Position })
			end
		end)
	end
	local function move(to: string?) -- to another seat, if a player isn't in it
		local is = to and model:GetAttribute(to .. "Is")
		if to and to ~= role and (is == "" or is == "Bot") and os.clock() > swapping then
			swapping = os.clock() + 1
			combat:FireServer("TankSeat", to)
		end
	end

	local tips, thumb, with = {}, {} :: { Touch.Button }, Ui.input()
	-- tip: its key and what it does, two spaces between them. at, text: where it lies under a thumb (see Touch) and what it says there
	local function bind(name: string, tip: string?, at: string?, text: string?, fn: (boolean) -> (), ...: any)
		local function use(down: boolean)
			fn(down and not (Gun.Reading or Gun.Choosing and name == "Fire"))
		end
		ContextActionService:BindActionAtPriority("Tank" .. name, function(_, state)
			use(state == Enum.UserInputState.Begin)
			return Enum.ContextActionResult.Sink
		end, false, 2100, ...)
		if at and text then
			table.insert(thumb, { At = at, Text = text, Do = use })
		end
		if tip and with == "Pad" then
			for _, key in { ... } do
				if key.Name:find("^Button") or key.Name:find("^DPad") then
					table.insert(tips, Ui.pad(key) .. tip:match("  .*$") :: string)
				end
			end
		elseif tip then
			table.insert(tips, tip)
		end
	end
	local function press(fn: () -> ()): (boolean) -> ()
		return function(down)
			if down then
				fn()
			end
		end
	end
	if wings then
		table.insert(tips, if with == "Keys" then "Mouse  steer      W  power      S  less, brakes on the ground" else "Right stick  steer      Left stick  power")
		bind("Look", "Right mouse  look about", "Crouch", "LOOK", function(down)
			free = down
		end, Enum.UserInputType.MouseButton2, K.ButtonL1)
	elseif pilots then
		table.insert(tips, if with == "Keys" then "Mouse  steer      W A S D  fly" else "Right stick  steer      Left stick  fly")
		bind("Down", "Shift  down", "Jump", "DOWN", function(down)
			sink = down
		end, K.LeftShift, K.LeftControl, K.ButtonL2)
		bind("Look", "Right mouse  look about", "Crouch", "LOOK", function(down)
			free = down
		end, Enum.UserInputType.MouseButton2, K.ButtonL1)
	elseif steers then
		table.insert(tips, if with == "Keys" then "W A S D  drive" else "Left stick  drive")
	end
	if own then
		bind("Fire", "Left mouse  fire", "Fire", "FIRE", function(down)
			held = down and not main
			if down and main then
				combat:FireServer("TankFire", own.Yaw, own.Pitch)
			end
		end, Enum.UserInputType.MouseButton1, K.ButtonR2)
	end
	-- Space would make you jump out of the seat, so every seat takes it
	local bombs = steers and spec.Shells.Bomb ~= nil
	bind("MG", if main then "Space  machine gun" elseif bombs then "Space  bomb" elseif pilots and not wings then "Space  up" else nil, if main or bombs then "Jump" elseif pilots and not wings then "Aim" else nil, if main then "MG" elseif bombs then "BOMB" else "UP", function(down)
		if bombs then
			if down then
				combat:FireServer("TankBomb")
			end
			return
		end
		held, rise = down and main, down and pilots
	end, K.Space, K.ButtonR1)
	if VIEWS[views[1]].Zoom and not pilots then
		bind("Zoom", "Right mouse  zoom", "Aim", "ZOOM", function(down)
			zoom = down
		end, Enum.UserInputType.MouseButton2, K.ButtonL2)
	end
	if main then
		bind("Round", "X  other shell", "Reload", "OTHER\nSHELL", press(function()
			combat:FireServer("TankRound", if model:GetAttribute("Round") == "AP" then "HE" else "AP")
		end), K.X, K.ButtonX)
	end
	if #views > 1 then
		bind("View", if role == "Commander" then "C  hatch" else "C  view", "Swap", if role == "Commander" then "HATCH" else "VIEW", press(function()
			looking = looking % #views + 1
			if role == "Commander" then
				combat:FireServer("TankHatch", views[looking] == "Hatch")
			end
		end), K.C, K.ButtonB)
	end
	bind("Mark", if rides then "V  tell the driver where to, hold for calls" else "V  mark a target, hold for calls", "Mark", "MARK", Squad.key, K.V, K.DPadRight, Enum.UserInputType.MouseButton3)
	if spec.Smoke > 0 and not rides then
		bind("Smoke", "G  smoke", "Frag", "SMOKE", press(function()
			combat:FireServer("TankSmoke")
		end), K.G, K.ButtonL1)
	end
	if next(spec.Parts) then
		bind("Fix", "R  repair", "Bandage", "REPAIR", press(function()
			combat:FireServer("TankFix")
		end), K.R, K.DPadUp)
	end
	bind("Seat", "1 to " .. math.min(9, #spec.Crew) .. "  change places", "More", "SEAT", press(function()
		local here = table.find(spec.Crew, role) or 1
		for i = 1, #spec.Crew - 1 do -- the next one that no player has
			local r = spec.Crew[(here + i - 1) % #spec.Crew + 1]
			local is = model:GetAttribute(r .. "Is")
			if is == "" or is == "Bot" then
				move(r)
				break
			end
		end
	end), K.DPadLeft)
	bind("Leave", if spec.Air then (if wings then "F  get out, in the air by parachute" else "F  get out, in the air by rope or parachute") else "F  climb out", "Gadget", "GET OUT", press(function()
		combat:FireServer("TankLeave")
	end), K.F, K.ButtonY)
	local numbers = UserInputService.InputBegan:Connect(function(input, taken)
		local n = input.KeyCode.Value - K.One.Value + 1
		if not taken and spec.Crew[n] then
			move(spec.Crew[n])
		end
	end)
	Touch.set(thumb)
	Panel.open(if with == "Touch" then "" else table.concat(tips, "      "))
	ProximityPromptService.Enabled = false -- the doors are for those outside

	local state: Drive.State = { Speed = 0, Yaw = nil }
	local flight: Fly.State = { Speed = nil, Yaw = nil, Lean = Vector3.zero }
	local motor = body:FindFirstChild("Motor") :: Sound?
	local step = RunService.PreSimulation:Connect(function(dt)
		if body.Anchored or not steers then
			state.Speed, flight.Speed, wing.Speed = 0, nil, nil
			return
		end
		-- MoveDirection is relative to the camera, so take it back apart into stick forward and stick right
		local look, right = cam.CFrame.LookVector * V(1, 0, 1), cam.CFrame.RightVector
		local forward = if look.Magnitude > 0.01 then h.MoveDirection:Dot(look.Unit) else 0
		if wings then
			if not free then
				course = Fly.heading(cam.CFrame)
				nose = math.asin(math.clamp(cam.CFrame.LookVector.Y, -1, 1))
			end
			gas = math.clamp(gas + math.clamp(forward * 1.5, -1, 1) * 0.7 * dt, 0, 1)
			Wing.step(body, wing, { Yaw = course or wing.Yaw, Pitch = nose, Gas = gas, Brake = forward < -0.3 }, dt, around)
			return
		end
		if pilots then
			course = if free then course else Fly.heading(cam.CFrame)
			local way = CFrame.Angles(0, flight.Yaw or course, 0) * V(h.MoveDirection:Dot(right) * 0.55, 0, -forward * (if forward < 0 then 0.45 else 1))
			Fly.step(body, flight, { Way = way, Up = (if rise then 1 else 0) - (if sink then 1 else 0), Yaw = course }, dt, around)
			return
		end
		Drive.step(body, state, forward, h.MoveDirection:Dot(right), dt, around)
	end)
	local was = cam.CFrame
	RunService:BindToRenderStep("WarTank", Enum.RenderPriority.Camera.Value + 2, function(dt)
		local cf, speed = body.CFrame, (body.AssemblyLinearVelocity * V(1, 0, 1)).Magnitude
		if motor and not spec.Air then
			motor.PlaybackSpeed = 0.8 + speed / spec.Speed * 0.5
		end
		-- where you look from
		local view = views[looking]
		local under = yawOf(model, if m then m.On else "Turret")
		local fov = VIEWS[view]
		local look = Options.turn(was, cam.CFrame, cam.FieldOfView, if zoom and fov.Zoom then 1 else 0).Rotation
		local eye = cam.CFrame.Position
		was = look
		if view == "Chase" then
			local over = cf.Position + V(0, if spec.Air then 8 else 5.5, 0)
			local back = look.LookVector * (if spec.Wing then -spec.Body.Z * 1.25 elseif spec.Air then -52 else -26) + V(0, if spec.Air then 6 else 3, 0)
			local wall = workspace:Raycast(over, back, around)
			eye = over + (if wall then back.Unit * math.max(2, wall.Distance - 1) else back)
		elseif view == "Slit" then
			eye = cf * (spec.Slit or Vector3.zero)
		elseif view == "Sight" and at and own and m and m.Eye then
			local to = cf:VectorToObjectSpace(look.LookVector) -- where the turret will stand when it has caught up with you
			eye = Drive.gun(cf, at, math.atan2(-to.X, -to.Z), 0, under) * m.Eye
		elseif view == "Scope" or view == "Hatch" then
			local rim, turret = model:GetAttribute("Hatch") :: Vector3, Drive.mounting(model, "Turret")
			eye = cf * Drive.carried(turret, rim, yawOf(model, "Turret")) + V(0, Config.Lookout, 0)
		end
		if World.Shake > 0.01 then
			World.Shake *= math.exp(-dt * 4.5)
			local shake = World.Shake * Options.get("Shake")
			look *= CFrame.Angles(0, 0, math.rad((math.random() - 0.5) * shake * 4))
			eye += V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * shake * 0.25
		end
		cam.CFrame = CFrame.new(eye) * look
		if hold then
			hold.Show(view == "Hold", cf)
		end
		Panel.glass(view)
		cam.FieldOfView += ((if zoom and fov.Zoom then fov.Zoom else fov.Fov) - cam.FieldOfView) * math.min(1, dt * 10)

		local ray = look.LookVector * 1500
		local hit = workspace:Raycast(eye, ray, sight)
		local far = if hit then hit.Distance else 1500
		local guns, ready, able = "", 1, false
		if own and at and m and belt then
			local yaw, pitch = Drive.aimAt(body, Drive.axis(at, under), eye + look.LookVector * far, m)
			own.Yaw = Drive.turnTo(own.Yaw, yaw, m.Swing * (if mount == "Turret" then Drive.nimble(model) else 1) * dt)
			own.Pitch = Drive.turnTo(own.Pitch, pitch, m.Lift * dt)
			if os.clock() - sentAt > 0.12 then
				sentAt = os.clock()
				combat:FireServer("TankAim", own.Yaw, own.Pitch)
			end
			local now, name = workspace:GetServerTimeNow(), mount :: string
			local wait = num(name .. "Ready") - now
			local ammo = ("MG %s"):format(if wait > 0 then "--" else tostring(num(name .. "Belt")))
			local round = Config.Shells[(model:GetAttribute("Round") or "HE") :: string]
			if main then
				local loading = num("Loaded") - now
				ready = 1 - math.max(0, loading) / spec.Reload
				able = ready >= 1 and num(model:GetAttribute("Round") :: string) > 0 and num("Gun") > 0
				guns = ("%s  %s      AP %d   HE %d      %s"):format(string.upper(round.Name), if num("Gun") <= 0 then "GUN BROKEN" elseif not able and loading <= 0 then "NONE LEFT" elseif loading > 0 then "LOADING" else "READY", num("AP"), num("HE"), ammo)
			else
				local broken = mount == "Turret" and model:GetAttribute("Gun") == 0
				ready = if wait > 0 then 1 - wait / belt.Reload else 1
				able = ready >= 1 and not broken and (role ~= "Commander" or view == "Hatch")
				guns = if broken then "GUN BROKEN" elseif role == "Commander" and view ~= "Hatch" then "OPEN THE HATCH FOR THE GUN" else ("%s  %s"):format(string.upper(belt.Name), if wait > 0 then "LOADING" else tostring(num(name .. "Belt")))
			end
			-- where a round fired now comes down, as far out as whatever you are looking at
			local gun = Drive.gun(cf, at, own.Yaw, own.Pitch, under)
			local fall = if main then 0.5 * round.Drop * (far / round.Velocity) ^ 2 else Rules.drop(far, belt.Velocity, Config.Gravity)
			local spot, on = cam:WorldToViewportPoint(gun * V(0, 0, -far) - V(0, fall, 0))
			Panel.aim(if on then V2(spot.X, spot.Y) else nil, able)
			if held and wait <= 0 and (main or able) and os.clock() >= nextAt then
				nextAt = math.max(nextAt, os.clock() - 0.02) + 60 / belt.Rpm
				shoot(gun * Drive.mouth(at, m), belt)
			end
		else
			Panel.aim(nil, false)
		end
		if wings then
			local v, away = body.AssemblyLinearVelocity, math.abs(cf.X) > Config.Airspace.HalfX or math.abs(cf.Z) > Config.Airspace.HalfZ
			guns ..= if bombs then ("      BOMBS %d"):format(num("Bomb")) else ""
			Panel.Note = ("POWER %d%%%s"):format(gas * 100, if away then ", TURNING BACK TO THE WAR" elseif v.Magnitude < wings.Stall and cf.Y > Config.Field.Y + 30 then ", TOO SLOW" else "")
			if os.clock() > fallsAt then -- where it would hit, a quarter of a second of its way at a time
				fallsAt, falls = os.clock() + 0.1, nil
				local p, w = cf.Position, v
				for _ = 1, if num("Bomb") > 0 and bombs and v.Magnitude > 60 then 32 else 0 do
					w -= V(0, Config.Shells.Bomb.Drop * 0.25, 0)
					local on = workspace:Raycast(p, w * 0.25, sight)
					if on then
						falls = on.Position
						break
					end
					p += w * 0.25
				end
			end
			local spot, on = cam:WorldToViewportPoint(falls or cf.Position)
			Panel.bomb(if falls and on then V2(spot.X, spot.Y) else nil)
		end
		if os.clock() - last > 0.05 then
			last = os.clock()
			if sheet then
				local spun = if turning[model] then turning[model].Spun else 0
				needle("Speed", speed * 0.28 * 1.94 * 6)
				needle("Height", math.max(0, Fly.over(body, around)) * 0.28 * 7.2)
				needle("Rotor", spun * 300)
				needle("Course", -math.deg(Fly.heading(cf)))
				needle("Climb", math.clamp(body.AssemblyLinearVelocity.Y * 0.28 * 10, -170, 170) - 90)
				needle("Bank", math.deg(math.asin(cf.RightVector.Y)))
				for i, name in { "Oil", "Fuel", "Heat", "Volts" } do
					needle(name, -120 + spun * (130 + i * 23))
				end
				for _, name in { "Engine", "Tail" } do
					for _, lamp in needles[name .. "Out"] or {} do
						lamp.BackgroundColor3 = if model:GetAttribute(name) == 0 and os.clock() % 0.6 < 0.4 then Color3.fromRGB(255, 52, 36) else Color3.fromRGB(48, 14, 12)
					end
				end
			end
			Panel.show(model, role, speed, if spec.Air then math.max(0, Fly.over(body, around)) else nil, if role ~= "Driver" and not rides and hit then far else nil, guns, ready)
		end
	end)

	while model.Parent and Gun.Alive and h.SeatPart == seat do
		task.wait()
	end
	step:Disconnect()
	numbers:Disconnect()
	RunService:UnbindFromRenderStep("WarTank")
	if hold then
		hold.Gone()
	end
	for _, name in BINDS do
		ContextActionService:UnbindAction("Tank" .. name)
	end
	Touch.clear()
	mine = nil
	Panel.Note = ""
	Panel.bomb(nil)
	h.JumpHeight = jump
	while os.clock() < swapping and Gun.Alive and h.Parent and not h.SeatPart do
		task.wait()
	end
	local on = h.SeatPart
	if on and on.Parent == model and Gun.Alive then
		return -- to the next seat, without the gun coming up in between
	end
	Panel.close()
	ProximityPromptService.Enabled = true
	Gun.fly(nil)
	if Gun.Alive then
		cam.CameraSubject = h
	end
end

local function watch(character: Model)
	local h = character:WaitForChild("Humanoid", 10) :: Humanoid?
	while h and character.Parent and h.Health > 0 do
		local seat = h.SeatPart
		local model = seat and seat.Parent
		if seat and model and model:IsA("Model") and model.Parent == vehicles and Gun.Alive then
			drive(model, h, seat)
		else
			task.wait(0.1)
		end
	end
end
me.CharacterAdded:Connect(watch)
if me.Character then
	task.spawn(watch, me.Character)
end

return nil
