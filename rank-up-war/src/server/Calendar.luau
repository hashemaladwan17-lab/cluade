--!strict
-- What changes with the date: the special operation of the weekend and the contest of the week. Attributes on Battle
-- tell everyone: Event (into Config.Events, "" for none), Hour (when it stays one time of day), WeekRed and WeekBlue.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)
local Rules = require(ReplicatedStorage.War.Rules)
local Campaign = require(script.Parent.Campaign)
local Net = require(script.Parent.Net)

local Calendar = { Event = "", Force = nil :: string? } -- Force: for tests, as if that one ran
local M, rgb = Enum.Material, Color3.fromRGB
-- Snow that has been walked in and driven over: neither army's uniform vanishes against it.
local SNOW: { [Enum.Material]: Color3 } = { [M.Grass] = rgb(196, 200, 204), [M.LeafyGrass] = rgb(178, 184, 186), [M.Ground] = rgb(188, 184, 178), [M.Rock] = rgb(136, 138, 140) }
local bare: { [Enum.Material]: Color3 } = {} -- as the ground was before

function Calendar.step()
	local event, on = Rules.event(Config, os.time())
	local now = if Calendar.Force then Rules.eventOf(Config, Calendar.Force) elseif on then event else nil
	local id = if now then now.Id else ""
	if id ~= Calendar.Event then
		Calendar.Event = id
		Net.Battle:SetAttribute("Event", id)
		Net.Battle:SetAttribute("Hour", if now then now.Hour else nil)
		for material, color in bare do
			workspace.Terrain:SetMaterialColor(material, color)
		end
		table.clear(bare)
		for material, color in if now and now.Snow then SNOW else {} :: { [Enum.Material]: Color3 } do
			bare[material] = workspace.Terrain:GetMaterialColor(material)
			workspace.Terrain:SetMaterialColor(material, color)
		end
	end
	for team, points in Campaign.Week do
		Net.Battle:SetAttribute("Week" .. team, points)
	end
end

function Calendar.cost(kind: string): number
	return Rules.cost(Config, Calendar.Event, kind)
end
function Calendar.back(kind: string, usual: number): number
	return Rules.back(Config, Calendar.Event, kind, usual)
end

function Calendar.run()
	Calendar.step()
	task.spawn(function()
		while true do
			task.wait(15)
			Calendar.step()
		end
	end)
end

return Calendar
