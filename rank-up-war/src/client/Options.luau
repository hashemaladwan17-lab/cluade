--!strict
-- What this player has set for himself, see Config.Settings. It counts at once here, and the server keeps it with the
-- rest of his record.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.War.Config)
local Rules = require(ReplicatedStorage.War.Rules)
local action = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Action") :: RemoteEvent

local Options = {}
local now: { [string]: number } = {}
for _, s in Config.Settings do
	now[s.Id] = s.Start
end
local touched = false -- changed here: what the server still had comes too late

-- Everything that sounds without anybody doing something: wind, rain, far guns.
Options.Valley = Instance.new("SoundGroup")
Options.Valley.Name = "Valley"
Options.Valley.Parent = SoundService

function Options.get(id: string): number
	return now[id]
end

local sending = false
function Options.set(id: string, value: number)
	local one = Rules.settings(Config, { [id] = value })
	if one[id] == nil or one[id] == now[id] then
		return
	end
	now[id], touched = one[id], true
	if id == "Advice" then
		now.Learned = 0
	end
	Options.Valley.Volume = now.Valley
	if not sending then
		sending = true
		task.delay(1, function() -- a slider on the move is not worth a message for every step
			sending = false
			action:FireServer("Settings", now)
		end)
	end
end

function Options.load(saved: any)
	if not touched then
		for id, n in Rules.settings(Config, saved) do
			now[id] = n
		end
		Options.Valley.Volume = now.Valley
	end
end

-- Does this button work by pressing it once? A thumb that holds it down could not look around.
function Options.presses(id: string, input: InputObject?): boolean
	return now[id] == 1 or input ~= nil and input.UserInputType == Enum.UserInputType.Touch
end

-- Once a frame: how fast the view turns. `was` is the view as it was left the frame before, `is` what the camera has
-- made of it since. aim: how far the sights are up, 0 to 1. near: asked only for thumbs, see Rules.sticky.
function Options.turn(was: CFrame, is: CFrame, fov: number, aim: number, near: (() -> number)?): CFrame
	local speed = now.Look * Rules.lookSpeed(fov, now.Fov) * (1 + ((if fov < 32 then now.Scope else now.Sights) - 1) * aim)
	local kind = UserInputService:GetLastInputType()
	if kind == Enum.UserInputType.Touch or kind.Name:find("^Gamepad") then
		UserInputService.MouseDeltaSensitivity = 1
		return Rules.slow(was, is, speed * (if near then near() else 1))
	end
	UserInputService.MouseDeltaSensitivity = speed
	return is
end
function Options.free() -- in a menu, and while nothing is aimed
	UserInputService.MouseDeltaSensitivity = now.Look
end

return Options
