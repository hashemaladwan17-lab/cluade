--!strict
local Players = game:GetService("Players")

local Match = require(script.Parent.Match)
local Profile = require(script.Parent.Profile)
local Progress = require(script.Parent.Progress)

Profile.start()

local function join(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local rank = Instance.new("StringValue") -- see Progress.push
	rank.Name = "Rank"
	rank.Parent = stats
	for _, name in { "Kills", "Deaths" } do
		local v = Instance.new("IntValue")
		v.Name = name
		v.Parent = stats
	end
	stats.Parent = player
	Progress.join(player) -- waits for the save, so the first deployment has the right kit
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
