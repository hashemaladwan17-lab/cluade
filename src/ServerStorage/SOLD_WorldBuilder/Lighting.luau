-- Global lighting for SOLD!: enclosed building at night, lit only by its own fixtures.
-- Per-area grading is done on the client (WorldClient/ZoneController) from Shared.Zones presets.

return function(Kit)
	local Lighting = game:GetService("Lighting")
	local Zones = require(game:GetService("ReplicatedStorage").SOLD.Shared.Zones)
	local p = Zones.Presets.Warehouse

	for _, c in Lighting:GetChildren() do
		c:Destroy()
	end

	Lighting.ClockTime = 0.5
	Lighting.GeographicLatitude = 30
	Lighting.Brightness = 0
	Lighting.Ambient = p.Ambient
	Lighting.OutdoorAmbient = Color3.fromRGB(16, 17, 22)
	Lighting.EnvironmentDiffuseScale = 0.25
	Lighting.EnvironmentSpecularScale = 0.8
	Lighting.ExposureCompensation = 0.75
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.3
	Lighting.FogEnd = 100000

	local sky = Instance.new("Sky")
	sky.StarCount = 1500
	sky.CelestialBodiesShown = false
	sky.Parent = Lighting

	local atm = Instance.new("Atmosphere")
	atm.Density = p.AtmosphereDensity
	atm.Offset = 0.05
	atm.Color = p.AtmosphereColor
	atm.Decay = p.AtmosphereDecay
	atm.Glare = 0
	atm.Haze = p.AtmosphereHaze
	atm.Parent = Lighting

	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.35
	bloom.Size = 20
	bloom.Threshold = 1.5
	bloom.Parent = Lighting

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "ZoneGrade"
	cc.Brightness = p.Brightness
	cc.Contrast = p.Contrast
	cc.Saturation = p.Saturation
	cc.TintColor = p.Tint
	cc.Parent = Lighting

	-- Player camera / movement feel for a walkable interior.
	local sp = game:GetService("StarterPlayer")
	sp.CameraMaxZoomDistance = 36
	sp.CameraMinZoomDistance = 0.5
	sp.CharacterWalkSpeed = 16

	workspace.StreamingEnabled = true
	workspace.StreamingMinRadius = 96
	workspace.StreamingTargetRadius = 400
end
