--!strict
-- The item catalog, rarity tiers and lot definitions.
-- Shared because the client needs names, rarity and art ids to stage the reveal.
-- What a lot actually contains is rolled on the server and only sent out at the reveal.

local rgb = Color3.fromRGB

export type Rarity = { Order: number, Label: string, Color: Color3, Weight: number, Hold: number }
export type Item = {
	Id: string,
	Name: string,
	Rarity: string,
	Category: string,
	Min: number,
	Max: number,
	Art: string,
	Hints: { string },
}
export type Slot = {
	Id: string, -- matches the Slot attribute on the inspectable in the world
	Label: string, -- what players call the object
	Pool: { string }, -- item ids it can hold
	Cam: Vector3, -- reveal camera offset from the slot base, world space
	Mode: string, -- "Replace" (object becomes the item) | "Inside" (item rises out of it)
}
export type Lot = {
	Id: string,
	Unit: string, -- name of the unit model under Storage.Units
	UnitLabel: string,
	Location: string,
	OpeningBid: number,
	Titles: { { Title: string, Blurb: string } },
	Slots: { Slot },
}

local Rarity: { [string]: Rarity } = {
	Common = { Order = 1, Label = "COMMON", Color = rgb(178, 172, 160), Weight = 55, Hold = 1.2 },
	Uncommon = { Order = 2, Label = "UNCOMMON", Color = rgb(138, 166, 122), Weight = 27, Hold = 1.6 },
	Rare = { Order = 3, Label = "RARE", Color = rgb(118, 152, 196), Weight = 12, Hold = 2.3 },
	Epic = { Order = 4, Label = "EXCEPTIONAL", Color = rgb(176, 128, 190), Weight = 5, Hold = 3.2 },
	Legendary = { Order = 5, Label = "LEGENDARY", Color = rgb(232, 196, 120), Weight = 1, Hold = 4.6 },
}

