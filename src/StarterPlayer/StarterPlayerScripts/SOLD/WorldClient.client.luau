--!strict
-- Client entry point for SOLD! v2: audio, HUD, wayfinding, reveal effects, styled prompts
-- and the plaza boards. Each module starts in its own thread inside a pcall, so one failing
-- (or waiting on the server) never blocks the others. Nothing here is trusted by the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = ReplicatedStorage:WaitForChild("SOLD"):WaitForChild("Client")

-- Audio first so the others can play sounds straight away.
for _, name in { "Audio", "Hud", "Marker", "Reveal", "Prompts", "Boards" } do
	task.spawn(function()
		local ok, err = pcall(function()
			require(Client:WaitForChild(name) :: ModuleScript).start()
		end)
		if not ok then
			warn("[SOLD] " .. name .. " failed to start: " .. tostring(err))
		end
	end)
end
