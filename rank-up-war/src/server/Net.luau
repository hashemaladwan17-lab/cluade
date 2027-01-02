--!strict
-- All remotes, created once by the server.
--  Combat (client -> server): "Enlist" ("Red" or "Blue") | "Deploy" (where: -3 the airfield, -2 headquarters, -1 your squad, 0 behind the front, 1..5 a sector) | "Squad" | "Call" (one of Config.Calls or "Mark", and where he looks) | "Request" (one of Config.Requests, and where he looks; from a squad's leader) | "Goal" (a sector, from a squad's leader) | "Medic" | "GiveUp" | "Fire" | "Hit" | "Reload" | "Swap" | "Frag" | "Bandage" | "Pose" (standing, crouching or prone, and which way you lean) | "Look" | "Gadget" | "Detonate" | "Recall" | "Sign" (see Pose.Signs) | "Refit" (at an armoury) | in a vehicle "TankAim" | "TankFire" | "TankRound" (AP or HE) | "TankShot" and "TankHit" (a machine gun) | "TankSeat" (role) | "TankHatch" | "TankSmoke" | "TankFix" | "TankBomb" | "TankLeave"
--  Action (client -> server): menu requests, see Progress
--  Fx     (server -> client): one-off events (kill feed, explosions, smoke, pay, "Armoury" opens its pages, "Paper" shows one of Config.Papers...)
--  Mates  (server -> client, unreliable): where your own army is, as int16 triples: x, z, squad; squad 0 is an enemy it has in sight
--  Squad  (server -> client, unreliable): your squad, a row each: name, fireteam, fighter, health (-1: down), leader or not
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
	Mates = remote("Mates", "UnreliableRemoteEvent") :: UnreliableRemoteEvent,
	Squad = remote("Squad", "UnreliableRemoteEvent") :: UnreliableRemoteEvent,
	Shot = remote("Shot", "UnreliableRemoteEvent") :: UnreliableRemoteEvent,
	-- The war as attributes: Phase ("Live" once the map stands), Active (the sector being fought over), WonRed/Blue
	-- (operations), StockRed/Blue (supplies), PlayersRed/Blue,
	-- Weather and Began (server time at the start of the first day; see Sky), Opens (when capturing starts), and per sector Live, Progress, Owner, Push (men ahead: - Red, + Blue),
	-- Event, Hour, WeekRed/Blue (see Calendar),
	-- and per army and squad Lead (its leader's name) and Goal ("Take 3 name": what, which sector, and who set it),
	-- Hot (enemies of its owner are on it), Post (its command post works), PostAt (where it is) and Y (ground height), each followed by 1..5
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
