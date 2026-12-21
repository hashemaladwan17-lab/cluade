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
	Set: string,
}
export type ContainerKind = { Name: string, Weight: number, Odds: { [string]: number } }

-- Min/Max is the value band every item of that rarity must fall inside (checked by SelfTest).
local Rarity: { [string]: Rarity } = {
	Common = { Order = 1, Label = "COMMON", Color = rgb(190, 190, 196), Min = 15, Max = 150, Hold = 1.2 },
	Uncommon = { Order = 2, Label = "UNCOMMON", Color = rgb(88, 204, 96), Min = 150, Max = 600, Hold = 1.6 },
	Rare = { Order = 3, Label = "RARE", Color = rgb(64, 156, 255), Min = 600, Max = 2500, Hold = 2.3 },
	Epic = { Order = 4, Label = "EPIC", Color = rgb(176, 96, 240), Min = 2500, Max = 9000, Hold = 3.2 },
	Legendary = { Order = 5, Label = "LEGENDARY", Color = rgb(255, 192, 40), Min = 15000, Max = 60000, Hold = 4.6 },
	Mythic = { Order = 6, Label = "MYTHIC", Color = rgb(255, 64, 96), Min = 75000, Max = 250000, Hold = 5.6 },
	Secret = { Order = 7, Label = "SECRET", Color = rgb(24, 20, 36), Min = 500000, Max = 2000000, Hold = 7 },
}

local RarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }

-- Collection Book sets (v4). Order is the book's page order.
local Sets: { [string]: { Label: string, Color: Color3, Order: number } } = {
	Garage = { Label = "Garage Sale", Color = rgb(255, 150, 60), Order = 1 },
	Retro = { Label = "Retro Tech", Color = rgb(64, 190, 255), Order = 2 },
	Music = { Label = "Music Room", Color = rgb(255, 90, 170), Order = 3 },
	Sports = { Label = "Sports Locker", Color = rgb(60, 200, 110), Order = 4 },
	Toys = { Label = "Toy Chest", Color = rgb(255, 205, 60), Order = 5 },
	Art = { Label = "Fine Art", Color = rgb(170, 110, 240), Order = 6 },
	Jewel = { Label = "Jewel Box", Color = rgb(80, 220, 230), Order = 7 },
	Antique = { Label = "Antique Parlor", Color = rgb(190, 130, 80), Order = 8 },
	Money = { Label = "Money Vault", Color = rgb(70, 200, 90), Order = 9 },
	Pop = { Label = "Pop Culture", Color = rgb(255, 80, 80), Order = 10 },
	Space = { Label = "Space & Science", Color = rgb(70, 90, 220), Order = 11 },
	Treasure = { Label = "Lost Treasures", Color = rgb(230, 170, 30), Order = 12 },
	Secret = { Label = "??? SECRET ???", Color = rgb(24, 20, 36), Order = 13 },
}
local SetOrder = { "Garage", "Retro", "Music", "Sports", "Toys", "Art", "Jewel", "Antique", "Money", "Pop", "Space", "Treasure", "Secret" }

-- Book set of each pre-v4 item (new items name their set in `n`).
local SET_OF: { [string]: string } = {
	Toolbox = "Garage", GardenGnome = "Garage", Trophy = "Garage", Lamp = "Garage", EmptyBox = "Garage",
	OldTV = "Retro", ValveRadio = "Retro", CathedralRadio = "Retro", GameConsole = "Retro", RetroComputer = "Retro", Typewriter = "Retro", FieldRadio = "Retro",
	Guitar = "Music", RecordPlayer = "Music", Jukebox = "Music",
	Skateboard = "Sports", Bicycle = "Sports", SignedBaseball = "Sports", Sneakers = "Sports",
	TeddyBear = "Toys",
	PaintLandscape = "Art", PaintHarbour = "Art", PaintPortrait = "Art", PaintGarden = "Art", Vase = "Art",
	PocketWatch = "Jewel", GoldWatch = "Jewel", Brooch = "Jewel", Diamond = "Jewel",
	CrackedMirror = "Antique", Wardrobe = "Antique", DecoMirror = "Antique", GrandfatherClock = "Antique", TatteredChair = "Antique",
	ClubChair = "Antique", Throne = "Antique", Cutlery = "Antique", Letters = "Antique",
	CoinRoll = "Money", Bonds = "Money", CashStack = "Money", GoldBars = "Money",
	ComicBox = "Pop", ArcadeCabinet = "Pop",
}

