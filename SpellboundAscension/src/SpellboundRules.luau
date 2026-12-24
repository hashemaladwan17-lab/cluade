--!strict
-- Pure game rules with no state, so SpellboundSelfTest can check them.
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("SpellboundConfig")) :: any

local Rules = {}

-- Mastery is stored as experience. Levels need more and more of it: 5, 20, 45, 80...
function Rules.Level(xp: number): number
	return math.floor(math.sqrt(xp / 5))
end

function Rules.LevelProgress(xp: number): number
	local level = Rules.Level(xp)
	local from, to = 5 * level ^ 2, 5 * (level + 1) ^ 2
	return (xp - from) / (to - from)
end

-- A fusion's experience is the average of its two elements.
function Rules.SpellXp(mastery: { [string]: number }, id: string): number
	local fusion = Config.Fusions[id]
	if fusion then
		return (mastery[fusion.A] + mastery[fusion.B]) / 2
	end
	return mastery[id] or 0
end

function Rules.Multiplier(ascensions: number): number
	-- Grow meaningfully each cycle, with a gentler long-run curve to avoid overflow.
	local early = math.min(ascensions, 20)
	local late = math.max(0, ascensions - 20)
	return 1.55 ^ early * (1 + late * 0.5)
end

function Rules.ManaPerTrain(ascensions: number): number
	return math.floor(12 * Rules.Multiplier(ascensions))
end

function Rules.ManaPerSecond(ascensions: number): number
	return math.floor(4 * Rules.Multiplier(ascensions))
end

function Rules.AscendCost(ascensions: number): number
	-- Keep the cost growing a little faster than the mana income multiplier.
	return math.floor(1500 * Rules.Multiplier(ascensions) ^ 1.3)
end

-- The first fusion is cheap; each later one costs more.
function Rules.FusionCost(known: number): number
	return math.floor(80 * 1.35 ^ known)
end

function Rules.IsWeak(id: string, enemyElement: string): boolean
	local fusion = Config.Fusions[id]
	if fusion then
		return Config.Beats[fusion.A] == enemyElement or Config.Beats[fusion.B] == enemyElement
	end
	return Config.Beats[id] == enemyElement
end

function Rules.Damage(mastery: { [string]: number }, ascensions: number, id: string, enemyElement: string): number
	local spell = Config.Elements[id] or Config.Fusions[id]
	if not spell then
		return 0
	end
	local damage = spell.Base * (1 + 0.2 * Rules.Level(Rules.SpellXp(mastery, id))) * Rules.Multiplier(ascensions)
	if Rules.IsWeak(id, enemyElement) then
		damage *= Config.WeaknessBonus
	end
	return math.floor(damage)
end

return Rules
