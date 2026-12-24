--!strict
-- Demo only: fake numbers on the client, so the screens and effects can be tried without the game rules.
-- The real game must keep all of this on the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Visuals = ReplicatedStorage:WaitForChild("SpellboundVisuals")
local Elements = require(Visuals:WaitForChild("Elements")) :: any
local Floating = require(Visuals:WaitForChild("Floating")) :: any
local UI = require(Visuals:WaitForChild("UI")) :: any
local VFX = require(Visuals:WaitForChild("VFX")) :: any

local player = Players.LocalPlayer
Floating.start()

local spells = {}
local function addSpell(name: string, a: string, b: string?, unlocked: boolean)
	table.insert(spells, { id = a .. (b or ""), name = name, element = a, element2 = b, unlocked = unlocked, mastery = 1, masteryProgress = 0, cooldown = if b then 3 else 1 })
end
for _, id in Elements.ORDER do
	addSpell(id .. " Bolt", id, nil, true)
end
for i, a in Elements.ORDER do
	for j = i + 1, #Elements.ORDER do
		addSpell(`{a} {Elements.ORDER[j]} Fusion`, a, Elements.ORDER[j], false)
	end
end

local state: any = {
	mana = 0, manaPerSecond = 5, manaPerTrain = 25, ascensions = 0, ascendCost = 5000, multiplier = 1,
	spells = spells, equipped = { "Ember", "Tide", "Gale", "Void" }, fusionCost = 100,
}
local ui: any

local function rootPosition(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function byId(id: any): any
	for _, spell in spells do
		if spell.id == id then
			return spell
		end
	end
	return nil
end

ui = UI.mount(player:WaitForChild("PlayerGui"), {
	train = function()
		local at = rootPosition()
		if at then
			state.mana += state.manaPerTrain
			VFX.train(at)
			ui.render(state)
		end
	end,
	cast = function(slot: number)
		local from, spell = rootPosition(), byId(state.equipped[slot])
		local now = workspace:GetServerTimeNow()
		if not from or not spell or now < (spell.readyAt or 0) then
			return
		end
		spell.readyAt = now + spell.cooldown
		local best: Vector3?, name, distance = nil, "", 120
		local enemies = workspace:FindFirstChild("DemoEnemies")
		for _, model in if enemies then enemies:GetChildren() else {} do
			if model:IsA("Model") and model.PrimaryPart then
				local d = (model.PrimaryPart.Position - from).Magnitude
				if d < distance then
					best, name, distance = model.PrimaryPart.Position, model.Name, d
				end
			end
		end
		local character = player.Character :: Model
		local to = best or (from + character:GetPivot().LookVector * 50)
		VFX.cast(spell.element, spell.element2, from, to)
		if best then
			task.delay(0.5, VFX.hit, to, 125 * state.multiplier, spell.element)
			state.target = { name = name, hp = math.random(20, 90), maxHp = 100 }
		end
		ui.render(state)
	end,
	equip = function(slot: number, id: string)
		local spell = byId(id)
		if spell and spell.unlocked then
			state.equipped[slot] = id
			ui.render(state)
		end
	end,
	combine = function(a: string, b: string)
		local spell = byId(a .. b) or byId(b .. a)
		if not spell or spell.unlocked then
			return
		elseif state.mana < state.fusionCost then
			ui.notify("Not enough mana")
			return
		end
		state.mana -= state.fusionCost
		spell.unlocked = true
		ui.render(state)
		ui.fusionReveal(spell.name, a, b)
	end,
	ascend = function()
		local at = rootPosition()
		if at and state.mana >= state.ascendCost then
			state.mana = 0
			state.ascensions += 1
			state.multiplier *= 2
			VFX.ascend(at)
			ui.render(state)
		end
	end,
})
ui.render(state)
ui.notify("Visual demo: numbers here are pretend")
while true do
	task.wait(1)
	state.mana += state.manaPerSecond * state.multiplier
	ui.render(state)
end
