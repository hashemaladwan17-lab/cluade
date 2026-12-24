-- Decorative details for the academy entrance. Built separately from World.
local SceneDetails = {}
local gold = Color3.fromRGB(231, 183, 101)
local stone = Color3.fromRGB(64, 46, 98)
local light = Color3.fromRGB(167, 137, 255)

function SceneDetails.build()
    local root = Instance.new("Folder")
    root.Name = "AcademyDetails"
    root.Parent = workspace
    local function part(name, size, cf, color, material)
        local p = Instance.new("Part")
        p.Name = name
        p.Size = size
        p.CFrame = cf
        p.Color = color
        p.Material = material
        p.Anchored = true
        p.CanCollide = false
        p.CanTouch = false
        p.CanQuery = false
        p.CastShadow = false
        p.Parent = root
        return p
    end
    -- Inlaid brass strips and diamond markers lead from spawn to the book.
    for _, side in {-1, 1} do
        part("WalkwayInlay", Vector3.new(0.15, 0.06, 38),
            CFrame.new(side * 6, 0.47, 69), gold, Enum.Material.Metal)
        for z = 53, 85, 4 do
            part("InlayDiamond", Vector3.new(0.7, 0.07, 0.7),
                CFrame.new(side * 6, 0.49, z) * CFrame.Angles(0, math.pi / 4, 0),
                light, Enum.Material.Neon)
        end
    end
    local function beam(name, a, b, width, color, material)
        local length = (b - a).Magnitude
        return part(name, Vector3.new(width, width, length),
            CFrame.lookAt((a + b) / 2, b), color, material)
    end
    -- A gilded arch frames the first view of the great spellbook.
    local archZ = 55
    for _, side in {-1, 1} do
        local x = side * 10.5
        part("ArchPlinth", Vector3.new(2.6, 1.2, 2.6), CFrame.new(x, 0.9, archZ), stone, Enum.Material.Marble)
        part("ArchColumn", Vector3.new(1.5, 9, 1.5), CFrame.new(x, 5.5, archZ), stone, Enum.Material.Marble)
        for _, y in {1.6, 2.3, 9.2, 10} do
            part("ColumnTrim", Vector3.new(1.9, 0.22, 1.9), CFrame.new(x, y, archZ), gold, Enum.Material.Metal)
        end
        local points = {
            Vector3.new(x, 10.2, archZ),
            Vector3.new(side * 7.2, 13.2, archZ),
            Vector3.new(side * 2.8, 14.7, archZ),
            Vector3.new(0, 15.1, archZ),
        }
        for i = 1, #points - 1 do
            beam("ArchStone", points[i], points[i + 1], 1.1, stone, Enum.Material.Marble)
            beam("ArchFiligree", points[i] + Vector3.new(0, 0, 0.58),
                points[i + 1] + Vector3.new(0, 0, 0.58), 0.17, gold, Enum.Material.Metal)
        end
    end
    part("Keystone", Vector3.new(1.2, 1.2, 1.2),
        CFrame.new(0, 15.2, archZ + 0.3) * CFrame.Angles(0, 0, math.pi / 4),
        light, Enum.Material.Neon)
    local function sign(position, title, subtitle)
        local mount = part("Wayfinding", Vector3.new(0.5, 0.5, 0.5),
            CFrame.new(position), stone, Enum.Material.SmoothPlastic)
        mount.Transparency = 1
        local gui = Instance.new("BillboardGui")
        gui.Name = "AcademySign"
        gui.Adornee = mount
        gui.Size = UDim2.fromOffset(190, 54)
        gui.StudsOffset = Vector3.new(0, 1.5, 0)
        gui.MaxDistance = 65
        gui.AlwaysOnTop = false
        gui.Parent = mount
        local card = Instance.new("Frame")
        card.Size = UDim2.fromScale(1, 1)
        card.BackgroundColor3 = stone
        card.BackgroundTransparency = 0.12
        card.BorderSizePixel = 0
        card.Parent = gui
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 8)
        corner.Parent = card
        local stroke = Instance.new("UIStroke")
        stroke.Color = gold
        stroke.Thickness = 1.5
        stroke.Parent = card
        local function label(value, y, height, size, color)
            local l = Instance.new("TextLabel")
            l.BackgroundTransparency = 1
            l.Position = UDim2.fromOffset(5, y)
            l.Size = UDim2.new(1, -10, 0, height)
            l.Font = Enum.Font.GothamBold
            l.TextSize = size
            l.TextColor3 = color
            l.Text = value
            l.Parent = card
        end
        label(title, 3, 25, 17, gold)
        label(subtitle, 28, 20, 11, Color3.fromRGB(239, 231, 255))
    end
    sign(Vector3.new(-12, 5, 68), "ACADEMY", "Follow the path to the spellbook")
    return root
end
return SceneDetails
