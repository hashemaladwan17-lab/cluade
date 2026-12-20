--!strict
-- Wayfinding: a bouncing BillboardGui over the active unit ("AUCTION — B-03 · 42 m"),
-- coloured by phase, hidden once you're standing at the door. Lives in PlayerGui so
-- streaming can't delete it; it just re-targets the unit's Front part.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Client = ReplicatedStorage:WaitForChild("SOLD"):WaitForChild("Client")
local Ui = require(Client:WaitForChild("Ui"))
local Net = require(Client:WaitForChild("Net"))

local C, F = Ui.C, Ui.F
local new = Ui.new

local Marker = {}

local HIDE_WITHIN = 28 -- studs from Front: you're there
local STUDS_TO_M = 0.28

function Marker.start()
	local pg = Net.me():WaitForChild("PlayerGui")
	local bb: BillboardGui = new("BillboardGui", {
		Name = "SOLD_Marker",
		AlwaysOnTop = true,
		LightInfluence = 0,
		Size = UDim2.fromOffset(300, 110),
		StudsOffsetWorldSpace = Vector3.new(0, 17, 0),
		MaxDistance = math.huge,
		ResetOnSpawn = false,
		Enabled = false,
		Parent = pg,
	})
	local holder = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = bb })
	local tag = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(280, 54), BackgroundColor3 = C.White, Parent = holder }, { Ui.corner(), Ui.stroke(C.Sky, 0, 4) })
	local text: TextLabel = new("TextLabel", { Size = UDim2.fromScale(1, 1), Text = "AUCTION", FontFace = F.Head, TextSize = 24, TextColor3 = C.Ink, Parent = tag })
	local arrow: TextLabel = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 52), Size = UDim2.fromOffset(60, 50), Text = "▼", FontFace = F.Head, TextSize = 46, TextColor3 = C.Sky, Parent = holder }, { Ui.textStroke(C.White, 3) })
	local stroke = tag:FindFirstChildOfClass("UIStroke") :: UIStroke

	Net.state()
	local function paint()
		local acc = Ui.phase(Net.phase())
		stroke.Color = acc.Color
		arrow.TextColor3 = acc.Color
	end
	Net.watch({ "Phase" }, paint)
	paint()

	local t = 0
	local cachedId, cachedFront = nil :: any, nil :: BasePart?
	RunService.RenderStepped:Connect(function(dt)
		t += dt
		local phase = Net.phase()
		local unitId = Net.get("UnitId")
		if unitId ~= cachedId or not (cachedFront and cachedFront.Parent) then
			cachedId, cachedFront = unitId, Net.unitPart(unitId, "Front")
		end
		local front = if phase ~= "Closing" then cachedFront else nil
		local root = Net.rootPart()
		if not front then
			bb.Enabled = false
			return
		end
		bb.Adornee = front
		local dist = if root then (root.Position - front.Position).Magnitude else math.huge
		bb.Enabled = dist > HIDE_WITHIN
		if bb.Enabled then
			local label = if phase == "Intermission" then "NEXT" elseif phase == "Opening" then "OPENING" else "AUCTION"
			text.Text = string.format("%s — %s · %d m", label, tostring(unitId), math.floor(dist * STUDS_TO_M + 0.5))
			arrow.Position = UDim2.new(0.5, 0, 0, 52 + math.abs(math.sin(t * 4)) * -8)
		end
	end)
end

return Marker
