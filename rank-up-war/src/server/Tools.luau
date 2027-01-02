--!strict
-- What an engineer and a support gunner leave on the ground: anti-tank mines and boxes of ammunition.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)
local Combat = require(script.Parent.Combat)
local Net = require(script.Parent.Net)
local Progress = require(script.Parent.Progress)
local Soldiers = require(script.Parent.Soldiers)
local Support = require(script.Parent.Support)
local Tanks = require(script.Parent.Tanks)

type Unit = Soldiers.Unit
type Thing = { Owner: string, By: Unit, Model: Model, At: Vector3, Since: number, Left: number } -- Owner: his name, which outlives his body

local V, rgb = Vector3.new, Color3.fromRGB
local Tools = {}
local mines: { Thing }, boxes: { Thing } = {}, {}

local folder = Instance.new("Folder")
folder.Name = "Tools"
folder.Parent = workspace

local function put(model: Model, shape: Enum.PartType, size: Vector3, at: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Shape, p.Size, p.CFrame, p.Color, p.Material = shape, size, at, color, material
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Anchored, p.CanCollide, p.CanTouch = true, false, false
	p.Parent = model
	model.PrimaryPart = model.PrimaryPart or p
	return p
end

-- Where something can be set down: what he looks at, if that is near enough and level. Nobody builds on water.
local function spot(unit: Unit, dir: Vector3): RaycastResult?
	local from = unit.Head.Position
	local hit = workspace:Raycast(from, dir * Config.Mine.Reach, Combat.Cover)
	if not hit or hit.Normal.Y < 0.7 then
		local flat = (dir * V(1, 0, 1))
		local ahead = if flat.Magnitude > 0.01 then flat.Unit * 4 else unit.Root.CFrame.LookVector * 4
		hit = if Combat.clear(from, from + ahead) then Combat.land(from + ahead, Config.Mine.Reach) else nil
	end
	return if hit and hit.Normal.Y > 0.7 and hit.Material ~= Enum.Material.Water and not hit.Instance:IsDescendantOf(workspace:FindFirstChild("Vehicles") :: Instance) then hit else nil
end
local function lying(hit: RaycastResult, yaw: number): CFrame -- flat on the ground there
	local across = hit.Normal:Cross(V(math.sin(yaw), 0, math.cos(yaw))).Unit
	return CFrame.fromMatrix(hit.Position, across, hit.Normal)
end

local function drop(list: { Thing }, thing: Thing)
	local i = table.find(list, thing)
	if i then
		table.remove(list, i)
	end
	thing.Model:Destroy()
end
local function add(list: { Thing }, unit: Unit, model: Model, at: Vector3, left: number, most: number): Thing
	local own: { Thing } = {}
	for _, t in list do
		if t.Owner == unit.Name and t.By.Team == unit.Team then
			table.insert(own, t)
		end
	end
	if #own >= most then
		drop(list, own[1]) -- the one that has been there longest
	end
	model:SetAttribute("Team", unit.Team)
	model:SetAttribute("By", unit.Name)
	model.Parent = folder
	local thing: Thing = { Owner = unit.Name, By = unit, Model = model, At = at, Since = os.clock(), Left = left }
	table.insert(list, thing)
	return thing
end

local function no(player: Player, text: string): boolean
	Net.Fx:FireClient(player, "Toast", { Text = text })
	return false
end

function Support.gadgets.Mines(unit, player, dir)
	local hit = spot(unit, dir)
	if not hit then
		return no(player, "No level ground there to lay a mine")
	end
	for _, m in mines do
		if (m.At - hit.Position).Magnitude < 5 then
			return no(player, "Too close to another mine")
		end
	end
	local model = Instance.new("Model")
	model.Name = "Mine"
	local at = lying(hit, math.random() * math.pi * 2)
	local round = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder lies along its X
	local olive, dark = rgb(74, 78, 54), rgb(48, 50, 40)
	local body = put(model, Enum.PartType.Cylinder, V(0.42, 1.2, 1.2), at * CFrame.new(0, 0.1, 0) * round, olive, Enum.Material.Metal)
	put(model, Enum.PartType.Cylinder, V(0.12, 0.72, 0.72), at * CFrame.new(0, 0.34, 0) * round, dark, Enum.Material.Metal)
	put(model, Enum.PartType.Cylinder, V(0.1, 0.24, 0.24), at * CFrame.new(0, 0.42, 0) * round, rgb(120, 108, 74), Enum.Material.Metal)
	put(model, Enum.PartType.Block, V(0.5, 0.06, 0.1), at * CFrame.new(0, 0.1, 0.72), dark, Enum.Material.Metal)
	local thing = add(mines, unit, model, hit.Position, 1, Config.Mine.Most)
	unit.BusyUntil = os.clock() + 1
	Support.prompt(body, "Disarm", "Mine", Config.Mine.Disarm, 7).Triggered:Connect(function(by: Player)
		local enemy = Soldiers.forPlayer(by)
		if enemy and enemy.Alive and enemy.Team ~= thing.By.Team and table.find(mines, thing) and (enemy.Root.Position - thing.At).Magnitude < 14 then
			drop(mines, thing)
			Progress.addXp(by, Config.Xp.Repair)
			Net.Fx:FireClient(by, "Pay", { Text = "MINE DISARMED", Coins = Progress.pay(by, Config.Coins.Repair) })
		end
	end)
	return true
end

-- A box of ammunition. Anybody in the army can fill up at it: magazines, grenades and bandages, and what the T key does,
-- unless that is another box.
function Tools.box(unit: Unit, hit: RaycastResult)
	local model = Instance.new("Model")
	model.Name = "Box"
	local look = unit.Root.CFrame.LookVector
	local at = lying(hit, math.atan2(look.X, look.Z))
	local green, steel, wood = rgb(66, 72, 48), rgb(52, 54, 48), rgb(104, 88, 62)
	local body = put(model, Enum.PartType.Block, V(2.7, 1, 1.3), at * CFrame.new(0, 0.5, 0), green, Enum.Material.WoodPlanks)
	put(model, Enum.PartType.Block, V(2.76, 0.14, 1.36), at * CFrame.new(0, 1.05, 0.5) * CFrame.Angles(-1.9, 0, 0) * CFrame.new(0, 0, -0.5), green, Enum.Material.WoodPlanks) -- the lid, open
	put(model, Enum.PartType.Block, V(2.5, 0.06, 1.1), at * CFrame.new(0, 0.97, 0), wood, Enum.Material.Wood)
	for i = -3, 3 do -- magazines standing in it
		put(model, Enum.PartType.Block, V(0.24, 0.3, 0.78), at * CFrame.new(i * 0.33, 1.06, 0), steel, Enum.Material.Metal)
	end
	put(model, Enum.PartType.Block, V(0.62, 0.9, 1.3), at * CFrame.new(1.95, 0.45, 0.1) * CFrame.Angles(0, 0.2, 0), rgb(70, 76, 52), Enum.Material.Metal)
	put(model, Enum.PartType.Block, V(0.16, 0.1, 0.7), at * CFrame.new(1.95, 0.95, 0.1) * CFrame.Angles(0, 0.2, 0), steel, Enum.Material.Metal)
	local thing = add(boxes, unit, model, hit.Position, Config.Box.Uses, Config.Box.Most)
	Support.prompt(body, "Resupply", "Ammunition", Config.Supply.Time, Config.Supply.Reach).Triggered:Connect(function(player: Player)
		local taker = Soldiers.forPlayer(player)
		if not taker or taker.Team ~= thing.By.Team or not table.find(boxes, thing) or not Support.resupply(player, taker.Setup.Gadget == "Ammo") then
			return
		end
		thing.Left -= 1
		local giver = thing.By.Player
		if giver and giver ~= player and giver.Parent then
			Progress.count(giver, "Supplies")
			Progress.addXp(giver, Config.Xp.Supply)
			Net.Fx:FireClient(giver, "Pay", { Text = "RESUPPLIED " .. string.upper(taker.Name), Coins = Progress.pay(giver, Config.Coins.Supply) })
		end
		if thing.Left <= 0 then
			drop(boxes, thing)
		end
	end)
end
-- Put down at a soldier's feet, or where he looks.
function Tools.supply(unit: Unit, dir: Vector3): boolean
	local hit = spot(unit, dir)
	if hit then
		Tools.box(unit, hit)
	end
	return hit ~= nil
end
function Support.gadgets.Ammo(unit, player, dir)
	return Tools.supply(unit, dir) or no(player, "No level ground there to put it down")
end

task.spawn(function()
	while true do
		task.wait(0.1)
		local now = os.clock()
		for _, m in table.clone(mines) do
			if now > m.Since + Config.Mine.Lasts then
				drop(mines, m)
			elseif now > m.Since + Config.Mine.Arm and Combat.Live and Tanks.over(m.At, m.By.Team) then
				drop(mines, m)
				Combat.blast(m.At + V(0, 0.4, 0), Config.Mine.Radius, Config.Mine.Damage, m.By, "Mine", 1.3)
			end
		end
		for _, b in table.clone(boxes) do
			if now > b.Since + Config.Box.Lasts then
				drop(boxes, b)
			end
		end
	end
end)

return Tools
