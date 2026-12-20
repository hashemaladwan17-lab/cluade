--!strict
-- Showroom plots: one per player (PlotIndex 1..8), the server-built displays on their pedestals,
-- the owner sign, the 1 s income tick and the Home teleport.
-- WORLD builds the plots (tag SOLD_Plot, attribute PlotIndex, Pedestals/Pedestal_NN, Sign, Spawn);
-- they may appear after the server starts, so everything is looked up by index on demand.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SOLD = ReplicatedStorage:WaitForChild("SOLD")
local Items = require(SOLD.Shared.Items)
local Config = require(SOLD.Shared.Config)
local Format = require(SOLD.Shared.Format)
-- ItemArt only builds parts, so the client's module is safe (and keeps the art identical) on the server.
local ItemArt = require(SOLD:WaitForChild("Client"):WaitForChild("ItemArt")) :: any

local Collection = require(script.Parent.Collection)
local Profile = require(script.Parent.Profile)

local MAX_PLOTS = 8
local EMPTY_SIGN = "EMPTY SHOWROOM"
local GOLD = Color3.fromRGB(255, 196, 40)
local ICE = Color3.fromRGB(150, 235, 255)

type Shown = { Model: Model, Slot: number, Mut: string, ItemId: string, Label: TextLabel }

local Showroom = {}

local plotOf: { [Player]: number } = {}
local shown: { [Player]: { [string]: Shown } } = {}

local root = workspace:FindFirstChild("SOLD_Showrooms") or Instance.new("Folder")
root.Name = "SOLD_Showrooms"
root.Parent = workspace

local function plotModel(index: number): Instance?
	for _, inst in CollectionService:GetTagged("SOLD_Plot") do
		if inst:GetAttribute("PlotIndex") == index then
			return inst
		end
	end
	return nil
end

local function pedestal(plot: Instance, slot: number): BasePart?
	local folder = plot:FindFirstChild("Pedestals")
	if not folder then
		return nil
	end
	local p = folder:FindFirstChild(string.format("Pedestal_%02d", slot))
	if p and p:IsA("BasePart") then
		return p
	end
	for _, c in folder:GetChildren() do
		if c:IsA("BasePart") and c:GetAttribute("Slot") == slot then
			return c
		end
	end
	return nil
end

local function setSign(index: number, text: string)
	local plot = plotModel(index)
	local sign = plot and plot:FindFirstChild("Sign")
	local label = sign and sign:FindFirstChild("Label", true)
	if label and label:IsA("TextLabel") then
		label.Text = text
	end
end

local function plotFolder(index: number): Folder
	local name = "Plot_" .. index
	local f = root:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = root
	end
	return f :: Folder
end

----------------------------------------------------------------------------------------------------
-- Display models
----------------------------------------------------------------------------------------------------

local function applyMutation(m: Model, mut: string)
	if mut ~= "Gold" and mut ~= "Diamond" then
		return -- Rainbow is animated by the client from the Mutation attribute
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			if mut == "Gold" then
				d.Color = GOLD
				d.Material = Enum.Material.Metal
				d.Reflectance = 0.25
			else
				d.Color = ICE
				d.Material = Enum.Material.Glass
				d.Transparency = math.max(d.Transparency, 0.15)
				d.Reflectance = 0.35
			end
		end
	end
end

local function billboard(m: Model, ped: BasePart): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Name = "Tag"
	gui.Adornee = ped
	gui.Size = UDim2.fromOffset(200, 64)
	gui.StudsOffsetWorldSpace = Vector3.new(0, ped.Size.Y / 2 + Config.Progression.DisplayHeight + 1.4, 0)
	gui.MaxDistance = 70
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.RichText = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Parent = gui
	gui.Parent = m
	return label
end

local function tagText(it: Collection.Item, perSec: number): string
	local def = Items.get(it.Id)
	local rarity = def and Items.Rarity[def.Rarity]
	local mut = Items.Mutations[it.Mut]
	local head = if mut and mut.Label ~= ""
		then string.format('<font color="#%s">%s</font> ', mut.Color:ToHex(), mut.Label)
		else ""
	return string.format(
		'%s<font color="#%s">%s</font>\n<font color="#7CFF8A">%s/s</font>',
		head,
		if rarity then rarity.Color:ToHex() else "FFFFFF",
		def and def.Name or it.Id,
		Format.money(perSec)
	)
end

