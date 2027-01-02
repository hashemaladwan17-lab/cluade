--!strict
-- For the command bar of Studio, in a copy of the place, not while playing: hangs every gun with every part it takes
-- on a wall high above the map. Then `shared.rack(1)`, `shared.rack(2)` ... point the camera at one picture's worth
-- after the other; the call returns how many there are. `shared.rack(1, "left")` shows the other side.
local War: any = game:GetService("ReplicatedStorage"):WaitForChild("War")
local Config, Rules, Guns = require(War.Config) :: any, require(War.Rules) :: any, require(War.Guns) :: any

local old = workspace:FindFirstChild("Rack")
if old then
	old:Destroy()
end
local rack = Instance.new("Folder")
rack.Name = "Rack"
rack.Parent = workspace
local WIDE, TALL, COLUMNS, ROWS = 5.6, 2.4, 4, 4

local codes: { string } = {}
for _, group in { Config.PrimaryOrder, Config.SideOrder } do
	for _, fighter in group do
		for _, id in if Config.Fighters[fighter] then Config.Fighters[fighter].Guns else { fighter } do
			if Guns.plain(id) and not table.find(codes, id) then
				table.insert(codes, id)
				for _, slot in Config.SlotOrder do
					for i, part in Config.Fit[id][slot] or {} do
						if i > 1 then
							table.insert(codes, (Rules.code(Config, id, { [slot] = part }, 99)))
						end
					end
				end
				-- and one with the lot, where parts could get in each other's way
				table.insert(codes, (Rules.code(Config, id, { Optic = "Holo", Muzzle = "Suppressor", Guard = "Covers", Grip = "Angled", Laser = "Laser", Light = "Light", Mag = "Extended", Stock = "Skeleton" }, 99)))
			end
		end
	end
end
local per = COLUMNS * ROWS
local base = CFrame.new(0, 1500, 0)
for i, code in codes do
	local page, n = (i - 1) // per, (i - 1) % per
	local at = base * CFrame.new(0, -page * (ROWS * TALL + 6), 0) * CFrame.new(0, -(n // COLUMNS) * TALL, ((COLUMNS - 1) / 2 - n % COLUMNS) * WIDE)
	local gun = Guns.model(code):Clone()
	for _, p in gun:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
		end
	end
	gun:PivotTo(at)
	gun.Parent = rack
	for _, x in { -1, 1 } do -- its name, readable from either side
		local sign = Instance.new("Part")
		sign.Anchored, sign.Transparency, sign.Size = true, 1, Vector3.new(0.05, 0.3, WIDE - 0.4)
		sign.CFrame = at * CFrame.new(x * 0.3, -1.15, 0)
		local board = Instance.new("SurfaceGui")
		board.Face = if x > 0 then Enum.NormalId.Right else Enum.NormalId.Left
		board.LightInfluence, board.PixelsPerStud = 0, 90
		local text = Instance.new("TextLabel")
		text.Size, text.BackgroundTransparency, text.TextScaled, text.Text = UDim2.fromScale(1, 1), 1, true, code
		text.TextColor3 = Color3.new()
		text.Parent = board
		board.Parent = sign
		sign.Parent = rack
	end
end
for page = 0, (#codes - 1) // per do
	for _, x in { -3, 3 } do -- a light wall behind, seen from the front only
		local wall = Instance.new("Part")
		wall.Name = if x < 0 then "WallRight" else "WallLeft" -- by the side of the gun that is looked at
		wall.Anchored, wall.Material, wall.Color = true, Enum.Material.SmoothPlastic, Color3.fromRGB(190, 194, 198)
		wall.Size = Vector3.new(0.2, ROWS * TALL + 6, COLUMNS * WIDE + 20)
		wall.CFrame = base * CFrame.new(x, -page * (ROWS * TALL + 6) - (ROWS - 1) * TALL / 2, 0)
		wall.Parent = rack
	end
end
shared.rack = function(page: number, side: string?): number
	local x = if side == "left" then -1 else 1
	for _, wall in rack:GetChildren() do
		if wall.Name == "WallLeft" or wall.Name == "WallRight" then
			(wall :: BasePart).Transparency = if (wall.Name == "WallRight") == (x > 0) then 0 else 1
		end
	end
	local cam = workspace.CurrentCamera :: Camera
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 20
	local middle = base * CFrame.new(0, -(page - 1) * (ROWS * TALL + 6) - (ROWS - 1) * TALL / 2 - 0.3, 0)
	cam.CFrame = CFrame.lookAt((middle * CFrame.new(x * 40, 0, 0)).Position, middle.Position)
	return (#codes - 1) // per + 1
end
print("rack: " .. #codes .. " guns, " .. shared.rack(1) .. " pictures")
