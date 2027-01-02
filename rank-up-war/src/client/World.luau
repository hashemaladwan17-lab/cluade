--!strict
-- What the battlefield looks and sounds like on this machine: rounds in flight, impacts, blasts,
-- gunfire that arrives late from far away, and every other soldier's movement.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Arms = require(ReplicatedStorage.War.Arms)
local Config = require(ReplicatedStorage.War.Config)
local Drive = require(ReplicatedStorage.War.Drive)
local Pose = require(ReplicatedStorage.War.Pose)
local Rules = require(ReplicatedStorage.War.Rules)

local Options = require(script.Parent.Options)

local me = Players.LocalPlayer
local field = workspace:WaitForChild("Soldiers")
local World = {
	Shake = 0,
	Pressed = 0, -- how hard enemy fire presses on you, 0 to 1
}

local V = Vector3.new
local SOUND_SPEED = 1225 -- 343 m/s

local fx = Instance.new("Folder")
fx.Name = "Fx"
fx.Parent = workspace

function World.side(): string
	local side = me:GetAttribute("Side")
	return if side == "Red" then "Red" else "Blue" -- "" or nothing before the choice
end
function World.eye(): Vector3
	local cam = workspace.CurrentCamera
	return if cam then cam.CFrame.Position else Vector3.zero
end

-- A battle fires dozens of rounds a second, and building parts, emitters and sounds for each one and throwing
-- them away again costs far more than showing them. So every effect is built once, `size` of each kind, and
-- handed out in turn: when all are in use, the oldest is used again.
local function ring<T>(size: number, make: () -> T): () -> T
	local all: { T }, n = {}, 0
	return function(): T
		n = n % size + 1
		if not all[n] then
			all[n] = make()
		end
		return all[n]
	end
end
-- A point in the world to hang a sound, a light or an emitter on. The terrain never moves.
local function point(): Attachment
	local at = Instance.new("Attachment")
	at.Parent = workspace.Terrain
	return at
end

----------------------------------------------------------------------------------------------------
-- Sound
----------------------------------------------------------------------------------------------------
type Voice = { Sound: Sound, At: Attachment?, Far: EqualizerSoundEffect? }
local voices: { [string]: () -> Voice } = {}

-- dull: 0 to 1, how much of the crack is gone, as through a suppressor or over a distance
function World.sound(name: string, at: Vector3?, pitch: number?, volume: number?, dull: number?)
	local def = Config.Sounds[name]
	if not def or def.Id == "" then
		return
	end
	local key = if at then name else name .. " in your ears"
	local take = voices[key]
	if not take then
		take = ring(18, function(): Voice -- enough that a gunshot is over before its turn comes again
			local s = Instance.new("Sound")
			s.SoundId = def.Id
			if def.Part then
				s.PlaybackRegionsEnabled, s.PlaybackRegion = true, def.Part
			end
			s.RollOffMode = Enum.RollOffMode.InverseTapered
			s.RollOffMinDistance, s.RollOffMaxDistance = def.Near or 28, def.Far or 1600
			local eq = Instance.new("EqualizerSoundEffect")
			eq.Parent = s
			if not at then
				s.Parent = fx
				return { Sound = s, At = nil, Far = eq }
			end
			local where = point()
			s.Parent = where
			return { Sound = s, At = where, Far = eq }
		end)
		voices[key] = take
	end
	local d = if at then (at - World.eye()).Magnitude else 0
	local function play()
		local v = take()
		v.Sound.Volume = def.Volume * (volume or 1)
		v.Sound.PlaybackSpeed = (pitch or 1) * (0.97 + math.random() * 0.06)
		if at and v.At then
			v.At.WorldPosition = at
		end
		if v.Far then
			local far = math.max(math.clamp((d - 200) / 700, 0, 1), dull or 0) -- distance eats the crack and leaves the thump
			v.Far.Enabled = far > 0
			v.Far.HighGain, v.Far.MidGain, v.Far.LowGain = -28 * far, -9 * far, 2 * far
		end
		v.Sound:Play()
	end
	if at then
		task.delay(d / SOUND_SPEED, play)
	else
		play()
	end
end

----------------------------------------------------------------------------------------------------
-- Particles
----------------------------------------------------------------------------------------------------
local SMOKE, FIRE = "rbxasset://textures/particles/smoke_main.dds", "rbxasset://textures/particles/fire_main.dds"
local function emitter(at: Instance, props: { [string]: any }): ParticleEmitter
	local e: any = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.EmissionDirection = Enum.NormalId.Front
	e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-40, 40)
	e.LightInfluence = 1
	for k, v in props do
		e[k] = v
	end
	e.Parent = at
	return e
end
local function grow(a: number, b: number): NumberSequence
	return NumberSequence.new(a, b)
end
local function fade(from: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, from), NumberSequenceKeypoint.new(0.25, from + (1 - from) * 0.3), NumberSequenceKeypoint.new(1, 1) })
end

