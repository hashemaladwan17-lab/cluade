--!strict
-- Demo only: shows the world and creatures with no game rules. Not for the real game.
local ServerStorage = game:GetService("ServerStorage")
local Visuals = ServerStorage:WaitForChild("SpellboundVisuals")
local Creatures = require(Visuals:WaitForChild("Creatures")) :: any
local World = require(Visuals:WaitForChild("World")) :: any

local anchors = World.build(workspace)
local enemies = Instance.new("Folder")
enemies.Name = "DemoEnemies"
local ELEMENTS = { "Ember", "Tide", "Gale", "Stone", "Radiance", "Void", "Ember", "Tide" }
for i, cf in anchors.enemySpawns do
	local model = Creatures.make(if i % 2 == 0 then "Golem" else "Wisp", ELEMENTS[i])
	model:PivotTo(cf)
	model.Parent = enemies
end
local boss = Creatures.make("Boss", "Void")
boss:PivotTo(anchors.bossSpawn)
boss.Parent = enemies
enemies.Parent = workspace
