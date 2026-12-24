--!strict
-- Every tunable number and name. Shared with clients for display only; the server decides outcomes.

export type Element = { Base: number, Cooldown: number }
export type Effect = "Burst" | "Pierce" | "Siphon"
export type Fusion = { Name: string, A: string, B: string, Effect: Effect, Base: number, Cooldown: number }
export type Region = {
	Name: string,
	Elements: { string }, -- regular enemies cycle through these
	HP: number,
	Damage: number,
	Mana: number,
	Boss: string,
	BossElement: string,
	BossHP: number,
	BossDamage: number,
	BossMana: number,
}

local config = {}

config.Order = { "Ember", "Tide", "Gale", "Stone", "Radiance", "Void" }
config.Elements = {
	Ember = { Base = 12, Cooldown = 0.65 },
	Tide = { Base = 11, Cooldown = 0.6 },
	Gale = { Base = 9, Cooldown = 0.5 },
	Stone = { Base = 15, Cooldown = 0.8 },
	Radiance = { Base = 12, Cooldown = 0.65 },
	Void = { Base = 13, Cooldown = 0.7 },
} :: { [string]: Element }

-- Strong against: a matching spell deals WeaknessBonus times damage.
config.Beats = { Tide = "Ember", Ember = "Gale", Gale = "Stone", Stone = "Tide", Radiance = "Void", Void = "Radiance" } :: { [string]: string }
config.WeaknessBonus = 1.5

config.EffectText = {
	Burst = "Hits every enemy near the target",
	Pierce = "Hits every enemy in a line",
	Siphon = "Heals you and gives mana",
} :: { [string]: string }

local EFFECT_STATS = {
	Burst = { Base = 38, Cooldown = 2.4 },
	Pierce = { Base = 46, Cooldown = 2.4 },
	Siphon = { Base = 34, Cooldown = 2.4 },
}

local FUSIONS: { { any } } = {
	{ "Ember", "Tide", "Steam Burst", "Siphon" },
	{ "Ember", "Gale", "Fire Vortex", "Burst" },
	{ "Ember", "Stone", "Magma Surge", "Pierce" },
	{ "Ember", "Radiance", "Solar Flare", "Burst" },
	{ "Ember", "Void", "Ash Rift", "Pierce" },
	{ "Tide", "Gale", "Cyclone Wave", "Burst" },
	{ "Tide", "Stone", "Silt Tide", "Pierce" },
	{ "Tide", "Radiance", "Prism Torrent", "Siphon" },
	{ "Tide", "Void", "Abyss Current", "Pierce" },
	{ "Gale", "Stone", "Sand Spiral", "Burst" },
	{ "Gale", "Radiance", "Dawn Stream", "Siphon" },
	{ "Gale", "Void", "Rift Wind", "Pierce" },
	{ "Stone", "Radiance", "Amber Pillar", "Burst" },
	{ "Stone", "Void", "Gravity Well", "Pierce" },
	{ "Radiance", "Void", "Eclipse", "Siphon" },
}

config.Fusions = {} :: { [string]: Fusion }
config.FusionOrder = {} :: { string }
local pairLookup: { [string]: string } = {}
for _, entry in FUSIONS do
	local a, b, name, effect = table.unpack(entry)
	local id = a .. "+" .. b
	local stats = (EFFECT_STATS :: any)[effect]
	config.Fusions[id] = { Name = name, A = a, B = b, Effect = effect, Base = stats.Base, Cooldown = stats.Cooldown }
	table.insert(config.FusionOrder, id)
	pairLookup[a .. ":" .. b] = id
	pairLookup[b .. ":" .. a] = id
end

function config.PairId(a: unknown, b: unknown): string?
	if typeof(a) ~= "string" or typeof(b) ~= "string" then
		return nil
	end
	return pairLookup[a .. ":" .. b]
end

-- Reach in studs, measured by the server from the caster.
config.CastRange = 90
config.BurstRadius = 18
config.PierceWidth = 9
config.SiphonHeal = 18 -- health per cast
config.SiphonMana = 0.5 -- of one training action
config.CrystalRadius = 15 -- training this close to a crystal is better
config.FirstFusionLevel = 1

config.Regions = {
	{
		Name = "Shattered Library", Elements = { "Gale", "Tide", "Void", "Ember" },
		HP = 60, Damage = 8, Mana = 25,
		Boss = "The Pageless King", BossElement = "Void", BossHP = 9000, BossDamage = 24, BossMana = 800,
	},
	{
		Name = "Cinder Reach", Elements = { "Ember", "Stone" },
		HP = 500, Damage = 13, Mana = 160,
		Boss = "The Ashen Regent", BossElement = "Ember", BossHP = 60000, BossDamage = 32, BossMana = 4500,
	},
	{
		Name = "Frostbound Archive", Elements = { "Tide", "Radiance" },
		HP = 2800, Damage = 19, Mana = 900,
		Boss = "The Frozen Scribe", BossElement = "Tide", BossHP = 240000, BossDamage = 40, BossMana = 26000,
	},
} :: { Region }

return config