local puffs = ring(28, function() -- a shotgun lands nine at once
	local at = point()
	return {
		At = at,
		Dust = emitter(at, { Texture = SMOKE, Transparency = fade(0.35), Lifetime = NumberRange.new(0.5, 1.1), Speed = NumberRange.new(4, 11), SpreadAngle = Vector2.new(24, 24), Drag = 5, Acceleration = V(0, -3, 0) }),
		Chips = emitter(at, { Texture = SMOKE, Size = grow(0.09, 0.05), Transparency = grow(0, 0.3), Lifetime = NumberRange.new(0.3, 0.7), Speed = NumberRange.new(10, 26), SpreadAngle = Vector2.new(38, 38), Acceleration = V(0, -60, 0) }),
		Sparks = emitter(at, { Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(Color3.fromRGB(255, 208, 140)), Size = grow(0.14, 0.02), Lifetime = NumberRange.new(0.1, 0.3), Speed = NumberRange.new(16, 36), SpreadAngle = Vector2.new(50, 50), Acceleration = V(0, -60, 0), LightEmission = 1, LightInfluence = 0 }),
	}
end)
local function dust(at: Vector3, normal: Vector3, color: Color3, size: number, sparks: boolean?)
	local p = puffs()
	p.At.WorldCFrame = CFrame.lookAlong(at, normal)
	p.Dust.Color, p.Dust.Size = ColorSequence.new(color), grow(size * 0.3, size)
	p.Chips.Color = ColorSequence.new(color:Lerp(Color3.new(), 0.4))
	p.Dust:Emit(5)
	p.Chips:Emit(6)
	if sparks then
		p.Sparks:Emit(5)
	end
end

local function glow(at: Attachment, color: Color3, range: number, brightness: number): PointLight
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows, light.Enabled = color, range, brightness, false, false
	light.Parent = at
	return light
end
local function blink(light: PointLight, seconds: number)
	light.Enabled = true
	task.delay(seconds, function()
		light.Enabled = false
	end)
end

local flashes = ring(16, function()
	local at = point()
	return {
		At = at,
		Fire = emitter(at, { Texture = FIRE, Color = ColorSequence.new(Color3.fromRGB(255, 214, 150), Color3.fromRGB(255, 150, 70)), Transparency = fade(0.2), Lifetime = NumberRange.new(0.03, 0.06), Speed = NumberRange.new(8, 16), LightEmission = 1, LightInfluence = 0 }),
		Smoke = emitter(at, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(150, 148, 142)), Size = grow(0.2, 1.5), Transparency = fade(0.8), Lifetime = NumberRange.new(0.4, 0.9), Speed = NumberRange.new(3, 8), Drag = 4, Acceleration = V(0, 1.5, 0) }),
		Light = glow(at, Color3.fromRGB(255, 190, 120), 16, 3.5),
	}
end)
function World.flash(at: Vector3, dir: Vector3, near: boolean, size: number?) -- size: 1 as usual, 0 through a suppressor
	local f, k = flashes(), size or 1
	f.At.WorldCFrame = CFrame.lookAlong(at, dir)
	if k > 0 then
		f.Fire.Size = grow((if near then 0.35 else 0.9) * k, (if near then 0.7 else 1.6) * k)
		f.Fire:Emit(3)
	end
	if (at - World.eye()).Magnitude > 160 then
		return -- too far off to see smoke or lit walls, and a dozen rifles make a lot of both
	end
	f.Smoke:Emit(2)
	if k > 0 then
		f.Light.Brightness = 3.5 * k
		blink(f.Light, 0.05)
	end
end

-- What a shot sounds like: louder with a brake, a dull thud through a suppressor.
function World.report(w: any, at: Vector3?)
	local quiet = w.Loud < 0.5
	World.sound(w.Sound, at, w.Pitch * (if quiet then 1.12 else 1), if quiet then 0.34 else w.Loud ^ 0.5, if quiet then 0.75 else 0)
end

local WET = Color3.fromRGB(196, 204, 204)
local holes: { Part } = {}
local function impact(hit: RaycastResult)
	local color = if hit.Instance == workspace.Terrain then Color3.fromRGB(104, 90, 70) else hit.Instance.Color:Lerp(Color3.fromRGB(150, 145, 136), 0.5)
	if (hit.Position - World.eye()).Magnitude > 220 then
		return
	end
	local matter = Rules.matter(hit.Material.Name)
	dust(hit.Position, hit.Normal, if matter == "Water" then WET else color, if matter == "Soil" then 2.2 else 1.5, matter == "Metal")
	World.sound("Impact" .. matter, hit.Position, 0.9 + math.random() * 0.2)
	if hit.Instance == workspace.Terrain or not hit.Instance.Anchored or hit.Instance:FindFirstAncestor("Vehicles") then
		return
	end
	local hole = if #holes >= 80 then table.remove(holes, 1) :: Part else Instance.new("Part")
	hole.Shape = Enum.PartType.Cylinder
	hole.Anchored, hole.CanCollide, hole.CanQuery, hole.CanTouch, hole.CastShadow = true, false, false, false, false
	hole.Size, hole.Color, hole.Material = V(0.02, 0.16, 0.16), Color3.fromRGB(28, 26, 24), Enum.Material.Slate
	hole.CFrame = CFrame.lookAlong(hit.Position, hit.Normal) * CFrame.Angles(0, math.pi / 2, 0)
	hole.Parent = fx
	table.insert(holes, hole)
end

