-- Global lighting for SOLD! v2: sunny mid-afternoon, bright warm ambient, no black shadows.

return function(_Kit)
	local Lighting = game:GetService("Lighting")
	for _, c in Lighting:GetChildren() do
		c:Destroy()
	end

	Lighting.ClockTime = 14.5
	Lighting.GeographicLatitude = 35
	Lighting.Brightness = 3
	Lighting.Ambient = Color3.fromRGB(160, 156, 148)
	Lighting.OutdoorAmbient = Color3.fromRGB(188, 184, 174)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 244, 224)
	Lighting.ColorShift_Bottom = Color3.fromRGB(0, 0, 0)
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	Lighting.ExposureCompensation = 0
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.25
	Lighting.FogEnd = 100000

	local sky = Instance.new("Sky")
	sky.CelestialBodiesShown = true
	sky.SunAngularSize = 14
	sky.Parent = Lighting

	local atm = Instance.new("Atmosphere")
	atm.Density = 0.25
	atm.Offset = 0.1
	atm.Color = Color3.fromRGB(199, 225, 255)
	atm.Decay = Color3.fromRGB(150, 190, 235)
	atm.Glare = 0.2
	atm.Haze = 0.6
	atm.Parent = Lighting

	-- Clouds must live under Terrain.
	local oldClouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if oldClouds then
		oldClouds:Destroy()
	end
	local clouds = Instance.new("Clouds")
	clouds.Cover = 0.5
	clouds.Density = 0.6
	clouds.Color = Color3.fromRGB(255, 255, 255)
	clouds.Parent = workspace.Terrain

	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.25
	bloom.Size = 24
	bloom.Threshold = 1.6
	bloom.Parent = Lighting

	local rays = Instance.new("SunRaysEffect")
	rays.Intensity = 0.04
	rays.Spread = 0.6
	rays.Parent = Lighting

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "Grade"
	cc.Brightness = 0.02
	cc.Contrast = 0.06
	cc.Saturation = 0.15
	cc.TintColor = Color3.fromRGB(255, 252, 246)
	cc.Parent = Lighting
end
