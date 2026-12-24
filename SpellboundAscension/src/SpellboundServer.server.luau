local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage:WaitForChild("SpellboundConfig"))
local Rules = require(script.Parent:WaitForChild("SpellboundRules"))

local folder = Instance.new("Folder")
folder.Name = "Spellbound"
folder.Parent = ReplicatedStorage
local action = Instance.new("RemoteEvent")
action.Name = "Action"
action.Parent = folder
local state = Instance.new("RemoteEvent")
state.Name = "State"
state.Parent = folder

local worldFolder = ServerStorage:FindFirstChild("SpellboundVisuals")
local anchors
if worldFolder and worldFolder:FindFirstChild("World") then
    local root = Instance.new("Folder")
    root.Name = "SpellboundWorld"
    root.Parent = workspace
    anchors = require(worldFolder.World).build(root)
else
    local world = require(script.Parent:WaitForChild("WorldFallback"))
    world.Build()
    anchors = {spawn = CFrame.new(world.Spawns[1]), bossSpawn = CFrame.new(world.Targets[1])}
end

local profiles = {}
local store = not RunService:IsStudio() and DataStoreService:GetDataStore("SpellboundAscension_v1") or nil
local function fresh()
    local mastery = {}
    for _, id in Config.Order do mastery[id] = 0 end
    return {
        Mana = 0, Ascensions = 0, Mastery = mastery, Fusions = {},
        Equipped = {"Ember","Tide","Gale","Stone"}, Wins = 0,
        TargetHP = 110, LastCast = 0, LastTrain = 0, CanSave = false,
    }
end
local function maxHP(p)
    return Rules.MaxHP(p.Wins)
end
local function ascendCost(p) return Rules.AscendCost(p.Ascensions) end
local function spellInfo(id)
    return Config.Elements[id] or Config.Fusions[id]
end
local function unlocked(p, id)
    return Config.Elements[id] ~= nil or p.Fusions[id] == true
end
local function spellMastery(p, id)
    return Rules.Mastery(p.Mastery,id)
end
local function send(player, message, cast)
    local p = profiles[player]
    if not p then return end
    local spells = {}
    for _, id in Config.Order do
        table.insert(spells, {id=id, name=id, element=id, unlocked=true,
            mastery=p.Mastery[id], masteryProgress=(p.Mastery[id]%5)/5, cooldown=0.65})
    end
    for _, id in Config.FusionOrder do
        local f = Config.Fusions[id]
        table.insert(spells, {id=id, name=f.Name, element=f.A, element2=f.B,
            unlocked=unlocked(p,id), mastery=spellMastery(p,id),
            masteryProgress=math.min(p.Mastery[f.A],p.Mastery[f.B],5)/5, cooldown=0.65})
    end
    state:FireClient(player, {
        mana=p.Mana, manaPerSecond=4+p.Ascensions*2, manaPerTrain=12+p.Ascensions*6,
        ascensions=p.Ascensions, ascendCost=ascendCost(p), multiplier=1+p.Ascensions*0.25,
        spells=spells, equipped=p.Equipped, fusionCost=80,
        target={name="Trial Sentinel", hp=p.TargetHP, maxHp=maxHP(p), position=anchors.bossSpawn.Position},
        wins=p.Wins, canAscend=p.Wins>=3 and p.Mana>=ascendCost(p),
    }, message, cast)
end
local function save(player, p)
    if not store or not p.CanSave then return end
    local record = {Mana=p.Mana, Ascensions=p.Ascensions, Mastery=p.Mastery,
        Fusions=p.Fusions, Equipped=p.Equipped, Wins=p.Wins, TargetHP=p.TargetHP}
    local ok, err = pcall(function() store:SetAsync(tostring(player.UserId), record) end)
    if not ok then warn("Spellbound save failed:", err) end