local blasts = ring(8, function() -- six artillery shells land within ten seconds
	local at = point()
	return {
		At = at,
		Fire = emitter(at, { Texture = FIRE, Color = ColorSequence.new(Color3.fromRGB(255, 190, 110), Color3.fromRGB(110, 60, 36)), Transparency = fade(0.1), Lifetime = NumberRange.new(0.08, 0.2), Speed = NumberRange.new(8, 24), SpreadAngle = Vector2.new(180, 180), LightEmission = 0.8, LightInfluence = 0 }),
		Smoke = emitter(at, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(74, 68, 60)), Transparency = fade(0.15), Lifetime = NumberRange.new(1.8, 4.2), Speed = NumberRange.new(8, 34), SpreadAngle = Vector2.new(70, 70), Drag = 3, Acceleration = V(0, 2, 0) }),
		Dirt = emitter(at, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(50, 42, 34)), Size = grow(0.45, 0.25), Transparency = grow(0, 0.2), Lifetime = NumberRange.new(0.8, 1.8), Speed = NumberRange.new(36, 82), SpreadAngle = Vector2.new(48, 48), Acceleration = V(0, -62, 0) }),
		Light = glow(at, Color3.fromRGB(255, 176, 100), 50, 8),
	}
end)
function World.blast(at: Vector3, size: number?)
	local k = size or 1
	World.sound("Explosion", at, 1.1 - k * 0.12, 0.5 + k * 0.5)
	local b = blasts()
	b.At.WorldCFrame = CFrame.lookAlong(at, V(0, 1, 0))
	b.Fire.Size, b.Smoke.Size = grow(3 * k, 8 * k), grow(4 * k, 17 * k)
	b.Fire:Emit(10)
	b.Smoke:Emit(26)
	b.Dirt:Emit(34)
	blink(b.Light, 0.1)
	local d = (at - World.eye()).Magnitude
	World.Shake = math.max(World.Shake, math.clamp(1.4 * k - d / 130, 0, 1.6))
	World.Pressed = Rules.pressure(World.Pressed, 0, 0, Config.Press.Blast * math.clamp(1 - d / (70 * k), 0, 1))
end

----------------------------------------------------------------------------------------------------
-- Rounds
----------------------------------------------------------------------------------------------------
type Round = { P: Vector3, Vel: Vector3, Far: number, Went: number, Params: RaycastParams, Mine: ((RaycastResult) -> ())?, Streak: Part?, Shown: Vector3, Passed: boolean, Press: number }
local rounds: { Round } = {}
local streaks: { Part }, spent: { Part } = {}, {} -- tracers out of sight, and those drawn for the last time
local AWAY = CFrame.new(0, 5000, 0)
local stains = ring(8, function()
	local at = point()
	return { At = at, Puff = emitter(at, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(92, 40, 34)), Size = grow(0.25, 1.1), Transparency = fade(0.35), Lifetime = NumberRange.new(0.2, 0.45), Speed = NumberRange.new(2, 8), SpreadAngle = Vector2.new(35, 35), Drag = 4 }) }
end)

-- `visible` is where the eye sees it leave (the muzzle); the round itself leaves from `origin`.
function World.round(origin: Vector3, dir: Vector3, w: any, shooter: Instance, visible: Vector3, tracer: boolean, mine: ((RaycastResult) -> ())?)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { shooter, fx, workspace.CurrentCamera :: any }
	local streak = if tracer then table.remove(streaks) else nil
	if tracer and not streak then
		streak = Instance.new("Part")
		streak.Anchored, streak.CanCollide, streak.CanQuery, streak.CanTouch, streak.CastShadow = true, false, false, false, false
		streak.Material, streak.Color, streak.Transparency = Enum.Material.Neon, Color3.fromRGB(255, 178, 104), 0.25
		streak.Size = V(0.06, 0.06, 1)
		streak.CFrame = AWAY
		streak.Parent = fx
	end
	local team = shooter:GetAttribute("Team") or shooter:GetAttribute("Side") -- a tank's bullets press on you too
	local press = if team and team ~= World.side() then Config.Press.Add + w.Damage / 400 else 0
	table.insert(rounds, { P = origin, Vel = dir * w.Velocity, Far = w.MaxRange, Went = 0, Params = params, Mine = mine, Streak = streak, Shown = visible - origin, Passed = mine ~= nil, Press = press })
end

RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 0.1)
	World.Pressed = Rules.pressure(World.Pressed, dt, Config.Press.Fade, 0)
	for _, p in spent do
		p.CFrame = AWAY
		table.insert(streaks, p)
	end
	table.clear(spent)
	for i = #rounds, 1, -1 do
		local r = rounds[i]
		local vel = r.Vel + V(0, -Config.Gravity * dt, 0)
		local step = (r.Vel + vel) / 2 * dt
		r.Vel = vel
		local hit = workspace:Raycast(r.P, step, r.Params)
		if hit and hit.Material == Enum.Material.Water then -- a splash, and on it goes
			impact(hit)
			r.Params.IgnoreWater = true
			hit = workspace:Raycast(r.P, step, r.Params)
		end
		local to = if hit then hit.Position else r.P + step
		if not r.Passed then -- supersonic crack as it goes by your head
			local eye = World.eye()
			local t = math.clamp((eye - r.P):Dot(step) / step:Dot(step), 0, 1)
			local miss = (r.P + step * t - eye).Magnitude
			if t > 0 and t < 1 and miss < 14 then
				r.Passed = true
				World.sound(if miss < 5 then "Whiz" else "Crack", r.P + step * t, 1, 1.2 - miss / 16)
				World.Shake = math.max(World.Shake, 0.16 * (1 - miss / 14))
				World.Pressed = Rules.pressure(World.Pressed, 0, 0, r.Press * math.max(0, 1 - miss / Config.Press.Near))
			end
		end
		if r.Streak then
			local shift = r.Shown * math.max(0, 1 - r.Went / 120)
			local a, b = r.P + shift, to + r.Shown * math.max(0, 1 - (r.Went + step.Magnitude) / 120)
			local len = math.clamp((b - a).Magnitude, 0.5, 26)
			r.Streak.Size = V(0.06, 0.06, len)
			r.Streak.CFrame = CFrame.lookAt(b, a) * CFrame.new(0, 0, -len / 2)
		end
		r.P = to
		r.Went += step.Magnitude
		if hit then
			if r.Mine then
				r.Mine(hit)
			end
			if hit.Instance:IsDescendantOf(field) then
				-- a short puff off the uniform; nothing gory
				local s = stains()
				s.At.WorldCFrame = CFrame.lookAlong(hit.Position, hit.Normal)
				s.Puff:Emit(4)
			else
				impact(hit)
			end
		end
		if hit or r.Went > r.Far then
			if r.Streak then
				table.insert(spent, r.Streak)
			end
			table.remove(rounds, i)
		end
	end
end)

-- What a vehicle's tracks or wheels throw up. Gives something to call with its speed.
function World.wake(body: BasePart): (number) -> ()
	local both: { ParticleEmitter } = {}
	for _, x in { -0.42, 0.42 } do
		local at = Instance.new("Attachment")
		at.CFrame = CFrame.lookAlong(V(x * body.Size.X, -body.Size.Y / 2 - 0.6, body.Size.Z * 0.42), V(0, 0.5, 1))
		at.Parent = body
		table.insert(both, emitter(at, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(134, 122, 102)), Size = grow(1.2, 5.5), Transparency = fade(0.62), Lifetime = NumberRange.new(0.8, 1.7), Speed = NumberRange.new(3, 8), SpreadAngle = Vector2.new(24, 24), Drag = 2, Acceleration = V(0, 0.8, 0) }))
	end
	return function(speed)
		for _, e in both do
			e.Enabled, e.Rate = speed > 5, math.min(16, math.floor(speed * 0.5))
		end
	end
end

-- What the rotor of a helicopter blows off the ground. Call it with how fast the rotor turns, 0 to 1.
function World.wash(body: BasePart): (number) -> ()
	local at = point()
	local dust = emitter(at, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(150, 140, 120)), Size = grow(4, 15), Transparency = fade(0.72), Lifetime = NumberRange.new(1, 1.9), Speed = NumberRange.new(26, 44), EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(6, 180), Drag = 1.6, Acceleration = V(0, 2, 0) })
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { workspace:WaitForChild("Vehicles"), workspace:WaitForChild("Soldiers") }
	local looked = 0
	body.Destroying:Once(function()
		at:Destroy()
	end)
	return function(power)
		if os.clock() > looked then
			looked = os.clock() + 0.15
			local hit = if power > 0.5 then workspace:Raycast(body.Position, V(0, -42, 0), params) else nil
			dust.Enabled = hit ~= nil
			if hit then
				dust.Rate = 34 * (1 - hit.Distance / 50)
				at.WorldCFrame = CFrame.new(hit.Position + V(0, 1, 0))
			end
		end
	end
end

-- A cloud that hides what is behind it for some seconds.
local screens = ring(10, function()
	local at = point()
	return {
		At = at,
		Smoke = emitter(at, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(148, 149, 147)), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(0.15, 0.06), NumberSequenceKeypoint.new(0.7, 0.15), NumberSequenceKeypoint.new(1, 1) }), Rate = 9, Lifetime = NumberRange.new(4.5, 6), Speed = NumberRange.new(3, 9), SpreadAngle = Vector2.new(180, 180), RotSpeed = NumberRange.new(-14, 14), Drag = 0.7, Acceleration = V(0.6, 0.5, 0) }),
	}
end)
function World.smoke(at: Vector3, radius: number, lasts: number)
	local s = screens()
	World.sound("Rocket", at, 1.5, 0.25)
	s.At.WorldPosition = at
	s.Smoke.Size = grow(radius * 0.45, radius * 1.15)
	s.Smoke:Emit(7)
	s.Smoke.Enabled = true
	local since = os.clock()
	s.At:SetAttribute("Since", since)
	task.delay(math.max(0, lasts - 4), function()
		if s.At:GetAttribute("Since") == since then -- not in use again
			s.Smoke.Enabled = false
		end
	end)
end

