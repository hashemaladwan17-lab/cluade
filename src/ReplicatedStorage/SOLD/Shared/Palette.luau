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

	-- v2 sunny facility
	Tomato = rgb(238, 72, 58),
	Sunflower = rgb(255, 200, 40),
	Sky = rgb(58, 160, 238),
	Mint = rgb(64, 204, 156),
	Tangerine = rgb(255, 138, 36),
	Grape = rgb(150, 96, 220),
	Bubblegum = rgb(255, 120, 170),
	Lemon = rgb(255, 236, 120),
	Cream = rgb(250, 244, 230),
	White = rgb(255, 255, 255),
	Navy = rgb(30, 46, 84),
	Asphalt = rgb(128, 132, 140),
	Sidewalk = rgb(214, 210, 200),
	Paver = rgb(232, 196, 160),
	LaneYellow = rgb(255, 210, 50),
	Grass = rgb(104, 196, 74),
	GrassDark = rgb(80, 170, 60),
	Leaf = rgb(70, 170, 70),
	LeafLight = rgb(130, 210, 80),
	Bark = rgb(130, 88, 56),
	Water = rgb(90, 190, 240),
}

local Fonts = {
	Serif = Font.new(Font.fromEnum(Enum.Font.Garamond).Family, Enum.FontWeight.Regular, Enum.FontStyle.Italic),
	SerifUpright = Font.fromEnum(Enum.Font.Garamond),
	Sans = Font.new(Font.fromEnum(Enum.Font.Montserrat).Family, Enum.FontWeight.Medium),
	SansBold = Font.new(Font.fromEnum(Enum.Font.Montserrat).Family, Enum.FontWeight.Bold),
	SansLight = Font.new(Font.fromEnum(Enum.Font.Montserrat).Family, Enum.FontWeight.Light),
	Mono = Font.fromEnum(Enum.Font.RobotoMono),
	Fun = Font.fromEnum(Enum.Font.FredokaOne),
}

return table.freeze({
	Colors = table.freeze(Palette),
	Fonts = table.freeze(Fonts),
})
