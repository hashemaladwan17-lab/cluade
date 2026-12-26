--!strict
local Players = game:GetService("Players")

local Match = require(script.Parent.Match)
local Profile = require(script.Parent.Profile)
local Progress = require(script.Parent.Progress)

Profile.start()

local function join(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for name, class in { Rank = "StringValue", Kills = "IntValue", Deaths = "IntValue" } :: { [string]: string } do
		local v = Instance.new(class)
		v.Name = name
		v.Parent = stats
	end
	stats.Parent = player
	Progress.join(player) -- waits for the save, so guns and skins are right on the first spawn
	if player.Parent then
		Match.join(player)
	end
end

Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(function(player)
	Match.leave(player)
	Progress.leave(player)
end)
for _, player in Players:GetPlayers() do
	task.spawn(join, player)
end

Match.run()
