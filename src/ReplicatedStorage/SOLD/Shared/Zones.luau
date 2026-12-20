--!strict
-- Areas of the SOLD! world: bounds (axis-aligned boxes, studs) and the look each one gets.
-- Used by the client zone controller for the title card and the lighting grade.
-- First match wins, so list smaller areas before larger ones.

local rgb = Color3.fromRGB

export type Preset = {
	AtmosphereDensity: number,
	AtmosphereColor: Color3,
	AtmosphereDecay: Color3,
	AtmosphereHaze: number,
	Tint: Color3,
	Contrast: number,
	Saturation: number,
	Brightness: number,
	Ambient: Color3,
}

export type Zone = {
	Id: string,
	Title: string,
	Subtitle: string,
	Min: Vector3,
	Max: Vector3,
	Preset: string,
}

local Presets: { [string]: Preset } = {
	Warehouse = {
		AtmosphereDensity = 0.3,
		AtmosphereColor = rgb(72, 64, 56),
		AtmosphereDecay = rgb(46, 40, 36),
		AtmosphereHaze = 1.4,
		Tint = rgb(255, 244, 230),
		Contrast = 0.1,
		Saturation = -0.05,
		Brightness = 0.02,
		Ambient = rgb(30, 27, 25),
	},
	Lounge = {
		AtmosphereDensity = 0.26,
		AtmosphereColor = rgb(84, 66, 52),
		AtmosphereDecay = rgb(52, 40, 32),
		AtmosphereHaze = 1.2,
		Tint = rgb(255, 236, 214),
		Contrast = 0.08,
		Saturation = 0,
		Brightness = 0.03,
		Ambient = rgb(34, 28, 24),
	},
	Showroom = {
		AtmosphereDensity = 0.22,
		AtmosphereColor = rgb(50, 48, 48),
		AtmosphereDecay = rgb(30, 30, 32),
		AtmosphereHaze = 0.8,
		Tint = rgb(250, 246, 240),
		Contrast = 0.14,
		Saturation = -0.04,
		Brightness = 0,
		Ambient = rgb(28, 26, 25),
	},
	Storage = {
		AtmosphereDensity = 0.45,
		AtmosphereColor = rgb(58, 60, 64),
		AtmosphereDecay = rgb(34, 32, 30),
		AtmosphereHaze = 2.4,
		Tint = rgb(236, 240, 255),
		Contrast = 0.16,
		Saturation = -0.12,
		Brightness = -0.01,
		Ambient = rgb(18, 18, 20),
	},
}

local Zones: { Zone } = {
	{ Id = "Lobby", Title = "The Lobby", Subtitle = "SOLD! AUCTION HOUSE", Min = Vector3.new(-34, -5, 66), Max = Vector3.new(34, 40, 108), Preset = "Warehouse" },
	{ Id = "Floor", Title = "The Auction Floor", Subtitle = "MAIN HALL", Min = Vector3.new(-64, -5, -64), Max = Vector3.new(64, 60, 66), Preset = "Warehouse" },
	{ Id = "Lounge", Title = "The Lounge", Subtitle = "MEMBERS & BIDDERS", Min = Vector3.new(64, -5, -8), Max = Vector3.new(114, 40, 54), Preset = "Lounge" },
	{ Id = "Showroom", Title = "Collectors' Gallery", Subtitle = "SHOWROOM", Min = Vector3.new(-114, -5, -8), Max = Vector3.new(-64, 40, 54), Preset = "Showroom" },
	{ Id = "Gallery", Title = "Expeditions", Subtitle = "PREVIEW GATES", Min = Vector3.new(64, -5, -66), Max = Vector3.new(114, 40, -10), Preset = "Warehouse" },
	{ Id = "Storage", Title = "Storage Units", Subtitle = "LOCATION A  ·  B-WING", Min = Vector3.new(114, -5, -90), Max = Vector3.new(250, 40, -10), Preset = "Storage" },
}

return table.freeze({
	Presets = Presets,
	List = Zones,
})
