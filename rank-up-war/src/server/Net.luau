--!strict
-- All remotes, created once by the server.
--  Combat (client -> server): "Deploy" | "Fire" | "Hit" | "Reload" | "Swap" | "Frag" | "Bandage" | "Crouch" | "Gadget" | "Detonate" | "Recall" | "TankAim" | "TankFire" | "TankLeave"
--  Action (client -> server): menu requests, see Progress
--  Fx     (server -> client): one-off events (kill feed, explosions, pay...)
--  Shot   (server -> client, unreliable): other soldiers' rounds
--  State  (server -> client): the player's own saved data, for menus
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local folder = Instance.new("Folder")
folder.Name = "WarNet"

local function remote(name: string, class: string): any
	local r = Instance.new(class)
	r.Name = name
	r.Parent = folder
	return r
end

local Net = {
	Combat = remote("Combat", "RemoteEvent") :: RemoteEvent,
	Action = remote("Action", "RemoteEvent") :: RemoteEvent,
	Fx = remote("Fx", "RemoteEvent") :: RemoteEvent,
	State = remote("State", "RemoteEvent") :: RemoteEvent,
	Shot = remote("Shot", "UnreliableRemoteEvent") :: UnreliableRemoteEvent,
	-- Live battle state as attributes: Mode, Phase, EndsAt, Active, Winner, ScoreRed/Blue,
	-- and per sector Live1..5, Progress1..5, Owner1..5
	Battle = Instance.new("Folder"),
}
Net.Battle.Name = "Battle"
Net.Battle.Parent = folder
folder.Parent = ReplicatedStorage

function Net.others(except: Player?, remoteEvent: any, ...: any)
	for _, p in Players:GetPlayers() do
		if p ~= except then
			remoteEvent:FireClient(p, ...)
		end
	end
end

return Net
