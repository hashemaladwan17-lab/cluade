-- `lune run tests/run` : rules, config sanity and map checks. No Roblox needed.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local function load(path: string)
	local env = { Color3 = roblox.Color3, Enum = roblox.Enum, Vector3 = roblox.Vector3, typeof = typeof }
	return luau.load(fs.readFile(path), { debugName = path, environment = env })()
end
local Rules = load("src/shared/Rules.luau")
local Config = load("src/shared/Config.luau")
local n = 0
local function eq(got, want, what)
	n += 1
	assert(got == want, `{what}: got {got}, want {want}`)
end
local R = Config.Ranks

eq(Rules.rankFor(R, 0), 1, "start as private")
eq(Rules.rankFor(R, 99), 1, "just under corporal")
eq(Rules.rankFor(R, 100), 2, "one takedown = corporal")
eq(Rules.rankFor(R, 99999), 7, "general is the top")
eq(Rules.xpAfterDeath(R, 5000), R[6].Xp, "general falls to colonel")
eq(Rules.xpAfterDeath(R, 720), 720, "captain keeps xp")

eq(Rules.level(0), 1, "level 1")
eq(Rules.level(299), 1, "level 1 end")
eq(Rules.level(300), 2, "level 2")
eq(Rules.level(720), 3, "level 3 = 300 + 420")

local ranger = Config.Weapons.Ranger
eq(Rules.damage(ranger, 10, false), 22, "full damage near")
eq(Rules.damage(ranger, 9999, false), 14, "floor damage far")
eq(Rules.damage(ranger, 10, true), 33, "headshot")
eq(Rules.blast(100, 10, 10), 0, "blast edge")
eq(Rules.blast(100, 10, 0), 100, "blast centre")

-- rate limiter: a client firing 100x a second for 10 s gets the gun's real rate, not 1000 shots
local tokens, shots = 0, 0
for _ = 1, 1000 do
	local ok
	ok, tokens = Rules.spend(tokens, 0.01, 11, 4, 1)
	shots += if ok then 1 else 0
end
assert(shots >= 108 and shots <= 111, "rate limit let through " .. shots)

eq(Rules.coins(60, false, false, 0), 60, "plain coins")
eq(Rules.coins(60, true, true, 0.1), 198, "vip x double x friend")
eq(Rules.pickTeam(1, 0, 0, 0), "Blue", "fewer humans")
eq(Rules.pickTeam(1, 1, 50, 10), "Blue", "losing side")

local p = 0.5
for _ = 1, 24 do
	p = Rules.capture(p, 0, 1, 0.25, Config.Match.CaptureTime)
end
eq(p, 1, "one soldier takes a neutral flag within CaptureTime")
eq(Rules.capture(0.5, 2, 2, 1, 6), 0.5, "contested flag holds")

eq(Rules.finite(roblox.Vector3.new(0 / 0, 0, 0)), false, "NaN rejected")
eq(Rules.finite(roblox.Vector3.new(math.huge, 0, 0)), false, "inf rejected")
eq(Rules.finite("x"), false, "string rejected")
eq(Rules.finite(roblox.Vector3.new(1, 2, 3)), true, "good vector")

for day = 20000, 20400 do
	local pick = Rules.dailyPick(Config.Quests, day, 3)
	eq(#pick, 3, "3 quests")
	assert(pick[1] ~= pick[2] and pick[2] ~= pick[3] and pick[1] ~= pick[3], "quests repeat on day " .. day)
end

-- config: every skin that can be given exists, every gun is listed, ids line up
local function skinOk(id)
	assert(id == nil or Config.Skins[id], "unknown skin " .. tostring(id))
end
for _, r in Config.Daily do skinOk(r.Skin) end
for t = 1, 20 do skinOk(Config.Season.Free[t].Skin) skinOk(Config.Season.Gold[t].Skin) end
for _, prod in Config.Products do skinOk(prod.Skin) end
local listed = 0
for id in Config.Skins do assert(table.find(Config.SkinOrder, id), id .. " not in SkinOrder") listed += 1 end
eq(listed, #Config.SkinOrder, "skin order")
for id, w in Config.Weapons do assert(w.Kind ~= "Primary" or table.find(Config.PrimaryOrder, id), id) end
for name in Config.Abilities do assert(Config.RankIndex[name], name .. " has no rank") end

-- maps: fair (every solid part has its turned twin), spawns and flags present, nothing in a spawn
local maps = roblox.deserializeModel(fs.readFile("place/Maps.rbxm"))[1]
for _, map in maps:GetChildren() do
	local spawns, flags = map.Spawns:GetChildren(), map.Flags:GetChildren()
	eq(#spawns, 16, map.Name .. " spawns")
	eq(#flags, 3, map.Name .. " flags")
	local seen = {}
	local function key(x, y, z) return `{math.round(x * 10)},{math.round(y * 10)},{math.round(z * 10)}` end
	local parts = map.Geometry:GetChildren()
	for _, q in parts do seen[key(q.CFrame.Position.X, q.CFrame.Position.Y, q.CFrame.Position.Z)] = true end
	local odd = 0
	for _, q in parts do
		if not seen[key(-q.CFrame.Position.X, q.CFrame.Position.Y, -q.CFrame.Position.Z)] then odd += 1 end
		if q.Name ~= "Ground" and q.Transparency < 1 then
			for _, s in spawns do
				local rel = q.CFrame:PointToObjectSpace(s.CFrame.Position + roblox.Vector3.new(0, 3.5, 0))
				local h = q.Size / 2
				assert(not (math.abs(rel.X) < h.X + 1 and math.abs(rel.Y) < h.Y + 2 and math.abs(rel.Z) < h.Z + 1), map.Name .. ": a part blocks a spawn")
			end
			for _, f in flags do
				local rel = q.CFrame:PointToObjectSpace(f.CFrame.Position + roblox.Vector3.new(0, 3, 0))
				local h = q.Size / 2
				assert(not (math.abs(rel.X) < h.X and math.abs(rel.Y) < h.Y and math.abs(rel.Z) < h.Z), map.Name .. ": a part covers flag " .. f.Name)
			end
		end
	end
	assert(odd <= 40, `{map.Name}: {odd} parts without a twin`)
	print(map.Name, #parts, "solid parts,", odd, "without exact twin")
end
print("ok", n, "checks")
