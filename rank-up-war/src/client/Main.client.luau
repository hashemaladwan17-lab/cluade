--!strict
-- Wires server events to the screen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Two copies of this folder in a place would draw two guns and fight over the walking speed.
local player = game:GetService("Players").LocalPlayer
if player:GetAttribute("WarRunning") then
	warn("A second copy of the War client was found and stopped: " .. script:GetFullName())
	return
end
player:SetAttribute("WarRunning", true)

local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("War"):WaitForChild("Config"))
local Models = require(ReplicatedStorage.War:WaitForChild("Models"))
local Rules = require(ReplicatedStorage.War:WaitForChild("Rules"))
local Chart = require(script.Parent:WaitForChild("Chart"))
local Down = require(script.Parent:WaitForChild("Down"))
local Far = require(script.Parent:WaitForChild("Far"))
local World = require(script.Parent:WaitForChild("World"))
local Gun = require(script.Parent:WaitForChild("Gun"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local Radio = require(script.Parent:WaitForChild("Radio"))
local Squad = require(script.Parent:WaitForChild("Squad"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Menu = require(script.Parent:WaitForChild("Menu"))
require(script.Parent:WaitForChild("Advice"))
require(script.Parent:WaitForChild("Base"))
require(script.Parent:WaitForChild("Lasers"))
require(script.Parent:WaitForChild("People"))
local Papers = require(script.Parent:WaitForChild("Papers"))
require(script.Parent:WaitForChild("Drone"))
require(script.Parent:WaitForChild("Tank"))
require(script.Parent:WaitForChild("Zones"))
require(script.Parent:WaitForChild("Sky"))

local net = ReplicatedStorage:WaitForChild("WarNet")

for _, kind in { Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.EmotesMenu } do
	StarterGui:SetCoreGuiEnabled(kind, false)
end
for signal, on in { [UserInputService.InputBegan] = true, [UserInputService.InputEnded] = false } :: { [any]: boolean } do
	signal:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.Tab then
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, on)
		end
	end)
end

-- A tab each in the chat window for everybody, your army and your squad.
task.spawn(function()
	(TextChatService:WaitForChild("ChannelTabsConfiguration") :: ChannelTabsConfiguration).Enabled = true
end)

local events: { [string]: (any) -> () } = {
	Kill = Hud.kill,
	Struck = Hud.struck,
	Down = Down.show,
	Photo = Chart.photo,
}
function events.Armoury()
	Menu.visit("ARMOURY")
end
local found: { [string]: boolean } = {}
;(net:WaitForChild("State") :: RemoteEvent).OnClientEvent:Connect(function(state)
	found = state.Papers
end)
function events.Paper(info)
	local n = if info.New and not found[info.Id] then 1 else 0 -- the news that it is yours may still be on its way
	for _ in found do
		n += 1
	end
	Papers.show(info.Id, info.New, n)
end
function events.Hurt(info)
	Hud.hurt(info.From, info.Amount)
end
function events.Call(info)
	Squad.call(info)
	if info.By ~= player.Name then
		Hud.note(info.By .. ":  " .. Config.Calls[info.Kind].Text)
		Radio.mate(info.By, Config.Calls[info.Kind].Text .. ".")
	end
end
function events.Blast(info)
	World.blast(info.At, info.Size)
end
function events.Smoke(info)
	World.smoke(info.At, info.Radius, info.Lasts)
end
function events.Shell(at)
	World.sound("Shell", at)
end
function events.Missile(info)
	World.missile(info.Weapon, info.From, info.Dir, info.Speed)
end
function events.Gadget(left)
	Gun.Gadget = left
end
function events.Kit(info)
	Gun.fill(info.Keep)
	Hud.note("Resupplied", Ui.C.Accent)
end
function events.Pay(info)
	Hud.pay(info.Text, info.Coins)
end
function events.Sector(info)
	local what = Config.Teams[info.Team].Name .. (if info.Held then " HAS HELD " else " HAS TAKEN ") .. Ui.letter(info.Index) .. ", " .. Config.Sectors[info.Index].Name
	local more = ("Federation holds %d, Coalition holds %d"):format(info.Red, info.Blue)
	local nxt = Config.Sectors[info.Next or 0]
	Hud.headline(what, if nxt then more .. ".  Next: " .. nxt.Name else more, 5, info.Team)
	local side, here = World.side(), Config.Sectors[info.Index].Say
	local ours = info.Team == side
	here = here:sub(1, 1):upper() .. here:sub(2)
	local news = here .. (if ours then (if info.Held then " is holding." else " is ours. Well done.") else (if info.Held then " is still theirs." else " has fallen."))
	Radio.base(news .. (if not nxt then "" elseif ours then (" Move on to %s."):format(nxt.Say) else (" Fall back and hold %s."):format(nxt.Say)), 3)
end
function events.Operation(info)
	Hud.headline(Config.Teams[info.By].Name .. " HAS TAKEN THE WHOLE VALLEY", (if info.Won then "Operation won. Hold it: they are coming back with reinforcements" else "Operation lost. Reinforcements are at headquarters. Take the valley back") .. "   +" .. Ui.comma(info.Coins) .. " pay", 10, info.By)
	Radio.base(if info.Won then "The whole valley is ours. Dig in, they will be back." else "We have lost the valley. Reinforcements are at headquarters. We are taking it back.", 3)
end
local checked = -1000 -- when the radio was last tried out
function events.Deployed()
	task.spawn(Hud.briefing)
	local kind, sector = Squad.goal()
	local goal = Config.Sectors[sector]
	if kind and goal and os.clock() - checked > 240 then
		checked = os.clock()
		Radio.base(("Radio check. You are with %s squad. %s"):format(Config.Squads[Squad.mine()]:lower(), ({ Take = "Take %s.", Hold = "Hold %s.", Mend = "Repair the command post at %s.", Blow = "Blow up the command post at %s." })[kind]:format(goal.Say)), 2)
	end
end
function events.LevelUp(info)
	local new = table.concat(Rules.issued(Config, World.side(), info.From, info.Level, Models.hasGun, Models.hasWear), ", ")
	local pay = "+" .. Ui.comma(info.Coins) .. " pay"
	if info.Rank then
		Hud.headline("PROMOTED TO " .. string.upper(Config.Ranks[info.Rank].Name), "Level " .. info.Level .. "   " .. pay, 6)
	else
		Hud.note("Level " .. info.Level .. ".  " .. pay, Ui.C.Accent)
	end
	if new ~= "" then
		Hud.note("Issued to you: " .. new, Ui.C.Accent, 9)
	end
end
function events.Reward(info)
	local what = {}
	if info.Coins then
		table.insert(what, Ui.comma(info.Coins) .. " pay")
	end
	if info.Skin then
		table.insert(what, Config.Skins[info.Skin].Name .. " finish")
	end
	if info.Xp then
		table.insert(what, Ui.comma(info.Xp) .. " experience")
	end
	Hud.note(info.Source .. ":  " .. table.concat(what, " and "), Ui.C.Accent)
end
function events.Toast(info)
	Hud.note(info.Text, if info.Good then Ui.C.Accent else Ui.C.Bad, if info.Long then 14 else nil)
	if info.Say then
		Radio.base(info.Say, info.Rank or 1)
	end
end

;(net:WaitForChild("Fx") :: RemoteEvent).OnClientEvent:Connect(function(name: string, info: any)
	local fn = events[name]
	if fn then
		fn(info)
	end
end)
;(net:WaitForChild("Shot") :: UnreliableRemoteEvent).OnClientEvent:Connect(World.shot)

task.delay(4, Far.build) -- while you look at the menu
