--!strict
-- Pure game rules: no Instances, no services, so tests/rules.spec.luau can run them outside Roblox.
local Rules = {}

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

function Rules.damage(w: any, distance: number, part: number): number
	local t = math.clamp((distance - w.Range) / math.max(1, w.MaxRange - w.Range), 0, 1)
	return (w.Damage + (w.MinDamage - w.Damage) * t) * part
end

-- A gun and what is fitted to it, in one word: "Rifle", "Rifle:Muzzle=Suppressor;Optic=Prism". Leaves out every
-- part that does not fit, is not issued yet, or is there anyway.
function Rules.code(config: any, gun: string, build: any, level: number): (string, { [string]: string })
	local parts, words = {}, {}
	for _, slot in config.SlotOrder do
		local list = config.Fit[gun][slot]
		local part = if type(build) == "table" then build[slot] else nil
		if list and type(part) == "string" and part ~= list[1] and table.find(list, part) and (part == "" or level >= config.Parts[part].Level) then
			parts[slot] = part
			table.insert(words, slot .. "=" .. part)
		end
	end
	return if #words == 0 then gun else gun .. ":" .. table.concat(words, ";"), parts
end

-- That gun as it shoots and handles with those parts on it.
local tuned: { [string]: any } = {}
function Rules.weapon(config: any, code: string): any
	if tuned[code] then
		return tuned[code]
	end
	local gun, rest = code:match("^(%w+):?(.*)$")
	local base = config.Weapons[gun]
	local w = table.clone(base)
	w.Id, w.Parts, w.Loud, w.Flash, w.Breath = gun, {}, 1, 1, 1
	for slot, list in config.Fit[gun] do
		w.Parts[slot] = list[1]
	end
	for slot, part in (rest :: string):gmatch("(%w+)=(%w*)") do
		w.Parts[slot] = part
	end
	for slot, part in w.Parts do
		local came, new = config.Parts[config.Fit[gun][slot][1]] or {}, config.Parts[part] or {}
		for _, k in { "AimTime", "Weight", "Kick", "Drift", "Spread", "AimSpread", "Velocity", "Range", "Reload", "Mag", "Spare" } do
			w[k] *= (new[k] or 1) / (came[k] or 1) -- the gun's own numbers count what it comes with already
		end
		for _, k in { "Loud", "Flash", "Breath" } do
			w[k] *= new[k] or 1
		end
		if slot == "Optic" and part ~= config.Fit[gun][slot][1] then
			w.AimFov = new.Fov
		end
	end
	w.Mag, w.Spare = math.max(1, math.round(w.Mag)), math.max(1, math.round(w.Spare))
	w.MaxRange = math.max(w.MaxRange, w.Range + 1)
	tuned[code] = table.freeze(w)
	return w
end

-- What a fighter goes out with: the saved choice where it is allowed, his own kit where it isn't.
function Rules.setup(config: any, fighter: string, saved: any, level: number, exists: (string) -> boolean): any
	local f = config.Fighters[fighter]
	local s = if type(saved) == "table" then saved else {}
	local function may(list: { string }, id: any): boolean
		return table.find(list, id) ~= nil and level >= config.Weapons[id].Level and exists(id)
	end
	local gun = if may(f.Guns, s.Gun) then s.Gun else fighter
	local builds = {}
	for _, list in { f.Guns, config.SideOrder } do
		for _, id in list do
			local _, parts = Rules.code(config, id, if type(s.Builds) == "table" then s.Builds[id] else nil, level)
			if next(parts) then
				builds[id] = parts
			end
		end
	end
	return {
		Gun = gun,
		Side = if may(config.SideOrder, s.Side) then s.Side else "Pistol",
		Builds = builds,
		Gadget = if type(s.Gadget) == "string" and table.find(f.Gadgets, s.Gadget) then s.Gadget else f.Gadgets[1],
		Vest = if type(s.Vest) == "string" and config.Vests[s.Vest] then s.Vest else "Standard",
	}
end

-- How many of a gadget this fighter carries.
function Rules.carries(config: any, fighter: string, gadget: string): number
	local more = config.Fighters[fighter].More
	return config.Gadgets[gadget].Count + (more and more[gadget] or 0)
