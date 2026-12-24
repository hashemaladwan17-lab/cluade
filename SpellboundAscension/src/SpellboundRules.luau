local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("SpellboundConfig"))
local Rules = {}
function Rules.MaxHP(wins)
    return math.floor(110 * (1.65 ^ (wins % 12)))
end
function Rules.AscendCost(ascensions)
    return 600 * (ascensions + 1)
end
function Rules.Mastery(mastery,id)
    local f = Config.Fusions[id]
    if f then return math.floor((mastery[f.A]+mastery[f.B])/2) end
    return mastery[id] or 0
end
function Rules.Damage(mastery,ascensions,wins,hp,maxHp,id)
    local fusion = Config.Fusions[id]
    local spell = Config.Elements[id] or fusion
    if not spell then return 0 end
    local damage = math.floor((spell.Base+Rules.Mastery(mastery,id)*2)*(1+ascensions*0.25))
    if fusion and fusion.Effect == "Burst" then damage = math.floor(damage*1.25) end
    if wins >= 2 and hp < maxHp*0.5 and not (fusion and fusion.Effect == "Pierce") then
        damage = math.floor(damage*0.7)
    end
    return damage
end
return Rules