-- A tank shell or rocket on its way. The server decides where it lands; this only draws it.
function World.missile(weapon: string, from: Vector3, dir: Vector3, speed: number)
	local shell = Config.Shells[weapon]
	local spec = shell or Config.Rocket
	local bomb = weapon == "Bomb"
	if not bomb then
		World.sound(if shell then "Cannon" else weapon, from)
		World.flash(from, dir, false)
	end
	if shell and not bomb then
		dust(from, dir, Color3.fromRGB(140, 132, 118), 9)
		World.Shake = math.max(World.Shake, math.clamp(0.8 - (from - World.eye()).Magnitude / 120, 0, 0.8))
	end
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size, p.Position, p.Material, p.Color = V(0.3, 0.3, 2.2), from, Enum.Material.Neon, Color3.fromRGB(255, 170, 96)
	if bomb then
		p.Shape, p.Size, p.Material, p.Color = Enum.PartType.Cylinder, V(5, 1, 1), Enum.Material.Metal, Color3.fromRGB(62, 66, 52)
	end
	p.Parent = fx
	Debris:AddItem(p, if bomb then 12 else spec.Range / speed + 1)
	if weapon == "Rocket" then
		local e: any = Instance.new("ParticleEmitter")
		e.Texture, e.Rate, e.Lifetime, e.Speed = SMOKE, 90, NumberRange.new(0.8, 1.6), NumberRange.new(0, 2)
		e.Size, e.Transparency, e.Color = grow(0.5, 2.6), fade(0.35), ColorSequence.new(Color3.fromRGB(150, 148, 142))
		e.Parent = p
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { fx, workspace.CurrentCamera :: any }
	params.IgnoreWater = true
	local at, vel, went = from, dir * speed, 0
	local fly: RBXScriptConnection
	fly = RunService.RenderStepped:Connect(function(dt)
		vel -= V(0, spec.Drop * dt, 0)
		went += vel.Magnitude * dt
		local hit = if went > 12 then workspace:Raycast(at, vel * dt, params) else nil -- let it clear the barrel first
		if hit or went > spec.Range or not p.Parent then
			fly:Disconnect()
			p.Transparency = 1
			local e = p:FindFirstChildOfClass("ParticleEmitter")
			if e then
				e.Enabled = false
			end
			return
		end
		at += vel * dt
		p.CFrame = CFrame.lookAlong(at, vel) * (if bomb then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity)
	end)
end

-- One step: what it sounds like depends on the ground, how fast you go and how low you keep.
local underfoot = RaycastParams.new()
underfoot.FilterDescendantsInstances = { field, fx }
function World.step(at: Vector3, speed: number, quiet: number, own: boolean)
	local hit = workspace:Raycast(at, V(0, -6, 0), underfoot)
	if hit then
		local loud = quiet * math.clamp(0.4 + speed / 35, 0.4, 1) * (if own then 0.5 else 1)
		local where = if own then nil else hit.Position
		local matter = Rules.matter(hit.Material.Name)
		World.sound("Step" .. matter, where, 0.92 + math.random() * 0.16, loud)
		if matter == "Water" and (hit.Position - World.eye()).Magnitude < 160 then
			dust(hit.Position, V(0, 1, 0), WET, 0.7 + speed * 0.06)
		end
		if speed > 15 then
			World.sound("Gear", where, 0.92 + math.random() * 0.16, loud)
		end
	end
end
function World.wet(at: Vector3): boolean -- are you standing in the stream
	local hit = workspace:Raycast(at, V(0, -5, 0), underfoot)
	return hit ~= nil and hit.Material == Enum.Material.Water
end
function World.stride(speed: number): number -- studs from one step to the next
	return 2.6 + speed * 0.2
end

-- Another soldier fired.
local count = 0
function World.shot(model: Model?, weaponId: string, origin: Vector3, dirs: { Vector3 })
	if not Config.Weapons[weaponId] then
		return
	end
	-- the server says which gun; what is fitted to it is written on the soldier who carries it
	local code = model and model:GetAttribute("Code")
	local w = Rules.weapon(Config, if type(code) == "string" and code:match("^%w+") == weaponId then code else weaponId)
	local gun = model and model:FindFirstChild("Gun")
	local muzzle = gun and gun:FindFirstChild("Muzzle", true)
	local from = if muzzle and muzzle:IsA("Attachment") then muzzle.WorldPosition else origin + dirs[1] * 3
	World.report(w, from)
	if (from - World.eye()).Magnitude < 700 then
		World.flash(from, dirs[1], false, w.Flash)
	end
	count += 1
	for _, d in dirs do
		World.round(origin, d, w, model or fx, from, count % 4 == 0, nil)
	end
end

----------------------------------------------------------------------------------------------------
-- Everyone else's body: walk, run, crouch, and a gun that points where its owner is looking
----------------------------------------------------------------------------------------------------
local ANIM: { [string]: string } = { Idle = "rbxassetid://507766388", Walk = "rbxassetid://913402848", Run = "rbxassetid://913376220", Fall = "rbxassetid://507767968", Sit = "rbxassetid://2506281703" }
local clips: { [string]: Animation } = {}
for name, id in ANIM do
	local a = Instance.new("Animation")
	a.AnimationId = id
	clips[name] = a
