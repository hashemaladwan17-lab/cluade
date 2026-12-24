local Lighting = game:GetService("Lighting")
local World = {}
World.Spawns = {}
World.Targets = {}

local function part(parent, name, size, cf, color, material, solid)
    local p = Instance.new("Part")
    p.Name = name
    p.Size = size
    p.CFrame = cf
    p.Color = color
    p.Material = material or Enum.Material.SmoothPlastic
    p.Anchored = true
    p.CanCollide = solid == true
    p.CanTouch = false
    p.Parent = parent
    return p
end
local function beam(parent, a, b, width, color)
    return part(parent, "Inlay", Vector3.new(width, width, (b-a).Magnitude),
        CFrame.lookAt((a+b)/2, b), color, Enum.Material.Neon)
end
local function ring(parent, center, radius, color, count)
    for i = 0, count-1 do
        local a = i * math.pi * 2 / count
        local b = (i+1) * math.pi * 2 / count
        beam(parent, center + Vector3.new(math.cos(a)*radius, 0, math.sin(a)*radius),
            center + Vector3.new(math.cos(b)*radius, 0, math.sin(b)*radius), 0.13, color)
    end
end
function World.Build()
    if workspace:FindFirstChild("SpellboundWorld") then return end
    local root = Instance.new("Folder")
    root.Name = "SpellboundWorld"
    root.Parent = workspace
    Lighting.ClockTime = 16.8
    Lighting.Brightness = 2
    Lighting.Ambient = Color3.fromRGB(115, 106, 151)
    Lighting.OutdoorAmbient = Color3.fromRGB(157, 166, 208)
    local atmosphere = Instance.new("Atmosphere")
    atmosphere.Color = Color3.fromRGB(194, 184, 255)
    atmosphere.Decay = Color3.fromRGB(110, 101, 172)
    atmosphere.Density = 0.24
    atmosphere.Parent = Lighting
    local stone = Color3.fromRGB(53, 46, 83)
    local gold = Color3.fromRGB(255, 199, 110)
    local colors = {Color3.fromRGB(143, 113, 255), Color3.fromRGB(255, 119, 82), Color3.fromRGB(91, 224, 241)}
    for region = 1, 3 do
        local model = Instance.new("Model")
        model.Name = ({"Astral Academy", "Ember Reach", "Frost Archive"})[region]
        model.Parent = root
        local o = Vector3.new((region-1)*180, 0, 0)
        local accent = colors[region]
        part(model, "Foundation", Vector3.new(94, 8, 72), CFrame.new(o + Vector3.new(0,-4.1,0)), stone, Enum.Material.Slate, true)
        part(model, "Courtyard", Vector3.new(91, 0.2, 69), CFrame.new(o), Color3.fromRGB(91,83,128), Enum.Material.Slate, true)
        ring(model, o + Vector3.new(0,0.16,0), 13, accent, 32)
        ring(model, o + Vector3.new(0,0.16,0), 10, gold, 24)
        for i = 0, 5 do
            local angle = i * math.pi/3
            local nextAngle = (i+2) * math.pi/3
            beam(model, o + Vector3.new(9*math.cos(angle),0.18,9*math.sin(angle)),
                o + Vector3.new(9*math.cos(nextAngle),0.18,9*math.sin(nextAngle)), 0.13, accent)
        end
        for side = -1, 1, 2 do
            for x = -36, 36, 18 do
                local base = o + Vector3.new(x,0,side*29)
                part(model, "Plinth", Vector3.new(5,1.4,5), CFrame.new(base+Vector3.new(0,0.7,0)), stone, Enum.Material.Basalt)
                part(model, "Pillar", Vector3.new(2.7,10,2.7), CFrame.new(base+Vector3.new(0,6,0)), stone, Enum.Material.Slate)
                part(model, "Crown", Vector3.new(3.8,0.5,3.8), CFrame.new(base+Vector3.new(0,11,0)), gold, Enum.Material.Metal)
                part(model, "Crystal", Vector3.new(2.6,4,2.6), CFrame.new(base+Vector3.new(0,13.4,0))*CFrame.Angles(0,math.pi/4,0), accent, Enum.Material.Neon)
            end
        end
        local target = o + Vector3.new(27,6,0)
        part(model, "Trial Dais", Vector3.new(12,1,12), CFrame.new(o+Vector3.new(27,0.6,0)), stone, Enum.Material.Metal, true)
        part(model, "Trial Crystal", Vector3.new(5,8,5), CFrame.new(target)*CFrame.Angles(0,math.pi/4,0.15), accent, Enum.Material.Neon)
        ring(model, o+Vector3.new(27,1.2,0), 5, gold, 20)
        local light = Instance.new("PointLight")
        light.Color = accent
        light.Brightness = 2
        light.Range = 18
        light.Parent = model["Trial Crystal"]
        World.Spawns[region] = o + Vector3.new(-29,4,0)
        World.Targets[region] = target
    end
end
return World
