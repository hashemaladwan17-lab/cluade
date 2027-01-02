--!strict
-- Who cheats? What no honest game sends or does adds up here, and fades again in Config.Cheats.Fade seconds. Once means
-- nothing: lag and bugs make odd things too. Enough of it in a short time takes the player off this server. Nobody is
-- banned by a machine; what it saw is in the server's log and, as the event "Watch", in the game's analytics.
local AnalyticsService = game:GetService("AnalyticsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.War.Config)
local Rules = require(ReplicatedStorage.War.Rules)

local Watch = {}
type Case = { Score: number, At: number, Told: { [string]: boolean } }
local cases: { [Player]: Case } = setmetatable({}, { __mode = "k" }) :: any

-- what: one of Config.Cheats.Weight. 0 there: worth a look by a person, but no proof.
function Watch.note(player: Player?, what: string)
	if not (player and player.Parent) then
		return
	end
	local now, weight = os.clock(), Config.Cheats.Weight[what]
	local case = cases[player] or { Score = 0, At = now, Told = {} }
	cases[player] = case
	case.Score, case.At = Rules.pressure(case.Score, now - case.At, 1 / Config.Cheats.Fade, weight), now
	local out = case.Score >= 1
	if (weight == 0 or case.Score > 0.5) and not case.Told[what] then
		case.Told[what] = true
		warn(("[War] watch: %s (%d), %s, %.2f"):format(player.Name, player.UserId, what, case.Score))
		pcall(function()
			AnalyticsService:LogCustomEvent(player, "Watch", 1, { [Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = what })
		end)
	end
	if out and not RunService:IsStudio() then -- tests there move people about
		player:Kick("This server and your game no longer agree on where you are and what you do. Please join again.")
	end
end

-- After every shot and hit of a player: too good to be true over a whole run of shots?
local runs: { [Player]: { Shots: number, Hits: number, Heads: number } } = setmetatable({}, { __mode = "k" }) :: any
function Watch.aim(player: Player, what: "Shots" | "Hits" | "Heads")
	local run = runs[player] or { Shots = 0, Hits = 0, Heads = 0 }
	runs[player] = run
	run[what] += 1
	if run.Shots >= Config.Cheats.Run then
		runs[player] = nil
		if Rules.tooGood(run.Shots, run.Hits, run.Heads) then
			Watch.note(player, "Aim")
		end
	end
end

return Watch
