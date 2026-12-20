--!strict
-- Renders server auction state onto every world display (SurfaceGuis tagged SOLD_Display).
-- Any TextLabel with a "Bind" attribute shows the AuctionState attribute of that name.
-- "Countdown" is computed locally from EndsAt so the network only carries phase changes.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage.SOLD.Shared.Palette)
local C = Palette.Colors

local Displays = {}

local PILL = {
	Preview = { bg = C.Champagne, fg = C.NearBlack },
	Call = { bg = C.Ivory, fg = C.NearBlack },
	Bidding = { bg = C.Signal, fg = C.Ivory },
	Intermission = { bg = C.Graphite, fg = C.Ivory },
	Reveal = { bg = C.Champagne, fg = C.NearBlack },
	Results = { bg = C.Champagne, fg = C.NearBlack },
	Passed = { bg = C.Graphite, fg = C.Ivory },
}

function Displays.start()
	local state = ReplicatedStorage.SOLD:WaitForChild("AuctionState")
	local bound: { [TextLabel]: string } = {}
	local pills: { [Frame]: boolean } = {}

	local function formatTime(seconds: number): string
		seconds = math.max(0, math.ceil(seconds))
		return string.format("%02d:%02d", seconds // 60, seconds % 60)
	end

	local function paintPill(pill: Frame)
		local look = PILL[state:GetAttribute("PhaseKey") :: string] or PILL.Preview
		pill.BackgroundColor3 = look.bg
		for _, child in pill:GetChildren() do
			if child:IsA("TextLabel") then
				child.TextColor3 = look.fg
			end
		end
	end

	local function refresh(label: TextLabel, key: string)
		if key == "Countdown" then
			return -- handled by the clock loop
		end
		local value = state:GetAttribute(key)
		if value ~= nil then
			label.Text = tostring(value)
		end
	end

	local function consider(d: Instance)
		if d:IsA("TextLabel") then
			local key = d:GetAttribute("Bind")
			if typeof(key) == "string" then
				bound[d] = key
				refresh(d, key)
			end
			-- a pill's label can replicate after the pill itself; repaint so it gets the right colour
			local parent = d.Parent
			if parent and parent:IsA("Frame") and parent.Name == "PhasePill" then
				paintPill(parent)
			end
		elseif d:IsA("Frame") and d.Name == "PhasePill" then
			pills[d] = true
			paintPill(d)
		end
	end

	-- A display can stream in before its labels have replicated, so keep listening for children.
	local listeners: { [Instance]: RBXScriptConnection } = {}
	local function track(gui: Instance)
		if listeners[gui] then
			return
		end
		for _, d in gui:GetDescendants() do
			consider(d)
		end
		listeners[gui] = gui.DescendantAdded:Connect(consider)
	end
	local function untrack(gui: Instance)
		if listeners[gui] then
			listeners[gui]:Disconnect()
			listeners[gui] = nil
		end
		for _, d in gui:GetDescendants() do
			bound[d :: any] = nil
			pills[d :: any] = nil
		end
	end

	for _, gui in CollectionService:GetTagged("SOLD_Display") do
		track(gui)
	end
	CollectionService:GetInstanceAddedSignal("SOLD_Display"):Connect(track)
	CollectionService:GetInstanceRemovedSignal("SOLD_Display"):Connect(untrack)

	state.AttributeChanged:Connect(function(attr: string)
		if attr == "PhaseKey" then
			for pill in pills do
				paintPill(pill)
			end
			return
		end
		for label, key in bound do
			if key == attr then
				refresh(label, key)
			end
		end
	end)

	-- countdown clock: 4 updates a second is plenty for a mm:ss readout
	task.spawn(function()
		while true do
			local endsAt = state:GetAttribute("EndsAt")
			if typeof(endsAt) == "number" then
				local left = endsAt - workspace:GetServerTimeNow()
				local text = formatTime(left)
				local urgent = left <= 10
				for label, key in bound do
					if key == "Countdown" then
						label.Text = text
						label.TextColor3 = if urgent then C.Signal else C.Ivory
					end
				end
			end
			task.wait(0.25)
		end
	end)
end

return Displays
