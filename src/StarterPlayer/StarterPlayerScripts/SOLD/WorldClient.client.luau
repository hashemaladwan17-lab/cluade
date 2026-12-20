--!strict
-- Client entry point for SOLD!: world visuals (displays, area grading, ambient life) and the
-- auction UI (HUD, inspection prompts, cinematic reveal). Nothing here is trusted by the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = ReplicatedStorage:WaitForChild("SOLD"):WaitForChild("Client")

for _, name in { "Displays", "ZoneController", "Ambient", "Hud", "Inspection", "Reveal" } do
	local ok, err = pcall(function()
		require(Client:WaitForChild(name) :: ModuleScript).start()
	end)
	if not ok then
		warn("[SOLD] " .. name .. " failed to start: " .. tostring(err))
	end
end