local function item(id: string, name: string, rarity: string, category: string, min: number, max: number, hints: { string }, art: string?): Item
	return { Id = id, Name = name, Rarity = rarity, Category = category, Min = min, Max = max, Art = art or id, Hints = hints, Set = SET_OF[id] or category }
end

-- v4 items: the set is also the category; art id = item id (built in Client/ItemArt).
local function n(id: string, name: string, rarity: string, set: string, min: number, max: number, hint: string): Item
	return { Id = id, Name = name, Rarity = rarity, Category = set, Min = min, Max = max, Art = id, Hints = { hint }, Set = set }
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

	-- v4: Common
	n("RubberDuck", "Rubber Duck", "Common", "Toys", 15, 60, "Something squeaks."),
	n("TrafficCone", "Traffic Cone", "Common", "Garage", 15, 50, "Bright orange plastic."),
	n("LawnFlamingo", "Pink Lawn Flamingo", "Common", "Garage", 20, 80, "A long pink leg sticks out."),
	n("Walkman", "Cassette Walkman", "Common", "Retro", 30, 140, "Foam headphones, tangled."),
	n("FlipPhone", "Flip Phone", "Common", "Retro", 25, 120, "It snaps shut with a click."),
	n("VHSStack", "Stack of VHS Tapes", "Common", "Retro", 15, 90, "Plastic cases clatter."),
	n("Basketball", "Scuffed Basketball", "Common", "Sports", 20, 90, "It bounces once."),
	n("BikeHelmet", "Bike Helmet", "Common", "Sports", 20, 100, "Stickers all over it."),
	n("ToyRobot", "Wind-up Toy Robot", "Common", "Toys", 30, 150, "A key sticks out of its back."),
	n("YoYo", "Glow Yo-Yo", "Common", "Toys", 15, 70, "A string dangles."),
	n("PiggyBank", "Piggy Bank", "Common", "Money", 25, 140, "Coins jingle inside!"),
	n("CoinJar", "Jar of Pennies", "Common", "Money", 40, 150, "Heavy and jingly."),
	-- v4: Uncommon
	n("PowerDrill", "Cordless Power Drill", "Uncommon", "Garage", 150, 400, "A battery pack, still charged."),
	n("Camcorder", "Retro Camcorder", "Uncommon", "Retro", 180, 500, "A tape door pops open."),
	n("Boombox", "Chrome Boombox", "Uncommon", "Retro", 200, 600, "Two big speakers."),
	n("InstantCamera", "Instant Camera", "Uncommon", "Retro", 160, 450, "A photo is still in the slot."),
	n("Trumpet", "Brass Trumpet", "Uncommon", "Music", 220, 580, "Something brass and curly."),
	n("Accordion", "Red Accordion", "Uncommon", "Music", 180, 520, "It wheezes when squeezed."),
	n("Surfboard", "Retro Surfboard", "Uncommon", "Sports", 200, 550, "Long, flat and waxed."),
	n("BoxingGloves", "Signed Boxing Gloves", "Uncommon", "Sports", 250, 600, "Laces tied together."),
	n("Dollhouse", "Wooden Dollhouse", "Uncommon", "Toys", 220, 600, "Tiny furniture rattles."),
	n("RockingHorse", "Rocking Horse", "Uncommon", "Toys", 180, 500, "It rocks on its own."),
	n("Gramophone", "Brass Gramophone", "Uncommon", "Antique", 300, 600, "A big brass horn."),
	n("Candelabra", "Silver Candelabra", "Uncommon", "Antique", 200, 560, "Five arms, wax drips."),
	n("ActionFigure", "Boxed Action Figure", "Uncommon", "Pop", 200, 600, "Never opened!"),
	n("Microscope", "Brass Microscope", "Uncommon", "Space", 220, 580, "Glass lenses glint."),
	-- v4: Rare
	n("GoKart", "Racing Go-Kart", "Rare", "Garage", 900, 2300, "Four little wheels."),
	n("Handheld", "Mint Handheld Console", "Rare", "Retro", 700, 2000, "Still in the blister pack."),
	n("Synth", "Analog Synthesizer", "Rare", "Music", 1100, 2500, "Knobs and keys."),
	n("GoldRecord", "Framed Gold Record", "Rare", "Music", 1000, 2400, "A shiny disc behind glass."),
	n("HoloCard", "Holo Trading Card", "Rare", "Toys", 800, 2500, "A graded slab, it sparkles."),
	n("MarbleBust", "Marble Bust", "Rare", "Art", 1200, 2500, "A cold stone face."),
	n("PearlNecklace", "Pearl Necklace", "Rare", "Jewel", 1000, 2500, "Beads click together."),
	n("MusicBox", "Music Box", "Rare", "Antique", 700, 1900, "A tiny tune plays."),
	n("AntiqueGlobe", "Antique Globe", "Rare", "Antique", 900, 2300, "It spins on a brass stand."),
	n("Briefcase", "Locked Briefcase", "Rare", "Money", 800, 2500, "Locked tight. Something shifts inside."),
	n("NeonSign", "Neon Diner Sign", "Rare", "Pop", 900, 2400, "Glass tubes, still glowing."),
	n("Telescope", "Brass Telescope", "Rare", "Space", 1000, 2500, "A long brass tube."),
	-- v4: Epic
	n("Motorbike", "Vintage Motorbike", "Epic", "Garage", 4000, 9000, "Chrome handlebars!"),
	n("PrototypeConsole", "Prototype Game Console", "Epic", "Retro", 3500, 9000, "Stamped NOT FOR SALE."),
	n("Violin", "Antique Violin", "Epic", "Music", 3000, 8500, "A curved wooden case."),
	n("ChampionRing", "Championship Ring", "Epic", "Sports", 3000, 8000, "Heavy gold and gems."),
	n("CollectorPlush", "Limited Collector Plush", "Epic", "Toys", 2600, 7000, "A numbered tag: 1 of 100."),
	n("BronzeHorse", "Bronze Horse Statue", "Epic", "Art", 3500, 9000, "Heavy metal hooves."),
	n("Tiara", "Diamond Tiara", "Epic", "Jewel", 4000, 9000, "Something sparkles in a velvet box."),
	n("RubyRing", "Ruby Ring", "Epic", "Jewel", 3000, 8000, "A red flash."),
	n("SuitOfArmor", "Suit of Armor", "Epic", "Antique", 4000, 9000, "Clanks like a knight."),
	n("DoubloonChest", "Chest of Doubloons", "Epic", "Treasure", 4500, 9000, "Gold coins spill out."),
	n("Pinball", "Pinball Machine", "Epic", "Pop", 3500, 9000, "Flippers and flashing lights."),
	n("Meteorite", "Iron Meteorite", "Epic", "Space", 3000, 9000, "A heavy, pitted rock."),
	-- v4: Legendary
	n("PlatinumMic", "Platinum Microphone", "Legendary", "Music", 16000, 40000, "A shining mic on a stand."),
	n("GoldMedal", "Olympic Gold Medal", "Legendary", "Sports", 15000, 38000, "A ribbon and a gold disc."),
	n("GoldenDuck", "Golden Rubber Duck", "Legendary", "Toys", 15000, 35000, "It squeaks... in gold."),
	n("MingVase", "Ming Dynasty Vase", "Legendary", "Art", 25000, 60000, "Blue and white, very old."),
	n("RoyalCrown", "Royal Crown", "Legendary", "Jewel", 30000, 60000, "Velvet, gold and jewels."),
	n("Chandelier", "Crystal Chandelier", "Legendary", "Antique", 18000, 45000, "Hundreds of crystals tinkle."),
	n("PlatinumBar", "Platinum Bar", "Legendary", "Money", 20000, 50000, "Silver-white and heavy."),
	n("FirstComic", "Issue #1 Comic", "Legendary", "Pop", 20000, 55000, "Graded, sealed, perfect."),
	n("AstroHelmet", "Astronaut Helmet", "Legendary", "Space", 22000, 60000, "A gold visor reflects you."),
	-- v4: Mythic (very rare)
	n("LostMasterpiece", "The Lost Masterpiece", "Mythic", "Art", 120000, 250000, "A gilded frame under a sheet."),
	n("OceanSapphire", "Ocean Star Sapphire", "Mythic", "Jewel", 100000, 240000, "Deep blue light leaks out."),
	n("GoldToilet", "Solid Gold Toilet", "Mythic", "Money", 80000, 200000, "Shiny... and a toilet?!"),
	n("GoldenArcade", "Golden Arcade Cabinet", "Mythic", "Pop", 90000, 220000, "A gold marquee glows."),
	n("MoonRock", "Moon Rock", "Mythic", "Space", 110000, 250000, "A grey rock in a sealed case."),
	n("TRexSkull", "T-Rex Skull", "Mythic", "Space", 120000, 250000, "Huge teeth!"),
	n("PirateChest", "Pirate Treasure Chest", "Mythic", "Treasure", 90000, 230000, "Barnacles and gold."),
	n("GoldenIdol", "Golden Idol", "Mythic", "Treasure", 75000, 200000, "A small gold statue stares back."),
	-- v4: Secret (the chase: almost never)
	n("AlienArtifact", "Alien Artifact", "Secret", "Secret", 800000, 2000000, "It hums. It glows. It is not from here."),
	n("TimeMachine", "Time Machine", "Secret", "Secret", 700000, 1800000, "Clocks spin backwards around it."),
	n("DragonEgg", "Dragon Egg", "Secret", "Secret", 600000, 1600000, "It's warm. Something moves inside."),
	n("GoldenGnome", "The Golden Gnome", "Secret", "Secret", 500000, 1200000, "He's back. And he's gold."),
	n("BlackStar", "The Black Star Diamond", "Secret", "Secret", 900000, 2000000, "Light bends around it."),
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
	Box = { Name = "Cardboard Box", Weight = 40, Odds = { Common = 74, Uncommon = 21, Rare = 4.5, Epic = 0.5, Legendary = 0, Mythic = 0, Secret = 0 } },
	Tote = { Name = "Plastic Tote", Weight = 22, Odds = { Common = 70, Uncommon = 23, Rare = 6, Epic = 0.9, Legendary = 0.1, Mythic = 0, Secret = 0 } },
	Crate = { Name = "Wooden Crate", Weight = 18, Odds = { Common = 63.99, Uncommon = 26, Rare = 8, Epic = 1.8, Legendary = 0.2, Mythic = 0.01, Secret = 0 } },
	Sheet = { Name = "Covered Furniture", Weight = 9, Odds = { Common = 50.97, Uncommon = 30, Rare = 14.6, Epic = 4, Legendary = 0.4, Mythic = 0.03, Secret = 0 } },
	Trunk = { Name = "Steamer Trunk", Weight = 8, Odds = { Common = 47.95, Uncommon = 31, Rare = 16, Epic = 4.5, Legendary = 0.5, Mythic = 0.05, Secret = 0 } },
	Safe = { Name = "Steel Safe", Weight = 3, Odds = { Common = 11.58, Uncommon = 24, Rare = 37.5, Epic = 24, Legendary = 2.5, Mythic = 0.4, Secret = 0.02 } },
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
Items.Sets = Sets
Items.SetOrder = SetOrder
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