end
-- How long work takes him that takes others `time`.
function Rules.work(config: any, fighter: string, what: string, time: number): number
	local quick = config.Fighters[fighter].Quick
	return time * (quick and quick[what] or 1)
end

-- Which squad somebody new goes to: where most players are already and there still is room; the first when all are full.
function Rules.squadFor(players: { number }, size: number): number
	local best, most = 1, -1
	for i, n in players do
		if n < size and n > most then
			best, most = i, n
		end
	end
	return best
end

-- What a squad can do about a sector, if anything: "Take" or "Hold" the one being fought over, "Mend" its army's wrecked
-- command post, "Blow" up the enemy's.
function Rules.objective(owner: { string }, active: number, up: { boolean }, team: string, sector: number): string?
	if sector == active then
		return if owner[sector] == team then "Hold" else "Take"
	elseif owner[sector] == team then
		return if up[sector] then nil else "Mend"
	end
	return if owner[sector] and owner[sector] ~= "" and up[sector] then "Blow" else nil
end

-- What headquarters has for a squad whose leader set nothing. Squad 1 attacks, 2 sees to command posts first, 3 goes
-- behind the enemy's front. Also nearest to the front first.
function Rules.mission(owner: { string }, active: number, up: { boolean }, team: string, squad: number): (string, number)
	local want = ({ "", "Mend", "Blow" })[squad]
	local best, bestAt = active, math.huge
	for i in owner do
		if Rules.objective(owner, active, up, team, i) == want and math.abs(i - active) < bestAt then
			best, bestAt = i, math.abs(i - active)
		end
	end
	return Rules.objective(owner, active, up, team, best) :: string, best
end

-- Has it been done (true), is it lost or no longer there to do (false), or is it still on (nil)?
function Rules.done(owner: { string }, active: number, up: { boolean }, team: string, kind: string, sector: number): boolean?
	local mine = owner[sector] == team
	if kind == "Take" then
		return if mine then true elseif sector ~= active then false else nil
	elseif kind == "Hold" then
		return if not mine then false elseif sector ~= active then true else nil
	elseif kind == "Mend" then
		return if not mine then false elseif up[sector] then true else nil
	end
	return if mine or owner[sector] == "" then false elseif not up[sector] then true else nil
end

-- What of a saved look this fighter can wear, by place. The rest stays as issued.
function Rules.look(config: any, team: string, fighter: string, saved: any, level: number, exists: (string, any) -> boolean): { [string]: string }
	local look = {}
	for slot, list in config.WearOrder do
		local id = if type(saved) == "table" then saved[slot] else nil
		if type(id) == "string" and table.find(list, id) and not (slot == "Back" and config.Fighters[fighter].Heals) then
			local item = config.Wear[id]
			if level >= item.Level and (item.Army or team) == team and exists(team, item) then
				look[slot] = id
			end
		end
	end
	return look
end

