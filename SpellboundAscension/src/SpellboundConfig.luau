local config = {}
config.Order = {"Ember", "Tide", "Gale", "Stone", "Radiance", "Void"}
config.Elements = {
    Ember = {Name = "Ember", Color = Color3.fromRGB(255,110,72), Base = 12},
    Tide = {Name = "Tide", Color = Color3.fromRGB(73,172,255), Base = 11},
    Gale = {Name = "Gale", Color = Color3.fromRGB(105,231,177), Base = 10},
    Stone = {Name = "Stone", Color = Color3.fromRGB(220,172,112), Base = 13},
    Radiance = {Name = "Radiance", Color = Color3.fromRGB(255,222,133), Base = 12},
    Void = {Name = "Void", Color = Color3.fromRGB(173,128,255), Base = 12},
}
local pairsList = {
    {"Ember","Tide","Steam Burst","Siphon"},
    {"Ember","Gale","Fire Vortex","Burst"},
    {"Ember","Stone","Magma Surge","Pierce"},
    {"Ember","Radiance","Solar Flare","Burst"},
    {"Ember","Void","Ash Rift","Pierce"},
    {"Tide","Gale","Cyclone Wave","Burst"},
    {"Tide","Stone","Silt Tide","Pierce"},
    {"Tide","Radiance","Prism Torrent","Siphon"},
    {"Tide","Void","Abyss Current","Pierce"},
    {"Gale","Stone","Sand Spiral","Burst"},
    {"Gale","Radiance","Dawn Stream","Siphon"},
    {"Gale","Void","Rift Wind","Pierce"},
    {"Stone","Radiance","Amber Pillar","Burst"},
    {"Stone","Void","Gravity Well","Pierce"},
    {"Radiance","Void","Eclipse","Siphon"},
}
config.Fusions = {}
config.FusionOrder = {}
local pairLookup = {}
for _, entry in pairsList do
    local a, b, name, effect = table.unpack(entry)
    local id = a .. "+" .. b
    local ca, cb = config.Elements[a].Color, config.Elements[b].Color
    config.Fusions[id] = {Name = name, A = a, B = b, Color = ca:Lerp(cb, 0.5), Base = 32, Cost = 80, Effect = effect}
    table.insert(config.FusionOrder, id)
    pairLookup[a .. ":" .. b] = id
    pairLookup[b .. ":" .. a] = id
end
function config.PairId(a, b)
    if typeof(a) ~= "string" or typeof(b) ~= "string" then return nil end
    return pairLookup[a .. ":" .. b]
end
config.Regions = {
    {Name = "Astral Academy", Boss = "Trial Sentinel", HP = 110, Reward = 35},
    {Name = "Ember Reach", Boss = "Cinder Warden", HP = 340, Reward = 90},
    {Name = "Frost Archive", Boss = "Archive Keeper", HP = 850, Reward = 200},
}
return config
