--!strict
-- Showroom effects: rainbow hue cycling + sparkles on SOLD_Display models (by their Mutation
-- attribute), and on your own plot a "+" marker over each free pedestal (tap: open Inventory)
-- and a padlock over pedestals you haven't unlocked yet (tap: open Shop).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Client = ReplicatedStorage:WaitForChild("SOLD"):WaitForChild("Client")
local Ui = require(Client:WaitForChild("Ui"))
local Net = require(Client:WaitForChild("Net"))
local Audio = require(Client:WaitForChild("Audio"))
local Menus = require(Client:WaitForChild("Menus"))

local C = Ui.C
local new = Ui.new

local Showroom = {}

---------------------------------------------------------------- display FX
local rainbow: { [Model]: { BasePart } } = {}
local fx: { [Model]: Instance } = {}

local SPARKLE: { [string]: Color3 } = { Gold = Ui.Mutation.Gold.Color, Diamond = Ui.Mutation.Diamond.Color, Rainbow = C.White }

local function undress(m: Model)
	rainbow[m] = nil
	if fx[m] then
		fx[m]:Destroy()
		fx[m] = nil
	end
end

local function dress(inst: Instance)
	if not inst:IsA("Model") then
		return
	end
	local m = inst :: Model
	undress(m)
	local mut = m:GetAttribute("Mutation")
	if mut == "Rainbow" then
		local parts = {}
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				table.insert(parts, d)
			end
		end
		rainbow[m] = parts
	end
	local col = SPARKLE[tostring(mut)]
	local part = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	if col and part then
		fx[m] = new("ParticleEmitter", {
			Name = "SOLD_MutationSparkle",
			Texture = "rbxasset://textures/particles/sparkles_main.dds",
			Color = ColorSequence.new(Ui.lighten(col, 0.5), col),
			LightEmission = 0.9,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) }),
			Transparency = NumberSequence.new(0.1, 1),
			Lifetime = NumberRange.new(0.8, 1.4),
			Speed = NumberRange.new(0.5, 2),
			SpreadAngle = Vector2.new(180, 180),
			Rate = if mut == "Rainbow" then 10 elseif mut == "Diamond" then 7 else 4,
			Parent = part,
		})
	end
end

---------------------------------------------------------------- pedestal markers
type Marker = { bb: BillboardGui, plus: TextButton, lock: TextButton }
local markers: { [BasePart]: Marker } = {}
local myPlot: Instance? = nil

local function slotOf(p: BasePart): number
	return tonumber(p:GetAttribute("Slot")) or tonumber(p.Name:match("%d+")) or 0
end

local function markerFor(ped: BasePart, pg: PlayerGui): Marker
	local mk = markers[ped]
	if mk then
		return mk
	end
	local bb: BillboardGui = new("BillboardGui", { Name = "SOLD_Pedestal", Adornee = ped, AlwaysOnTop = false, LightInfluence = 0, Size = UDim2.fromOffset(64, 64), StudsOffsetWorldSpace = Vector3.new(0, ped.Size.Y / 2 + 1.8, 0), MaxDistance = 70, ResetOnSpawn = false, Active = true, Parent = pg })
	local plus, plusL = Ui.button({ Name = "Plus", Size = UDim2.fromScale(1, 1), Radius = 32, Parent = bb }, C.Mint, "+", 40)
	plusL.Size = UDim2.fromScale(1, 1)
	local lock, _ = Ui.button({ Name = "Lock", Size = UDim2.fromScale(1, 1), Radius = 32, Parent = bb }, C.Sub, "🔒", 30)
	plus.Activated:Connect(function()
		Menus.open("Inventory")
	end)
	lock.Activated:Connect(function()
		Audio.play("Click")
		Menus.open("Shop")
	end)
	mk = { bb = bb, plus = plus, lock = lock }
	markers[ped] = mk
	ped.Destroying:Once(function()
		bb:Destroy()
		markers[ped] = nil
	end)
	return mk :: Marker
end

local function paintMarkers(pg: PlayerGui)
	local p = Net.profile
	local pedestals = myPlot and myPlot:FindFirstChild("Pedestals")
	if not pedestals or not p then
		for _, mk in markers do
			mk.bb.Enabled = false
		end
		return
	end
	local used: { [number]: boolean } = {}
	for _, it in (if type(p.Items) == "table" then p.Items else {}) :: any do
		local s = tonumber(it.Slot) or 0
		if s > 0 then
			used[s] = true
		end
	end
	local slots = tonumber(p.Slots) or 8
	for _, ped in pedestals:GetChildren() do
		if ped:IsA("BasePart") then
			local n = slotOf(ped)
			local mk = markerFor(ped, pg)
			-- only the next locked pedestal shows a padlock, so a fresh showroom is not a wall of locks
			mk.bb.Enabled = n > 0 and not used[n] and n <= slots + 1
			mk.plus.Visible = n <= slots
			mk.lock.Visible = n > slots
		end
	end
	-- markers left on another plot (plot index changed)
	for ped, mk in markers do
		if not ped:IsDescendantOf(pedestals) then
			mk.bb.Enabled = false
		end
	end
end

local function findPlot(): Instance?
	local idx = Net.me():GetAttribute("PlotIndex")
	if idx == nil then
		return nil
	end
	for _, plot in CollectionService:GetTagged("SOLD_Plot") do
		if plot:GetAttribute("PlotIndex") == idx then
			return plot
		end
	end
	return nil
end

---------------------------------------------------------------- start
function Showroom.start()
	local pg = Net.me():WaitForChild("PlayerGui") :: PlayerGui

	for _, m in CollectionService:GetTagged("SOLD_Display") do
		dress(m)
	end
	CollectionService:GetInstanceAddedSignal("SOLD_Display"):Connect(dress)
	CollectionService:GetInstanceRemovedSignal("SOLD_Display"):Connect(function(m)
		if m:IsA("Model") then
			undress(m)
		end
	end)

	-- rainbow: ~15 Hz is plenty and cheap
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 1 / 15 then
			return
		end
		acc = 0
		local t = os.clock()
		for m, parts in rainbow do
			if not m.Parent then
				rainbow[m] = nil
			else
				for i, part in parts do
					part.Color = Ui.rainbow(t, i * 0.07)
				end
			end
		end
	end)

	local function refresh()
		myPlot = findPlot()
		paintMarkers(pg)
	end
	Net.me():GetAttributeChangedSignal("PlotIndex"):Connect(refresh)
	CollectionService:GetInstanceAddedSignal("SOLD_Plot"):Connect(function()
		task.defer(refresh)
	end)
	Net.onProfile(function()
		refresh()
	end)
	refresh()
end

return Showroom
