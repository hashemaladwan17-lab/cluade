--!strict
-- What this machine draws of headquarters: the arm of the gate, the map on the board in the command tent, the card that
-- shows where your shots went on the firing range, the turning antenna of the radar. Which prompts there are yours to use
-- is decided here too.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.War.Config)
local Rules = require(ReplicatedStorage.War.Rules)
local Chart = require(script.Parent.Chart)
local Gun = require(script.Parent.Gun)
local Ui = require(script.Parent.Ui)
local World = require(script.Parent.World)

local me = Players.LocalPlayer
local battle = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Battle")
local C, V2 = Ui.C, Vector2.new
local Base = {}

local function ours(at: Vector3): boolean
	return (at.X < 0) == (World.side() == "Red")
end

-- Nobody is offered the other army's armoury or radio.
local hidden: { ProximityPrompt } = {}
ProximityPromptService.PromptShown:Connect(function(p: ProximityPrompt)
	local at = p.Parent
	if (p.Name == "Change kit" or p.Name == "Ask for a report") and at and at:IsA("BasePart") and not ours(at.Position) then
		p.Enabled = false
		table.insert(hidden, p)
	end
end)
me:GetAttributeChangedSignal("Side"):Connect(function()
	for _, p in hidden do
		p.Enabled = true
	end
	table.clear(hidden)
end)

----------------------------------------------------------------------------------------------------
-- The gates. The server says whether one is open; its arm swings here. The map comes and goes with the distance.
----------------------------------------------------------------------------------------------------
type Gate = { Up: number, Next: number, At: CFrame, Parts: { [BasePart]: CFrame } } -- Parts: where each sits from the hinge, closed
local gates: { [Model]: Gate } = {}
local boards: { [Model]: boolean } = {}

local function swing(model: Model, g: Gate, dt: number)
	local hinge = model.PrimaryPart
	if not hinge or (hinge.Position - World.eye()).Magnitude > 400 then
		return
	end
	local to = if model:GetAttribute("Open") then 1 else 0
	if g.Up == to and hinge.CFrame == g.At and os.clock() < g.Next then
		return
	end
	g.Up += math.clamp(to - g.Up, -dt / 1.4, dt / 1.4)
	g.At, g.Next = hinge.CFrame, os.clock() + 1
	local turn = CFrame.Angles((1 - math.cos(g.Up * math.pi)) / 2 * math.rad(76), 0, 0)
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p ~= hinge then
			local at = g.Parts[p] or hinge.CFrame:ToObjectSpace(p.CFrame) -- new here: as the server has it, closed
			g.Parts[p] = at
			p.CFrame = hinge.CFrame * turn * at
		end
	end
end

-- The antenna of a radar that works: round once in five seconds. Its station comes and goes with the distance.
type Radar = { Turn: number, Parts: { [BasePart]: CFrame } } -- Parts: where each sits from the hub
local radars: { [Model]: Radar } = {}
local function sweep(model: Model, r: Radar, dt: number)
	local hub = model.PrimaryPart
	local antenna = model:FindFirstChild("Antenna")
	if not (hub and antenna) or (hub.Position - World.eye()).Magnitude > 600 or battle:GetAttribute("Radar" .. (if hub.Position.X < 0 then "Red" else "Blue")) ~= true then
		return
	end
	r.Turn = (r.Turn + dt * math.pi * 2 / 5) % (math.pi * 2)
	local at = hub.CFrame * CFrame.Angles(0, -r.Turn, 0)
	local parts, goals = {}, {}
	for _, p in antenna:GetChildren() do
		if p:IsA("BasePart") then
			local from = r.Parts[p] or hub.CFrame:ToObjectSpace(p.CFrame) -- new here: as the server has it
			r.Parts[p] = from
			table.insert(parts, p)
			table.insert(goals, at * from)
		end
	end
	workspace:BulkMoveTo(parts, goals, Enum.BulkMoveMode.FireCFrameChanged)
end
-- Blow up theirs, repair your own.
local function offers()
	for model in radars do
		local panel = model:FindFirstChild("Panel") :: BasePart?
		for _, p in if panel then panel:GetChildren() else {} do
			if panel and p:IsA("ProximityPrompt") then
				local own = ours(panel.Position)
				p.Enabled = (p.Name == "Repair") == own and (battle:GetAttribute("Radar" .. (if panel.Position.X < 0 then "Red" else "Blue")) == true) ~= own
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- The board in the command tent: the front as it is now
----------------------------------------------------------------------------------------------------
local glass = Ui.new("SurfaceGui", { Name = "WarBoard", ResetOnSpawn = false, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 100, LightInfluence = 1, Enabled = false, Parent = me:WaitForChild("PlayerGui") })
local map = Chart.new(glass, V2(660, 424), 0.4583, false)
map.Frame.Size = UDim2.fromOffset(660, 424)

