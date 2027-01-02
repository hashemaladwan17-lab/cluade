--!strict
-- The hour and the weather. The server decides both and tells everyone (attributes on Battle); each player's
-- machine turns them into light, clouds and rain (client Sky). Lamps go on at dusk.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)
local Rules = require(ReplicatedStorage.War.Rules)
local Calendar = require(script.Parent.Calendar)
local Net = require(script.Parent.Net)

local Sky = { Sight = 1 } -- how much of their full range bots see
local battle = Net.Battle

local function set(name: string)
	battle:SetAttribute("Weather", name)
end

function Sky.run()
	battle:SetAttribute("Began", workspace:GetServerTimeNow())
	set("Clear")
	local map = workspace:WaitForChild("Map")
	local lamps: { BasePart } = {}
	for _, d in map:GetDescendants() do
		if d.Name == "Lamp" and d:IsA("BasePart") then
			table.insert(lamps, d)
		end
	end
	local lit = false
	local changes = os.clock() + 60 * Config.WeatherLasts[1]
	local bearing = math.random() * math.pi * 2
	while true do
		local now = Config.Weather[battle:GetAttribute("Weather") :: string]
		local hour = (battle:GetAttribute("Hour") or Rules.hour(Config.Day, workspace:GetServerTimeNow() - battle:GetAttribute("Began") :: number)) :: number
		Sky.Sight = Rules.sight(Config.Day, hour, now)
		local dark = hour < Config.Day.Dawn + 0.8 or hour > Config.Day.Dusk - 0.8
		if dark ~= lit then
			lit = dark
			for _, l in lamps do
				l.Material = if dark then Enum.Material.Neon else Enum.Material.SmoothPlastic
				local light = l:FindFirstChildOfClass("SpotLight")
				if light then
					light.Enabled = dark
				end
			end
		end
		-- smoke, clouds and grass lean with the wind, which turns slowly
		bearing += (math.random() - 0.5) * 0.12
		local want = Vector3.new(math.cos(bearing), 0, math.sin(bearing)) * now.Wind
		workspace.GlobalWind = workspace.GlobalWind:Lerp(want, 0.08)
		local event = Rules.eventOf(Config, Calendar.Event)
		local only: { string }? = event and event.Weather
		if os.clock() > changes or only and not table.find(only, battle:GetAttribute("Weather") :: string) then
			local from = only or now.Next
			set(from[math.random(#from)])
			changes = os.clock() + 60 * (Config.WeatherLasts[1] + math.random() * (Config.WeatherLasts[2] - Config.WeatherLasts[1]))
		end
		task.wait(1)
	end
end

return Sky
