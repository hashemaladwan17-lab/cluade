--!strict
-- Every number a designer would want to tune. No logic here (see Rules).
local rgb = Color3.fromRGB

export type Weapon = {
	Name: string,
	Kind: "Primary" | "Pistol" | "Rocket",
	Level: number, -- career level that unlocks it
	Damage: number,
	Head: number, -- headshot multiplier
	Rpm: number,
	Auto: boolean,
	Mag: number,
	Reload: number,
	Pellets: number,
	Spread: number, -- hip-fire cone in degrees
	AimSpread: number,
	Recoil: number, -- degrees of kick per shot
	Range: number, -- full damage up to here, then falls to MinDamage at MaxRange
	MaxRange: number,
	MinDamage: number,
	AimFov: number,
	Speed: number, -- walk speed multiplier
	Pitch: number, -- gunshot pitch
	Blurb: string,
}
export type Skin = { Name: string, Rarity: string, Price: number, Colors: { Color3 }, Material: Enum.Material?, Glow: boolean? }
export type Reward = { Coins: number?, Skin: string?, Xp: number? }

local Config = {}

Config.Title = "RANK UP WAR"

Config.Match = {
	Length = 480,
	ScoreToWin = 300,
	Intermission = 14,
	TeamSize = 8, -- bots fill each team up to this
	FlagTick = 2, -- seconds between points for held flags
	CaptureTime = 6, -- one soldier; more soldiers are faster, up to 3x
	CaptureRadius = 18,
	RespawnTime = 3,
	SpawnProtection = 3,
}

Config.Teams = {
	Red = { Name = "RED", Color = rgb(235, 64, 58) },
	Blue = { Name = "BLUE", Color = rgb(44, 132, 245) },
} :: { [string]: { Name: string, Color: Color3 } }

-- Battle ranks reset every battle. This is the hook: everyone starts a Private, the best become General.
Config.Ranks = {
	{ Name = "PRIVATE", Xp = 0, Color = rgb(176, 184, 196), Perk = "Rifle and pistol" },
	{ Name = "CORPORAL", Xp = 100, Color = rgb(116, 196, 110), Perk = "GRENADES unlocked" },
	{ Name = "SERGEANT", Xp = 250, Color = rgb(60, 186, 220), Perk = "Reload 30% faster" },
	{ Name = "LIEUTENANT", Xp = 450, Color = rgb(80, 130, 255), Perk = "ROCKET LAUNCHER unlocked" },
	{ Name = "CAPTAIN", Xp = 700, Color = rgb(166, 98, 255), Perk = "Body armor: 130 health" },
	{ Name = "COLONEL", Xp = 1000, Color = rgb(255, 122, 50), Perk = "RADAR SWEEP unlocked" },
	{ Name = "GENERAL", Xp = 1400, Color = rgb(255, 200, 40), Perk = "AIRSTRIKE unlocked" },
}
Config.RankIndex = { Grenade = 2, FastReload = 3, Rocket = 4, Armor = 5, Radar = 6, Airstrike = 7 } :: { [string]: number }
Config.GeneralBounty = 200 -- extra rank XP for taking down a General (who drops back to Colonel)

Config.RankXp = { Kill = 100, Headshot = 25, Assist = 50, Capture = 100, Defend = 25 }
Config.Coins = { Kill = 5, Assist = 2, Capture = 15, Win = 60, Loss = 30, Mvp = 40 }

Config.Abilities = {
	Grenade = { Cooldown = 14, Radius = 16, Damage = 115, Fuse = 2 },
	Rocket = { Cooldown = 22, Radius = 14, Damage = 120, Speed = 170 },
	Radar = { Cooldown = 45, Duration = 10 },
	Airstrike = { Cooldown = 50, Radius = 18, Damage = 140, Bombs = 8, Delay = 2, MaxRange = 320 },
} :: { [string]: any }

Config.Health = { Base = 100, Armor = 130, RegenDelay = 5, RegenPerSecond = 18 }
Config.Move = { Walk = 16, Sprint = 24, Slide = 46, SlideTime = 0.55, SlideCooldown = 1.4 }

local function weapon(w: any): Weapon
	return w