local list: { Item } = {
	-- tall pieces under the big dust sheet
	{ Id = "CrackedMirror", Name = "Cracked Cheval Mirror", Rarity = "Common", Category = "Furniture", Min = 40, Max = 160, Art = "CrackedMirror",
		Hints = { "Glass rattles loose in the frame.", "Light catches a jagged edge through a tear in the sheet." } },
	{ Id = "Wardrobe", Name = "Walnut Wardrobe", Rarity = "Uncommon", Category = "Furniture", Min = 320, Max = 760, Art = "Wardrobe",
		Hints = { "A hollow knock. A key turns somewhere inside.", "Heavy, square shoulders under the cloth." } },
	{ Id = "DecoMirror", Name = "Art Deco Vanity Mirror", Rarity = "Rare", Category = "Furniture", Min = 1800, Max = 3400, Art = "DecoMirror",
		Hints = { "Light catches a bevelled edge through a tear in the sheet.", "Glass clinks against chrome." } },
	{ Id = "GrandfatherClock", Name = "Longcase Clock, c.1890", Rarity = "Epic", Category = "Clocks", Min = 6000, Max = 11500, Art = "GrandfatherClock",
		Hints = { "A pendulum knocks gently against wood.", "Something tall ticks once, then stops." } },

	-- the armchair silhouette
	{ Id = "TatteredChair", Name = "Moth-eaten Armchair", Rarity = "Common", Category = "Furniture", Min = 25, Max = 120, Art = "TatteredChair",
		Hints = { "Stuffing pokes through the cloth.", "Carved legs poke out from under the cloth." } },
	{ Id = "ClubChair", Name = "Leather Club Chair", Rarity = "Uncommon", Category = "Furniture", Min = 400, Max = 950, Art = "ClubChair",
		Hints = { "Smells of old leather and pipe smoke.", "Low, wide and heavy." } },
	{ Id = "Throne", Name = "Carved Rosewood Armchair", Rarity = "Rare", Category = "Furniture", Min = 2100, Max = 4600, Art = "Throne",
		Hints = { "Carved legs poke out from under the cloth.", "A tall back with something gilded at the crest." } },

	-- the radio on the crate
	{ Id = "ValveRadio", Name = "Valve Radio", Rarity = "Common", Category = "Electronics", Min = 70, Max = 220, Art = "ValveRadio",
		Hints = { "Valve radio. The serial plate has been scratched off.", "The dial is stuck between two stations." } },
	{ Id = "CathedralRadio", Name = "Bakelite Cathedral Radio", Rarity = "Uncommon", Category = "Electronics", Min = 500, Max = 1150, Art = "CathedralRadio",
		Hints = { "Smooth and glossy under the dust.", "An arched case. The dial is stuck between two stations." } },
	{ Id = "FieldRadio", Name = "Wartime Field Transmitter", Rarity = "Rare", Category = "Militaria", Min = 2400, Max = 5200, Art = "FieldRadio",
		Hints = { "Stencilled numbers under the dust.", "Valve radio. The serial plate has been scratched off." } },

	-- the canvas turned to the wall
	{ Id = "PaintLandscape", Name = "Hotel-lobby Landscape", Rarity = "Common", Category = "Art", Min = 30, Max = 150, Art = "PaintLandscape",
		Hints = { "A canvas, face to the wall. Staples, not tacks.", "A cheap frame, sticker still on the back." } },
	{ Id = "PaintHarbour", Name = "Signed Harbour Study", Rarity = "Uncommon", Category = "Art", Min = 600, Max = 1450, Art = "PaintHarbour",
		Hints = { "A canvas, face to the wall. Pencil initials on the stretcher.", "Salt marks on the frame." } },
	{ Id = "PaintPortrait", Name = "Gallery-stamped Portrait", Rarity = "Rare", Category = "Art", Min = 3000, Max = 7200, Art = "PaintPortrait",
		Hints = { "A canvas, face to the wall. The stretcher bars carry a gallery stamp.", "Hand-cut tacks. Old linen." } },
	{ Id = "PaintGarden", Name = "Lost Impressionist Garden", Rarity = "Legendary", Category = "Art", Min = 26000, Max = 62000, Art = "PaintGarden",
		Hints = { "A canvas, face to the wall. The stretcher bars carry a gallery stamp.", "Hand-cut tacks. A customs label in French." } },

	-- inside the steamer trunk
	{ Id = "Letters", Name = "Letters & Postcards", Rarity = "Common", Category = "Paper", Min = 20, Max = 90, Art = "Letters",
		Hints = { "Light. Paper slides around inside.", "Heavy. Something shifts inside when tilted." } },
	{ Id = "Cutlery", Name = "Silver Cutlery Canteen", Rarity = "Uncommon", Category = "Silver", Min = 420, Max = 980, Art = "Cutlery",
		Hints = { "Metal chimes against metal inside.", "Heavy. Something shifts inside when tilted." } },
	{ Id = "PocketWatch", Name = "Gold Hunter Pocket Watch", Rarity = "Rare", Category = "Jewellery", Min = 2200, Max = 4900, Art = "PocketWatch",
		Hints = { "Something small ticks faintly inside.", "A velvet pouch slides about inside." } },
	{ Id = "Brooch", Name = "Sapphire Brooch in Case", Rarity = "Epic", Category = "Jewellery", Min = 8000, Max = 16500, Art = "Brooch",
		Hints = { "A velvet pouch slides about inside.", "A small hard case rattles in the tray." } },

	-- the lockbox tucked out of sight
	{ Id = "EmptyBox", Name = "Empty Lockbox", Rarity = "Common", Category = "Curio", Min = 10, Max = 45, Art = "Receipt",
		Hints = { "Locked. It feels light.", "Locked. Something thin slides inside." } },
	{ Id = "CoinRoll", Name = "Roll of Silver Dollars", Rarity = "Rare", Category = "Coins", Min = 1500, Max = 3600, Art = "CoinRoll",
		Hints = { "Locked. Coins chink when it moves.", "Locked. Heavier than it looks." } },
	{ Id = "Bonds", Name = "Bundle of Bearer Bonds", Rarity = "Epic", Category = "Paper", Min = 5000, Max = 14000, Art = "Bonds",
		Hints = { "Locked. Something thin slides inside.", "Locked. Paper, tightly bound." } },
	{ Id = "Diamond", Name = "The Ashford Diamond", Rarity = "Legendary", Category = "Jewellery", Min = 30000, Max = 80000, Art = "Diamond",
		Hints = { "Locked. Heavier than it looks.", "Locked. Something tiny rolls in a corner." } },
}

