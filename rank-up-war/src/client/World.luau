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
local Gait = require(ReplicatedStorage.War.Gait)
local Hands = require(ReplicatedStorage.War.Hands)
local Pose = require(ReplicatedStorage.War.Pose)
local Rules = require(ReplicatedStorage.War.Rules)

local Options = require(script.Parent.Options)

local me = Players.LocalPlayer
local field = workspace:WaitForChild("Soldiers")
local World = {
	Shake = 0,
	Pressed = 0, -- how hard enemy fire presses on you, 0 to 1
	Flashed = -math.huge, -- when you last saw the sun in a scope that was pointed at you, see Lasers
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

local rumble: HapticEffect? = nil
-- Shakes the view, and from a wound or a near blast on the gamepad or phone in your hands too. n: about 0.1 to 1.6
function World.jolt(n: number)
	if n >= 0.3 and World.Shake < 0.25 and Options.get("Shake") > 0 then
		local r = rumble or Instance.new("HapticEffect")
		r.Type = if n > 0.7 then Enum.HapticEffectType.GameplayExplosion else Enum.HapticEffectType.GameplayCollision
		r.Parent = workspace
		r:Play()
		rumble = r
	end
	World.Shake = math.max(World.Shake, n)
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
		-- what the blast drives along the ground, and the column that is still there when everything has come down
		Ground = emitter(at, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(112, 100, 82)), Transparency = fade(0.35), Lifetime = NumberRange.new(0.7, 1.6), Speed = NumberRange.new(30, 66), SpreadAngle = Vector2.new(88, 88), Drag = 6 }),
		Column = emitter(at, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(58, 54, 50), Color3.fromRGB(104, 100, 94)), Transparency = fade(0.45), Lifetime = NumberRange.new(5, 10), Speed = NumberRange.new(3, 13), SpreadAngle = Vector2.new(16, 16), Drag = 0.6, Acceleration = V(0, 1.2, 0), WindAffectsDrag = true }),
		Light = glow(at, Color3.fromRGB(255, 176, 100), 50, 8),
	}
end)
function World.blast(at: Vector3, size: number?)
	local k = size or 1
	World.sound("Explosion", at, 1.1 - k * 0.12, 0.5 + k * 0.5)
	local b = blasts()
	b.At.WorldCFrame = CFrame.lookAlong(at, V(0, 1, 0))
	b.Fire.Size, b.Smoke.Size = grow(3 * k, 8 * k), grow(4 * k, 17 * k)
	local d = (at - World.eye()).Magnitude
	b.Fire:Emit(10)
	b.Smoke:Emit(26)
	if d < 500 then -- beyond that it is a few pixels
		b.Ground.Size = grow(2 * k, 9 * k)
		b.Ground:Emit(16)
		b.Dirt:Emit(34)
	end
	if k >= 0.9 then
		b.Column.Size = grow(5 * k, 20 * k)
		b.Column:Emit(9)
	end
	blink(b.Light, 0.1)
	World.jolt(math.clamp(1.4 * k - d / 130, 0, 1.6))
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
				World.jolt(0.16 * (1 - miss / 14))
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
		World.jolt(math.clamp(0.8 - (from - World.eye()).Magnitude / 120, 0, 0.8))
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

-- The next sound of a reload, once it is due. heard: how many there were. at: nil for your own.
function World.work(gun: Hands.Gun, t: number, empty: boolean, shells: number, heard: number, at: Vector3?): number
	if Config.Sounds.MagOut.Id == "" then -- all of it in one
		if heard == 0 then
			World.sound("Reload", at)
		end
		return 1
	end
	local next = Hands.sounds(gun, empty, shells)[heard + 1]
	if next and t >= next[1] then
		World.sound(next[2], at, 0.96 + math.random() * 0.08)
		return heard + 1
	end
	return heard
end