end
Config.Weapons = {
	Ranger = weapon({ Name = "Ranger", Kind = "Primary", Level = 1, Damage = 22, Head = 1.5, Rpm = 620, Auto = true, Mag = 30, Reload = 2, Pellets = 1, Spread = 2.2, AimSpread = 0.35, Recoil = 0.55, Range = 110, MaxRange = 260, MinDamage = 14, AimFov = 48, Speed = 1, Pitch = 1, Blurb = "All-round assault rifle" }),
	Buzz = weapon({ Name = "Buzz", Kind = "Primary", Level = 3, Damage = 17, Head = 1.4, Rpm = 880, Auto = true, Mag = 32, Reload = 1.7, Pellets = 1, Spread = 2.8, AimSpread = 0.9, Recoil = 0.4, Range = 55, MaxRange = 150, MinDamage = 9, AimFov = 56, Speed = 1.08, Pitch = 1.35, Blurb = "Run-and-gun SMG" }),
	Breacher = weapon({ Name = "Breacher", Kind = "Primary", Level = 5, Damage = 13, Head = 1.2, Rpm = 85, Auto = false, Mag = 6, Reload = 2.4, Pellets = 9, Spread = 4.2, AimSpread = 3.2, Recoil = 2.4, Range = 24, MaxRange = 70, MinDamage = 3, AimFov = 60, Speed = 1.04, Pitch = 0.7, Blurb = "Door-kicking shotgun" }),
	Scout = weapon({ Name = "Scout", Kind = "Primary", Level = 8, Damage = 46, Head = 1.8, Rpm = 230, Auto = false, Mag = 12, Reload = 2.2, Pellets = 1, Spread = 2.6, AimSpread = 0.1, Recoil = 1.3, Range = 180, MaxRange = 340, MinDamage = 34, AimFov = 32, Speed = 0.98, Pitch = 0.9, Blurb = "Three taps, any range" }),
	Hammer = weapon({ Name = "Hammer", Kind = "Primary", Level = 12, Damage = 20, Head = 1.4, Rpm = 700, Auto = true, Mag = 75, Reload = 4.2, Pellets = 1, Spread = 3.4, AimSpread = 0.7, Recoil = 0.5, Range = 100, MaxRange = 260, MinDamage = 13, AimFov = 52, Speed = 0.88, Pitch = 0.85, Blurb = "75 rounds of cover fire" }),
	Longshot = weapon({ Name = "Longshot", Kind = "Primary", Level = 16, Damage = 95, Head = 2, Rpm = 48, Auto = false, Mag = 5, Reload = 2.8, Pellets = 1, Spread = 6, AimSpread = 0, Recoil = 3.2, Range = 400, MaxRange = 600, MinDamage = 80, AimFov = 18, Speed = 0.92, Pitch = 0.6, Blurb = "One headshot, one kill" }),
	Sidekick = weapon({ Name = "Sidekick", Kind = "Pistol", Level = 1, Damage = 26, Head = 1.5, Rpm = 330, Auto = false, Mag = 12, Reload = 1.3, Pellets = 1, Spread = 1.6, AimSpread = 0.5, Recoil = 0.9, Range = 60, MaxRange = 160, MinDamage = 14, AimFov = 58, Speed = 1.1, Pitch = 1.5, Blurb = "Never reload when you can swap" }),
	Thumper = weapon({ Name = "Thumper", Kind = "Rocket", Level = 1, Damage = 0, Head = 1, Rpm = 60, Auto = false, Mag = 1, Reload = 1, Pellets = 1, Spread = 0, AimSpread = 0, Recoil = 3, Range = 1, MaxRange = 1, MinDamage = 0, AimFov = 55, Speed = 0.95, Pitch = 0.5, Blurb = "Lieutenants and up" }),
} :: { [string]: Weapon }
Config.PrimaryOrder = { "Ranger", "Buzz", "Breacher", "Scout", "Hammer", "Longshot" }