end
type Body = {
	Tracks: { [string]: AnimationTrack },
	Now: string,
	Legs: { [string]: Motor6D },
	Mount: Motor6D?,
	Right: Vector3, -- where the hands hold the gun
	Left: Vector3,
	Low: number, -- 0 to 1: how far into a crouch
	Flat: number, -- and into lying down
	Pitch: number,
	Said: string, -- the last sign he made, see Pose.Signs, and how far his arm is up for it
	Arm: number,
	Ahead: CFrame, -- straight ahead, for a chest that stands turned
	Hips: CFrame, -- where the server put them, eased
	Chest: CFrame,
	Way: number, -- studs walked, and where the last step fell
	Step: number,
	From: { [string]: CFrame }, -- see `clip`
	To: { [string]: CFrame },
}
local bodies: { [Model]: Body } = {}

local function adopt(model: Model)
	if model.Name == "Drone" then
		return
	end
	local humanoid = model:WaitForChild("Humanoid", 10) :: Humanoid?
	local animator = humanoid and humanoid:WaitForChild("Animator", 10) :: Animator?
	if not animator or (model.Name == me.Name and not model:GetAttribute("Bot")) then
		return
	end
	local body: Body = { Tracks = {}, Now = "", Legs = {}, Mount = nil, Right = Vector3.zero, Left = Vector3.zero, Low = 0, Flat = 0, Pitch = 0, Said = "", Arm = 0, Ahead = CFrame.identity, Hips = CFrame.identity, Chest = CFrame.identity, Way = 0, Step = 0, From = {}, To = {} }
	for name, clip in clips :: { [string]: Animation } do
		local ok, track = pcall(animator.LoadAnimation, animator, clip)
		if ok then
			track.Priority = Enum.AnimationPriority.Movement
			track.Looped = true
			body.Tracks[name] = track
		end
	end
	for _, j in model:GetDescendants() do
		if j:IsA("Motor6D") then
			body.Legs[j.Name] = j
		end
	end
	local hips: Motor6D?, waist: Motor6D? = body.Legs.Root, body.Legs.Waist
	if hips and waist then
		body.Hips, body.Chest = hips.C0, waist.C0
	end
	bodies[model] = body
end
field.ChildAdded:Connect(function(m)
	if m:IsA("Model") then
		adopt(m)
	end
end)
field.ChildRemoved:Connect(function(m)
	(bodies :: any)[m] = nil
end)
for _, m in field:GetChildren() do
	if m:IsA("Model") then
		task.spawn(adopt, m)
	end
end

-- Nobody is offered the other army's fallen or ammunition, or his own army's mines to disarm.
local tools = workspace:WaitForChild("Tools")
local function offer(p: Instance)
	local model = p:FindFirstAncestorOfClass("Model")
	if p:IsA("ProximityPrompt") and model and (p.Name == "Revive" or model.Parent == tools) then
		p.Enabled = model ~= me.Character and (model:GetAttribute("Team") == World.side()) == (p.Name ~= "Disarm")
	end
end
field.DescendantAdded:Connect(offer)
tools.DescendantAdded:Connect(offer)
local function offers()
	for _, p in tools:GetDescendants() do
		offer(p)
	end
end
me:GetAttributeChangedSignal("Side"):Connect(offers)
offers()
-- A medic has the fallen up sooner, an engineer is quicker with tools.
ProximityPromptService.PromptShown:Connect(function(p: ProximityPrompt)
	local time = (p:GetAttribute("Time") or p.HoldDuration) :: number -- as the server has it
	p:SetAttribute("Time", time)
	p.HoldDuration = Rules.work(Config, ((me.Character and me.Character:GetAttribute("Fighter")) :: string?) or "Rifle", p.Name, time)
end)

-- Those at work in headquarters, by their bodies: what hands and head are at, and how he walks there (see client People).
World.Busy = {} :: { [Model]: { Does: Pose.Busy?, Walk: Vector3 } }

-- Bend one arm to the gun. The gun hangs from UpperTorso, so all of this is in UpperTorso's space and
-- stays exact however fast the soldier moves. `aim` is the gun's own rotation there: -Z is the barrel.
local function holdWith(body: Body, side: string, grip: Vector3, aim: CFrame)
	local s, e, w = body.Legs[side .. "Shoulder"], body.Legs[side .. "Elbow"], body.Legs[side .. "Wrist"]
	local hand = w and w.Part1
	if not (s and e and w and hand) then
		return
	end
	local right = side == "Right"
	local point = aim:VectorToWorldSpace(if right then V(0, -0.2, -1) else V(0.3, 0.3, -1)).Unit
	local wrist = grip - point * w.C1.Position.Magnitude * 0.85 - aim:VectorToWorldSpace(V(0, if right then 0 else hand.Size.Z * 0.25, 0))
	local flat = body.Flat
	local pole = V(if right then 0.7 else -0.5, -1 + 0.6 * flat, 0.2 - 1.1 * flat) -- elbows on the ground when lying down
	local back = aim:VectorToWorldSpace(if right then V(0, -1, 0) else V(1, 0, 0)) -- right palm inward, left palm up
	local sign, up = Pose.Signs[body.Said], body.Arm
	if sign and sign.Arm == side and up > 0.02 then -- on the way from the gun to a sign, or back
		local a, at = body.Ahead, os.clock() * 7
		wrist = wrist:Lerp(s.C0.Position + a:VectorToWorldSpace(sign.At + V(math.cos(at), 0, math.sin(at)) * sign.Round), up)
		point = point:Lerp(a:VectorToWorldSpace(sign.Way), up).Unit
		back = back:Lerp(a:VectorToWorldSpace(sign.Edge), up).Unit
		pole = pole:Lerp(a:VectorToWorldSpace(sign.Elbow), up)
	end
	s.Transform, e.Transform, w.Transform = Arms.hand(s, e, w, wrist, point, back, pole)