-- Another soldier fired.
local count = 0
local worked: { [Model]: number } = {} -- when he last fired a gun whose bolt or pump is worked by hand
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
	if model and w.Works then
		worked[model] = os.clock()
	end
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
type Body = {
	Root: BasePart,
	Humanoid: Humanoid,
	Joints: { [string]: Motor6D },
	Rest: Vector3, -- the hips of an upright body
	Build: Gait.Build,
	Walk: Gait.Walk,
	Wait: number, -- seconds since he was last moved, see `often`
	Mount: Motor6D?,
	Right: Vector3, -- where the hands hold the gun
	Left: Vector3,
	Gun: Hands.Gun?, -- for his hands at it, in its own space
	Space: CFrame, -- which is this, seen from the part the gun hangs by
	Mag: Motor6D?,
	Rounds: number?, -- left in it when he began to reload, nil while he doesn't
	Since: number, -- when that was
	Takes: number, -- and how long it goes on
	Heard: number, -- sounds of it so far
	Low: number, -- 0 to 1: how far into a crouch
	Flat: number, -- into lying down
	Air: number, -- off the ground
	Port: number, -- with his gun across his chest, as he runs
	Pitch: number,
	Said: string, -- the last sign he made, see Pose.Signs, and how far his arm is up for it
	Arm: number,
	Ahead: CFrame, -- straight ahead, for a chest that stands turned
	Hips: CFrame, -- where the server put them, eased
	Chest: CFrame,
	Way: number, -- studs crawled
}
local bodies: { [Model]: Body } = {}

local function adopt(model: Model)
	if model.Name == "Drone" or (model.Name == me.Name and not model:GetAttribute("Bot")) then
		return
	end
	local humanoid = model:WaitForChild("Humanoid", 10) :: Humanoid?
	local root = model:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	local joints: { [string]: Motor6D } = {}
	for _, j in model:GetDescendants() do
		if j:IsA("Motor6D") then
			joints[j.Name] = j
		end
	end
	if not (humanoid and root) then
		return
	end
	for _, name in { "Root", "Waist", "Neck", "LeftHip", "LeftKnee", "LeftAnkle", "RightHip", "RightKnee", "RightAnkle" } do
		if not joints[name] or not joints[name].Part1 then
			return -- not a body that can walk
		end
	end
	local rest = ((joints.Root:GetAttribute("Rest") or joints.Root.C0) :: CFrame).Position
	bodies[model] = {
		Root = root,
		Humanoid = humanoid,
		Joints = joints,
		Rest = rest,
		Build = Gait.build(joints, rest, humanoid.HipHeight + root.Size.Y / 2, (joints.LeftAnkle.Part1 :: BasePart).Size.Y),
		Walk = Gait.new(),
		Wait = math.random(),
		Mount = nil,
		Right = Vector3.zero,
		Left = Vector3.zero,
		Gun = nil,
		Space = CFrame.identity,
		Mag = nil,
		Rounds = nil,
		Since = 0,
		Takes = 1,
		Heard = 0,
		Low = 0,
		Flat = 0,
		Air = 0,
		Port = 0,
		Pitch = 0,
		Said = "",
		Arm = 0,
		Ahead = CFrame.identity,
		Hips = joints.Root.C0,
		Chest = joints.Waist.C0,
		Way = 0,
	}
