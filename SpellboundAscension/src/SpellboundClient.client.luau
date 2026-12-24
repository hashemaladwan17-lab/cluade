local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Tween = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local player = Players.LocalPlayer
local guiRoot = player:WaitForChild("PlayerGui")
local remotes = Storage:WaitForChild("Spellbound")
local action = remotes:WaitForChild("Action")
local stateEvent = remotes:WaitForChild("State")
local config = require(Storage:WaitForChild("SpellboundConfig"))
local visuals = Storage:FindFirstChild("SpellboundVisuals")
local snapshot
local ui
local fx
local function request(...) action:FireServer(...) end
local function cast(slot) request("Cast",slot) end
local function combine(a,b) request("Combine",a,b) end
local function equip(slot,id) request("Equip",slot,id) end
local function train() request("Train") end
local function ascend() request("Ascend") end

if visuals and visuals:FindFirstChild("UI") then
    ui = require(visuals.UI).mount(guiRoot, {
        train=train, cast=cast, equip=equip, combine=combine, ascend=ascend,
    })
end
if visuals and visuals:FindFirstChild("VFX") then fx = require(visuals.VFX) end

if not ui then
    local gui = Instance.new("ScreenGui")
    gui.Name = "SpellboundHUD"
    gui.ResetOnSpawn = false
    gui.Parent = guiRoot
    local dark = Color3.fromRGB(23,20,43)
    local card = Color3.fromRGB(47,40,79)
    local accent = Color3.fromRGB(116,87,192)
    local gold = Color3.fromRGB(255,206,128)
    local white = Color3.fromRGB(244,239,255)
    local function round(obj,n)
        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0,n)
        c.Parent = obj
    end
    local panel = Instance.new("Frame")
    panel.Size = UDim2.fromOffset(340,520)
    panel.Position = UDim2.fromOffset(14,18)
    panel.BackgroundColor3 = dark
    panel.BorderSizePixel = 0
    panel.Parent = gui
    round(panel,16)
    local stroke = Instance.new("UIStroke")
    stroke.Color = accent
    stroke.Parent = panel
    local scale = Instance.new("UIScale")
    scale.Parent = panel
    local function resize()
        local cam = workspace.CurrentCamera
        if cam then scale.Scale = math.clamp(math.min(cam.ViewportSize.X/740,(cam.ViewportSize.Y-32)/520),0.58,1) end
    end
    resize()
    if workspace.CurrentCamera then workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize) end
    local function label(parent,text,x,y,w,h,color,size)
        local l = Instance.new("TextLabel")
        l.BackgroundTransparency = 1
        l.Position = UDim2.fromOffset(x,y)
        l.Size = UDim2.fromOffset(w,h)
        l.Text = text
        l.TextColor3 = color
        l.Font = Enum.Font.GothamBold
        l.TextSize = size
        l.TextXAlignment = Enum.TextXAlignment.Left
        l.TextWrapped = true
        l.Parent = parent
        return l
    end
    local function button(parent,text,x,y,w,h,fn,color)
        local b = Instance.new("TextButton")
        b.Position = UDim2.fromOffset(x,y)
        b.Size = UDim2.fromOffset(w,h)
        b.BackgroundColor3 = color or card
        b.BorderSizePixel = 0
        b.Text = text
        b.TextColor3 = white
        b.Font = Enum.Font.GothamBold
        b.TextSize = 13
        b.TextWrapped = true
        b.Parent = parent
        round(b,8)
        b.Activated:Connect(fn)
        return b
    end
    label(panel,"SPELLBOUND ASCENSION",14,8,310,30,gold,20)
    local stats = label(panel,"Loading...",14,40,310,26,white,14)
    local status = label(panel,"",14,68,310,30,gold,13)
    local content = Instance.new("ScrollingFrame")
    content.Size = UDim2.fromOffset(318,360)
    content.Position = UDim2.fromOffset(11,149)
    content.BackgroundTransparency = 1
    content.BorderSizePixel = 0
    content.ScrollBarThickness = 4
    content.Parent = panel
    local list = Instance.new("UIListLayout")
    list.Padding = UDim.new(0,7)
    list.Parent = content
    list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        content.CanvasSize = UDim2.fromOffset(0,list.AbsoluteContentSize.Y+12)
    end)
    local page, slot, first, second = "Train", 1, 1, 2
    local tabs = {}
    local function row(text,fn,color)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1,-8,0,42)
        b.BackgroundColor3 = color or card
        b.BorderSizePixel = 0
        b.TextColor3 = white
        b.Text = text
        b.Font = Enum.Font.GothamBold
        b.TextSize = 13
        b.TextWrapped = true
        b.Parent = content
        round(b,8)
        b.Activated:Connect(fn)
        return b
    end
    local function spellName(id)
        if not snapshot then return id end
        for _, s in snapshot.spells do if s.id == id then return s.name end end
        return id
    end
    local function build()
        for _, child in content:GetChildren() do if child:IsA("GuiObject") then child:Destroy() end end
        content.CanvasPosition = Vector2.zero
        for name,b in pairs(tabs) do b.BackgroundColor3 = name == page and accent or card end
        if page == "Train" then
            row("Train affinities  +mana",train,accent)
            row("Train five times to unlock combinations",function() end)
            if snapshot then
                for _,s in snapshot.spells do
                    if not s.element2 then row(s.name.."  •  Mastery "..s.mastery,function() end) end
                end
            end
        elseif page == "Spells" then
            for i=1,4 do
                row("Slot "..i.."  •  "..spellName(snapshot and snapshot.equipped[i] or ""),function()
                    slot=i
                    build()
                end,i == slot and accent or card)
            end
            if snapshot then
                for _,s in snapshot.spells do
                    if s.unlocked then row("Equip "..s.name,function() equip(slot,s.id) end) end
                end
            end
        elseif page == "Fuse" then
            row("Affinity A  •  "..config.Order[first],function() first=first%#config.Order+1; build() end)
            row("Affinity B  •  "..config.Order[second],function() second=second%#config.Order+1; build() end)
            row("Combine  •  80 mana",function() combine(config.Order[first],config.Order[second]) end,accent)
            if snapshot then
                for _,s in snapshot.spells do
                    if s.element2 then row(s.name..(s.unlocked and "  •  Unlocked" or "  •  Locked"),function() end) end
                end
            end
        else
            if snapshot then
                row(snapshot.target.name.."  •  HP "..snapshot.target.hp.."/"..snapshot.target.maxHp,function() end)
                for i=1,4 do
                    row("Cast "..spellName(snapshot.equipped[i]),function() cast(i) end,accent)
                end
                row("Ascend  •  "..snapshot.ascendCost.." mana + 3 wins",ascend)
            end
        end
    end
    for i,name in {"Train","Spells","Fuse","Trials"} do
        tabs[name] = button(panel,name,11+(i-1)*80,108,76,34,function() page=name; build() end)
    end
    local hide = button(gui,"HUD",0,0,68,32,function() panel.Visible=not panel.Visible end)
    hide.Position = UDim2.new(1,-80,0,18)
    ui = {
        render=function(s)
            local changed = not snapshot or not snapshot.equipped
            if snapshot then
                for i=1,4 do if snapshot.equipped[i] ~= s.equipped[i] then changed=true end end
                for i,spell in s.spells do
                    if snapshot.spells[i].unlocked ~= spell.unlocked then changed=true end
                    if page == "Train" and snapshot.spells[i].mastery ~= spell.mastery then changed=true end
                end
            end
            snapshot = s
            stats.Text = "Mana "..math.floor(s.mana).."   |   Ascensions "..s.ascensions
            status.Text = s.target.name.."  •  HP "..s.target.hp.."/"..s.target.maxHp
            if changed then build() end
        end,
        notify=function(message)
            status.Text = message
        end,
    }
end

local function simpleCast(c)
    local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    if not root or not snapshot then return end
    local orb = Instance.new("Part")
    orb.Shape = Enum.PartType.Ball
    orb.Size = Vector3.new(1.5,1.5,1.5)
    orb.Material = Enum.Material.Neon
    orb.Color = c.Color
    orb.Anchored = true
    orb.CanCollide, orb.CanTouch, orb.CanQuery = false,false,false
    orb.Position = root.Position + Vector3.new(0,1,0)
    orb.Parent = workspace
    Debris:AddItem(orb,0.8)
    Tween:Create(orb,TweenInfo.new(0.35,Enum.EasingStyle.Quad),{
        Position=snapshot.target.position, Size=Vector3.new(5,5,5), Transparency=1,
    }):Play()
end
stateEvent.OnClientEvent:Connect(function(s,message,event)
    ui.render(s)
    snapshot = s
    if message then ui.notify(message) end
    local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    if event and root then
        if fx and event.Kind == "Train" then fx.train(root.Position)
        elseif fx and event.Kind == "Ascend" then fx.ascend(root.Position)
        elseif event.Kind == "Cast" then
            if fx then fx.cast(event.Element,event.Element2,root.Position,s.target.position)
            else simpleCast(event) end
        end
    end
end)
request("Sync")
