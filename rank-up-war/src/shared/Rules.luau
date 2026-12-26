--!strict
-- Pure game rules: no Instances, no services, so tests/rules.spec.luau can run them outside Roblox.
local Rules = {}

type RankDef = { Xp: number }

function Rules.rankFor(ranks: { any }, xp: number): number
	local rank = 1
	for i, r: RankDef in ranks do
		if xp >= r.Xp then
			rank = i
		end
	end
	return rank
end

-- A General who falls is demoted one rank; everyone else keeps their XP.
function Rules.xpAfterDeath(ranks: { any }, xp: number): number
	local top = #ranks
	if Rules.rankFor(ranks, xp) == top then
		return ranks[top - 1].Xp
	end
	return xp
end

-- Career level: level n -> n+1 costs 300 + 120 * (n - 1).
function Rules.level(totalXp: number): (number, number, number)
	local level, left, need = 1, math.max(0, totalXp), 300
	while left >= need and level < 200 do
		left -= need
		level += 1
		need = 300 + 120 * (level - 1)
	end
	return level, left, need
end

function Rules.damage(w: any, distance: number, head: boolean): number
	local t = math.clamp((distance - w.Range) / math.max(1, w.MaxRange - w.Range), 0, 1)
	local base = w.Damage + (w.MinDamage - w.Damage) * t
	return base * (if head then w.Head else 1)
end

function Rules.blast(maxDamage: number, radius: number, distance: number): number
	if distance >= radius then
		return 0
	end
	return maxDamage * (1 - 0.7 * distance / radius)
end

-- Tokens for a rate limiter. Returns allowed, new tokens.
function Rules.spend(tokens: number, elapsed: number, rate: number, burst: number, cost: number): (boolean, number)
	local t = math.min(burst, tokens + elapsed * rate)
	if t < cost then
		return false, t
	end
	return true, t - cost
end

function Rules.coins(base: number, vip: boolean, double: boolean, friend: number): number
	return math.floor(base * (if double then 2 else 1) * (if vip then 1.5 else 1) * (1 + friend) + 0.5)
end

-- progress runs 0 (Red) .. 1 (Blue). Owner flips only at the ends.
function Rules.capture(progress: number, red: number, blue: number, dt: number, captureTime: number): number
	local net = math.clamp(blue - red, -3, 3)
	return math.clamp(progress + net * dt / (captureTime * 2), 0, 1)
end

-- Same answer for everyone on the same day, without a server: `count` distinct picks from `list`.
function Rules.dailyPick(list: { any }, day: number, count: number): { any }
	local pool = table.clone(list)
	local seed = (day * 7919 + 13) % 2147483647
	local out = {}
	for _ = 1, math.min(count, #pool) do
		seed = (seed * 48271) % 2147483647
		table.insert(out, table.remove(pool, seed % #pool + 1))
	end
	return out
end

function Rules.salePrice(price: number): number
	return math.floor(price * 0.8)
end

function Rules.day(unix: number): number
	return math.floor(unix / 86400)
end

-- Joiners go to the side with fewer humans, then to the side that is losing.
function Rules.pickTeam(redHumans: number, blueHumans: number, redScore: number, blueScore: number): string
	if redHumans ~= blueHumans then
		return if redHumans < blueHumans then "Red" else "Blue"
	end
	return if redScore <= blueScore then "Red" else "Blue"
end

function Rules.finite(v: any): boolean
	return typeof(v) == "Vector3" and v.X == v.X and v.Y == v.Y and v.Z == v.Z and math.abs(v.X) < 1e5 and math.abs(v.Y) < 1e5 and math.abs(v.Z) < 1e5
end

return Rules
