--!strict
-- The item catalog, rarity tiers and container kinds.
-- Shared because the client needs names, rarity colours and art ids to stage reveals.
-- What a container holds is rolled on the server and only sent out when it is opened.

local rgb = Color3.fromRGB

export type Rarity = { Order: number, Label: string, Color: Color3, Min: number, Max: number, Hold: number }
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
export type ContainerKind = { Name: string, Weight: number, Odds: { [string]: number } }

-- Min/Max is the value band every item of that rarity must fall inside (checked by SelfTest).
local Rarity: { [string]: Rarity } = {
	Common = { Order = 1, Label = "COMMON", Color = rgb(190, 190, 196), Min = 15, Max = 150, Hold = 1.2 },
	Uncommon = { Order = 2, Label = "UNCOMMON", Color = rgb(88, 204, 96), Min = 150, Max = 600, Hold = 1.6 },
	Rare = { Order = 3, Label = "RARE", Color = rgb(64, 156, 255), Min = 600, Max = 2500, Hold = 2.3 },
	Epic = { Order = 4, Label = "EPIC", Color = rgb(176, 96, 240), Min = 2500, Max = 9000, Hold = 3.2 },
	Legendary = { Order = 5, Label = "LEGENDARY", Color = rgb(255, 192, 40), Min = 15000, Max = 60000, Hold = 4.6 },
}

local RarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }

local function item(id: string, name: string, rarity: string, category: string, min: number, max: number, hints: { string }, art: string?): Item
	return { Id = id, Name = name, Rarity = rarity, Category = category, Min = min, Max = max, Art = art or id, Hints = hints }
end

local list: { Item } = {
	-- v1 catalog (ids/art kept, values retuned)
	item("CrackedMirror", "Cracked Cheval Mirror", "Common", "Furniture", 20, 120, { "Glass rattles loose in the frame." }),
	item("Wardrobe", "Walnut Wardrobe", "Uncommon", "Furniture", 250, 600, { "Heavy, square shoulders under the cloth." }),
	item("DecoMirror", "Art Deco Vanity Mirror", "Rare", "Furniture", 900, 2200, { "Light catches a bevelled edge." }),
	item("GrandfatherClock", "Longcase Clock, c.1890", "Epic", "Clocks", 3500, 8000, { "Something tall ticks once, then stops." }),
	item("TatteredChair", "Moth-eaten Armchair", "Common", "Furniture", 15, 90, { "Stuffing pokes through the cloth." }),
	item("ClubChair", "Leather Club Chair", "Uncommon", "Furniture", 200, 550, { "Smells of old leather." }),
	item("Throne", "Carved Rosewood Armchair", "Rare", "Furniture", 1200, 2500, { "Carved legs poke out." }),
	item("ValveRadio", "Valve Radio", "Common", "Electronics", 40, 150, { "The dial is stuck between two stations." }),
	item("CathedralRadio", "Bakelite Cathedral Radio", "Uncommon", "Electronics", 260, 600, { "Smooth and glossy under the dust." }),
	item("FieldRadio", "Wartime Field Transmitter", "Rare", "Militaria", 1100, 2400, { "Stencilled numbers under the dust." }),
	item("PaintLandscape", "Hotel-lobby Landscape", "Common", "Art", 20, 130, { "A cheap frame, sticker still on the back." }),
	item("PaintHarbour", "Signed Harbour Study", "Uncommon", "Art", 300, 600, { "Pencil initials on the stretcher." }),
	item("PaintPortrait", "Gallery-stamped Portrait", "Rare", "Art", 1500, 2500, { "The stretcher bars carry a gallery stamp." }),
	item("PaintGarden", "Lost Impressionist Garden", "Legendary", "Art", 25000, 60000, { "A customs label in French." }),
	item("Letters", "Letters & Postcards", "Common", "Paper", 15, 80, { "Paper slides around inside." }),
	item("Cutlery", "Silver Cutlery Canteen", "Uncommon", "Silver", 250, 600, { "Metal chimes against metal." }),
	item("PocketWatch", "Gold Hunter Pocket Watch", "Rare", "Jewellery", 1000, 2400, { "Something small ticks faintly." }),
	item("Brooch", "Sapphire Brooch in Case", "Epic", "Jewellery", 4000, 9000, { "A small hard case rattles." }),
	item("EmptyBox", "Empty Lockbox", "Common", "Curio", 15, 45, { "It feels light." }, "Receipt"),
	item("CoinRoll", "Roll of Silver Dollars", "Rare", "Coins", 800, 2200, { "Coins chink when it moves." }),
	item("Bonds", "Bundle of Bearer Bonds", "Epic", "Paper", 3000, 8500, { "Paper, tightly bound." }),
	item("Diamond", "The Ashford Diamond", "Legendary", "Jewellery", 30000, 60000, { "Something tiny rolls in a corner." }),

	-- v2 storage-unit finds
	item("OldTV", "Wood-panel TV", "Common", "Electronics", 20, 110, { "A rabbit-ear antenna pokes out." }),
	item("Toolbox", "Rusty Toolbox", "Common", "Tools", 25, 140, { "Spanners clank inside." }),
	item("Trophy", "Bowling Trophy", "Common", "Curio", 15, 90, { "Something gold-ish and plastic." }),
	item("GardenGnome", "Garden Gnome", "Common", "Garden", 15, 60, { "A pointy red hat." }),
	item("Lamp", "Fringed Floor Lamp", "Common", "Furniture", 20, 110, { "A tasselled shade." }),
	item("Skateboard", "Old Skateboard", "Common", "Sports", 30, 150, { "Grip tape, worn smooth." }),
	item("TeddyBear", "Well-loved Teddy Bear", "Common", "Toys", 15, 70, { "One button eye." }),
	item("Bicycle", "Vintage Cruiser Bicycle", "Uncommon", "Sports", 150, 420, { "A bell, still shiny." }),
	item("Guitar", "Electric Guitar", "Uncommon", "Music", 200, 600, { "Strings twang when bumped." }),
	item("GameConsole", "Retro Game Console", "Uncommon", "Electronics", 180, 520, { "Cartridges rattle around." }),
	item("RecordPlayer", "Suitcase Record Player", "Uncommon", "Music", 220, 580, { "A stack of vinyl alongside." }),
	item("RetroComputer", "Beige Home Computer", "Uncommon", "Electronics", 300, 600, { "A chunky keyboard and floppy slot." }),
	item("Vase", "Painted Porcelain Vase", "Uncommon", "Decor", 150, 500, { "Wrapped in newspaper." }),
	item("Typewriter", "Manual Typewriter", "Uncommon", "Office", 160, 450, { "Keys clack when moved." }),
	item("Sneakers", "Deadstock Sneakers", "Rare", "Fashion", 700, 1800, { "Still in the original box." }),
	item("ComicBox", "Box of Golden-Age Comics", "Rare", "Paper", 800, 2500, { "Bagged and boarded." }),
	item("GoldWatch", "Gold Wristwatch", "Rare", "Jewellery", 1200, 2500, { "A heavy little case." }),
	item("CashStack", "Stack of Cash", "Rare", "Cash", 600, 2000, { "Rubber bands, lots of them." }),
	item("ArcadeCabinet", "Arcade Cabinet", "Epic", "Games", 2800, 7000, { "A marquee peeks out." }),
	item("Jukebox", "Chrome Jukebox", "Epic", "Music", 3500, 9000, { "Bubble tubes and chrome." }),
	item("SignedBaseball", "Signed Home-Run Baseball", "Epic", "Sports", 2500, 6000, { "A display cube, ink inside." }),
	item("GoldBars", "Gold Bars", "Legendary", "Bullion", 18000, 45000, { "Absurdly heavy for its size." }),
}