end
local function join(player)
    local p = fresh()
    if store then
        local ok, record = pcall(function() return store:GetAsync(tostring(player.UserId)) end)
        if ok then
            if type(record) == "table" then
                p.Mana = tonumber(record.Mana) or 0
                p.Ascensions = tonumber(record.Ascensions) or 0
                p.Wins = tonumber(record.Wins) or 0
                p.TargetHP = tonumber(record.TargetHP) or maxHP(p)
                for _, id in Config.Order do
                    p.Mastery[id] = tonumber(record.Mastery and record.Mastery[id]) or 0
                end
                for _, id in Config.FusionOrder do
                    p.Fusions[id] = record.Fusions and record.Fusions[id] == true or nil
                end
                for slot = 1, 4 do
                    local id = record.Equipped and record.Equipped[slot]
                    if id and spellInfo(id) and unlocked(p,id) then p.Equipped[slot] = id end
                end
            end
            p.CanSave = true
        else
            warn("Spellbound load failed; this session will not save.")
        end
    end
    if not player.Parent then return end
    profiles[player] = p
    local function place(character)
        if character:WaitForChild("HumanoidRootPart", 10) then character:PivotTo(anchors.spawn) end
    end
    player.CharacterAdded:Connect(place)
    if player.Character then task.spawn(place, player.Character) end
    send(player)
end
Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(function(player)
    local p = profiles[player]
    if p then save(player,p) end
    profiles[player] = nil
end)
for _, player in Players:GetPlayers() do task.spawn(join,player) end

action.OnServerEvent:Connect(function(player, kind, a, b)
    local p = profiles[player]
    if not p then return end
    if kind == "Sync" then
        send(player)
    elseif kind == "Train" then
        local now = os.clock()
        if now-p.LastTrain < 0.18 then return end
        p.LastTrain = now
        p.Mana += 12+p.Ascensions*6
        for _, id in Config.Order do p.Mastery[id] += 1 end
        send(player, nil, {Kind="Train"})
    elseif kind == "Combine" then
        local id = Config.PairId(a,b)
        local f = id and Config.Fusions[id]
        if not f or p.Fusions[id] then return end
        if p.Mastery[f.A] < 5 or p.Mastery[f.B] < 5 then
            send(player,"Train to mastery 5 to combine.")
        elseif p.Mana < f.Cost then
            send(player,"More mana required.")
        else
            p.Mana -= f.Cost
            p.Fusions[id] = true
            send(player,f.Name.." discovered!")
        end
    elseif kind == "Equip" then
        if typeof(a) ~= "number" or a%1 ~= 0 or a < 1 or a > 4 then return end
        if typeof(b) ~= "string" or not spellInfo(b) or not unlocked(p,b) then return end
        p.Equipped[a] = b
        send(player,"Spell equipped.")
    elseif kind == "Cast" then
        if typeof(a) ~= "number" or a%1 ~= 0 or a < 1 or a > 4 then return end
        local id = p.Equipped[a]
        local spell = spellInfo(id)
        local now = os.clock()
        if not spell or not unlocked(p,id) or now-p.LastCast < 0.65 then return end
        p.LastCast = now
        local fusion = Config.Fusions[id]
        local damage = Rules.Damage(p.Mastery,p.Ascensions,p.Wins,p.TargetHP,maxHP(p),id)
        if fusion and fusion.Effect == "Siphon" then p.Mana += 8 end
        p.TargetHP = math.max(0,p.TargetHP-damage)
        local message = spell.Name.." dealt "..damage
        if p.TargetHP == 0 then
            p.Wins += 1
            p.Mana += 45
            p.TargetHP = maxHP(p)
            message = "Trial won! +45 mana"
        end
        send(player,message,{Kind="Cast", Name=spell.Name, Color=spell.Color,
            Element=fusion and fusion.A or id, Element2=fusion and fusion.B or nil, Damage=damage})
    elseif kind == "Ascend" then
        if p.Wins < 3 or p.Mana < ascendCost(p) then
            send(player,"Win 3 trials and collect the required mana first.")
            return
        end
        local nextProfile = fresh()
        nextProfile.Ascensions = p.Ascensions + 1
        nextProfile.CanSave = p.CanSave
        profiles[player] = nextProfile
        send(player,"Ascended! Your permanent multiplier increased.",{Kind="Ascend"})
    end
end)
task.spawn(function()
    local ticks = 0
    while task.wait(1) do
        ticks += 1
        for player,p in pairs(profiles) do
            p.Mana += 4+p.Ascensions*2
            send(player)
            if ticks%60 == 0 then task.spawn(save,player,p) end
        end
    end
end)
game:BindToClose(function()
    for player,p in pairs(profiles) do save(player,p) end
end)
