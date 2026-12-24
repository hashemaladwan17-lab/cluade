--!strict
-- Checks the pure rules each time the game starts in Studio. Prints one line when all pass.
if not game:GetService("RunService"):IsStudio() then
	return
end
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("SpellboundConfig")) :: any
local Rules = require(script.Parent:WaitForChild("SpellboundRules")) :: any

assert(#Config.Order == 6 and #Config.FusionOrder == 15, "expected 6 elements and 15 fusions")
for _, id in Config.FusionOrder do
	local f = Config.Fusions[id]
	assert(Config.PairId(f.A, f.B) == id and Config.PairId(f.B, f.A) == id, "pair lookup mismatch")
	assert(Config.EffectText[f.Effect], "fusion without a known effect")
end
assert(Config.PairId("Ember", "Ember") == nil and Config.PairId(1, {}) == nil, "bad pairs must be rejected")

assert(Rules.Level(0) == 0 and Rules.Level(4) == 0 and Rules.Level(5) == 1 and Rules.Level(20) == 2)
assert(Rules.LevelProgress(5) == 0 and Rules.LevelProgress(19) < 1)

local function mastery(xp: number)
	local m = {}
	for _, id in Config.Order do
		m[id] = xp
	end
	return m
end
local base = Rules.Damage(mastery(0), 0, "Ember", "Ember")
assert(base == Config.Elements.Ember.Base)
assert(Rules.Damage(mastery(500), 0, "Ember", "Ember") > base, "mastery must add damage")
assert(Rules.Damage(mastery(0), 2, "Ember", "Ember") > base, "ascension must add damage")
assert(Rules.Damage(mastery(0), 0, "Ember", "Gale") > base, "weakness must add damage")
assert(Rules.Damage(mastery(0), 0, "nonsense", "Gale") == 0)
assert(Rules.AscendCost(1) > Rules.AscendCost(0) and Rules.FusionCost(1) > Rules.FusionCost(0))
assert(Rules.FusionCost(0) == 80, "first fusion should stay affordable")
for asc = 1, 40 do
	assert(Rules.Multiplier(asc) > Rules.Multiplier(asc - 1), "ascension bonus must keep growing")
	assert(Rules.AscendCost(asc) / Rules.Multiplier(asc) > Rules.AscendCost(asc - 1) / Rules.Multiplier(asc - 1),
		"ascension cost per unit of income should grow gradually")
end
-- Every region must be harder than the one before it.
for i = 2, #Config.Regions do
	local a, b = Config.Regions[i - 1], Config.Regions[i]
	assert(b.HP > a.HP and b.BossHP > a.BossHP and b.Mana > a.Mana, "region " .. i .. " is not harder")
end
print("Spellbound rules: all checks passed")