-- What comes with the levels after `from` up to `to`: fighters, guns, parts for them and equipment of this army, by name.
function Rules.issued(config: any, team: string, from: number, to: number, hasGun: (string) -> boolean, hasWear: (string, any) -> boolean): { string }
	local out = {}
	local function add(item: any, name: string)
		if item.Level > from and item.Level <= to and not table.find(out, name) then
			table.insert(out, name)
		end
	end
	for _, fighter in config.PrimaryOrder do
		for _, id in config.Fighters[fighter].Guns do
			if id == fighter then
				add(config.Weapons[id], config.Fighters[id].Name .. " with the " .. config.Weapons[id].Name)
			elseif not config.Fighters[id] and hasGun(id) then
				add(config.Weapons[id], config.Weapons[id].Name)
			end
		end
	end
	for _, id in config.SideOrder do
		if hasGun(id) then
			add(config.Weapons[id], config.Weapons[id].Name)
		end
	end
	local rest = #out
	for _, part in config.Parts do
		add(part, part.Name)
	end
	for _, item in config.Wear do
		if (item.Army or team) == team and hasWear(team, item) then
			add(item, item.Name)
		end
	end
	local small = table.move(out, rest + 1, #out, 1, {})
	table.sort(small)
	return table.move(small, 1, #small, rest + 1, out)
end

-- "Head" | "Torso" | "Limb" for an R15 part name.
function Rules.zone(partName: string): string
	if partName == "Head" then
		return "Head"
	elseif partName == "UpperTorso" or partName == "LowerTorso" or partName == "HumanoidRootPart" then
		return "Torso"
	end
	return "Limb"
end

-- How far a round has dropped after covering `distance`.
function Rules.drop(distance: number, velocity: number, gravity: number): number
	local t = distance / velocity
	return 0.5 * gravity * t * t
end

-- How to throw something so that it comes down there, in a high arc; nil when it is too far for a throw of `most`.
function Rules.lob(from: Vector3, to: Vector3, gravity: number, most: number): Vector3?
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local far, up = flat.Magnitude, to.Y - from.Y
	if far < up + 1 then
		return nil
	end
	local speed = math.sqrt(gravity * far * far / (far - up))
	return if speed > most then nil else (flat.Unit + Vector3.new(0, 1, 0)) * speed * math.sqrt(0.5)
end

-- Mouse speed for a narrowed view, so the picture moves past the sights as fast as it did before.
function Rules.lookSpeed(fov: number, normal: number): number
	return math.min(1, math.tan(math.rad(fov / 2)) / math.tan(math.rad(normal / 2)))
end

-- A saved or sent list of settings: what is there and makes sense of it.
function Rules.settings(config: any, raw: any): { [string]: number }
	local out = {}
	for _, s in config.Settings do
		local n = if type(raw) == "table" then raw[s.Id] else nil
		if type(n) == "number" and n == n then
			out[s.Id] = math.clamp(math.round(n / s.Step) * s.Step, s.Low, s.High)
		end
	end
	return out
end

-- The view after turning only a share of the way: a gamepad and a finger have no speed that could be set.
function Rules.slow(from: CFrame, to: CFrame, share: number): CFrame
	local p0, y0 = from:ToOrientation()
	local p1, y1 = to:ToOrientation()
	local turn = (y1 - y0 + math.pi) % (2 * math.pi) - math.pi
	if math.abs(turn) > 0.8 then
		return to -- that was no thumb: the view was put somewhere else
	end
	return CFrame.new(to.Position) * CFrame.fromOrientation(math.clamp(p0 + (p1 - p0) * share, -1.4, 1.4), y0 + turn * share, 0)
end

-- Over a run of shots at other soldiers: nearly every round a hit, and most of them in the head.
function Rules.tooGood(shots: number, hits: number, heads: number): boolean
	return hits >= shots * 0.8 and heads >= hits * 0.7
end

-- How much slower a thumb turns the view with an enemy by the aim point: `at` is where he stands as the eye sees him.
function Rules.sticky(at: Vector3): number
	if at.Z > -6 or at.Z < -500 then
		return 1
	end
	local off = math.sqrt(at.X * at.X + at.Y * at.Y) - 1.5 + at.Z * 0.01 -- past his body and half a degree
	return math.clamp(0.5 + off * 0.25, 0.5, 1)
end

function Rules.blast(maxDamage: number, radius: number, distance: number): number
	if distance >= radius then
		return 0
	end
	return maxDamage * (1 - 0.7 * distance / radius)
end

-- The sun in the glass of a scope, 0 to 1, for an eye in direction `to` of it: only within a few degrees of where it points.
function Rules.glint(aim: Vector3, to: Vector3): number
	return math.clamp((aim.Unit:Dot(to.Unit) - 0.9945) / 0.005, 0, 1) -- 6 degrees, full within 2
end

-- Being shot at, 0 to 1: it adds up and fades.
function Rules.pressure(was: number, elapsed: number, fade: number, add: number): number
	return math.min(1, math.max(0, was - elapsed * fade) + add)
end

-- What a boot or a bullet meets, by the name of its material: which sound it makes.
local MATTER: { [string]: string } = {
	Grass = "Soil", LeafyGrass = "Soil", Ground = "Soil", Mud = "Soil", Sand = "Soil", Snow = "Soil", Fabric = "Soil", Carpet = "Soil",
	Wood = "Wood", WoodPlanks = "Wood", RoofShingles = "Wood",
	Metal = "Metal", CorrodedMetal = "Metal", DiamondPlate = "Metal", Foil = "Metal",
	Water = "Water",
}
function Rules.matter(material: string): string
	return MATTER[material] or "Stone"
end

-- The hour of the day, 0 to 24, that many seconds after the server started.
function Rules.hour(day: { [string]: number }, elapsed: number): number
	local light, dark = day.Dusk - day.Dawn, 24 - day.Dusk + day.Dawn -- hours of each
	local m = (elapsed / 60 + (day.Start - day.Dawn) / light * day.Light) % (day.Light + day.Dark) -- minutes since dawn
	return if m < day.Light then day.Dawn + m / day.Light * light else (day.Dusk + (m - day.Light) / day.Dark * dark) % 24
end

-- What the light is like at an hour, between the two entries around it.
function Rules.light(frames: { any }, hour: number): any
	local n = 2
	while frames[n].Hour < hour do
		n += 1
	end
	local a, b, out = frames[n - 1], frames[n], {}
	local t = (hour - a.Hour) / (b.Hour - a.Hour)
	for k, v in a do
		out[k] = if type(v) == "number" then v + (b[k] - v) * t else v:Lerp(b[k], t)
	end
	return out
end

-- How far bots see: as far as a player would, in this weather and at this hour.
function Rules.sight(day: { [string]: number }, hour: number, weather: { Sight: number }): number
	local dark = math.clamp(math.max(day.Dawn + 0.7 - hour, hour - day.Dusk + 0.7) / 0.7, 0, 1)
	return math.min(weather.Sight, 1 - (1 - day.Night) * dark)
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

-- One sector is fought over at a time. progress runs -1 (Red has it) .. 1 (Blue has it).
function Rules.capture(progress: number, red: number, blue: number, dt: number, captureTime: number): number
	local net = math.clamp(blue - red, -3, 3)
	return math.clamp(progress + net * dt / captureTime, -1, 1)
end

-- Where to steer for to get from one place to another by road: a spot `ahead` studs further along it.
function Rules.byRoad(road: { { number } }, x: number, z: number, toX: number, toZ: number, ahead: number): (number, number)
	local length = { 0 }
	for i = 2, #road do
		length[i] = length[i - 1] + math.sqrt((road[i][1] - road[i - 1][1]) ^ 2 + (road[i][2] - road[i - 1][2]) ^ 2)
	end
	local function nearest(px: number, pz: number): number
		local best, at = math.huge, 0
		for i = 2, #road do
			local a, b = road[i - 1], road[i]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local t = math.clamp(((px - a[1]) * dx + (pz - a[2]) * dz) / (dx * dx + dz * dz), 0, 1)
			local d = (a[1] + dx * t - px) ^ 2 + (a[2] + dz * t - pz) ^ 2
			if d < best then
				best, at = d, length[i - 1] + (length[i] - length[i - 1]) * t
			end
		end
		return at
	end
	local from, to = nearest(x, z), nearest(toX, toZ)
	local s = from + math.clamp(to - from, -ahead, ahead)
	for i = 2, #road do
		if s <= length[i] or i == #road then
			local t = (s - length[i - 1]) / (length[i] - length[i - 1])
			return road[i - 1][1] + (road[i][1] - road[i - 1][1]) * t, road[i - 1][2] + (road[i][2] - road[i - 1][2]) * t
		end
	end
	return toX, toZ
end

-- Who holds what, from the two things that are saved: the sector being fought over and who has it. Everything
-- west of it is Red's, everything east of it Blue's. Anything that makes no sense starts the war in the middle.
function Rules.front(active: any, holder: any, sectors: number): ({ string }, number)
	local at = if type(active) == "number" and active % 1 == 0 and active >= 1 and active <= sectors then active else (sectors + 1) // 2
	local owner = {}
	for i = 1, sectors do
		owner[i] = if i < at then "Red" elseif i > at then "Blue" elseif at == active and (holder == "Red" or holder == "Blue") then holder else ""
	end
	return owner, at
end

function Rules.held(owner: { string }, team: string): number
	local n = 0
	for _, t in owner do
		n += if t == team then 1 else 0
	end
	return n
end

-- Supplies an army gets in dt seconds: something from home, and from each of its sectors whose command post works.
function Rules.supplies(owner: { string }, up: { boolean }, sectors: { any }, team: string, reserve: number, dt: number): number
	local n = reserve
	for i, t in owner do
		n += if t == team and up[i] then sectors[i].Supply else 0
	end
	return n * dt / 60
end

-- How long you wait to come back, and how fast you capture, by the sectors your army holds.
function Rules.respawn(base: number, stretch: number, held: number): number
	return base + stretch * math.max(0, held - 3)
end
function Rules.rally(rally: number, held: number): number
	return 1 + rally * math.max(0, 2 - held)
end
-- How long one soldier of an army needs for a sector. Less with their backs to the wall. More to drive an attack off than to
-- take a sector: the attackers have the longer way, and would never get there in time.
function Rules.captureTime(war: any, owner: { string }, sector: number, team: string): number
	return war.CaptureTime * (if owner[sector] == team then war.Hold else 1) / Rules.rally(war.Rally, Rules.held(owner, team))
end

-- May one more player join this army? A few friends may always play together; with more players it has to be fair.
function Rules.mayJoin(mine: number, theirs: number, size: number): boolean
	return mine < size and mine + 1 <= theirs + (if mine + theirs < 8 then 4 else 2)
end

-- Front line after a sector falls. active is the contested sector; returns the next one, or nil and
-- the winner when the last enemy sector has gone.
function Rules.advance(active: number, by: string, sectors: number): (number?, string?)
	local nxt = active + (if by == "Red" then 1 else -1)
	if nxt < 1 or nxt > sectors then
		return nil, by
	end
	return nxt, nil
end

-- The week of a moment, counted from 1970. Weeks begin on Monday at 00:00 UTC.
function Rules.week(unix: number): number
	return (unix // 86400 + 3) // 7
end
-- The campaign a week belongs to, and how many weeks of it are left, this one included.
function Rules.campaign(season: any, week: number): (number, number)
	local since = math.max(0, week - season.First)
	return since // season.Weeks + 1, season.Weeks - since % season.Weeks
end
-- The special operation that runs now, or else the next one; whether it runs; and when that changes.
function Rules.event(config: any, unix: number): (any, boolean, number)
	local WEEK, LASTS = 7 * 86400, 3 * 86400
	local noon = 8 * 86400 + 43200 -- a Friday in 1970
	local n = (unix - noon) // WEEK
	local began = noon + n * WEEK
	local on = unix < began + LASTS
	if not on then
		n += 1
	end
	local list = config.Events
	return list[(n + 1 - config.Season.First) % #list + 1], on, if on then began + LASTS else began + WEEK
end
function Rules.eventOf(config: any, id: unknown): any
	for _, e in config.Events do
		if e.Id == id then
			return e
		end
	end
	return nil
end
-- What something costs, and how long it takes to come back, while this special operation runs.
function Rules.cost(config: any, event: unknown, kind: string): number
	local e = Rules.eventOf(config, event)
	return math.ceil(config.War.Cost[kind] * (e and e.Cost and e.Cost[kind] or 1))
end
function Rules.back(config: any, event: unknown, kind: string, usual: number): number
	local e = Rules.eventOf(config, event)
	return usual * (e and e.Back and e.Back[kind] or 1)
end

-- Shots on a board, in words. Each is in studs from its middle, to the right and up; the newest is the last one.
function Rules.group(shots: { Vector2 }): string
	local p, wide = shots[#shots] * 28, 0 -- centimetres
	local sides = {}
	for _, s in { { p.X, "right", "left" }, { p.Y, "high", "low" } } :: { { any } } do
		if math.abs(s[1]) >= 1 then
			table.insert(sides, ("%d cm %s"):format(math.abs(s[1]) + 0.5, if s[1] > 0 then s[2] else s[3]))
		end
	end
	for i, a in shots do
		for k = i + 1, #shots do
			wide = math.max(wide, (a - shots[k]).Magnitude * 28)
		end
	end
	return (if #sides > 0 then table.concat(sides, ", ") else "Dead centre") .. (if #shots > 1 then ("\n%d shots within %d cm"):format(#shots, math.ceil(wide)) else "")
end

-- Do two tables hold the same, all the way down?
function Rules.same(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for k, v in a do
		if not Rules.same(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

-- The place in the list of ranks that a career level has earned.
function Rules.rank(ranks: { any }, level: number): number
	local n = 1
	for i, r in ranks do
		if level >= r.Level then
			n = i
		end
	end
	return n
end
-- How many of a medal's goals are reached.
function Rules.grade(goals: { number }, n: number): number
	local grade = 0
	for i, goal in goals do
		if n >= goal then
			grade = i
		end
	end
	return grade
end

-- What an order says. kind: Quests, Weekly or Special.
function Rules.order(config: any, kind: string, id: string): any
	for _, o in config.Orders[kind] do
		if o.Id == id then
			return o
		end
	end
	return nil
end
-- The orders for a day or a week: one of those done for others, and the rest from the others.
function Rules.orders(list: { any }, n: number, count: number): { any }
	local own, team = {}, {}
	for _, o in list do
		table.insert(if o.Team then team else own, o)
	end
	local out = Rules.dailyPick(own, n, count - 1)
	table.insert(out, Rules.dailyPick(team, n, 1)[1])
	return out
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

-- A hit on a vehicle. p: where, seen from its middle; half: half its size; yaw: which way its turret points.
-- Gives how much of the power gets through, and what is behind that spot. The armour is thickest in front.
function Rules.struck(p: Vector3, half: Vector3, yaw: number): (number, string?)
	if p.Y > half.Y then
		local d = CFrame.Angles(0, -yaw, 0) * Vector3.new(p.X, 0, p.Z) -- as the turret sees it
		return 1, if -d.Z > math.abs(d.X) then "Gun" else "Turret"
	elseif p.Z > half.Z * 0.8 then
		return 1.5, "Engine"
	elseif math.abs(p.X) > half.X * (if p.Z < -half.Z * 0.8 then 0.55 else 0.85) then -- the tracks stick out in front
		return if p.Z < -half.Z * 0.8 then 1 else 1.25, if p.X < 0 then "TrackL" else "TrackR"
	end
	return 1, nil
end

-- The same for an aircraft: the engines are on top, and it needs its tail.
function Rules.holed(p: Vector3, half: Vector3): (number, string?)
	if p.Z > half.Z * 0.45 then
		return 1.2, "Tail"
	elseif p.Y > half.Y * 0.45 then
		return 1.2, "Engine"
	end
	return 1, nil
end

-- Does smoke hide one spot from another?
export type Cloud = { At: Vector3, Radius: number }
function Rules.hidden(clouds: { Cloud }, from: Vector3, to: Vector3): boolean
	local way = to - from
	local long = way.Magnitude
	for _, c in clouds do
		local along = if long > 0 then math.clamp((c.At - from):Dot(way) / long, 0, long) else 0
		if (from + way * (along / math.max(long, 1e-6)) - c.At).Magnitude < c.Radius then
			return true
		end
	end
	return false
end

-- The one of these who has the most of the others around him, when they are that many together.
function Rules.crowd(men: { Vector3 }, within: number, least: number): Vector3?
	local best, most = nil :: Vector3?, least - 1
	for _, a in men do
		local n = 0
		for _, b in men do
			n += if ((a - b) * Vector3.new(1, 0, 1)).Magnitude < within then 1 else 0
		end
		if n > most then
			best, most = a, n
		end
	end
	return best
end

function Rules.finite(v: any): boolean
	return typeof(v) == "Vector3" and v.X == v.X and v.Y == v.Y and v.Z == v.Z and math.abs(v.X) < 1e5 and math.abs(v.Y) < 1e5 and math.abs(v.Z) < 1e5
end

return Rules
