--!strict
-- Wires server events to the screen.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("War"):WaitForChild("Config"))
local Gun = require(script.Parent:WaitForChild("Gun"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local World = require(script.Parent:WaitForChild("World"))
require(script.Parent:WaitForChild("Menu"))

local me = Players.LocalPlayer
local net = ReplicatedStorage:WaitForChild("WarNet")
local battle = net:WaitForChild("Battle")
local C = Ui.C

StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.Tab then
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, true)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.Tab then
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	end
end)

local events: { [string]: (any) -> () } = {
	Hit = Hud.hit,
	Kill = Hud.kill,
	Xp = Hud.xp,
	Died = Hud.died,
	Results = Hud.results,
	Strike = World.strike,
}
function events.Hurt(info)
	Hud.hurt(info.From)
end
function events.Boom(info)
	World.boom(info.At, info.Radius)
end
function events.Cooldown(info)
	Gun.Ready[info.Name] = os.clock() + info.Seconds
	if info.Name == "Rocket" and Gun.Slot == "Rocket" then
		task.delay(0.35, Gun.swap, "Primary")
	end
end
function events.Radar(info)
	World.radar(info.Seconds)
	Hud.toast(info.By .. " swept the radar: enemies revealed!", C.Green)
end
function events.Captured(info)
	local ours = info.Team == World.side()
	Hud.toast((if ours then "We took flag " else "They took flag ") .. info.Flag, Config.Teams[info.Team].Color)
	World.sound("Capture", nil, if ours then 1.1 else 0.7)
end
function events.Promoted(info)
	local r = Config.Ranks[info.Rank]
	Hud.banner(r.Name .. "!", r.Perk, r.Color, 2.2)
	World.sound(if info.Rank == #Config.Ranks then "General" else "Promote")
end
function events.General(info)
	if info.Name ~= me.DisplayName then
		Hud.toast(info.Name .. " is now a GENERAL!" .. (if info.Team == World.side() then "" else " Take them down for +" .. Config.GeneralBounty), C.Gold)
	end
end
function events.LevelUp(info)
	Hud.toast("LEVEL " .. info.Level .. "!  +" .. info.Coins .. " coins" .. (if info.Gun then "  New gun: " .. Config.Weapons[info.Gun].Name else ""), C.Gold)
	World.sound("Reward")
end
function events.Reward(info)
	local what = {}
	if info.Coins then
		table.insert(what, "+" .. Ui.comma(info.Coins) .. " coins")
	end
	if info.Skin then
		table.insert(what, Config.Skins[info.Skin].Name .. " skin")
	end
	Hud.toast(info.Source .. ":  " .. table.concat(what, " and "), C.Gold)
	World.sound(if info.Skin then "Buy" else "Reward")
end
function events.Toast(info)
	Hud.toast(info.Text, if info.Good then C.Gold else C.Red)
end
function events.Start()
	table.clear(Gun.Ready)
end

-- The briefing shows on the first spawn of each battle, whether you were here for the start or not.
local briefed: any = nil
local function brief()
	local id = battle:GetAttribute("EndsAt")
	if briefed == id or battle:GetAttribute("Phase") ~= "Battle" then
		return
	end
	briefed = id
	local side = World.side()
	Hud.banner((battle:GetAttribute("MapTitle") or "BATTLE") :: string, "You are " .. Config.Teams[side].Name .. ". Hold the flags. Every takedown promotes you!", Config.Teams[side].Color, 3)
end

;(net:WaitForChild("Fx") :: RemoteEvent).OnClientEvent:Connect(function(name: string, info: any)
	local fn = events[name]
	if fn then
		fn(info)
	end
end)

;(net:WaitForChild("Shot") :: UnreliableRemoteEvent).OnClientEvent:Connect(function(model: Model?, to: Vector3, weaponId: string)
	local head = model and model:FindFirstChild("Head")
	local tool = model and model:FindFirstChildOfClass("Tool")
	local handle = tool and tool:FindFirstChild("Handle")
	local muzzle = handle and handle:FindFirstChild("Muzzle")
	local from = if muzzle and muzzle:IsA("Attachment") then muzzle.WorldPosition elseif head and head:IsA("BasePart") then head.Position else nil
	if not (model and from) then
		return
	end
	local team = Config.Teams[(model:GetAttribute("Team") or "Red") :: string]
	World.tracer(from, to, team.Color:Lerp(Color3.new(1, 1, 0.8), 0.4))
	local cam = workspace.CurrentCamera
	if cam and (cam.CFrame.Position - from).Magnitude < 220 then
		World.sound("Shot", from, (Config.Weapons[weaponId] or Config.Weapons.Ranger).Pitch, 0.8)
	end
end)

me.CharacterAdded:Connect(brief)
if me.Character then
	brief()
end
