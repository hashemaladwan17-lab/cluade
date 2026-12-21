--!strict
-- Client entry point for SOLD! v3: audio, HUD, wayfinding, reveal effects, styled prompts,
-- the plaza boards, menus (bag, book, shop), gadgets and showroom effects. Each module starts
-- in its own thread inside a pcall, so one failing (or waiting on the server) never blocks
-- the others. Nothing here is trusted by the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = ReplicatedStorage:WaitForChild("SOLD"):WaitForChild("Client")

-- Audio first so the others can play sounds straight away.
for _, name in { "Audio", "Hud", "Marker", "Reveal", "Prompts", "Boards", "Menus", "Gadgets", "Showroom", "Retention" } do
	task.spawn(function()
		local ok, err = pcall(function()
			require(Client:WaitForChild(name) :: ModuleScript).start()
		end)
		if not ok then
			warn("[SOLD] " .. name .. " failed to start: " .. tostring(err))
		end
	end)
end