Config.Rarity = {
	Common = rgb(150, 162, 182),
	Rare = rgb(40, 150, 255),
	Epic = rgb(170, 80, 255),
	Legendary = rgb(255, 176, 0),
} :: { [string]: Color3 }
-- Skins fit every gun, so nobody can ever get one they can't use. Colors = body, accent, detail.
Config.Skins = {
	Standard = { Name = "Standard", Rarity = "Common", Price = 0, Colors = { rgb(58, 63, 72), rgb(120, 92, 62), rgb(28, 30, 36) } },
	Desert = { Name = "Desert", Rarity = "Common", Price = 300, Colors = { rgb(214, 180, 122), rgb(150, 112, 66), rgb(70, 58, 42) } },
	Jungle = { Name = "Jungle", Rarity = "Common", Price = 300, Colors = { rgb(78, 116, 62), rgb(46, 74, 44), rgb(30, 38, 28) } },
	Arctic = { Name = "Arctic", Rarity = "Rare", Price = 900, Colors = { rgb(236, 243, 250), rgb(120, 190, 236), rgb(60, 80, 104) } },
	Bubblegum = { Name = "Bubblegum", Rarity = "Rare", Price = 900, Colors = { rgb(255, 128, 196), rgb(255, 220, 240), rgb(130, 60, 160) } },
	Hazard = { Name = "Hazard", Rarity = "Rare", Price = 900, Colors = { rgb(255, 200, 30), rgb(30, 30, 34), rgb(60, 60, 66) } },
	Toxic = { Name = "Toxic", Rarity = "Epic", Price = 2200, Colors = { rgb(34, 40, 36), rgb(120, 255, 70), rgb(20, 24, 22) }, Glow = true },
	Ultraviolet = { Name = "Ultraviolet", Rarity = "Epic", Price = 2200, Colors = { rgb(46, 28, 84), rgb(190, 90, 255), rgb(24, 16, 44) }, Glow = true },
	Inferno = { Name = "Inferno", Rarity = "Legendary", Price = 5000, Colors = { rgb(44, 18, 16), rgb(255, 106, 20), rgb(20, 12, 12) }, Glow = true },
	Gold = { Name = "Solid Gold", Rarity = "Legendary", Price = 6500, Colors = { rgb(255, 200, 48), rgb(255, 232, 140), rgb(168, 112, 20) }, Material = Enum.Material.Metal },
	-- not sold for coins (Price < 0): earned or in a pack
	Recruit = { Name = "Recruit Red", Rarity = "Rare", Price = -1, Colors = { rgb(200, 44, 40), rgb(250, 240, 230), rgb(52, 22, 24) } },
	Veteran = { Name = "Veteran", Rarity = "Epic", Price = -1, Colors = { rgb(28, 58, 48), rgb(228, 186, 80), rgb(16, 28, 26) } },
	Vip = { Name = "VIP", Rarity = "Legendary", Price = -1, Colors = { rgb(24, 24, 30), rgb(255, 206, 60), rgb(255, 206, 60) }, Material = Enum.Material.Metal },
	Champion = { Name = "Season Champion", Rarity = "Legendary", Price = -1, Colors = { rgb(250, 250, 255), rgb(60, 220, 255), rgb(255, 200, 60) }, Glow = true },
} :: { [string]: Skin }
Config.SkinOrder = { "Standard", "Desert", "Jungle", "Arctic", "Bubblegum", "Hazard", "Toxic", "Ultraviolet", "Inferno", "Gold", "Recruit", "Veteran", "Vip", "Champion" }
Config.DailyShopSize = 4 -- skins on sale each day, same for everyone, 20% off

-- Robux. Id = 0 means "not created yet": the shop hides it. No random items are sold for Robux and
-- coins only buy named skins, so there are no loot-box odds to publish and no country blocks.
Config.Passes = {
	Vip = { Id = 0, Robux = 299, Name = "VIP", Text = "VIP gun skin, gold name, +50% coins every battle" },
	DoubleCoins = { Id = 0, Robux = 349, Name = "2x Coins", Text = "Double coins from battles, forever" },
	Season = { Id = 0, Robux = 399, Name = "Season 1 Pass", Text = "Unlocks the gold row of all 20 season tiers" },
} :: { [string]: { Id: number, Robux: number, Name: string, Text: string } }
Config.Products = {
	Starter = { Id = 0, Robux = 49, Name = "Starter Pack", Text = "Recruit Red skin + 1,000 coins. One time only", Coins = 1000, Skin = "Recruit", Once = true },
	Coins1 = { Id = 0, Robux = 79, Name = "1,000 Coins", Text = "", Coins = 1000 },
	Coins2 = { Id = 0, Robux = 299, Name = "4,500 Coins", Text = "+12% extra", Coins = 4500 },
	Coins3 = { Id = 0, Robux = 799, Name = "13,000 Coins", Text = "+29% extra", Coins = 13000 },
} :: { [string]: { Id: number, Robux: number, Name: string, Text: string, Coins: number, Skin: string?, Once: boolean? } }
Config.PassOrder = { "Season", "Vip", "DoubleCoins" }
Config.ProductOrder = { "Starter", "Coins1", "Coins2", "Coins3" }