local byId: { [string]: Item } = {}
local byRarity: { [string]: { Item } } = {}
for _, it in list do
	byId[it.Id] = it
	local bucket = byRarity[it.Rarity] or {}
	table.insert(bucket, it)
	byRarity[it.Rarity] = bucket
end

-- Container kinds: Weight is how often the server picks the kind; Odds is the rarity roll (sums to 100).
-- Reading the mix of kinds during Peek is the skill: Boxes are mostly junk, Trunks/Sheets better, Safes jackpots.
local Containers: { [string]: ContainerKind } = {
	Box = { Name = "Cardboard Box", Weight = 40, Odds = { Common = 74, Uncommon = 21, Rare = 4.5, Epic = 0.5, Legendary = 0 } },
	Tote = { Name = "Plastic Tote", Weight = 22, Odds = { Common = 70, Uncommon = 23, Rare = 6, Epic = 0.9, Legendary = 0.1 } },
	Crate = { Name = "Wooden Crate", Weight = 18, Odds = { Common = 64, Uncommon = 26, Rare = 8, Epic = 1.8, Legendary = 0.2 } },
	Sheet = { Name = "Covered Furniture", Weight = 9, Odds = { Common = 51, Uncommon = 30, Rare = 14.6, Epic = 4, Legendary = 0.4 } },
	Trunk = { Name = "Steamer Trunk", Weight = 8, Odds = { Common = 48, Uncommon = 31, Rare = 16, Epic = 4.5, Legendary = 0.5 } },
	Safe = { Name = "Steel Safe", Weight = 3, Odds = { Common = 12, Uncommon = 24, Rare = 37.5, Epic = 24, Legendary = 2.5 } },
}
local ContainerOrder = { "Box", "Tote", "Crate", "Sheet", "Trunk", "Safe" }

-- Mutation looks (odds live in Config.Progression.Mutations). Shared so UI and showrooms agree.
local Mutations: { [string]: { Label: string, Color: Color3 } } = {
	None = { Label = "", Color = rgb(255, 255, 255) },
	Gold = { Label = "GOLD", Color = rgb(255, 200, 50) },
	Diamond = { Label = "DIAMOND", Color = rgb(120, 230, 255) },
	Rainbow = { Label = "RAINBOW", Color = rgb(255, 90, 200) },
}

local Items = {}
Items.Mutations = Mutations
Items.Rarity = Rarity
Items.RarityOrder = RarityOrder
Items.List = list
Items.Containers = Containers
Items.ContainerOrder = ContainerOrder

function Items.get(id: string): Item?
	return byId[id]
end

function Items.ofRarity(rarity: string): { Item }
	return byRarity[rarity] or {}
end

-- Average value of a random item of this rarity.
function Items.rarityAverage(rarity: string): number
	local bucket = byRarity[rarity]
	if not bucket or #bucket == 0 then
		return 0
	end
	local sum = 0
	for _, it in bucket do
		sum += (it.Min + it.Max) / 2
	end
	return sum / #bucket
end

-- Expected value of one container of this kind.
function Items.expectedValue(kind: string): number
	local k = Containers[kind]
	if not k then
		return 0
	end
	local ev = 0
	for rarity, pct in k.Odds do
		ev += pct / 100 * Items.rarityAverage(rarity)
	end
	return ev
end

return table.freeze(Items)
