local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("SpellboundConfig"))
local Rules = require(script.Parent:WaitForChild("SpellboundRules"))
assert(#Config.Order == 6, "Expected six affinities")
assert(#Config.FusionOrder == 15, "Expected fifteen combinations")
for _,id in Config.FusionOrder do
    local f = Config.Fusions[id]
    assert(Config.PairId(f.A,f.B) == id and Config.PairId(f.B,f.A) == id, "Pair lookup mismatch")
end
local mastery = {}
for _,id in Config.Order do mastery[id] = 5 end
local normal = Rules.Damage(mastery,0,0,110,110,"Ember")
assert(normal > 0)
assert(Rules.Damage(mastery,1,0,110,110,"Ember") > normal, "Ascension bonus missing")
assert(Rules.Damage(mastery,0,2,20,110,"Ember") < normal, "Guard should reduce damage")
assert(Rules.Damage(mastery,0,2,20,110,"Ember+Stone") == Rules.Damage(mastery,0,0,110,110,"Ember+Stone"), "Pierce should bypass guard")
assert(Rules.AscendCost(1) > Rules.AscendCost(0))
print("Spellbound core checks passed")
