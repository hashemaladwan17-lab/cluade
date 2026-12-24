--!strict
-- Connects the server to the screens, effects, sounds and enemy models. It decides nothing.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Visuals = ReplicatedStorage:WaitForChild("SpellboundVisuals")
local Companion = require(Visuals:WaitForChild("Companion")) :: any
local EnemyView = require(Visuals:WaitForChild("EnemyView")) :: any
local Floating = require(Visuals:WaitForChild("Floating")) :: any
local Sounds = require(Visuals:WaitForChild("Sounds")) :: any
local UI = require(Visuals:WaitForChild("UI")) :: any
local VFX = require(Visuals:WaitForChild("VFX")) :: any

local remotes = ReplicatedStorage:WaitForChild("Spellbound")
local action = remotes:WaitForChild("Action") :: RemoteEvent
local stateEvent = remotes:WaitForChild("State") :: RemoteEvent
local fxEvent = remotes:WaitForChild("Fx") :: RemoteEvent

local player = Players.LocalPlayer
local playing = false
local regionNames: { { name: string, unlocked: boolean } } = {}

local function request(kind: string): (...any) -> ()
	return function(...)
		action:FireServer(kind, ...)
	end
end

local ui = UI.mount(player:WaitForChild("PlayerGui"), {
	train = request("Train"),
	cast = request("Cast"),
	equip = request("Equip"),
	combine = request("Combine"),
	ascend = request("Ascend"),
	travel = request("Travel"),
	sound = Sounds.play,
})

Floating.start()
Companion.start()
EnemyView.start(workspace:WaitForChild("SpellboundEnemies"))

local function rootOf(who: Player): BasePart?
	local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Puts the camera behind a position. The follow camera keeps the direction it is given.
local function lookFrom(cf: CFrame)
	local camera = workspace.CurrentCamera
	if camera then
		camera.CFrame = CFrame.lookAt((cf * CFrame.new(0, 7, 15)).Position, cf.Position)
	end
end

-- Effects far from the camera are skipped.
local function near(position: Vector3): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude < 220
end

----------------------------------------------------------------------------------------------------
-- Title screen: the camera circles the academy until Play is pressed
----------------------------------------------------------------------------------------------------
local orbit: RBXScriptConnection
orbit = RunService.RenderStepped:Connect(function()
	local camera = workspace.CurrentCamera
	if camera then
		local a = os.clock() * 0.07
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(Vector3.new(math.sin(a) * 105, 46, math.cos(a) * 105), Vector3.new(0, 14, 0))
	end
end)
Sounds.music("Hub")
ui.title(function()
	orbit:Disconnect()
	playing = true
	local camera = workspace.CurrentCamera
	if camera then
		local root = rootOf(player)
		if root then
			lookFrom(root.CFrame)
		end
		camera.CameraType = Enum.CameraType.Custom
	end
	ui.banner("The Academy", "Train, fuse and take back the lost pages")
end)

----------------------------------------------------------------------------------------------------
-- Server messages
----------------------------------------------------------------------------------------------------
stateEvent.OnClientEvent:Connect(function(state)
	ui.render(state)
	for _, barrier in CollectionService:GetTagged("SpellboundBarrier") do
		if barrier:IsA("BasePart") then
			local open = (barrier:GetAttribute("Region") :: number) <= state.region
			barrier.CanCollide = not open
			barrier.Transparency = if open then 1 else 0
		end
	end
	regionNames = state.regions
end)

local on: { [string]: (data: any) -> () } = {
	Notify = function(data)
		ui.notify(data.text)
		Sounds.play("Error")
	end,
	Train = function(data)
		local root = rootOf(data.player)
		if root and near(root.Position) then
			VFX.train(root.Position, data.element)
			if data.player == player then
				Sounds.play("Train")
			end
		end
	end,
	Cast = function(data)
		if not near(data.from) then
			return
		end
		local from = Companion.flare(data.player, data.element, data.element2) or data.from
		VFX.cast(data.element, data.element2, from, data.to)
		Sounds.play(if data.element2 then "CastFusion" else "Cast")
		if data.player == player then
			-- Turn to face the target, unless the player is walking somewhere.
			local root = rootOf(player)
			local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			local flat = (data.to - data.from) * Vector3.new(1, 0, 1)
			if root and humanoid and humanoid.MoveDirection.Magnitude < 0.1 and flat.Magnitude > 1 then
				root.CFrame = CFrame.lookAlong(root.Position, flat.Unit)
			end
		end
	end,
	Hit = function(data)
		if near(data.position) then
			EnemyView.flash(data.enemy)
			if data.by == player then
				VFX.hit(data.position, data.damage, data.element, data.weak)
				VFX.shake(if data.weak then 0.5 else 0.25)
				Sounds.play("Hit")
			end
		end
	end,
	Death = function(data)
		if near(data.position) then
			VFX.death(data.position, data.element, data.boss)
			Sounds.play(if data.boss then "Boom" else "Death")
			if data.boss then
				VFX.shake(1.2)
			end
		end
	end,
	Reward = function(data)
		VFX.reward(data.position, data.mana)
	end,
	Telegraph = function(data)
		if near(data.position) then
			VFX.telegraph(data.position, data.radius, data.seconds, data.element)
		end
	end,
	Arrive = function(data)
		lookFrom(data.cframe)
	end,
	Fusion = function(data)
		ui.fusionReveal(data.name, data.a, data.b, data.note)
		Sounds.play("Reveal")
	end,
	Banner = function(data)
		ui.banner(data.title, data.subtitle, data.victory)
		if data.victory then
			Sounds.play("Victory")
		end
	end,
	Ascend = function(data)
		local root = rootOf(data.player)
		if root and near(root.Position) then
			VFX.ascend(root.Position)
			VFX.shake(0.8)
		end
	end,
}
fxEvent.OnClientEvent:Connect(function(kind: string, data: any)
	if on[kind] then
		on[kind](data)
	end
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "SpellboundPanel" then
		ui.open(prompt.ObjectText)
	end
end)

----------------------------------------------------------------------------------------------------
-- Zones: music and region name cards
----------------------------------------------------------------------------------------------------
-- These match World.luau: regions start at z = -120, each 260 long, with the boss in the last 114.
local function zoneAt(z: number): (string, number)
	if z > -120 then
		return "Hub", 0
	end
	local into = -120 - z
	return if into % 260 >= 146 then "Boss" else "Arena", math.floor(into / 260) + 1
end

request("Sync")()
local lastRegion = 0
while true do
	task.wait(0.4)
	local root = playing and rootOf(player)
	if root then
		local zone, region = zoneAt(root.Position.Z)
		Sounds.music(zone)
		if region ~= lastRegion then
			lastRegion = region
			local info = regionNames[region]
			if info then
				ui.banner(info.name, `Region {region}`)
			end
		end
	end
end