local byId: { [string]: Item } = {}
for _, item in list do
	byId[item.Id] = item
end

local Lots: { Lot } = {
	{
		Id = "B07",
		Unit = "UnitB-07",
		UnitLabel = "UNIT B-07",
		Location = "STORAGE UNITS",
		OpeningBid = 800,
		Titles = {
			{ Title = "The Locked Steamer Trunk", Blurb = "Unit B-07, sealed since 1962. Contents unknown. Inspect it in the B-Wing before bidding opens." },
			{ Title = "The Ashford Estate", Blurb = "Unclaimed since the estate sale. A family's things under dust sheets. Preview open in the B-Wing." },
			{ Title = "A Sea Captain's Effects", Blurb = "Rent unpaid for eleven years. A trunk, a radio, a painting turned to the wall. Look closely." },
			{ Title = "The Haverly Sisters' Unit", Blurb = "Two sisters, one key, no heirs. Everything in Unit B-07 goes under the hammer today." },
		},
		Slots = {
			{ Id = "Trunk", Label = "Steamer trunk", Pool = { "Letters", "Cutlery", "PocketWatch", "Brooch" }, Cam = Vector3.new(0, 4.6, 6.6), Mode = "Inside" },
			{ Id = "Wardrobe", Label = "Tall covered shape", Pool = { "CrackedMirror", "Wardrobe", "DecoMirror", "GrandfatherClock" }, Cam = Vector3.new(1.4, 5.4, 9.5), Mode = "Replace" },
			{ Id = "Armchair", Label = "Covered chair", Pool = { "TatteredChair", "ClubChair", "Throne" }, Cam = Vector3.new(2.5, 5.5, 6.5), Mode = "Replace" },
			{ Id = "Radio", Label = "Radio on the crate", Pool = { "ValveRadio", "CathedralRadio", "FieldRadio" }, Cam = Vector3.new(-2.4, 1.6, 4.6), Mode = "Replace" },
			{ Id = "Painting", Label = "Canvas facing the wall", Pool = { "PaintLandscape", "PaintHarbour", "PaintPortrait", "PaintGarden" }, Cam = Vector3.new(-6.5, 1.4, 1.6), Mode = "Replace" },
			{ Id = "Lockbox", Label = "Hidden lockbox", Pool = { "EmptyBox", "CoinRoll", "Bonds", "Diamond" }, Cam = Vector3.new(-3.6, 2.6, 2.6), Mode = "Inside" },
		},
	},
}

-- Reveal pacing, shared so the server waits exactly as long as clients play it.
local Reveal = table.freeze({
	Intro = 4.2, -- aisle shot + door rolls up + room overview
	PerItem = 1.7, -- camera move + unveil, before the rarity hold
	Outro = 4.5, -- final wide shot with the result card
})

local Items = {}
Items.Rarity = Rarity
Items.List = list
Items.Lots = Lots
Items.Reveal = Reveal

function Items.get(id: string): Item?
	return byId[id]
end

function Items.revealDuration(ids: { string }): number
	local t = Reveal.Intro + Reveal.Outro
	for _, id in ids do
		local item = byId[id]
		t += Reveal.PerItem + (if item then Rarity[item.Rarity].Hold else 1)
	end
	return t
end

return table.freeze(Items)