-- Day 1..7, then loops. Missing a day keeps your place: we never punish a player for having a life.
Config.Daily = {
	{ Coins = 100 }, { Coins = 150 }, { Coins = 200 }, { Coins = 300 }, { Coins = 400 }, { Coins = 500 }, { Coins = 1000, Skin = "Veteran" },
} :: { Reward }
-- Minutes played this session -> gift.
Config.Playtime = {
	{ Minutes = 3, Coins = 50 }, { Minutes = 8, Coins = 100 }, { Minutes = 15, Coins = 200 }, { Minutes = 25, Coins = 350 },
}
Config.Quests = {
	{ Id = "Kills", Text = "Defeat %d enemies", Goal = 25, Coins = 120 },
	{ Id = "Captures", Text = "Capture %d flags", Goal = 6, Coins = 120 },
	{ Id = "Headshots", Text = "Land %d headshot takedowns", Goal = 8, Coins = 150 },
	{ Id = "Battles", Text = "Finish %d battles", Goal = 3, Coins = 120 },
	{ Id = "Wins", Text = "Win %d battles", Goal = 2, Coins = 150 },
	{ Id = "Captain", Text = "Reach CAPTAIN in %d battles", Goal = 2, Coins = 180 },
	{ Id = "Explosives", Text = "Defeat %d enemies with explosives", Goal = 6, Coins = 150 },
}
Config.QuestsPerDay = 3

Config.Season = {
	Name = "SEASON 1",
	XpPerTier = 900,
	Free = {} :: { [number]: Reward },
	Gold = {} :: { [number]: Reward },
}
for tier = 1, 20 do
	Config.Season.Free[tier] = { Coins = if tier % 5 == 0 then 200 else 50 }
	Config.Season.Gold[tier] = { Coins = if tier % 5 == 0 then 500 else 150 }
end
Config.Season.Free[10] = { Skin = "Jungle" }
Config.Season.Gold[1] = { Skin = "Hazard" }
Config.Season.Gold[10] = { Skin = "Ultraviolet" }
Config.Season.Gold[20] = { Skin = "Champion" }

Config.FriendBonus = 0.1 -- +10% coins while a friend is in the server

local function builtin(n: string): string
	return "rbxasset://sounds/" .. n
end
Config.Sounds = {
	Shot = { Id = builtin("Rocket shot.wav"), Volume = 0.35 },
	Boom = { Id = builtin("collide.wav"), Volume = 1 },
	Reload = { Id = builtin("switch.wav"), Volume = 0.5 },
	Hit = { Id = builtin("clickfast.wav"), Volume = 0.6 },
	Kill = { Id = builtin("electronicpingshort.wav"), Volume = 0.6 },
	Click = { Id = builtin("clickfast.wav"), Volume = 0.4 },
	Capture = { Id = "rbxassetid://9126073001", Volume = 0.7 },
	Promote = { Id = "rbxassetid://1840076509", Volume = 0.8 },
	General = { Id = "rbxassetid://1839881844", Volume = 0.8 },
	Win = { Id = "rbxassetid://1839881844", Volume = 0.8 },
	Lose = { Id = builtin("bass.wav"), Volume = 0.6 },
	Reward = { Id = "rbxassetid://9046893107", Volume = 0.6 },
	Buy = { Id = "rbxassetid://9113728042", Volume = 0.6 },
	Siren = { Id = builtin("electronicpingshort.wav"), Volume = 0.8 },
} :: { [string]: { Id: string, Volume: number } }

return Config