local function build(player: Player, uid: string, it: Collection.Item, ped: BasePart, parent: Instance): Shown?
	local def = Items.get(it.Id)
	if not def then
		return nil
	end
	local top = ped.CFrame * CFrame.new(0, ped.Size.Y / 2, 0)
	local plot = plotModel(plotOf[player] or 0)
	local spawn = plot and plot:FindFirstChild("Spawn")
	-- face the entrance (the plot's Spawn sits there); fall back to the pedestal's own facing
	local base = top
	if spawn and spawn:IsA("BasePart") then
		local target = Vector3.new(spawn.Position.X, top.Position.Y, spawn.Position.Z)
		if (target - top.Position).Magnitude > 0.1 then
			base = CFrame.lookAt(top.Position, target)
		end
	end
	local ok, model = pcall(ItemArt.build, def.Art, base)
	if not ok or typeof(model) ~= "Instance" then
		warn("[SOLD] display build failed for", def.Art, model)
		return nil
	end
	local m = model :: Model
	m.WorldPivot = base -- scale around the bottom centre so it stays on the pedestal
	local size = m:GetExtentsSize()
	local s = math.min(Config.Progression.DisplayHeight / math.max(size.Y, 0.1), 3.4 / math.max(size.X, size.Z, 0.1))
	pcall(function()
		m:ScaleTo(math.clamp(s, 0.2, 6))
	end)
	applyMutation(m, it.Mut)
	m.Name = "Display_" .. it.Id
	m:SetAttribute("Owner", player.UserId)
	m:SetAttribute("Uid", uid)
	m:SetAttribute("ItemId", it.Id)
	m:SetAttribute("Mutation", it.Mut)
	m:SetAttribute("Rarity", def.Rarity)
	m:SetAttribute("Value", it.Value)
	m:SetAttribute("Slot", it.Slot)
	CollectionService:AddTag(m, "SOLD_Display")
	local label = billboard(m, ped)
	m.Parent = parent
	return { Model = m, Slot = it.Slot, Mut = it.Mut, ItemId = it.Id, Label = label }
end

-- Brings the plot in line with the profile: builds new/moved displays, drops removed ones,
-- refreshes every tag's $/s (the multiplier changes with the Collection Book and passes).
local function render(player: Player, d: Collection.Data)
	local index = plotOf[player]
	local mine = shown[player]
	if not index or not mine then
		return
	end
	local plot = plotModel(index)
	local folder = plotFolder(index)
	local mult = Collection.multiplier(d)
	for uid, s in mine do
		local it = d.Items[uid]
		if not plot or not it or it.Slot ~= s.Slot or it.Mut ~= s.Mut or it.Id ~= s.ItemId then
			s.Model:Destroy()
			mine[uid] = nil
		end
	end
	if not plot then
		return
	end
	for uid, it in d.Items do
		if it.Slot > 0 then
			local s = mine[uid]
			if not s then
				local ped = pedestal(plot, it.Slot)
				s = if ped then build(player, uid, it, ped, folder) else nil
				mine[uid] = s
			end
			if s then
				s.Label.Text = tagText(it, math.floor(Collection.itemIncome(it.Value) * mult))
			end
		end
	end
end

local function rerenderAll()
	for p, index in plotOf do
		setSign(index, p.DisplayName .. "'s Showroom")
		local plot = plotModel(index)
		if plot then
			plot:SetAttribute("OwnerId", p.UserId)
		end
		local d = Profile.get(p)
		if d then
			render(p, d)
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Plots
----------------------------------------------------------------------------------------------------

local function assign(player: Player)
	local used: { [number]: boolean } = {}
	for _, i in plotOf do
		used[i] = true
	end
	for i = 1, MAX_PLOTS do
		if not used[i] then
			plotOf[player] = i
			shown[player] = {}
			player:SetAttribute("PlotIndex", i)
			setSign(i, player.DisplayName .. "'s Showroom")
			local plot = plotModel(i)
			if plot then
				plot:SetAttribute("OwnerId", player.UserId)
			end
			return
		end
	end
	player:SetAttribute("PlotIndex", 0) -- more players than plots (server size should be 8)
end

local function free(player: Player)
	local index = plotOf[player]
	plotOf[player] = nil
	shown[player] = nil
	if index then
		local f = root:FindFirstChild("Plot_" .. index)
		if f then
			f:ClearAllChildren()
		end
		setSign(index, EMPTY_SIGN)
		local plot = plotModel(index)
		if plot then
			plot:SetAttribute("OwnerId", 0)
		end
	end
end

-- Teleports the player to their plot's entrance.
function Showroom.home(player: Player): (boolean, string?)
	local plot = plotModel(plotOf[player] or 0)
	local spawn = plot and plot:FindFirstChild("Spawn")
	local char = player.Character
	if not (spawn and spawn:IsA("BasePart")) then
		return false, "Your showroom isn't open yet."
	end
	if not (char and char:FindFirstChild("HumanoidRootPart")) then
		return false, "Respawning, try again."
	end
	char:PivotTo(spawn.CFrame + Vector3.new(0, 3.5, 0))
	return true, nil
end

function Showroom.plotIndex(player: Player): number?
	return plotOf[player]
end

function Showroom.start(income: RemoteEvent)
	for _, p in Players:GetPlayers() do
		assign(p)
	end
	Players.PlayerAdded:Connect(assign)
	Players.PlayerRemoving:Connect(free)
	Profile.onChanged(render)
	CollectionService:GetInstanceAddedSignal("SOLD_Plot"):Connect(function()
		task.defer(rerenderAll) -- a plot streamed in / was built after players joined
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			for p, d in Profile.loaded() do
				local amount = Collection.incomePerSec(d)
				if amount > 0 and p.Parent then
					Profile.addCashQuiet(p, amount)
					income:FireClient(p, { Amount = amount })
				end
			end
		end
	end)
end

return Showroom
