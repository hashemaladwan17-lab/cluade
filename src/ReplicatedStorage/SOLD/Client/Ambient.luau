--!strict
-- Small signs of life, all client-side and driven by CollectionService tags:
--   SOLD_Spin    (Model or BasePart, attribute DegPerSec) slow rotation about its own Y axis
--   SOLD_Flicker (BasePart, attribute Style = Fire | Fluorescent | Bulb) light + glow flicker
--   SOLD_Pulse   (BasePart) gentle breathing glow
-- One Heartbeat loop; objects farther than ACTIVE_RANGE from the camera are skipped.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local ACTIVE_RANGE = 160

local Ambient = {}

type Spinner = { inst: Instance, base: CFrame, speed: number, angle: number }
type Flicker = { part: BasePart, light: Light?, base: number, baseT: number, style: string, offUntil: number, nextGlitch: number }
type Pulse = { part: BasePart, baseT: number, phase: number }

local function position(inst: Instance): Vector3?
	if inst:IsA("Model") then
		return inst:GetPivot().Position
	elseif inst:IsA("BasePart") then
		return inst.Position
	end
	return nil
end

function Ambient.start()
	local spinners: { [Instance]: Spinner } = {}
	local flickers: { [Instance]: Flicker } = {}
	local pulses: { [Instance]: Pulse } = {}
	local rng = Random.new()

	local function watch(tag: string, add: (Instance) -> (), store: { [Instance]: any })
		for _, i in CollectionService:GetTagged(tag) do
			add(i)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(add)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(i)
			store[i] = nil
		end)
	end

	watch("SOLD_Spin", function(i)
		local base = if i:IsA("Model") then i:GetPivot() elseif i:IsA("BasePart") then i.CFrame else nil
		if base then
			local speed = i:GetAttribute("DegPerSec")
			spinners[i] = { inst = i, base = base, speed = math.rad(if typeof(speed) == "number" then speed else 8), angle = 0 }
		end
	end, spinners)

	watch("SOLD_Flicker", function(i)
		if i:IsA("BasePart") then
			local light = i:FindFirstChildWhichIsA("Light")
			local style = i:GetAttribute("Style")
			flickers[i] = {
				part = i,
				light = light,
				base = if light then light.Brightness else 1,
				baseT = i.Transparency,
				style = if typeof(style) == "string" then style else "Bulb",
				offUntil = 0,
				nextGlitch = os.clock() + rng:NextNumber(2, 6),
			}
		end
	end, flickers)

	watch("SOLD_Pulse", function(i)
		if i:IsA("BasePart") then
			pulses[i] = { part = i, baseT = i.Transparency, phase = rng:NextNumber(0, math.pi * 2) }
		end
	end, pulses)

	local camera = workspace.CurrentCamera
	RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		local camPos = camera.CFrame.Position

		for _, s in spinners do
			local p = position(s.inst)
			if p and (p - camPos).Magnitude < ACTIVE_RANGE then
				s.angle = (s.angle + s.speed * dt) % (math.pi * 2)
				local cf = s.base * CFrame.Angles(0, s.angle, 0)
				if s.inst:IsA("Model") then
					s.inst:PivotTo(cf)
				else
					(s.inst :: BasePart).CFrame = cf
				end
			end
		end

		for _, f in flickers do
			if (f.part.Position - camPos).Magnitude > ACTIVE_RANGE then
				continue
			end
			local k = 1
			if f.style == "Fire" then
				k = 0.8 + 0.12 * math.sin(now * 7.3) + 0.08 * math.sin(now * 13.1 + 1.7)
			elseif f.style == "Fluorescent" then
				-- mostly steady, with an occasional stutter of quick blinks
				if now >= f.nextGlitch then
					f.offUntil = now + rng:NextNumber(0.04, 0.14)
					f.nextGlitch = now + (if rng:NextNumber() < 0.6 then rng:NextNumber(0.15, 0.4) else rng:NextNumber(3, 9))
				end
				k = if now < f.offUntil then 0.08 else 1
			else
				k = 0.92 + 0.08 * math.sin(now * 3.1) * math.sin(now * 1.3)
			end
			if f.light then
				f.light.Brightness = f.base * k
			end
			f.part.Transparency = f.baseT + (1 - f.baseT) * (1 - k) * 0.8
		end

		for _, p in pulses do
			if (p.part.Position - camPos).Magnitude < ACTIVE_RANGE then
				local k = 0.5 + 0.5 * math.sin(now * 1.6 + p.phase)
				p.part.Transparency = p.baseT + (1 - p.baseT) * 0.55 * k
			end
		end
	end)
end

return Ambient