end

-- What the animation asks of a joint. Roblox skips frames for soldiers far away, and then the joint still
-- holds what was written here last time: turning that again would wind it up.
local function clip(body: Body, name: string, j: Motor6D): CFrame
	if j.Transform ~= body.To[name] then
		body.From[name] = j.Transform
	end
	return body.From[name]
end
local function put(body: Body, name: string, j: Motor6D, to: CFrame)
	j.Transform = to
	body.To[name] = j.Transform
end
local A, rad = CFrame.Angles, math.rad
-- Kneeling when he stands still, bent knees under the walk when he moves, degrees.
type Fold = { Still: number, Moving: number }
local FOLD: { [string]: Fold } = {
	LeftHip = { Still = 88, Moving = 71 },
	LeftKnee = { Still = -100, Moving = -118 },
	LeftAnkle = { Still = 24, Moving = 59 },
	RightHip = { Still = 20, Moving = 71 },
	RightKnee = { Still = -112, Moving = -118 },
	RightAnkle = { Still = -20, Moving = 59 },
}

RunService.PreSimulation:Connect(function(dt)
	local eye = World.eye()
	for model, body in bodies :: { [Model]: Body } do
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if not (root and humanoid) or (root.Position - eye).Magnitude > 800 then
			continue
		end
		if humanoid.Health <= 0 then
			if body.Now ~= "" then -- limp, until a bot's next life gets it up again
				for _, t in body.Tracks do
					t:Stop(0)
				end
				body.Now = ""
			end
			continue
		end
		local busy = World.Busy[model]
		local vel = if busy then busy.Walk else root.AssemblyLinearVelocity
		local speed = Vector2.new(vel.X, vel.Z).Magnitude
		local pose = model:GetAttribute("Pose") :: string?
		local want = if humanoid.Sit then "Sit" elseif pose == "Prone" then "Idle" elseif humanoid.FloorMaterial == Enum.Material.Air and math.abs(vel.Y) > 8 then "Fall" elseif speed < 0.8 then "Idle" elseif speed < 13 then "Walk" else "Run"
		if want ~= body.Now then
			local old, new = body.Tracks[body.Now], body.Tracks[want]
			if old then
				old:Stop(0.18)
			end
			if new then
				new:Play(0.18)
			end
			body.Now = want
		end
		local track = body.Tracks[want]
		if track and (want == "Walk" or want == "Run") then
			local back = if vel:Dot(root.CFrame.LookVector) < -1 then -1 else 1
			track:AdjustSpeed(back * speed / (if want == "Run" then 17 else 9))
		end
		if speed > 1.5 and speed < 40 and want ~= "Sit" and math.abs(vel.Y) < 12 then
			body.Way += speed * dt
			if body.Way - body.Step > World.stride(speed) then
				body.Step = body.Way
				if (root.Position - eye).Magnitude < 120 then
					World.step(root.Position, speed, Pose.Kinds[pose or "Stand"].Quiet, false)
				end
			end
		end

		local soon = math.min(1, dt * 9)
		body.Low += ((if pose == "Crouch" then 1 else 0) - body.Low) * soon
		body.Flat += ((if pose == "Prone" then 1 else 0) - body.Flat) * soon
		body.Pitch += (((model:GetAttribute("Pitch") or 0) :: number) - body.Pitch) * math.min(1, dt * 12)
		local low, flat = body.Low, body.Flat
		local hips: Motor6D?, waist: Motor6D? = body.Legs.Root, body.Legs.Waist
		local tilt = 0 -- of the chest, which head and gun make up for
		if hips and waist then -- the server puts these two into a posture at once; here they get there smoothly
			body.Hips, body.Chest = body.Hips:Lerp(hips.C0, soon), body.Chest:Lerp(waist.C0, soon)
			put(body, "Root", hips, hips.C0:Inverse() * body.Hips * clip(body, "Root", hips))
			tilt = math.asin(math.clamp((body.Hips.Rotation * body.Chest.Rotation).LookVector.Y, -1, 1))
		end
		if low > 0.02 then
			local moving = math.clamp(speed / 3, 0, 1)
			for name, fold in FOLD :: { [string]: Fold } do
				local j = body.Legs[name]
				if j then
					put(body, name, j, clip(body, name, j):Lerp(A(rad(fold.Still), 0, 0), low * (1 - moving)) * A(rad(fold.Moving) * low * moving, 0, 0))
				end
			end
		end
		if flat > 0.02 then
			local crawl = math.sin(body.Way * 1.6) * math.clamp(speed, 0, 1)
			for side, sign in { Left = -1, Right = 1 } :: { [string]: number } do
				local up = math.max(0, -crawl * sign)
				for name, to in { Hip = A(0, 0, rad(12 + 16 * up) * sign), Knee = A(rad(-8 - 40 * up), 0, 0), Ankle = A(rad(-60), 0, 0) } :: { [string]: CFrame } do
					local j = body.Legs[side .. name]
					if j then
						put(body, side .. name, j, clip(body, side .. name, j):Lerp(to, flat))
					end
				end
			end
		end
		local mount = body.Mount
		if not mount or not mount.Parent then
			local gun = model:FindFirstChild("Gun")
			mount = gun and gun:FindFirstChild("GunMount", true) :: Motor6D?
			body.Mount = mount
			local handle = mount and mount.Part1
			if gun and handle then
				local function hold(name: string): Vector3
					for _, a in gun:GetDescendants() do
						if a.Name == name and a:IsA("Attachment") then
							return (handle.CFrame:PointToObjectSpace(a.WorldPosition))
						end
					end
					return Vector3.zero
				end
				local grip, fore = hold("Grip"), hold("Foregrip")
				local far = fore - grip
				-- no arm reaches the end of a long pump or rifle stock, so take it where the hand can get to
				body.Right, body.Left = grip, grip + far * math.min(1, 1.35 / math.max(far.Magnitude, 0.01))
			end
		end
		local seat = if mount or want ~= "Sit" then nil else humanoid.SeatPart
		local torso = body.Legs.Waist and body.Legs.Waist.Part1
		if seat and seat.Parent and torso then -- behind the gun or the wheel of a vehicle, with both hands on it
			local hull = (seat.Parent :: Model).PrimaryPart
			for _, side in if hull then { "Right", "Left" } else {} do
				local spot = seat.Parent:GetAttribute(seat.Name .. side)
				if hull and spot then
					local aim = torso.CFrame:ToObjectSpace(hull.CFrame)
					holdWith(body, side, aim * (spot :: Vector3), aim.Rotation)
				end
			end
			for _, name in Drive.Order do
				local pivot = seat.Parent:FindFirstChild(name .. "GunRoot")
				local right, left = seat.Parent:GetAttribute(name .. "Right"), seat.Parent:GetAttribute(name .. "Left")
				local gun = Config.Vehicles[seat.Parent:GetAttribute("Kind") :: string].Mounts[name]
				if pivot and pivot:IsA("BasePart") and right and left and gun.By == seat.Name then
					local aim = torso.CFrame:ToObjectSpace(pivot.CFrame)
					holdWith(body, "Right", aim * (right :: Vector3), aim.Rotation)
					holdWith(body, "Left", aim * (left :: Vector3), aim.Rotation)
				end
			end
		end
		local does = busy and busy.Does
		if does and torso then
			local aim = torso.CFrame:ToObjectSpace(root.CFrame)
			for side, at in { Right = aim * does.Right, Left = aim * does.Left } :: { [string]: CFrame } do
				holdWith(body, side, at.Position, at.Rotation)
			end
			local neck = body.Legs.Neck
			if neck then
				put(body, "Neck", neck, clip(body, "Neck", neck) * does.Look)
			end
		end
		if mount then
			local reloading = model:GetAttribute("Reloading") ~= nil
			local neck = body.Legs.Neck
			-- stand side-on behind a long gun: torso turned right, gun and head turned back to the front
			local blade = if Config.Weapons[(model:GetAttribute("Weapon") or "Rifle") :: string].Class == "Sidearm" then 0 else 0.42 * (1 - flat)
			if waist then
				put(body, "Waist", waist, waist.C0:Inverse() * body.Chest * clip(body, "Waist", waist) * A(0, -blade, 0))
			end
			-- lying down, the gun is held out in front of the face instead of against the chest
			mount.Transform = CFrame.new(0, 0.74 * flat, 0.26 * flat) * A(0, blade, 0) * A(body.Pitch - tilt - (if reloading then 0.35 else 0) - (if want == "Run" then 0.18 else 0), if want == "Run" then 0.5 else 0, if reloading then 0.4 else 0)
			local sign = model:GetAttribute("Sign") :: string?
			body.Said, body.Arm = sign or body.Said, body.Arm + ((if sign then 1 else 0) - body.Arm) * math.min(1, dt * 8)
			body.Ahead = A(0, blade, 0) * A((if body.Said == "Point" then body.Pitch else 0) - tilt, 0, 0)
			local gunAt = mount.C0 * mount.Transform * mount.C1:Inverse()
			holdWith(body, "Right", gunAt * body.Right, mount.C0.Rotation * mount.Transform.Rotation)
			holdWith(body, "Left", gunAt * body.Left, mount.C0.Rotation * mount.Transform.Rotation)
			if neck then
				put(body, "Neck", neck, clip(body, "Neck", neck) * A(0, blade, 0) * A(body.Pitch * 0.6 - tilt * 0.85, 0, 0))
			end
		end
	end
end)

-- The war goes on beyond the hills.
for _, name in { "Wind", "Battle" } do
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.Looped = Config.Sounds[name].Id, Config.Sounds[name].Volume, true
	s.SoundGroup = Options.Valley
	s.Parent = fx
	s:Play()
end
task.spawn(function()
	while true do
		task.wait(9 + math.random() * 22)
		local a = math.random() * math.pi * 2
		World.sound("Explosion", World.eye() + V(math.cos(a), 0.05, math.sin(a)) * (900 + math.random() * 500), 0.55 + math.random() * 0.2, 1.4)
	end
end)

return World
