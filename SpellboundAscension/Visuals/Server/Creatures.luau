--!strict
-- Original enemy models built from parts. They have no Humanoid, health or AI: gameplay code moves them
-- with Model:PivotTo and owns their stats. The pivot is at the feet and models face -Z.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Elements = require(ReplicatedStorage:WaitForChild("SpellboundVisuals"):WaitForChild("Elements")) :: any

export type Kind = "Wisp" | "Golem" | "Boss"

local Creatures = {}

local INK = Color3.fromRGB(24, 18, 40)

local function builder(model: Model)
	return function(shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Shape = shape
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.Parent = model
		return p
	end
end

local Ball, Block = Enum.PartType.Ball, Enum.PartType.Block
local Neon, Slate = Enum.Material.Neon, Enum.Material.Slate
local v3, at, turn = Vector3.new, CFrame.new, CFrame.Angles

-- A mean-looking glowing eye pair.
local function eyes(add: any, y: number, z: number, gap: number, size: number, color: Color3)
	for _, side in { -1, 1 } do
		add(Block, v3(size * 1.8, size * 0.7, 0.15), at(side * gap, y, z) * turn(0, 0, side * 0.35), color, Neon)
	end
end

local BUILD: { [string]: (add: any, el: any) -> BasePart } = {
	-- A hooded flame spirit ringed by shards.
	Wisp = function(add, el)
		local body = add(Ball, v3(4, 4, 4), at(0, 4, 0), INK)
		add(Ball, v3(3.2, 3.2, 3.2), at(0, 4, -0.7), el.dark)
		for i = 1, 4 do
			add(Block, v3(2.2 - i * 0.4, 1.3, 2.2 - i * 0.4), at(0, 2.8 - i * 0.6, i * 0.3) * turn(0.3, i, 0), INK)
			add(Block, v3(1.6 - i * 0.3, 1.4, 1.6 - i * 0.3), at(0, 5 + i * 0.8, i * 0.4) * turn(0.5, i * 0.7, 0), el.main, Neon)
		end
		for i = 1, 5 do
			add(Block, v3(0.5, 1.5, 0.5), at(0, 4, 0) * turn(0, i / 5 * math.pi * 2, 0) * at(0, 0, -3.6) * turn(0, 0, 0.6), el.light, Neon)
		end
		eyes(add, 4.2, -2.3, 0.75, 0.55, Color3.new(1, 1, 1))
		return body
	end,
	-- A stone brute with a glowing core.
	Golem = function(add, el)
		local rock = Color3.fromRGB(74, 70, 92)
		local body = add(Block, v3(6, 5, 4), at(0, 6.5, 0), rock, Slate)
		add(Block, v3(7.6, 2, 4.6), at(0, 8.8, 0.2) * turn(0.1, 0, 0), rock, Slate)
		add(Block, v3(2.6, 2.2, 2.4), at(0, 10, -1.4), INK, Slate)
		add(Block, v3(1.8, 1.8, 0.6), at(0, 6.8, -2) * turn(0, 0, math.pi / 4), el.main, Neon)
		for _, s in { -1, 1 } do
			add(Block, v3(2.2, 4.4, 2.4), at(s * 1.7, 2.2, 0), rock, Slate)
			add(Block, v3(2, 4, 2.2), at(s * 4.4, 7, 0) * turn(0, 0, s * 0.25), rock, Slate)
			add(Block, v3(3, 3.4, 3.2), at(s * 5, 3.8, -0.6), INK, Slate)
			add(Block, v3(3.1, 0.4, 3.3), at(s * 5, 4.6, -0.6), el.main, Neon)
			for i = 1, 2 do
				add(Block, v3(1, 3.4 - i * 0.6, 1), at(s * (1.4 + i), 10.4, 1) * turn(-0.4, 0, -s * 0.4), el.main, Neon)
			end
		end
		eyes(add, 10.2, -2.7, 0.6, 0.45, el.light)
		return body
	end,
	-- The Pageless King: a horned sorcerer who tore out his own spellbook.
	Boss = function(add, el)
		local gold, bone = Color3.fromRGB(214, 168, 78), Color3.fromRGB(232, 222, 206)
		local body = add(Block, v3(7, 9, 5), at(0, 15, 0), INK)
		for i = 1, 6 do -- robe
			add(Block, v3(7 + i * 1.3, 2.1, 5 + i * 1.3), at(0, 11.8 - i * 1.8, i * 0.15) * turn(0, i * 0.06, 0), if i == 6 then el.dark else INK)
		end
		add(Block, v3(1.6, 14, 0.4), at(0, 11, -3.4) * turn(-0.2, 0, 0), gold)
		add(Block, v3(12.5, 1.6, 6.4), at(0, 19.4, 0), gold)
		add(Ball, v3(5, 5, 5), at(0, 22.4, -0.4), INK)
		add(Block, v3(3, 3.4, 0.6), at(0, 22.2, -2.8), bone)
		eyes(add, 22.6, -3.2, 0.75, 0.6, el.main)
		for _, s in { -1, 1 } do
			add(Ball, v3(5, 5, 5), at(s * 6.4, 18.6, 0), INK)
			add(Block, v3(2.4, 8, 2.8), at(s * 7.8, 14.6, -1.4) * turn(0.5, 0, s * 0.25), INK)
			add(Block, v3(2.4, 2.4, 2.4), at(s * 8.6, 11, -3.4), bone)
			for i = 1, 4 do -- horns
				add(Block, v3(1.5 - i * 0.25, 2.4, 1.5 - i * 0.25), at(s * (1.6 + i * 0.75), 24 + i * 1.5, 0) * turn(0, 0, s * (0.2 - i * 0.18)), if i == 4 then el.main else bone, if i == 4 then Neon else nil)
			end
		end
		for i = 1, 10 do -- halo of torn pages
			local cf = at(0, 21, 4.5) * turn(0, 0, i / 10 * math.pi * 2) * at(0, 9, 0) * turn(0.2, 0.3, 0.2)
			add(Block, v3(2, 2.8, 0.12), cf, if i % 3 == 0 then el.main else bone, if i % 3 == 0 then Neon else nil)
		end
		return body
	end,
}

function Creatures.make(kind: Kind, element: string): Model
	local build = BUILD[kind]
	assert(build, `Creatures.make: unknown kind "{kind}"`)
	local model = Instance.new("Model")
	model.Name = kind
	model:SetAttribute("Element", element)
	local body = build(builder(model), Elements.get(element))
	body.Name = "Body"
	body.PivotOffset = body.CFrame:Inverse() -- pivot at the feet
	model.PrimaryPart = body
	-- Ink outline for the drawn, anime look. Roblox shows only a limited number of Highlights at once.
	local outline = Instance.new("Highlight")
	outline.FillTransparency = 1
	outline.OutlineColor = Color3.new(0, 0, 0)
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Parent = model
	return model
end

return Creatures
