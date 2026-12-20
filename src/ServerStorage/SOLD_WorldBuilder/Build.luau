-- Rebuilds SOLD! world sections in Edit mode (Studio command bar / MCP):
--   loadstring(game.ServerStorage.SOLD_WorldBuilder.Build.Source)()({ "Shell", "AuctionFloor" })
-- Pass nil to rebuild everything. Each section replaces its own model under workspace.SOLD_World.

local ORDER = { "Lighting", "Shell", "AuctionFloor", "Lobby", "Lounge", "Showroom", "Gallery", "Storage", "Signage" }

return function(only: { string }?)
	local WB = game:GetService("ServerStorage").SOLD_WorldBuilder
	local Kit = require(WB.Kit:Clone())
	local root = workspace:FindFirstChild("SOLD_World")
	if not root then
		root = Instance.new("Folder")
		root.Name = "SOLD_World"
		root.Parent = workspace
	end
	local report = {}
	for _, name in only or ORDER do
		local src = WB:FindFirstChild(name)
		if src then
			local old = root:FindFirstChild(name)
			if old then
				old:Destroy()
			end
			local fn = assert(loadstring(src.Source, "=" .. name))()
			local t = os.clock()
			fn(Kit, root)
			table.insert(report, string.format("%s %.2fs", name, os.clock() - t))
		end
	end
	local parts, lights = 0, 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		elseif d:IsA("Light") then
			lights += 1
		end
	end
	table.insert(report, string.format("parts=%d lights=%d", parts, lights))
	return report
end