----------------------------------------------------------------------------------------------------
-- The firing range: your last shots on the board they hit
----------------------------------------------------------------------------------------------------
local gui = Ui.new("ScreenGui", { Name = "WarRange", ResetOnSpawn = false, DisplayOrder = 3, Enabled = false, Parent = me:WaitForChild("PlayerGui") })
local card = Ui.cluster(gui, V2(1, 0.5), UDim2.new(1, -24, 0.64, 0), V2(190, 262))
Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Ink, BackgroundTransparency = 0.25, Parent = card }, { Ui.stroke(C.Line) })
local head = Ui.text(card, "", 15, { Position = UDim2.fromOffset(12, 8), Size = UDim2.fromOffset(166, 20), FontFace = Ui.Head })
local PX = 30 -- to a stud; a board is 3.2 by 5.4
local sheet = Ui.new("Frame", { Size = UDim2.fromOffset(3.2 * PX, 5.4 * PX), Position = UDim2.fromOffset(47, 34), BackgroundColor3 = Color3.fromRGB(190, 176, 146), ClipsDescendants = true, Parent = card })
for _, piece in { { 1.9, 2.9, 2.6 }, { 1, 1.1, 4.7 } } do -- the man on it, as WorldBuilder has him: how wide and tall, and how high up; the board goes up to 6.1
	Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(piece[1] * PX, piece[2] * PX), Position = UDim2.fromOffset(1.6 * PX, (6.1 - piece[3]) * PX), BackgroundColor3 = Color3.fromRGB(52, 54, 48), Parent = sheet })
end
Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(0.5 * PX, 0.5 * PX), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(222, 216, 200), Parent = sheet })
local marks: { Frame } = {}
for i = 1, Config.Range.Group do
	marks[i] = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(7, 7), BackgroundColor3 = C.Bad, Visible = false, ZIndex = 3, Parent = sheet }, { Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }), Ui.stroke(C.Text, 1) })
end
local foot = Ui.text(card, "", 13, { Position = UDim2.fromOffset(12, 202), Size = UDim2.fromOffset(170, 52), TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = C.Sub })
local group: { Vector2 } = {} -- studs from the middle of the board, right and up
local last, stamp = 0, 0

Gun.hit = function(hit: RaycastResult)
	local board = hit.Instance
	local metres = board:GetAttribute("Metres")
	if board.Name ~= "Target" or type(metres) ~= "number" then
		return
	end
	local p = (board :: BasePart).CFrame:PointToObjectSpace(hit.Position)
	if metres ~= last or os.clock() - stamp > 12 then
		table.clear(group)
	end
	last, stamp = metres, os.clock()
	table.insert(group, V2(-p.X, p.Y)) -- you look at it from the front, where +X is on your left
	if #group > Config.Range.Group then
		table.remove(group, 1)
	end
	for i, m in marks do
		local at = group[i]
		m.Visible = at ~= nil
		if at then
			m.Position = UDim2.fromOffset((1.6 + at.X) * PX, (2.7 - at.Y) * PX)
			m.BackgroundTransparency = if i == #group then 0 else 0.45
		end
	end
	head.Text = ("%d METRES"):format(metres)
	foot.Text = Rules.group(group)
	gui.Enabled = true
end

----------------------------------------------------------------------------------------------------
task.spawn(function()
	local field = workspace:WaitForChild("Map")
	local function see(m: Instance)
		if m:IsA("Model") and m.Name == "BarrierGate" then
			gates[m] = { Up = 0, Next = 0, At = CFrame.identity, Parts = {} }
		elseif m:IsA("Model") and m.Name == "Command" then
			boards[m] = true
		elseif m:IsA("Model") and m.Name == "Radar" then
			radars[m] = { Turn = 0, Parts = {} }
		end
	end
	field.ChildAdded:Connect(see)
	field.ChildRemoved:Connect(function(m)
		(gates :: any)[m], (boards :: any)[m], (radars :: any)[m] = nil, nil, nil
	end)
	for _, m in field:GetChildren() do
		see(m)
	end
end)

RunService.Heartbeat:Connect(function(dt)
	for model, g in gates do
		swing(model, g, dt)
	end
	for model, r in radars do
		sweep(model, r, dt)
	end
end)

task.spawn(function()
	while true do
		task.wait(0.5)
		offers()
		local board: BasePart? = nil
		for m in boards do
			local b = m:FindFirstChild("Board") :: BasePart?
			if b and ours(b.Position) and (b.Position - World.eye()).Magnitude < 70 then
				board = b
			end
		end
		glass.Adornee, glass.Enabled = board, board ~= nil
		if board then
			Chart.update(map)
		end
		gui.Enabled = gui.Enabled and os.clock() - stamp < 9 and Gun.Alive
	end
end)

return Base