end
field.ChildAdded:Connect(function(m)
	if m:IsA("Model") then
		adopt(m)
	end
end)
field.ChildRemoved:Connect(function(m)
	(bodies :: any)[m], (worked :: any)[m] = nil, nil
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
	local s, e, w = body.Joints[side .. "Shoulder"], body.Joints[side .. "Elbow"], body.Joints[side .. "Wrist"]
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

local A, rad = CFrame.Angles, math.rad
-- Legs that are not walking: on one knee, on a seat, in the air.
local BENT: { [string]: { [string]: CFrame } } = {
	Kneel = { LeftHip = A(rad(88), 0, 0), LeftKnee = A(rad(-100), 0, 0), LeftAnkle = A(rad(24), 0, 0), RightHip = A(rad(20), 0, 0), RightKnee = A(rad(-112), 0, 0), RightAnkle = A(rad(-20), 0, 0) },
	Sit = { LeftHip = A(rad(88), 0, rad(-5)), LeftKnee = A(rad(-88), 0, 0), LeftAnkle = CFrame.identity, RightHip = A(rad(88), 0, rad(5)), RightKnee = A(rad(-88), 0, 0), RightAnkle = CFrame.identity },
	Air = { LeftHip = A(rad(38), 0, 0), LeftKnee = A(rad(-55), 0, 0), LeftAnkle = A(rad(-18), 0, 0), RightHip = A(rad(10), 0, 0), RightKnee = A(rad(-38), 0, 0), RightAnkle = A(rad(-28), 0, 0) },
}
local tread = RaycastParams.new() -- feet go through water
tread.FilterDescendantsInstances = { field, fx }
tread.IgnoreWater = true
local function floor(at: Vector3): (number?, Vector3?)
	local hit = workspace:Raycast(at + V(0, 2.8, 0), V(0, -5.8, 0), tread)
	if hit then
		return hit.Position.Y, hit.Normal
	end
	return nil, nil
end
local function level(): (number?, Vector3?) -- too far off to see what he treads on
	return nil, nil
end

-- One soldier, `dt` seconds on. `frame`: seconds until this is seen. `near`: how many studs away he looks to be.
local function move(model: Model, body: Body, dt: number, frame: number, near: number)
	local root, humanoid, joints, walk = body.Root, body.Humanoid, body.Joints, body.Walk
	if humanoid.Health <= 0 then -- limp, until a bot's next life gets it up again
		walk.Placed, body.Air, body.Port = false, 0, 0
		return
	end
	local busy = World.Busy[model]
	local vel = if busy then busy.Walk else root.AssemblyLinearVelocity
	local speed = Vector2.new(vel.X, vel.Z).Magnitude
	local pose = model:GetAttribute("Pose") :: string?
	local sits = humanoid.Sit
	local build = body.Build
	local aloft = not sits and math.abs(vel.Y) > (if near < 90 then 4 else 16) and (near >= 90 or not workspace:Raycast(root.Position, V(0, -build.Stand - 0.9, 0), tread))

	local soon = math.min(1, dt * 9)
	body.Low += ((if pose == "Crouch" then 1 else 0) - body.Low) * soon
	body.Flat += ((if pose == "Prone" then 1 else 0) - body.Flat) * soon
	body.Air += ((if aloft then 1 else 0) - body.Air) * soon
	body.Pitch += (((model:GetAttribute("Pitch") or 0) :: number) - body.Pitch) * math.min(1, dt * 12)
	local low, flat, air = body.Low, body.Flat, body.Air
	local hips, waist, neck = joints.Root, joints.Waist, joints.Neck
	-- the server puts hips and chest into a posture at once; here they get there smoothly, and move with his steps
	body.Hips, body.Chest = body.Hips:Lerp(hips.C0, soon), body.Chest:Lerp(waist.C0, soon)
	local walks = not sits and flat < 0.97 and air < 0.97
	local hipsGo: CFrame, chestGoes: CFrame = CFrame.identity, CFrame.identity
	local here = root.CFrame + (if busy then Vector3.zero else vel * frame)
	if walks then
		Gait.walk(walk, build, dt, here, vel, low, body.Rest.Y - body.Hips.Y, if near < 90 then floor else level)
		local on = (1 - flat) * (1 - air)
		hipsGo, chestGoes = CFrame.identity:Lerp(walk.Hips, on), CFrame.identity:Lerp(walk.Chest, on)
		if walk.Landed and speed > 1.5 and near < 120 then
			World.step(walk.Landed + V(0, 1, 0), speed, Pose.Kinds[pose or "Stand"].Quiet, false)
		end
	else
		walk.Placed = false
	end
	local breath = math.sin(os.clock() * 1.5 + body.Rest.X * 1e4) * 0.012 * (1 - flat)
	local pelvis = body.Hips * hipsGo
	local chest = body.Chest * chestGoes * A(breath, 0, 0)
	local tilt = math.asin(math.clamp((pelvis.Rotation * chest.Rotation).LookVector.Y, -1, 1)) -- of the chest, which head and gun make up for
	hips.Transform = hips.C0:Inverse() * pelvis

	if sits then
		for name, to in BENT.Sit do
			joints[name].Transform = to
		end
	else
		local still = low * (1 - flat) * (1 - math.clamp(walk.Speed / 3, 0, 1))
		local under = here * pelvis * hips.C1:Inverse()
		local crawl = 0
		if flat > 0.02 then
			body.Way += speed * dt
			crawl = math.sin(body.Way * 1.6) * math.clamp(speed, 0, 1)
			if speed > 1.5 and near < 120 and (body.Way % 3) < speed * dt then
				World.step(root.Position, speed, Pose.Kinds.Prone.Quiet, false)
			end
		end
		for _, side in { "Left", "Right" } do
			local h, k, a = joints[side .. "Hip"], joints[side .. "Knee"], joints[side .. "Ankle"]
			local hip, knee, ankle = CFrame.identity, CFrame.identity, CFrame.identity
			if walks then
				local foot = if side == "Left" then walk.Left else walk.Right
				hip, knee, ankle = Gait.leg(h, k, a, under, Gait.ankle(foot, build), Gait.knee(foot, under))
			end
			for shape, by in { Kneel = still, Air = air } :: { [string]: number } do
				if by > 0.02 then
					local to = BENT[shape]
					hip = hip:Lerp(to[side .. "Hip"], by)
					knee = knee:Lerp(to[side .. "Knee"], by)
					ankle = ankle:Lerp(to[side .. "Ankle"], by)
				end
			end
			if flat > 0.02 then
				local sign = if side == "Left" then -1 else 1
				local up = math.max(0, -crawl * sign)
				hip = hip:Lerp(A(0, 0, rad(12 + 16 * up) * sign), flat)
				knee = knee:Lerp(A(rad(-8 - 40 * up), 0, 0), flat)
				ankle = ankle:Lerp(A(rad(-60), 0, 0), flat)
			end
			h.Transform, k.Transform, a.Transform = hip, knee, ankle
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
			local joint = gun:FindFirstChild("MagJoint", true)
			local space = handle.CFrame:ToObjectSpace((gun :: Model):GetPivot())
			body.Mag, body.Space = if joint and joint:IsA("Motor6D") then joint else nil, space
			local action = Config.Action[(model:GetAttribute("Weapon") or "Rifle") :: string]
			body.Gun = Hands.gun(action, space:PointToObjectSpace(body.Left), if body.Mag then space:PointToObjectSpace(body.Mag.C0.Position) else nil)
		end
	end
	local torso = waist.Part1 :: BasePart
	local blade, look: CFrame = 0, A(body.Pitch * 0.6 - tilt * 0.85, 0, 0)
	if mount then
		local kind = Config.Weapons[(model:GetAttribute("Weapon") or "Rifle") :: string]
		local rounds = model:GetAttribute("Reloading") :: number?
		if rounds ~= body.Rounds then
			body.Rounds = rounds
			body.Heard, body.Since, body.Takes = 0, os.clock(), Rules.weapon(Config, (model:GetAttribute("Code") or kind.Id) :: string).Reload * 0.94
			if body.Mag then
				body.Mag.Transform = CFrame.identity
			end
		end
		local work: Hands.Work? = nil
		local cycle = (os.clock() - (worked[model] or 0)) * kind.Rpm / 60
		if body.Gun and rounds then
			local done, shells = (os.clock() - body.Since) / body.Takes, math.max(1, kind.Mag - rounds)
			work = Hands.reload(body.Gun, done, rounds == 0, shells)
			if near < 60 then
				body.Heard = World.work(body.Gun, done, rounds == 0, shells, body.Heard, root.Position)
			end
		elseif body.Gun and kind.Works and cycle < 1 then
			work = Hands.cycle(body.Gun, cycle)
		end
		-- stand side-on behind a long gun: torso turned right, gun and head turned back to the front
		blade = if kind.Class == "Sidearm" then 0 else 0.42 * (1 - flat)
		body.Port += ((if speed > 13 and flat < 0.5 and vel:Dot(root.CFrame.LookVector) > speed * 0.5 then 1 else 0) - body.Port) * math.min(1, dt * 7)
		local port = body.Port
		-- lying down, the gun is held out in front of the face instead of against the chest
		mount.Transform = CFrame.new(0, 0.74 * flat, 0.26 * flat) * A(0, blade, 0) * A(body.Pitch * (1 - port) - tilt - 0.18 * port, 0.5 * port, 0) * (if work then work.Turn else CFrame.identity)
		local sign = model:GetAttribute("Sign") :: string?
		body.Said, body.Arm = sign or body.Said, body.Arm + ((if sign then 1 else 0) - body.Arm) * math.min(1, dt * 8)
		body.Ahead = A(0, blade, 0) * A((if body.Said == "Point" then body.Pitch else 0) - tilt, 0, 0)
		local gunAt = mount.C0 * mount.Transform * mount.C1:Inverse()
		local right, left = body.Right, body.Left
		if work then
			right += body.Space:VectorToWorldSpace(work.Right)
			left = body.Space * work.Left
			local shoulder = gunAt:PointToObjectSpace(joints.LeftShoulder.C0.Position)
			local way = left - shoulder
			local short = way * math.min(0, 1.4 / math.max(way.Magnitude, 0.01) - 1) -- what his arm is too short by to reach his belt
			left += short
			if body.Mag then
				local out = work.Mag or Vector3.zero
				local gone = body.Space:VectorToWorldSpace(out) + short * math.min(1, out.Magnitude * 2)
				body.Mag.Transform = CFrame.new((body.Mag.C0:VectorToObjectSpace(gone)))
			end
		end
		holdWith(body, "Right", gunAt * right, mount.C0.Rotation * mount.Transform.Rotation)
		holdWith(body, "Left", gunAt * left, mount.C0.Rotation * mount.Transform.Rotation)
	elseif busy and busy.Does then
		local does = busy.Does
		local aim = torso.CFrame:ToObjectSpace(root.CFrame)
		for side, at in { Right = aim * does.Right, Left = aim * does.Left } :: { [string]: CFrame } do
			holdWith(body, side, at.Position, at.Rotation)
		end
		look = does.Look
	end
	local seat = if sits and not mount then humanoid.SeatPart else nil
	if seat and seat.Parent then -- behind the gun or the wheel of a vehicle, with both hands on it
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
	waist.Transform = waist.C0:Inverse() * chest * A(0, -blade, 0)
	neck.Transform = A(0, blade, 0) * look
end

-- Nobody can tell whether a soldier 200 studs away moves his legs 60 times a second or 15, or what those behind you do.
local function often(near: number, ahead: boolean): number -- seconds between two looks at him
	if near < 30 then
		return 0
	elseif not ahead then
		return 0.2
	end
	return if near < 80 then 0 elseif near < 160 then 1 / 30 elseif near < 320 then 1 / 15 else 1 / 8
end
RunService.PreSimulation:Connect(function(dt)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local eye, look, zoom = cam.CFrame.Position, cam.CFrame.LookVector, cam.FieldOfView / 70
	for model, body in bodies :: { [Model]: Body } do
		local away = body.Root.Position - eye
		local far = away.Magnitude
		if far < 800 then
			body.Wait += dt
			if body.Wait >= often(far * zoom, away:Dot(look) > far * 0.45) then
				move(model, body, math.min(body.Wait, 0.25), dt, far * zoom)
				body.Wait = 0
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
