--!strict
-- Client entry point for the SOLD! world: visuals only (displays, area grading, ambient life).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = ReplicatedStorage:WaitForChild("SOLD"):WaitForChild("Client")

for _, name in { "Displays", "ZoneController", "Ambient" } do
	local ok, err = pcall(function()
		require(Client:WaitForChild(name) :: ModuleScript).start()
	end)
	if not ok then
		warn("[SOLD] " .. name .. " failed to start: " .. tostring(err))
	end
end
