--!strict
-- Knows which area the local player is in. On change it eases the lighting grade to that
-- area's preset and shows a quiet title card. Purely visual: nothing here is gameplay-critical.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Palette = require(ReplicatedStorage.SOLD.Shared.Palette)
local Zones = require(ReplicatedStorage.SOLD.Shared.Zones)
local C, F = Palette.Colors, Palette.Fonts

local ZoneController = {}
ZoneController.Current = nil :: string?

local BLEND = TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local CARD_IN = TweenInfo.new(0.8, Enum.EasingStyle.Quad)
local CARD_OUT = TweenInfo.new(1.2, Enum.EasingStyle.Quad)
local CARD_HOLD = 2.8
local REPEAT_AFTER = 20 -- seconds before the same area's card can show again

local function findZone(pos: Vector3): Zones.Zone?
	for _, z in Zones.List do
		if pos.X >= z.Min.X and pos.X <= z.Max.X and pos.Y >= z.Min.Y and pos.Y <= z.Max.Y and pos.Z >= z.Min.Z and pos.Z <= z.Max.Z then
			return z
		end
	end
	return nil
end

local function applyPreset(name: string)
	local p = Zones.Presets[name]
	if not p then
		return
	end
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm then
		TweenService:Create(atm, BLEND, { Density = p.AtmosphereDensity, Color = p.AtmosphereColor, Decay = p.AtmosphereDecay, Haze = p.AtmosphereHaze }):Play()
	end
	local cc = Lighting:FindFirstChild("ZoneGrade")
	if cc and cc:IsA("ColorCorrectionEffect") then
		TweenService:Create(cc, BLEND, { TintColor = p.Tint, Contrast = p.Contrast, Saturation = p.Saturation, Brightness = p.Brightness }):Play()
	end
	TweenService:Create(Lighting, BLEND, { Ambient = p.Ambient }):Play()
end

-- Title card: small mono kicker, serif title, thin gold rule over a soft dark band.
-- Each element fades on its own (no CanvasGroup: cheaper on mobile, no render-texture).
type Card = { kicker: TextLabel, title: TextLabel, rule: Frame, band: Frame }

local BAND_ALPHA = 0.45

local function buildCard(parent: Instance): Card
	local gui = Instance.new("ScreenGui")
	gui.Name = "SOLD_ZoneCard"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	gui.Parent = parent
	local root = Instance.new("Frame")
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Position = UDim2.fromScale(0.5, 0.16)
	root.Size = UDim2.fromScale(0.6, 0.12)
	root.BackgroundTransparency = 1
	root.Parent = gui
	local band = Instance.new("Frame")
	band.Size = UDim2.fromScale(1, 1.2)
	band.Position = UDim2.fromScale(0, -0.1)
	band.BackgroundColor3 = C.NearBlack
	band.BackgroundTransparency = 1
	band.BorderSizePixel = 0
	band.ZIndex = 0
	band.Parent = root
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0),
		NumberSequenceKeypoint.new(0.7, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = band
	local kicker = Instance.new("TextLabel")
	kicker.BackgroundTransparency = 1
	kicker.Size = UDim2.fromScale(1, 0.24)
	kicker.FontFace = F.Mono
	kicker.TextScaled = true
	kicker.TextColor3 = C.Champagne
	kicker.TextTransparency = 1
	kicker.Parent = root
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromScale(0, 0.26)
	title.Size = UDim2.fromScale(1, 0.56)
	title.FontFace = F.Serif
	title.TextScaled = true
	title.TextColor3 = C.Ivory
	title.TextTransparency = 1
	title.Parent = root
	local rule = Instance.new("Frame")
	rule.AnchorPoint = Vector2.new(0.5, 0)
	rule.Position = UDim2.fromScale(0.5, 0.9)
	rule.Size = UDim2.new(0.08, 0, 0, 2)
	rule.BorderSizePixel = 0
	rule.BackgroundColor3 = C.Champagne
	rule.BackgroundTransparency = 1
	rule.Parent = root
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 64
	limit.Parent = title
	local klimit = Instance.new("UITextSizeConstraint")
	klimit.MaxTextSize = 18
	klimit.Parent = kicker
	return { kicker = kicker, title = title, rule = rule, band = band }
end

local function fadeCard(card: Card, info: TweenInfo, visible: boolean)
	local t = if visible then 0 else 1
	TweenService:Create(card.kicker, info, { TextTransparency = t }):Play()
	TweenService:Create(card.title, info, { TextTransparency = t }):Play()
	TweenService:Create(card.rule, info, { BackgroundTransparency = t }):Play()
	TweenService:Create(card.band, info, { BackgroundTransparency = if visible then BAND_ALPHA else 1 }):Play()
end

-- The reveal shows another area than the one the player stands in: let it pin a preset.
local override: string? = nil
function ZoneController.setOverride(zoneId: string?)
	override = zoneId
	if zoneId then
		for _, z in Zones.List do
			if z.Id == zoneId then
				applyPreset(z.Preset)
			end
		end
	else
		ZoneController.Current = nil -- the poll re-applies the player's real area
	end
end

function ZoneController.start()
	local player = Players.LocalPlayer
	local card = buildCard(player:WaitForChild("PlayerGui"))
	local showToken = 0
	local lastShown: { [string]: number } = {}

	local function show(z: Zones.Zone)
		showToken += 1
		local token = showToken
		card.kicker.Text = z.Subtitle
		card.title.Text = z.Title
		fadeCard(card, CARD_IN, true)
		task.delay(CARD_HOLD, function()
			if token == showToken then
				fadeCard(card, CARD_OUT, false)
			end
		end)
	end

	task.spawn(function()
		while true do
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hrp and hrp:IsA("BasePart") then
				local z = findZone(hrp.Position)
				if z and z.Id ~= ZoneController.Current and not override then
					ZoneController.Current = z.Id
					applyPreset(z.Preset)
					local now = os.clock()
					if now - (lastShown[z.Id] or -math.huge) > REPEAT_AFTER then
						lastShown[z.Id] = now
						show(z)
					end
				end
			end
			task.wait(0.3)
		end
	end)
end

return ZoneController
