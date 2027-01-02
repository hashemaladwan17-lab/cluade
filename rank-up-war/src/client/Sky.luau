--!strict
-- Light, clouds, rain, snow and thunder, for the hour and the weather the server gives (server Sky).
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage.War.Config)
local Rules = require(ReplicatedStorage.War.Rules)
local Options = require(script.Parent.Options)
local World = require(script.Parent.World)

local battle = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Battle")
local V = Vector3.new
local Sky = {}

local air = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
air.Parent = Lighting
local grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect")
grade.Parent = Lighting
local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
clouds.Parent = workspace.Terrain

local function weather(): string
	return (battle:GetAttribute("Weather") :: string?) or "Clear"
end
function Sky.hour(): number
	return (battle:GetAttribute("Hour") :: number?) or Rules.hour(Config.Day, workspace:GetServerTimeNow() - ((battle:GetAttribute("Began") :: number?) or workspace:GetServerTimeNow()))
end
function Sky.clock(): string -- "0840"
	local h = Sky.hour()
	return ("%02d%02d"):format(h // 1, h % 1 * 60 // 1)
end
function Sky.text(): string -- "0840  RAIN"
	return Sky.clock() .. "  " .. weather():upper()
end

----------------------------------------------------------------------------------------------------
-- Light and air
----------------------------------------------------------------------------------------------------
local now: { [string]: number } = {} -- the weather as it is; it takes a while to become what the server says
for k, v in Config.Weather[weather()] :: any do
	if type(v) == "number" then
		now[k] = v
	end
end
local flash = 0
local function light()
	local l = Rules.light(Config.Light, Sky.hour())
	Lighting.ClockTime = Sky.hour()
	Lighting.Brightness = l.Sun * now.Sun
	Lighting.OutdoorAmbient, Lighting.Ambient = l.Sky, l.Room
	grade.TintColor = l.Tint
	grade.Saturation = 0.06 - (1 - now.Sun) * 0.16 -- grey weather, grey colours
	air.Density, air.Haze = now.Density, now.Haze
	air.Offset = 0.15 * math.clamp((0.7 - now.Density) * 4, 0, 1) -- in fog nothing stands out against the sky
	local grey = Color3.new(l.Air.R * 0.9, l.Air.G * 0.9, l.Air.B * 0.9):Lerp(Color3.new(l.Sky.B, l.Sky.B, l.Sky.B):Lerp(l.Air, 0.5), 1 - now.Sun)
	air.Color, air.Decay = l.Air:Lerp(grey, 1 - now.Sun), l.Far
	clouds.Cover, clouds.Density = now.Cover, now.Thick
	clouds.Color = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(120, 124, 130), 1 - now.Sun)
	Lighting.ExposureCompensation = l.Lift
end
light()
task.spawn(function()
	while true do
		task.wait(1) -- often enough that you don't see shadows jump at night, when the hours go faster
		local want: any = Config.Weather[weather()]
		for k in now do
			now[k] += (want[k] - now[k]) * 0.03 -- about half a minute
		end
		light()
	end
end)

----------------------------------------------------------------------------------------------------
-- Rain and snow: 49 squares around you, each falling as far as the roof or the ground under it, so houses stay dry
----------------------------------------------------------------------------------------------------
local STEP, SIDE, TOP = 10, 3, 42 -- studs a square, squares each way, studs over your head
local FALL = { Rain = 105, Snow = 13 } -- studs a second
local fx = workspace:WaitForChild("Fx")
local rays = RaycastParams.new()
rays.FilterDescendantsInstances = { fx, workspace:WaitForChild("Soldiers") }

type Square = { Part: Part, Drops: ParticleEmitter }
local squares: { Square } = {}
local function falls(e: any, snow: boolean) -- what comes out of a square
	e.Color, e.Transparency = ColorSequence.new(if snow then Color3.fromRGB(236, 240, 244) else Color3.fromRGB(196, 206, 216)), NumberSequence.new(if snow then 0.15 else 0.45)
	e.Size, e.Squash = NumberSequence.new(if snow then 0.16 else 0.6), NumberSequence.new(if snow then 0 else -2.4) -- the long side of a drop lies along the way it falls
	e.Speed = NumberRange.new(if snow then FALL.Snow * 0.8 else FALL.Rain, if snow then FALL.Snow * 1.2 else FALL.Rain)
	e.SpreadAngle = if snow then Vector2.new(14, 14) else Vector2.new(1.5, 1.5)
end
local snowing = false
local function square(): Square
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency = true, false, false, false, false, 1
	p.Size = V(STEP, STEP, 0.2)
	local e: any = Instance.new("ParticleEmitter")
	e.Texture, e.Orientation = "rbxasset://textures/particles/sparkles_main.dds", Enum.ParticleOrientation.VelocityParallel
	falls(e, snowing)
	e.EmissionDirection, e.LightInfluence, e.LightEmission = Enum.NormalId.Front, 1, 0
	e.Rate = 0
	e.Parent = p
	p.Parent = fx
	return { Part = p, Drops = e }
