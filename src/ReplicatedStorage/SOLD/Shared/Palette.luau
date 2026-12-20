--!strict
-- SOLD! visual identity: one palette shared by the world builder and every UI.
-- Gold is for things that matter (logo mark, stage edge, the lot, highest bid, wayfinding).

local rgb = Color3.fromRGB

local Palette = {
	NearBlack = rgb(14, 14, 16),
	Charcoal = rgb(32, 31, 33),
	Graphite = rgb(52, 50, 50),
	Slate = rgb(78, 76, 74),
	Concrete = rgb(58, 57, 56),
	Ivory = rgb(236, 228, 212),
	Parchment = rgb(205, 194, 172),
	Champagne = rgb(201, 170, 110),
	Bronze = rgb(140, 104, 68),
	DarkBronze = rgb(86, 62, 42),
	Walnut = rgb(70, 46, 32),
	Oak = rgb(128, 94, 62),
	Leather = rgb(96, 58, 38),
	Steel = rgb(84, 86, 90),
	Galvanized = rgb(118, 120, 122),
	Rust = rgb(112, 70, 46),
	Cardboard = rgb(156, 122, 84),
	Signal = rgb(190, 52, 42),
	Hazard = rgb(196, 156, 40),
	Plant = rgb(58, 82, 52),

	WarmLight = rgb(255, 208, 150),
	SoftLight = rgb(255, 228, 196),
	CoolLight = rgb(206, 224, 255),
	AmberLight = rgb(255, 170, 90),
}

local Fonts = {
	Serif = Font.new(Font.fromEnum(Enum.Font.Garamond).Family, Enum.FontWeight.Regular, Enum.FontStyle.Italic),
	SerifUpright = Font.fromEnum(Enum.Font.Garamond),
	Sans = Font.new(Font.fromEnum(Enum.Font.Montserrat).Family, Enum.FontWeight.Medium),
	SansBold = Font.new(Font.fromEnum(Enum.Font.Montserrat).Family, Enum.FontWeight.Bold),
	SansLight = Font.new(Font.fromEnum(Enum.Font.Montserrat).Family, Enum.FontWeight.Light),
	Mono = Font.fromEnum(Enum.Font.RobotoMono),
}

return table.freeze({
	Colors = table.freeze(Palette),
	Fonts = table.freeze(Fonts),
})