end
local splashes, nextSplash = {} :: { { At: Attachment, Drop: ParticleEmitter } }, 0
local function splash(at: Vector3)
	nextSplash = nextSplash % 12 + 1
	local s = splashes[nextSplash]
	if not s then
		local a = Instance.new("Attachment")
		a.Parent = workspace.Terrain
		local e: any = Instance.new("ParticleEmitter")
		e.Enabled, e.Texture = false, "rbxasset://textures/particles/smoke_main.dds"
		e.Color, e.Transparency = ColorSequence.new(Color3.fromRGB(206, 214, 220)), NumberSequence.new(0.5, 1)
		e.Size, e.Lifetime, e.Speed = NumberSequence.new(0.08, 0.3), NumberRange.new(0.12, 0.2), NumberRange.new(2, 4)
		e.SpreadAngle, e.LightInfluence = Vector2.new(50, 50), 1
		e.Parent = a
		s = { At = a, Drop = e }
		splashes[nextSplash] = s
	end
	s.At.WorldPosition = at
	s.Drop:Emit(2)
end

local loop: Sound? = nil
local muffle: EqualizerSoundEffect? = nil
if Config.Sounds.Rain.Id ~= "" then
	local s, eq = Instance.new("Sound"), Instance.new("EqualizerSoundEffect")
	s.SoundId, s.Looped, s.Volume, s.SoundGroup = Config.Sounds.Rain.Id, true, 0, Options.Valley
	eq.LowGain, eq.MidGain = 0, 0
	eq.Parent, s.Parent = s, SoundService
	loop, muffle = s, eq
end

local turn, roof = 0, 0 -- which square is looked after next; and whether you are under one, 0 to 1
RunService.Heartbeat:Connect(function(dt)
	local snow = now.Snow > now.Rain
	local wet = math.max(0, math.max(now.Rain, now.Snow) - 0.05)
	if snow ~= snowing and wet > 0 then
		snowing = snow
		for _, s in squares do
			falls(s.Drops, snow)
		end
	end
	local fall = if snow then FALL.Snow else FALL.Rain
	local eye = World.eye()
	if wet <= 0 then
		if squares[1] and squares[1].Drops.Rate > 0 then
			for _, s in squares do
				s.Drops.Rate = 0
			end
		end
		if loop then
			loop.Playing = false
		end
		return
	end
	local wide = SIDE * 2 + 1
	local cx, cz = math.round(eye.X / STEP), math.round(eye.Z / STEP)
	local lean = workspace.GlobalWind / (if snow then FALL.Snow * 2 else fall) -- studs downwind for each stud it falls
	local down = V(lean.X, -1, lean.Z)
	for _ = 1, 3 do -- every square about four times a second
		turn = turn % (wide * wide) + 1
		local s = squares[turn]
		if not s then
			s = square()
			squares[turn] = s
		end
		-- a square keeps to its place in the world while you walk, or the drops in it would jump
		local gx, gz = (turn - 1) % wide, (turn - 1) // wide
		local x, z = cx - SIDE + (gx - cx + SIDE) % wide, cz - SIDE + (gz - cz + SIDE) % wide
		local from = V(x * STEP, eye.Y, z * STEP) - down * TOP
		local far = TOP + 40
		for corner = 0, 3 do -- the edge of a roof can run through a square
			local hit = workspace:Raycast(from + V((corner % 2 - 0.5) * STEP * 0.7, 0, (corner // 2 - 0.5) * STEP * 0.7), down * far, rays)
			far = if hit then math.min(far, hit.Distance) else far
		end
		s.Part.CFrame = CFrame.lookAlong(from, down, Vector3.zAxis)
		s.Drops.Lifetime = NumberRange.new(far / (fall * if snow then 1.2 else 1))
		s.Drops.Rate = (if math.abs(x - cx) < 2 and math.abs(z - cz) < 2 then 150 else 50) * wet * (if snow then 0.2 else 1) -- the near ones are those you see one by one
	end
	for _ = 1, 2 do
		local a, r = math.random() * math.pi * 2, 3 + math.random() * 22
		local hit = workspace:Raycast(eye + V(math.cos(a) * r, TOP, math.sin(a) * r), V(0, -TOP - 30, 0), rays)
		if hit and not snow and math.random() < wet then
			splash(hit.Position + hit.Normal * 0.05)
		end
	end
	local over = workspace:Raycast(eye, V(0, TOP, 0), rays) ~= nil
	roof += ((if over then 1 else 0) - roof) * math.min(1, dt * 4)
	if loop and muffle then
		loop.Playing = not snow
		loop.Volume = Config.Sounds.Rain.Volume * wet * (1 - 0.35 * roof)
		muffle.HighGain = -20 * roof
	end
end)

----------------------------------------------------------------------------------------------------
-- Thunder and crows
----------------------------------------------------------------------------------------------------
task.spawn(function()
	while true do
		task.wait(8 + math.random() * 20)
		if now.Rain > 0.85 and weather() == "Storm" then
			local d = 900 + math.random() * 2600
			flash = 0.8 * (1 - d / 4500)
			World.sound("Thunder", World.eye() + V(math.random() - 0.5, 0.2, math.random() - 0.5).Unit * d, 0.85 + math.random() * 0.3)
			local base = Lighting.ExposureCompensation
			while flash > 0.02 do
				Lighting.ExposureCompensation = base + flash
				flash *= 0.8
				RunService.Heartbeat:Wait()
			end
			Lighting.ExposureCompensation = base
		elseif now.Rain < 0.1 and now.Snow < 0.1 and Sky.hour() > Config.Day.Dawn and Sky.hour() < Config.Day.Dusk then
			local a = math.random() * math.pi * 2
			World.sound("Crows", World.eye() + V(math.cos(a) * 160, 40, math.sin(a) * 160), 0.9 + math.random() * 0.2)
		end
	end
end)

return Sky
