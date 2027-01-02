-- `lune run tests/run [dump.json]`: rules, config sanity and the battlefield. No Roblox needed.
local fs, luau, process, serde = require("@lune/fs"), require("@lune/luau"), require("@lune/process"), require("@lune/serde")
local rbx = require("@lune/roblox")

local function load(path: string, extra: any?)
	local env = { Color3 = rbx.Color3, UDim2 = rbx.UDim2, Vector2 = rbx.Vector2, NumberRange = rbx.NumberRange, NumberSequence = rbx.NumberSequence, NumberSequenceKeypoint = rbx.NumberSequenceKeypoint, ColorSequence = rbx.ColorSequence, Enum = rbx.Enum, Vector3 = rbx.Vector3, CFrame = rbx.CFrame, Region3 = rbx.Region3, Instance = rbx.Instance, typeof = typeof, task = { wait = function() end } }
	for k, v in extra or {} do env[k] = v end
	return luau.load(fs.readFile(path), { debugName = path, environment = env })()
end
local Rules, Config = load("src/shared/Rules.luau"), load("src/shared/Config.luau")
local n = 0
local function eq(got, want, what)
	n += 1
	assert(got == want, `{what}: got {got}, want {want}`)
end
local function ok(v, what)
	n += 1
	assert(v, what)
end

eq(Rules.level(0), 1, "level 1")
eq(Rules.level(300), 2, "level 2")
eq(Rules.level(720), 3, "level 3 = 300 + 420")

local rifle = Config.Weapons.Rifle
eq(Rules.damage(rifle, 10, 1), 36, "full damage near")
eq(Rules.damage(rifle, 9999, 1), 24, "floor damage far")
ok(Rules.damage(rifle, 10, Config.Body.Head) >= 100, "a rifle headshot kills")
eq(Rules.zone("Head"), "Head", "zone head")
eq(Rules.zone("LowerTorso"), "Torso", "zone torso")
eq(Rules.zone("LeftFoot"), "Limb", "zone limb")
eq(Rules.blast(100, 10, 10), 0, "blast edge")
eq(Rules.blast(100, 10, 0), 100, "blast centre")
local drop = Rules.drop(1070, rifle.Velocity, Config.Gravity) -- 300 m
ok(drop > 2 and drop < 4, "rifle drops about 0.8 m at 300 m, got " .. drop * 0.28)

-- fire that pins you: a long burst does it, one stray round does not, and it wears off
local pinned = 0
for _ = 1, 8 do pinned = Rules.pressure(pinned, 0.09, Config.Press.Fade, Config.Press.Add + rifle.Damage / 400) end
ok(pinned > 0.9 and pinned <= 1, "eight close rounds pin you, got " .. pinned)
ok(Rules.pressure(0, 0, Config.Press.Fade, Config.Press.Add + rifle.Damage / 400) < 0.25, "one round only makes you duck")
eq(Rules.pressure(1, 4, Config.Press.Fade, 0), 0, "calm again after four seconds")
eq(Rules.matter("LeafyGrass") .. Rules.matter("Concrete") .. Rules.matter("DiamondPlate"), "SoilStoneMetal", "what you step on")

-- the day: starts in the morning, runs forward, comes round to the same hour, and night is short
local round = (Config.Day.Light + Config.Day.Dark) * 60
ok(math.abs(Rules.hour(Config.Day, 0) - Config.Day.Start) < 0.001, "the first hour, got " .. Rules.hour(Config.Day, 0))
ok(math.abs(Rules.hour(Config.Day, round) - Config.Day.Start) < 0.001, "a day later")
local last, night = Rules.hour(Config.Day, 0), 0
for t = 10, round, 10 do
	local h = Rules.hour(Config.Day, t)
	assert(h >= 0 and h < 24 and (h - last) % 24 < 0.3, "the hour runs smoothly at " .. t)
	night += if h < Config.Day.Dawn or h > Config.Day.Dusk then 10 else 0
	last = h
	Rules.light(Config.Light, h)
	assert(Config.Weather.Clear.Sight * Config.Day.Night <= Rules.sight(Config.Day, h, Config.Weather.Clear) + 0.001, "sight at " .. h)
end
ok(math.abs(night / 60 - Config.Day.Dark) < 0.5, "minutes of night, got " .. night / 60)
eq(Rules.sight(Config.Day, 12, Config.Weather.Clear), 1, "bots see all of it at noon")
eq(Rules.sight(Config.Day, 1, Config.Weather.Clear), Config.Day.Night, "and less at night")
eq(Rules.sight(Config.Day, 12, Config.Weather.Fog), Config.Weather.Fog.Sight, "and in fog")
eq(Rules.light(Config.Light, 13).Sun, 3, "the light at an hour in the list")
ok(math.abs(Rules.light(Config.Light, 10.5).Sun - 2.85) < 0.001, "and halfway between two")
for name, w in Config.Weather do
	ok(#w.Next > 0, name .. " ends")
	for _, k in w.Next do ok(Config.Weather[k], name .. " turns into " .. k) end
end

-- rate limiter: a client firing 100x a second for 10 s gets the gun's real rate, not 1000 shots
local tokens, shots = 0, 0
for _ = 1, 1000 do
	local allowed
	allowed, tokens = Rules.spend(tokens, 0.01, 11, 4, 1)
	shots += if allowed then 1 else 0
end
ok(shots >= 108 and shots <= 111, "rate limit let through " .. shots)

eq(Rules.coins(60, false, false, 0), 60, "plain coins")
eq(Rules.coins(60, true, true, 0.1), 198, "vip x double x friend")
eq(Rules.pickTeam(1, 0, 0, 0), "Blue", "fewer humans")
eq(Rules.pickTeam(1, 1, 50, 10), "Blue", "losing side")

-- front line
local p = 0
for _ = 1, 4 * Config.War.CaptureTime + 1 do p = Rules.capture(p, 0, 1, 0.25, Config.War.CaptureTime) end
eq(p, 1, "one soldier takes a neutral sector within CaptureTime")
eq(Rules.capture(0.5, 3, 3, 1, 25), 0.5, "even numbers hold")
do
	local war, owner = { CaptureTime = 90, Hold = 2, Rally = 0.25 }, { "Red", "Red", "Blue", "Blue", "Blue" }
	eq(Rules.captureTime(war, owner, 3, "Red"), 90, "an attack takes the usual time")
	eq(Rules.captureTime(war, owner, 3, "Blue"), 180, "driving it off takes longer")
	eq(Rules.captureTime(war, { "Red", "Blue", "Blue", "Blue", "Blue" }, 2, "Red"), 72, "an army with its back to the wall is faster")
end
eq(Rules.capture(0, 0, 12, 1, 25), Rules.capture(0, 0, 3, 1, 25), "crowds cap at three")
eq((Rules.advance(3, "Red", 5)), 4, "Red pushes east")
eq((Rules.advance(3, "Blue", 5)), 2, "Blue pushes west")
local nxt, winner = Rules.advance(5, "Red", 5)
ok(nxt == nil and winner == "Red", "last sector wins")

-- the war is saved as two values; the rest follows from them
local function line(active, holder) local o, i = Rules.front(active, holder, 5) return table.concat(o, "|") .. " " .. i end
eq(line(nil, nil), "Red|Red||Blue|Blue 3", "a new war starts in the middle")
eq(line(4, "Blue"), "Red|Red|Red|Blue|Blue 4", "Red has the village and stands before the rail yard")
eq(line(5, "Red"), "Red|Red|Red|Red|Red 5", "Red has everything")
eq(line(1, ""), "|Blue|Blue|Blue|Blue 1", "the first sector is nobody's")
for _, bad in { 0, 6, 2.5, "4", -1, 0 / 0 } do eq(line(bad, "Red"), "Red|Red||Blue|Blue 3", "a broken save starts in the middle") end
eq(line(2, "Green"), "Red||Blue|Blue|Blue 2", "an unknown owner is nobody")

local up, west = { true, true, true, true, true }, { "Red", "Red", "", "Blue", "Blue" }
eq(Rules.supplies(west, up, Config.Sectors, "Red", 10, 60), Rules.supplies(west, up, Config.Sectors, "Blue", 10, 60), "both sides are supplied alike")
local full = Rules.supplies(west, up, Config.Sectors, "Red", 10, 60)
up[2] = false
eq(Rules.supplies(west, up, Config.Sectors, "Red", 10, 60), full - Config.Sectors[2].Supply, "a wrecked command post brings in nothing")
ok(full > Config.War.Cost.Truck and full * 4 > Config.War.Cost.Tank, "two sectors pay for a truck a minute and a tank every four")
eq(Rules.respawn(6, 3, 2) .. " " .. Rules.respawn(6, 3, 3) .. " " .. Rules.respawn(6, 3, 5), "6 6 12", "far from home it takes longer to come back")
eq(Rules.rally(0.25, 0) .. " " .. Rules.rally(0.25, 1) .. " " .. Rules.rally(0.25, 2) .. " " .. Rules.rally(0.25, 5), "1.5 1.25 1 1", "an army with its back to the wall is faster")
ok(Rules.mayJoin(0, 0, 12) and Rules.mayJoin(3, 0, 12) and not Rules.mayJoin(4, 0, 12), "four friends may play together")
ok(Rules.mayJoin(5, 4, 12) and not Rules.mayJoin(6, 4, 12), "with more players the armies stay even")
ok(not Rules.mayJoin(12, 12, 12), "an army can be full")

local bend = { { 0, 0 }, { 100, 0 }, { 100, 100 } }
local rx, rz = Rules.byRoad(bend, 90, 5, 100, 80, 30)
ok(math.abs(rx - 100) < 1e-6 and math.abs(rz - 20) < 1e-6, "the road goes round the corner")
rx, rz = Rules.byRoad(bend, 100, 60, 10, 0, 30)
ok(rx == 100 and rz == 30, "and back the other way")
rx, rz = Rules.byRoad(bend, 50, 9, 60, 9, 30)
ok(rx == 60 and rz == 0, "and stops beside the goal")
eq(Rules.lookSpeed(74, 74), 1, "full mouse speed from the hip")
ok(math.abs(Rules.lookSpeed(11, 74) - 0.128) < 0.001, "a 7x scope slows the mouse sevenfold")
-- what players set for themselves
local sane = Rules.settings(Config, { Look = 99, Fov = 71.6, AimKey = 1, Shake = 0 / 0, Radio = "loud", Admin = 1, Scope = -math.huge })
eq(sane.Look, 3, "looking around stays within its limits")
eq(sane.Fov, 72, "the field of view goes in whole degrees")
eq(sane.AimKey, 1, "aiming by a press")
ok(sane.Shake == nil and sane.Radio == nil and sane.Admin == nil, "nonsense isn't kept")
ok(sane.Scope > 0, "no scope that stands still")
ok(next(Rules.settings(Config, nil)) == nil and next(Rules.settings(Config, 7)) == nil, "no settings at all")
for _, s in Config.Settings do
	ok(s.Start >= s.Low and s.Start <= s.High and math.abs(Rules.settings(Config, { [s.Id] = s.Start })[s.Id] - s.Start) < 1e-6, s.Id .. " starts at a value it can have")
end
do -- advice: everything it names can be pressed, and can be learned
	local ids, client, buttons = {}, fs.readFile("src/client/Advice.luau"), fs.readFile("src/client/Ui.luau") .. fs.readFile("src/client/Gun.luau") .. fs.readFile("src/client/Hud.luau")
	for _, a in Config.Advice do
		ok(not ids[a.Id] and client:find("\t" .. a.Id .. " = function"), "advice " .. a.Id .. " comes once, at its time")
		ids[a.Id] = true
		ok(not a.By or buttons:find("\t" .. a.By .. " = { K%.") or buttons:find("Used%." .. a.By .. " = ") or a.By == "Aim", a.Id .. " waits for no control")
		for key in a.Text:gmatch("<(%a+)>") do
			ok(buttons:find("\t" .. key .. " = { \""), key .. " has no name on a keyboard")
		end
	end
	ok(#Config.Advice <= 31, "more advice than bits to remember it")
	eq(Rules.settings(Config, { Learned = 4095 }).Learned, 4095, "what was learned is kept whole")
end
-- a thumbstick's turn, half as fast, also across the south where the angle jumps
for _, yaw in { 0, 3.13, -3.13, 1.5 } do
	local was, is = rbx.CFrame.fromOrientation(0.1, yaw, 0), rbx.CFrame.new(1, 2, 3) * rbx.CFrame.fromOrientation(0.14, yaw + 0.1, 0)
	local half = Rules.slow(was, is, 0.5)
	local want = rbx.CFrame.fromOrientation(0.12, yaw + 0.05, 0)
	ok(half.LookVector:Dot(want.LookVector) > 0.99999 and half.Position == is.Position, "half the turn at " .. yaw)
end
ok(Rules.slow(rbx.CFrame.new(), rbx.CFrame.fromOrientation(0, 2, 0), 0.5).LookVector:Dot(rbx.CFrame.fromOrientation(0, 2, 0).LookVector) > 0.9999, "a view put somewhere else stays there")
ok(Rules.tooGood(60, 55, 45) and not Rules.tooGood(60, 30, 30) and not Rules.tooGood(60, 55, 20), "only hitting nearly always and in the head is too good to be true")
do -- what it takes to be put off the server, see Watch
	local W = Config.Cheats
	local function score(what: string, times: number, every: number): number
		local n = 0
		for _ = 1, times do
			n = Rules.pressure(n, every, 1 / W.Fade, W.Weight[what])
		end
		return n
	end
	ok(score("Moved", 5, 5) < 1 and score("Moved", 6, 5) >= 1, "put back six times in half a minute is enough")
	ok(score("Moved", 50, 70) < 1, "once in a while is not")
	ok(score("Spam", 200, 0) < 0.5, "a stored up burst after a lost connection is nothing")
	ok(score("Behind", 100, 10) < 0.1, "quick turns never add up")
	ok(score("Aim", 100, 0) == 0, "and a good shot is never thrown out by a machine")
end
do
	local V = rbx.Vector3.new
	ok(Rules.sticky(V(0, 0, -100)) == 0.5 and Rules.sticky(V(1, 1, -100)) == 0.5, "a thumb turns slower on an enemy")
	ok(Rules.sticky(V(8, 0, -100)) == 1 and Rules.sticky(V(0, 0, 100)) == 1 and Rules.sticky(V(0, 0, -900)) == 1, "but not beside, behind or out of sight of him")
end
eq(Rules.finite(rbx.Vector3.new(0 / 0, 0, 0)), false, "NaN rejected")
eq(Rules.finite(rbx.Vector3.new(math.huge, 0, 0)), false, "inf rejected")
eq(Rules.finite("x"), false, "string rejected")
eq(Rules.finite(rbx.Vector3.new(1, 2, 3)), true, "good vector")

-- arms: whatever the target, the bones keep their length and the wrist lands on it
local Arms = load("src/shared/Arms.luau")
local v3 = rbx.Vector3.new
for _, t in { v3(0.2, 0.3, -1), v3(-0.4, 0.2, -1.6), v3(0, -0.5, -0.3), v3(1, 2, -6) } do
	local e, s = Arms.bend(v3(1, 0.5, 0), t, 1.1, 1, v3(0.7, -1, 0.2))
	ok(math.abs((e - s).Magnitude - 1.1) < 0.01 and math.abs((t - e).Magnitude - 1) < 0.01, `arm length to {t}`)
	local upper = Arms.lay(v3(0, 0.5, 0), v3(0, -0.6, 0), s, (e - s).Unit, v3(0.7, -1, 0.2))
	ok((upper * v3(0, 0.5, 0) - s).Magnitude < 0.01 and (upper * v3(0, -0.6, 0) - e).Magnitude < 0.01, "upper arm meets the elbow")
end

-- postures: the head the server aims at is where that player's eye is. Joints measured on the model Soldiers.A.
local Pose = load("src/shared/Pose.luau")
local cf = rbx.CFrame.new
local hipsOn, hipsOf, chestOn, chestOf = cf(-0.011, -0.762, -0.034), cf(-0.011, 0.287, -0.034), cf(-0.011, 0.627, -0.011), cf(-0.465, -0.804, -0.011)
local neckOn, neckOf, stand = cf(-0.465, 0.532, 0.147), cf(-0.012, -0.473, 0.19), 3.925
-- signs and work: no hand goes where the arm of a soldier does not reach
for name, sign in Pose.Signs do
	ok(sign.At.Magnitude + sign.Round <= 1.6 and sign.At.Magnitude < 1.43, name .. " is out of reach")
end
for name, work in Pose.Work do
	for t = 0, 40, 0.1 do
		for _, met in { false, true } do
			local b = work(t, met)
			for side, at in { Right = b.Right, Left = b.Left } do
				local right = side == "Right"
				local way = at:VectorToWorldSpace(if right then v3(0, -0.2, -1) else v3(0.3, 0.3, -1)).Unit
				local wrist = at.Position - way * 0.35 - at:VectorToWorldSpace(v3(0, if right then 0 else 0.12, 0)) -- as in client World
				local far = (wrist - v3(if right then 0.59 else -0.59, 0.46, 0.25)).Magnitude
				ok(far < 1.5, `{name} at {t}: the {side} hand is {far} away`)
			end
		end
	end
end
eq(Rules.group({ rbx.Vector2.new(0.5, 0.1), rbx.Vector2.new(0, 0) }), "Dead centre\n2 shots within 15 cm", "the range card")
eq(Rules.group({ rbx.Vector2.new(-0.5, 0.25) }), "14 cm left, 7 cm high", "one shot on the range card")
ok(Rules.same({ A = { 1, 2 }, B = "x" }, { B = "x", A = { 1, 2 } }) and not Rules.same({ 1, 2 }, { 1, 2, 3 }) and not Rules.same({ 1, 2, 3 }, { 1, 2 }), "the same, all the way down")
local function headAt(kind, lean, rise, slope)
	local root, waist = Pose.joints(kind, lean, hipsOn, hipsOf, chestOn, stand, rise or 0, slope or 0)
	return (root * hipsOf:Inverse() * waist * chestOf:Inverse() * neckOn * neckOf:Inverse()).Position
end
local up = headAt("Stand", 0)
ok(math.abs(up.Y - 1.386) < 0.05 and math.abs(up.X) < 0.05, "an upright body is left as it is")
for kind, k in Pose.Kinds do
	local head = headAt(kind, 0)
	ok(math.abs((up.Y - head.Y) - k.Eye) < 0.25, `{kind}: the head drops {up.Y - head.Y}, the eye {k.Eye}`)
	ok(math.abs(head.Z) < 0.75, `{kind}: head {head.Z} from the eye`)
end
for _, side in { -1, 1 } do
	local head = headAt("Stand", side)
	ok(math.abs(head.X - side * Pose.Lean) < 0.2, `leaning moves the head {head.X}`)
end
ok(headAt("Prone", 0).Y + stand > 0.9, "a prone head is above the ground")
ok(headAt("Prone", 0, -0.7, math.atan(0.35)).Y > headAt("Prone", 0).Y - 0.3, "and still is on a slope")

-- tanks: turning the short way, and a barrel that points where it is told
local Drive = load("src/shared/Drive.luau", { require = function() return Config end, script = { Parent = {} } })
ok(math.abs(Drive.turnTo(3, -3, 1) - (3 + 2 * math.pi - 6)) < 1e-6, "turret goes the short way round")
eq(Drive.turnTo(0, 1, 0.1), 0.1, "turret swings at its own pace")
for _, target in { v3(100, 5, -200), v3(-150, 2, 80), v3(0, 10, 300) } do
	local hull, from = rbx.CFrame.new(10, 3, -5) * rbx.CFrame.Angles(0, 0.7, 0), v3(0, 3, 0.5)
	local yaw, pitch = Drive.aimAt({ CFrame = hull }, from, target, Config.Tank.Mounts.Turret)
	local dir = (hull * rbx.CFrame.new(from) * rbx.CFrame.Angles(0, yaw, 0) * rbx.CFrame.Angles(pitch, 0, 0)).LookVector
	ok(dir:Dot((target - hull * from).Unit) > 0.9999, `barrel on {target}`)
end
-- the gun on the roof, wherever the turret under it points
local turret = { Ring = v3(0, 1.4, 0), Pivot = v3(0, 1.9, -3.2), Reach = 16 }
local roof = { Ring = v3(1.8, 3.8, 1), Pivot = v3(1.8, 5, -0.4), Reach = 4, On = turret }
for _, under in { 0, 1.2, -2.5 } do
	for _, target in { v3(60, 5, -200), v3(-150, 2, 80) } do
		local hull = rbx.CFrame.new(10, 3, -5) * rbx.CFrame.Angles(0, 0.7, 0)
		local yaw, pitch = Drive.aimAt({ CFrame = hull }, Drive.axis(roof, under), target, Config.Tank.Mounts.Roof)
		local gun = Drive.gun(hull, roof, yaw, pitch, under)
		local far = (target - gun.Position).Magnitude
		ok((gun * v3(0, 0, -far) - target).Magnitude < 0.6, `the gun on the roof points at {target} with the turret at {under}`)
		ok(math.abs((gun.Position - (hull * v3(0, 5, 0))).Magnitude) < 3.6, "and stays on the roof")
	end
end

-- armour: where a hit goes in and what it breaks
local half = Config.Tank.Body / 2
local function hit(x, y, z, yaw) local through, part = Rules.struck(v3(x, y, z), half, yaw or 0) return through .. " " .. tostring(part) end
eq(hit(0, 0, -12), "1 nil", "the front plate")
eq(hit(-5, -1, -12), "1 TrackL", "a track from the front")
eq(hit(6.2, -1, 2), "1.25 TrackR", "a track from the side")
eq(hit(1, 0, 12), "1.5 Engine", "the engine from behind")
eq(hit(0, 3, -5), "1 Gun", "the gun")
eq(hit(0, 3, 5), "1 Turret", "the back of the turret")
eq(hit(0, 3, 5, math.pi), "1 Gun", "which is the gun when the turret looks back")
eq(hit(-5, 3, 0, math.pi / 2), "1 Gun", "or to the left")
local rocket, full = Config.Tank.Hurt.Rocket, Config.Tank.Health
ok(rocket * 2 < full and rocket * 3 >= full, "a tank takes three rockets from the front")
ok(rocket * 1.25 * 2 >= full and rocket * 1.5 < full, "and two from the side or from behind, never one")
ok(rocket >= Config.Tank.Parts.TrackL and Config.Tank.Hurt.Frag * 1.25 * 3 >= Config.Tank.Parts.TrackL and Config.Tank.Hurt.Frag * 1.25 * 2 < Config.Tank.Parts.TrackL, "a rocket or three grenades take a track off")
for kind, spec in Config.Vehicles do
	ok(Config.Coins[kind] and Config.Xp[kind] and (spec.Fixed or Config.War.Cost[kind] and (spec.Called or Config.Base.Depot[kind] or spec.Wing and Config.Field.Spots[kind])), kind .. " has a price, a reward and a place to stand")
	for _, role in spec.Crew do
		ok(Config.Crew[role] and #(if Config.Crew[role].Rides then spec.Views.Rider else spec.Views[role]) > 0, `{kind}: {role} is a place with a view`)
	end
	for name, m in spec.Mounts do
		ok(table.find(spec.Crew, m.By) and Config.Weapons[m.Gun] and m.Low < m.High and (not m.On or spec.Mounts[m.On]), `{kind}: mount {name}`)
	end
	for _, weapon in { "Rocket", "AP", "HE", "Drone", "Shell", "Frag", "Auto" } do
		ok(spec.Hurt[weapon], `{kind}: nothing says what {weapon} does to it`)
	end
	for part in spec.Parts do
		ok(Config.Breaks[part], `{kind}: {part} has no name`)
	end
	for shell in spec.Shells do
		ok(Config.Shells[shell], `{kind}: {shell} is not a shell`)
	end
end
-- a broken track holds it, a broken engine only slows it down
local function state(t) return { GetAttribute = function(_, name) return t[name] end } end
eq(Drive.able(state({ TrackL = 1, TrackR = 0, Engine = 1 })), 0, "no moving on one track")
ok(Drive.able(state({ TrackL = 0.6, TrackR = 1, Engine = 0 })) < 0.5, "slow with a broken engine")
eq(Drive.able(state({})) .. Drive.nimble(state({})), "11", "a truck has no parts that break")

-- smoke
local cloud = { { At = v3(0, 0, -50), Radius = 17 } }
ok(Rules.hidden(cloud, v3(0, 0, 0), v3(5, 0, -100)), "smoke in between hides")
ok(not Rules.hidden(cloud, v3(0, 0, 0), v3(100, 0, -50)), "smoke to the side doesn't")
ok(not Rules.hidden(cloud, v3(0, 0, 0), v3(0, 0, -30)), "nor smoke behind him")
ok(Rules.hidden(cloud, v3(0, 0, 0), v3(0, 0, -45)), "but he may stand in it")
ok(not Rules.hidden(cloud, v3(3, 3, 3), v3(3, 3, 3)), "no distance, no smoke")

for id, f in Config.Fighters do
	ok(#f.Name > 0 and #f.Gadgets > 0, id .. " has a name and a gadget")
	for _, gadget in f.Gadgets do
		ok(Config.Gadgets[gadget], id .. " carries a gadget that exists")
	end
	for gadget in f.More or {} do
		ok(table.find(f.Gadgets, gadget), id .. " carries more of something he may bring")
	end
	ok(f.Guns[1] == id, id .. " starts with his own gun")
	for _, gun in f.Guns do
		ok(Config.Weapons[gun] and Config.Weapons[gun].Class ~= "Sidearm" and Config.Weapons[gun].Class ~= "Vehicle", gun .. " is one to carry")
	end
end
eq(Rules.carries(Config, "Compact", "Launcher") .. Rules.carries(Config, "Rifle", "Launcher"), "31", "anti-vehicle carries three rockets")
eq(Rules.work(Config, "Smg", "Revive", 4) + Rules.work(Config, "Rifle", "Revive", 4), 6, "a medic needs half the time")
eq(Rules.work(Config, "Smg", "Repair", 4), 4, "but not for repairs")

-- squads
local places = Config.Match.TeamSize / #Config.Squads
ok(#Config.Places == #Config.Squads and #Config.SquadText == #Config.Squads, "every squad has its bots and its job")
for i, list in Config.Places do
	eq(#list, places, `squad {i} has a fighter for every place`)
	for _, id in list do ok(Config.Fighters[id], id .. " is a fighter") end
end
local has = {}
for _, list in Config.Places do for _, id in list do has[id] = true end end
for name, call in Config.Calls do
	ok(call.Needs == nil or has[call.Needs], name .. ": a bot who can help is there")
	ok(#call.Name <= 20 and #call.Text > 0, name .. " fits on the wheel")
end
for who, list in Config.CallOrder do
	eq(#list, 8, who .. ": eight on the wheel, and a leader's headquarters")
	local once = {}
	for _, name in list do
		ok(Config.Calls[name] and not once[name], `{who}: {name} is a call, once`)
		once[name] = true
	end
end
-- what headquarters sends
for _, kind in Config.RequestOrder do
	local q, call = Config.Requests[kind], Config.Calls[kind]
	ok(Config.War.Cost[kind] and call and call.Army and call.Aims and q.Every > q.Delay, kind .. " has a price, a mark and a wait")
	ok(#q.Coming:format(q.Delay) > 9 and #q.Text <= 46, kind .. " in words")
	ok(not q.Plane or Config.Vehicles[q.Plane] and Config.Sorties.Speed[q.Plane] <= Config.Vehicles[q.Plane].Speed, kind .. " comes by something that flies that fast")
end
eq(Rules.crowd({}, 40, 3), nil, "nobody")
eq(Rules.crowd({ v3(0, 0, 0), v3(30, 9, 0), v3(100, 0, 0) }, 40, 3), nil, "two are no crowd")
eq(Rules.crowd({ v3(300, 0, 0), v3(0, 0, 0), v3(30, 50, 0), v3(60, 0, 0) }, 40, 3), v3(30, 50, 0), "the one in the middle")
eq(Rules.squadFor({ 0, 0, 0 }, 4), 1, "the first one in")
eq(Rules.squadFor({ 1, 3, 2 }, 4), 2, "where most are")
eq(Rules.squadFor({ 4, 3, 2 }, 4), 2, "and there is room")
eq(Rules.squadFor({ 4, 4, 4 }, 4), 1, "all full")
do
	local own, up = { "Red", "Red", "Blue", "Blue", "" }, { true, false, true, true, true }
	local function goal(team, sector) return Rules.objective(own, 3, up, team, sector) end
	eq(goal("Red", 3), "Take", "the sector being fought over")
	eq(goal("Blue", 3), "Hold", "its owner holds it")
	eq(goal("Red", 2), "Mend", "your own wrecked post")
	eq(goal("Red", 1), nil, "nothing to do at a quiet one")
	eq(goal("Red", 4), "Blow", "the enemy's post behind the front")
	eq(goal("Blue", 2), nil, "one that is down already")
	eq(goal("Red", 5), nil, "nor one nobody holds")
	local function mission(team, squad) local k, s = Rules.mission(own, 3, up, team, squad) return k .. s end
	eq(mission("Red", 1) .. mission("Red", 2) .. mission("Red", 3), "Take3Mend2Blow4", "a job for each squad")
	eq(mission("Blue", 1) .. mission("Blue", 2) .. mission("Blue", 3), "Hold3Hold3Blow1", "or the front")
	local function done(team, kind, sector) return tostring(Rules.done(own, 3, up, team, kind, sector)) end
	eq(done("Red", "Take", 3) .. done("Blue", "Take", 3) .. done("Red", "Take", 4), "niltruefalse", "taking")
	eq(done("Blue", "Hold", 3) .. done("Red", "Hold", 3) .. done("Blue", "Hold", 4), "nilfalsetrue", "holding")
	eq(done("Red", "Mend", 2) .. done("Red", "Mend", 1) .. done("Blue", "Mend", 2), "niltruefalse", "repairing")
	eq(done("Red", "Blow", 4) .. done("Blue", "Blow", 2) .. done("Red", "Blow", 1), "niltruefalse", "blowing up")
	-- what headquarters sets is always something that can be done, whatever the map looks like
	for n = 1, 3000 do
		local o, u = {}, {}
		for i = 1, 5 do o[i], u[i] = ({ "Red", "Blue", "" })[math.random(3)], math.random() < 0.5 end
		local active, team, squad = math.random(5), ({ "Red", "Blue" })[math.random(2)], math.random(3)
		local kind, sector = Rules.mission(o, active, u, team, squad)
		ok(kind and Rules.done(o, active, u, team, kind, sector) == nil, "a mission still to be done")
	end
end
for kind, spec in Config.Vehicles do
	ok(spec.Fixed or (spec.Hurt.Mine or 0) > 0, kind .. " can run over a mine")
end
ok(Config.Mine.Arm > 0 and Config.Mine.Reach < 15 and Config.Drone.Range <= Config.Scout.Range, "tools")
ok(Config.Revive.Time < Config.Match.RespawnTime, "a revive beats waiting to respawn")

local function yes() return true end
local setup = Rules.setup(Config, "Rifle", { Gun = "Battle", Gadget = "Smoke", Vest = "Heavy" }, Config.Weapons.Battle.Level, yes)
ok(setup.Gun == "Battle" and setup.Gadget == "Smoke" and setup.Vest == "Heavy", "a saved loadout is used")
eq(Rules.setup(Config, "Rifle", { Gadget = "Radio" }, 9, yes).Gadget, Config.Fighters.Rifle.Gadgets[1], "not another fighter's gadget")
eq(Rules.setup(Config, "Rifle", { Gun = "Battle" }, Config.Weapons.Battle.Level - 1, yes).Gun, "Rifle", "not before its level")
eq(Rules.setup(Config, "Rifle", { Gun = "Battle" }, 9, function() return false end).Gun, "Rifle", "not without its model")
eq(Rules.setup(Config, "Rifle", { Gun = "Sniper", Gadget = 5, Vest = "Gold" }, 99, yes).Gun, "Rifle", "not another fighter's gun")
eq(Rules.setup(Config, "Smg", "junk", 1, yes).Vest, "Standard", "junk falls back")
-- clothes: what is saved is worn where it is allowed, and nothing about it helps in a fight
local look = Rules.look(Config, "Red", "Rifle", { Head = "Cap", Face = "Cap", Eyes = 5, Uniform = "Frost", Back = "Patrol", Wings = "Cap" }, 9, yes)
ok(look.Head == "Cap" and look.Back == "Patrol", "a saved look is worn")
ok(not (look.Face or look.Eyes or look.Uniform or look.Wings), "but not in the wrong place, and not the other army's")
ok(not Rules.look(Config, "Red", "Rifle", { Head = "Cap" }, 1, yes).Head, "nor before its level")
ok(not Rules.look(Config, "Red", "Rifle", { Head = "Cap" }, 9, function() return false end).Head, "nor without its model")
ok(not Rules.look(Config, "Red", "Smg", { Back = "Patrol" }, 9, yes).Back, "a medic keeps the medical pack")
ok(next(Rules.look(Config, "Red", "Rifle", "junk", 9, yes)) == nil, "junk is no look")
local ordered = {}
for slot, list in Config.WearOrder do
	ok(Config.WearNames[slot], slot .. " has a name")
	for _, id in list do
		ok(Config.Wear[id] and not ordered[id], id .. " is listed once and exists")
		ordered[id] = true
	end
end
local LOOKS = { Name = true, Level = true, Army = true, Gear = true, Like = true, Top = true, Legs = true, Glove = true }
for id, item in Config.Wear do
	ok(ordered[id], id .. " can be chosen")
	for key in item do
		ok(LOOKS[key], `{id} has {key}, which is more than looks`)
	end
	for _, tint in { item.Top or false, item.Legs or false } do -- against the issued cloth, which is white here
		if tint then
			local light = tint.R * 0.3 + tint.G * 0.59 + tint.B * 0.11
			ok(light > 0.85, `{id} makes the uniform {math.round((1 - light) * 100)}% darker`)
			ok(math.max(tint.R, tint.G, tint.B) - math.min(tint.R, tint.G, tint.B) < 0.25, id .. " is another colour altogether")
		end
	end
end

-- what can be fitted to the guns
eq(Rules.code(Config, "Rifle", nil, 1), "Rifle", "a gun as it is issued")
eq(Rules.code(Config, "Rifle", { Muzzle = "Suppressor", Optic = "Prism", Grip = "" }, 99), "Rifle:Optic=Prism;Muzzle=Suppressor", "in the order of the slots, without what is there anyway")
eq(Rules.code(Config, "Rifle", { Muzzle = "Suppressor", Optic = "Irons" }, 6), "Rifle:Optic=Irons", "no part before its level")
eq(Rules.code(Config, "Rifle", { Muzzle = "Choke", Optic = 5, Grip = { "Bipod" }, Stock = "Laser", Barrel = "Brake", [1] = "Brake" }, 99), "Rifle", "junk and parts of other guns are left out")
eq(Rules.code(Config, "Pistol", { Stock = "Pad", Muzzle = "Suppressor" }, 99), "Pistol:Muzzle=Suppressor", "no stock on a pistol")
eq(Rules.weapon(Config, "Rifle").Kick, rifle.Kick, "as issued it shoots as listed")
eq(Rules.weapon(Config, "Rifle").AimFov, rifle.AimFov, "and looks as listed")
local quiet = Rules.weapon(Config, "Rifle:Optic=Prism;Muzzle=Suppressor")
ok(quiet.Loud < 0.5 and quiet.Flash == 0 and quiet.Velocity < rifle.Velocity and quiet.AimFov == Config.Parts.Prism.Fov and quiet.Id == "Rifle" and quiet.Parts.Grip == "", "suppressed rifle with a prism")
eq(Rules.weapon(Config, "Rifle:Mag=Extended").Mag, 45, "extended magazine")
local LESS = { "AimTime", "Kick", "Drift", "Spread", "AimSpread", "Reload", "Loud", "Flash", "Breath" } -- less is better
local MORE = { "Weight", "Velocity", "Range", "Mag", "Spare" }
local function better(a, b): boolean -- than b in anything at all
	if a.AimFov ~= b.AimFov then return true end -- near or far: a choice, not a gain
	for _, k in LESS do if a[k] < b[k] - 1e-6 then return true end end
	for _, k in MORE do if a[k] > b[k] + 1e-6 then return true end end
	return false
end
for id, fit in Config.Fit do
	ok(Config.Weapons[id], id .. " is a gun")
	for slot, list in fit do
		ok(table.find(Config.SlotOrder, slot) and Config.SlotNames[slot], slot .. " has a name and a place")
		for _, a in list do
			ok(a == "" or Config.Parts[a].Slot == slot, `{id}: {a} belongs in {slot}`)
			local one = Rules.code(Config, id, { [slot] = a }, 99)
			eq(Rules.weapon(Config, one).Parts[slot], a, `{one} reads back`)
			ok(Rules.weapon(Config, one).AimTime < 1 and Rules.weapon(Config, one).Kick > 0.3 or id == "Heavy", one .. " can be used")
			for _, b in list do
				if a ~= b and a ~= "Light" and a ~= "Bipod" then -- what a light and a bipod do is not in the numbers
					local other = Rules.weapon(Config, (Rules.code(Config, id, { [slot] = b }, 99)))
					ok(better(Rules.weapon(Config, one), other) or (Config.Parts[b] or {}).Seen, `{id}: {b} is better than {a} in every way`)
				end
			end
		end
	end
end
for name, part in Config.Parts do
	ok(part.Level >= 1 and part.Level <= 30 and #part.Name > 2, name .. " is issued at some level")
end
local fitted = Rules.setup(Config, "Rifle", { Side = "Revolver", Builds = { Rifle = { Muzzle = "Brake" }, Pistol = { Optic = "RedDot" }, Sniper = { Muzzle = "Brake" }, Battle = "junk" } }, 99, yes)
ok(fitted.Side == "Revolver" and fitted.Builds.Rifle.Muzzle == "Brake" and fitted.Builds.Pistol.Optic == "RedDot", "sidearm and parts are kept")
ok(fitted.Builds.Sniper == nil and fitted.Builds.Battle == nil, "but not on guns this fighter cannot carry")
eq(Rules.setup(Config, "Rifle", { Side = "Sniper" }, 99, yes).Side, "Pistol", "no rifle in the holster")

for day = 20000, 20400 do
	local a = Rules.orders(Config.Orders.Quests, day, 3)
	ok(#a == 3 and a[1] ~= a[2] and a[2] ~= a[3] and a[1] ~= a[3], "orders repeat on day " .. day)
	ok(a[3].Team and not a[1].Team and not a[2].Team, "one of the three is for others")
end

-- the calendar: 29 December 2026 was a Tuesday
local tuesday = 20816 * 86400
eq(Rules.week(tuesday), Config.Season.First, "the first week of the first campaign")
eq(Rules.week(tuesday - 2 * 86400 - 1), Config.Season.First - 1, "Sunday belongs to the week before")
eq(Rules.week(tuesday + 6 * 86400), Config.Season.First + 1, "and Monday begins the next")
local number, weeks = Rules.campaign(Config.Season, Config.Season.First + Config.Season.Weeks - 1)
ok(number == 1 and weeks == 1, "the last week of the first campaign")
number, weeks = Rules.campaign(Config.Season, Config.Season.First + Config.Season.Weeks)
ok(number == 2 and weeks == Config.Season.Weeks, "then the second")
local e, on, when = Rules.event(Config, tuesday)
ok(e == Config.Events[1] and not on and when == tuesday + 3 * 86400 + 43200, "the first special operation begins on Friday noon")
e, on, when = Rules.event(Config, when)
ok(e == Config.Events[1] and on, "and then it runs")
e, on, when = Rules.event(Config, when - 1)
ok(e == Config.Events[1] and on and when == tuesday + 6 * 86400 + 43200, "until Monday noon")
e, on = Rules.event(Config, when)
ok(e == Config.Events[2] and not on, "after which the second is announced")
eq(Rules.event(Config, tuesday + #Config.Events * 7 * 86400), Config.Events[1], "after the last comes the first again")
for _, event in Config.Events do
	for _, shares in { event.Cost or {}, event.Back or {} } do
		for kind, share in shares do ok(Config.War.Cost[kind] and share > 0 and share <= 1, event.Id .. " makes " .. kind .. " cheaper") end
	end
	for _, name in event.Weather or {} do ok(Config.Weather[name], event.Id .. " has weather " .. name) end
	ok(not event.Hour or event.Hour >= 0 and event.Hour < 24, event.Id .. " at a time of day")
end
eq(Rules.cost(Config, "Steel", "Tank"), math.ceil(Config.War.Cost.Tank / 2), "tanks are cheap in the spearhead")
eq(Rules.cost(Config, "Steel", "Heli"), Config.War.Cost.Heli, "helicopters are not")
eq(Rules.cost(Config, "", "Tank"), Config.War.Cost.Tank, "and on other days nothing is")
eq(Rules.back(Config, "Guns", "Artillery", 70), 35, "the guns are ready sooner")
for name in Config.Weather do
	local open = false
	for _, w in Config.Weather do open = open or table.find(w.Next, name) ~= nil end
	for _, event in Config.Events do open = open or event.Weather and table.find(event.Weather, name) ~= nil end
	ok(open, name .. " never comes")
end
-- ranks and medals, and that somebody counts what they need
eq(Rules.rank(Config.Ranks, 1), 1, "everybody starts as a recruit")
do -- every level up to the last item brings something, and everything is announced once
	local yes, every, empty = function() return true end, {}, 0
	for level = 2, 28 do
		local new = Rules.issued(Config, "Red", level - 1, level, yes, yes)
		empty = if #new == 0 then empty + 1 else 0
		ok(empty < 2, "nothing for two levels at " .. level)
		for _, name in new do ok(not every[name], name .. " twice") every[name] = true end
	end
	eq(#Rules.issued(Config, "Red", 28, 200, yes, yes), 0, "nothing after that")
	ok(every["Support with the " .. Config.Weapons.Lmg.Name] and every["Aiming laser"] and every.Shemagh and not every.Frost, "guns, parts and clothes of his own army")
	eq(#Rules.issued(Config, "Red", 1, 28, function() return false end, function() return false end), 5 + 21, "only what there is a model for")
end
for _, list in { Config.Orders.Quests, Config.Orders.Weekly, Config.Medals } :: { any } do
	for _, o in list do
		ok(o.Id ~= "LongShots" or o.Text:find("beyond " .. Config.LongShot .. " metres", 1, true), "what is asked is what counts")
	end
end
do -- the flash of a scope: only for the one it is pointed at
	local V = rbx.Vector3.new
	local aim = V(0, 0, -300)
	eq(Rules.glint(aim, V(4, 0, -300)), 1, "right in front of it")
	ok(Rules.glint(aim, V(21, 0, -300)) > 0.2 and Rules.glint(aim, V(21, 0, -300)) < 1, "weaker to the side")
	eq(Rules.glint(aim, V(40, 0, -300)), 0, "not 8 degrees off")
	eq(Rules.glint(aim, V(0, 0, 300)), 0, "nor behind him")
end
eq(Rules.rank(Config.Ranks, Config.Ranks[5].Level - 1), 4, "one level short")
eq(Rules.rank(Config.Ranks, 200), #Config.Ranks, "the highest rank")
eq(Rules.grade({ 5, 10, 20 }, 4) + Rules.grade({ 5, 10, 20 }, 5) * 10 + Rules.grade({ 5, 10, 20 }, 99) * 100, 310, "grades")
local counted = ""
for _, file in fs.readDir("src/server") do counted ..= fs.readFile("src/server/" .. file) end
local function isCounted(id: string, by: string) ok(counted:find('Progress%.%a+%([%w%.]+, "' .. id .. '"'), by .. " needs " .. id .. ", which nobody counts") end
for _, m in Config.Medals do isCounted(m.Id, m.Name) ok(#m.Goals == 3 and m.Goals[1] < m.Goals[2] and m.Goals[2] < m.Goals[3], m.Name .. " gets harder") end
for kind, list in Config.Orders do
	for _, o in list do isCounted(o.Stat or o.Id, kind) ok(o.Goal > 0 and o.Coins > 0 and #o.Text:format(o.Goal) > 5, kind .. " " .. o.Id) end
end

-- config: every finish that can be given exists, every gun is listed and has a sound
local function skinOk(id) ok(id == nil or Config.Skins[id], "unknown skin " .. tostring(id)) end
for _, r in Config.Daily do skinOk(r.Skin) end
for t = 1, 20 do skinOk(Config.Season.Free[t].Skin) skinOk(Config.Season.Gold[t].Skin) end
for _, prod in Config.Products do skinOk(prod.Skin) end
skinOk(Config.VipSkin)
for id in Config.Skins do ok(table.find(Config.SkinOrder, id), id .. " not in SkinOrder") end
for _, id in Config.PrimaryOrder do ok(Config.Fighters[id], id .. " has no fighter") end
for id, w in Config.Weapons do
	local carried = table.find(Config.SideOrder, id) ~= nil
	for _, v in Config.Vehicles do for _, m in v.Mounts do carried = carried or m.Gun == id end end
	for _, f in Config.Fighters do carried = carried or table.find(f.Guns, id) ~= nil end
	ok(carried, id .. " is carried by nobody")
	ok(Config.Sounds[w.Sound], id .. " sound")
end

-- battlefield: builds, fair for both sides, open where reinforcements arrive
for name, s in Config.Sounds do
	if s.Id == "" then
		print("no sound id yet:", name)
		s.Id = "rbxassetid://1" -- so that what plays it gets built and checked too
	end
end
local Land = load("src/shared/Land.luau", { require = function() return Config end, script = { Parent = {} } })
local World = load("src/server/WorldBuilder.luau", {
	game = { GetService = function() return { War = { Config = Config, Land = Land } } end },
	require = function(x) return x end,
})
local terrain = { Clear = function() end, SetMaterialColor = function() end, WriteVoxels = function() end, WriteVoxelChannels = function() end, FillBlock = function() end }
local map = World.build(rbx.Instance.new("Folder"), terrain, nil)
local dump, parts, solid, shadows, walls = {}, 0, {}, 0, {}
for _, q in map:GetDescendants() do
	if q:IsA("BasePart") then
		parts += 1
		shadows += if q.CastShadow then 1 else 0
		if q.CanCollide and q.Name ~= "Border" then
			table.insert(walls, { Part = q, At = q.CFrame.Position })
		end
		if q.Transparency < 1 then
			local s, c, cf = q.Size, q.Color, q.CFrame
			table.insert(solid, { cf.Position, s.Magnitude / 2 })
			table.insert(dump, { k = if q.ClassName == "TrussPart" then "box" elseif q.Shape == rbx.Enum.PartType.Cylinder then "cyl" elseif q.Shape == rbx.Enum.PartType.Wedge then "wedge" else "box", s = { s.X, s.Y, s.Z }, c = { cf:GetComponents() }, h = { c.R, c.G, c.B } })
		end
	end
end
ok(parts > 5000 and parts < 28500, "part budget: " .. parts)
for x = -600, 600, 60 do
	for z = -400, 400, 60 do
		ok(math.abs(World.height(x, z) - World.height(-x, -z)) < 3, `ground differs between sides at {x},{z}`)
	end
end
for i, s in Config.Sectors do
	for _, dir in { -1, 1 } do
		local back = Config.Sectors[i + dir] or { X = s.X + dir * 160, Z = s.Z }
		local d = rbx.Vector3.new(back.X - s.X, 0, back.Z - s.Z).Unit
		local open = 0
		for _ = 1, 40 do
			local along, across = 140 + math.random() * 45, (math.random() - 0.5) * 110
			local x, z = s.X + d.X * along - d.Z * across, s.Z + d.Z * along + d.X * across
			local clear = math.abs(World.height(x + 4, z) - World.height(x - 4, z)) < 5
			for _, q in solid do
				if (q[1].X - x) ^ 2 + (q[1].Z - z) ^ 2 < (q[2] + 2) ^ 2 then clear = false break end
			end
			open += if clear then 1 else 0
		end
		ok(open >= 8, `{s.Name}: only {open} of 40 arrival points are open on side {dir}`)
	end
end
-- the country around it: meets the hills and the airfields without a step, and no mesh is larger than one may be
do
	local f, Far = Config.Field, load("src/client/Far.luau", { require = function(m) return m end, game = { GetService = function() return { War = { Config = Config, Land = Land } } end } })
	for a = -600, 600, 40 do
		for _, p in { { 841, a }, { -841, a }, { a, 601 }, { a, -601 } } do
			if math.abs(p[1]) > 840 or math.abs(p[1] - Land.river(p[2])) > 150 then
				local step = math.abs(Land.far(p[1], p[2]) - Land.natural(p[1], p[2]))
				ok(step < 1, `a step of {step} at the edge of the valley, {p[1]}, {p[2]}`)
			end
		end
		if math.abs(a) < f.HalfX then
			ok(math.abs(Land.far(f.X + a, f.HalfZ + 1) - f.Y) < 0.1, "the airfield stands out of the country")
		end
	end
	ok(Land.far(Land.river(-700), -700) < World.water(), "the stream runs out of the valley")
	local xs, zs = Far.lines(Config.World.HalfX + Land.Edge, 5120, { -f.X - f.HalfX, -f.X + f.HalfX }), Far.lines(Config.World.HalfZ + Land.Edge, 3072, { f.HalfZ })
	for tile = -2, 2 do
		local c, r = 0, 0
		for _, x in xs do c += if math.abs(x - tile * 2048) < 1025 then 1 else 0 end
		for _, z in zs do r += if math.abs(z) < 1025 then 1 else 0 end
		ok(c * r < 60000 and (c - 1) * (r - 1) * 2 < 20000, `a mesh of {c} by {r} points`)
	end
	local low, where = math.huge, ""
	for i = 2, #xs do
		for k = 2, #zs do
			if math.max(math.abs(xs[i - 1]), math.abs(xs[i])) < 840 and math.max(math.abs(zs[k - 1]), math.abs(zs[k])) < 600 then
				local a, b = Far.height(xs[i - 1], zs[k - 1]), Far.height(xs[i], zs[k])
				for t = 0, 1, 0.25 do -- along the edge that both triangles share
					local x, z = xs[i - 1] + (xs[i] - xs[i - 1]) * t, zs[k - 1] + (zs[k] - zs[k - 1]) * t
					local over = World.height(x, z) - (a + (b - a) * t)
					if over < low then low, where = over, `{x // 1}, {z // 1}` end
				end
			end
		end
	end
	ok(low > 0.5, `the picture of the country comes up through the valley at {where}, by {-low}`)
	for i = 2, #xs do ok(xs[i] > xs[i - 1] + 1, "two lines of the mesh at the same place") end
	local paint = Far.paint(64, function() end)
	ok(buffer.len(paint) == 64 * 64 * 4, "the picture of the country")
end
-- headquarters: a place for everybody who works there, with room to stand, and everything somebody wrote
do
	local marks, half = {}, { 0, 0 }
	for _, s in map.Spots:GetChildren() do
		marks[s.Name] = marks[s.Name] or { {}, {} }
		table.insert(marks[s.Name][if s.CFrame.Position.X < 0 then 1 else 2], s)
	end
	for _, g in map:GetDescendants() do
		if g.Name == "Gate" then half[if g.CFrame.Position.X < 0 then 1 else 2] += 1 end
	end
	eq(half[1] .. " " .. half[2], "1 1", "gates that guards keep")
	for name, count in { Armoury = 2, Armourer = 2, Operator = 1, Command = 1, Bay = 1, Mechanic = 2, Load = 1, Range = 1, Guard = 3, Rest = 2, Paper = #Config.Papers + 1 } do -- the armoury of the airfield has its book too
		eq(#marks[name][1] .. " " .. #marks[name][2], count .. " " .. count, name .. " marks in each half")
	end
	local function inside(at, room): any
		for _, w in walls do
			if (w.At - at).Magnitude < 60 then
				local p, size = w.Part.CFrame:PointToObjectSpace(at), w.Part.Size / 2
				if math.abs(p.X) < size.X + room and math.abs(p.Y) < size.Y and math.abs(p.Z) < size.Z + room then return w.Part end
			end
		end
		return nil
	end
	for name, sits in { Armourer = false, Operator = true, Mechanic = false, Guard = false, Rest = true } do
		for side = 1, 2 do
			for _, s in marks[name][side] do
				for up = if sits then 0.5 else 1, if sits then 4 else 5.5, 0.5 do
					local wall = inside(s.CFrame.Position + v3(0, up, 0), 0.35)
					ok(wall == nil, `{name} stands in {wall and wall:GetFullName()}, {wall and wall.Size} at {wall and wall.CFrame.Position}, {up} up`)
				end
			end
		end
	end
	for side = 1, 2 do
		local d, sign = Config.Base.Depot, if side == 1 then 1 else -1
		local load = marks.Load[side][1].CFrame.Position
		local far = math.sqrt((load.X - (d.X + d.Lorry[1]) * sign) ^ 2 + (load.Z - d.Lorry[2] * sign) ^ 2)
		ok(far > Config.Haul.Near + 6, `a truck where it is parked is {far} from the supplies: it would load at once`)
		local bay = marks.Bay[side][1].CFrame
		for x = -Config.Inspect.Wide / 2, Config.Inspect.Wide / 2, 1 do
			for z = -Config.Inspect.Long / 2, Config.Inspect.Long / 2, 1 do
				local wall = inside(bay * v3(x, 3, z), 0)
				ok(wall == nil, `{wall and wall:GetFullName()} stands in the inspection box, at {x}, {z}`)
			end
		end
		local seen = {}
		for _, s in marks.Paper[side] do
			seen[s:GetAttribute("Id")] = true
			local wall = inside(s.CFrame.Position, 0)
			ok(wall == nil, `the paper {s:GetAttribute("Id")} lies in {wall and wall:GetFullName()}`)
		end
		for _, p in Config.Papers do ok(seen[p.Id], `{p.Id} is nowhere in half {side}`) end
	end
	-- the radar: one each, level ground under it, its panel where a soldier gets to, its antenna clear of everything
	local radars = {}
	for _, m in map:GetChildren() do
		if m.Name == "Radar" then radars[if m.PrimaryPart.CFrame.Position.X < 0 then 1 else 2] = m end
	end
	for side = 1, 2 do
		local m = radars[side]
		local hub, panel = m.PrimaryPart.CFrame.Position, m:FindFirstChild("Panel").CFrame
		local floor = World.height(hub.X, hub.Z)
		for a = 0, 6, 0.5 do
			ok(math.abs(World.height(hub.X + 11 * math.cos(a), hub.Z + 11 * math.sin(a)) - floor) < 0.6, "the ground under the radar is not level")
		end
		local stand = (panel * rbx.CFrame.new(0, 0, 4)).Position
		ok(inside(v3(stand.X, floor + 3.5, stand.Z), 0.6) == nil and panel.Position.Y - floor < 6.5, "nobody gets to the panel of the radar")
		local wide, low = 0, math.huge
		for _, p in m:FindFirstChild("Antenna"):GetChildren() do
			for x = -1, 1, 2 do for y = -1, 1, 2 do for z = -1, 1, 2 do
				local c = (p.CFrame * rbx.CFrame.new(p.Size.X / 2 * x, p.Size.Y / 2 * y, p.Size.Z / 2 * z)).Position
				wide, low = math.max(wide, ((c - hub) * v3(1, 0, 1)).Magnitude), math.min(low, c.Y)
			end end end
		end
		for _, w in walls do
			local half = w.Part.Size.Magnitude / 2
			if not w.Part:IsDescendantOf(m) and ((w.At - hub) * v3(1, 0, 1)).Magnitude < wide + half then
				ok(w.At.Y + w.Part.Size.Y / 2 < low or ((w.At - hub) * v3(1, 0, 1)).Magnitude > wide + half, `the antenna of the radar hits {w.Part:GetFullName()}`)
			end
		end
	end
	for _, p in Config.Papers do ok(#p.Text < 290 and not p.Text:find("\u{2014}"), p.Id .. " does not fit its sheet") end
end
-- the airfields: nothing stands where a wing comes past or where men arrive, and both have their guns
do
	local f, guns = Config.Field, { 0, 0 }
	for _, q in map:GetChildren() do
		if q.Name == "Flak" then
			guns[if q.CFrame.Position.X < 0 then 1 else 2] += 1
		end
	end
	ok(guns[1] == 3 and guns[2] == 3, `flak guns: {guns[1]} and {guns[2]}`)
	for i = 1, 5 do
		for _, team in { "Red", "Blue" } do
			local pit = map:FindFirstChild("Works" .. i .. team):FindFirstChild("Flak")
			if pit then
				local at = pit.CFrame.Position
				print(`flak of {team} at {Config.Sectors[i].Name}: {math.floor((at - v3(Config.Sectors[i].X, at.Y, Config.Sectors[i].Z)).Magnitude)} studs away`)
			else
				print(`no room for a flak gun of {team} at {Config.Sectors[i].Name}`)
			end
		end
	end
	local count = 0
	for _, w in walls do
		local side = if w.At.X < 0 then 1 else -1
		if math.abs(w.At.X) > 1000 then
			count += 1
			local at, size, cf = v3(w.At.X * side - f.X, w.At.Y - f.Y, w.At.Z * side), w.Part.Size / 2, w.Part.CFrame
			local r, top = math.sqrt((cf.XVector.X ^ 2 + cf.XVector.Z ^ 2) * size.X ^ 2 + (cf.YVector.X ^ 2 + cf.YVector.Z ^ 2) * size.Y ^ 2 + (cf.ZVector.X ^ 2 + cf.ZVector.Z ^ 2) * size.Z ^ 2), at.Y + math.abs(cf.XVector.Y) * size.X + math.abs(cf.YVector.Y) * size.Y + math.abs(cf.ZVector.Y) * size.Z
			if top > 0.5 then
				ok(math.abs(at.Z - f.Main) - r > 60, `{w.Part:GetFullName()} stands in the way of the transport plane's wing, at {at}`)
				ok(math.abs(at.Z - f.Side) - r > 20 or at.X > 440, `{w.Part:GetFullName()} stands in the way of the fighter, at {at}`)
				ok(math.abs(at.X - f.Deploy[1] - 15) - r > 17 or math.abs(at.Z - f.Deploy[2] - 8) - r > 10, `{w.Part:GetFullName()} stands where men arrive, at {at}`)
			end
			ok(math.abs(at.X) < f.HalfX and math.abs(at.Z) < f.HalfZ, `{w.Part:GetFullName()} lies outside the airfield, at {at}`)
		end
	end
	ok(count > 400 and count < 2000, `the airfields have {count} solid parts`)
end
local function crushed(q)
	local thing = if q.Parent == map then q else q.Parent
	return thing.Name:match("^Sandbag") or thing.Name:match("^Barrier") or thing.Name:match("^Fence") or thing.Name:match("^BurntCar") or thing.Name:match("^PowerPole") -- as in Tanks
end
-- command posts: one in every sector, inside the ring; defences for both armies in every sector
for i, s in Config.Sectors do
	local post = map:FindFirstChild("Post" .. i)
	ok(post and post:FindFirstChild("Radio") and post:FindFirstChild("Shelter"), s.Name .. " has no command post")
	local at = post.Radio.CFrame.Position
	local far = math.sqrt((at.X - s.X) ^ 2 + (at.Z - s.Z) ^ 2)
	ok(far < Config.Match.CaptureRadius, `the command post of {s.Name} is {far} away`)
	for _, team in { "Red", "Blue" } do
		local works = map:FindFirstChild("Works" .. i .. team)
		ok(works and #works:GetChildren() >= 6, `{s.Name}: too few defences for {team}, {works and #works:GetChildren()}`)
	end
end
-- the helicopter, flown over level ground: it comes up, goes where it is sent, stops there and sets itself down
do
	local function fly(seconds: number, from: Vector3, attributes: any, ask: (Vector3, number, number) -> any, each: ((Vector3, Vector3) -> ())?)
		local spec, now = Config.Heli, 100
		local real = {}
		local fake = { GetServerTimeNow = function() return now end }
		function fake.Raycast(_, at, way) return { Distance = at.Y, Position = v3(at.X, 0, at.Z) } end
		local Fly = load("src/shared/Fly.luau", { require = function() return Config end, script = { Parent = {} }, workspace = fake })
		local move, turn = { VectorVelocity = v3() }, { CFrame = rbx.CFrame.identity }
		real.Position, real.CFrame, real.AssemblyLinearVelocity = from, rbx.CFrame.new(from), v3()
		real.Parent = { GetAttribute = function(_, name) return if name == "Kind" then "Heli" else attributes[name] end }
		real.FindFirstChild = function(_, name) return if name == "Move" then move else turn end
		local state = { Lean = v3() }
		for _ = 1, seconds * 60 do
			now += 1 / 60
			Fly.step(real, state, ask(real.Position, state.Yaw or 0, now - 100, Fly), 1 / 60, nil)
			real.AssemblyLinearVelocity = move.VectorVelocity
			real.Position += move.VectorVelocity / 60
			real.CFrame = rbx.CFrame.new(real.Position) * turn.CFrame
			if each then each(real.Position, move.VectorVelocity, turn.CFrame) end
		end
		return real.Position, state
	end
	local spec, hot = Config.Heli, { Started = 0 }
	local stand = v3(0, spec.Ride, 0)
	local up = fly(Config.Air.Start - 0.5, stand, { Started = 100 }, function() return { Way = v3(), Up = 1, Yaw = 0 } end)
	ok(up.Y < spec.Ride + 0.5, "it can't leave before the rotor is up to speed")
	up = fly(6, stand, hot, function() return { Way = v3(), Up = 1, Yaw = 0 } end)
	ok(up.Y > 90, "six seconds up, got " .. up.Y)
	up = fly(40, stand, hot, function() return { Way = v3(), Up = 1, Yaw = 0 } end)
	ok(up.Y < spec.Air.Ceiling + 1, "no higher than the ceiling, got " .. up.Y)
	local out = fly(60, v3(0, 80, 0), hot, function() return { Way = v3(1, 0, 0), Up = 0, Yaw = 0 } end)
	ok(out.X < Config.World.HalfX and math.abs(out.Y - 80) < 3, `it stays over the valley and keeps its height, got {out}`)
	local goal, fast, touch, tilt, landed = v3(400, 0, 260), 0, 0, 0, nil
	local there = fly(40, stand, hot, function(at, yaw, t, Fly)
		return Fly.toward(spec, at, goal, 0, yaw)
	end, function(at, v, turn)
		fast = math.max(fast, v.Magnitude)
		tilt = math.max(tilt, math.deg(math.acos(turn.UpVector.Y)))
		if at.Y < spec.Ride + 1 and at.X > 300 then touch = math.max(touch, -v.Y) end
	end)
	ok((there - goal - stand).Magnitude < 4, `a bot lands where it wants to, got {there}`)
	ok(fast > spec.Speed * 0.8, "and gets up to speed on the way, got " .. fast)
	ok(touch < 5, "touches down softly, got " .. touch)
	ok(tilt > 8 and tilt < 32, "leans into it, got " .. tilt)
	local low = 0
	up = fly(20, v3(0, 90, 0), { Started = 0, Engine = 0 }, function() return { Way = v3(), Up = 1, Yaw = 0 } end, function(_, v) low = math.min(low, v.Y) end)
	ok(up.Y < spec.Ride + 1 and low > -Config.Air.Crash, `without engines it still comes down in one piece, at {low}`)
	local turned = 0
	fly(4, v3(0, 90, 0), { Started = 0, Tail = 0 }, function() return { Way = v3(), Up = 0, Yaw = 0 } end, function(_, _, turn) turned = math.max(turned, math.abs(math.atan2(-turn.LookVector.X, -turn.LookVector.Z))) end)
	ok(turned > 2.5, "without its tail rotor it spins")
end
for kind, spec in Config.Vehicles do -- they stand side by side
	for other, o in if spec.Fixed or spec.Wing then {} else Config.Vehicles do
		if o.Fixed or o.Wing then continue end
		local a, b = Config.Base.Depot[kind], Config.Base.Depot[other]
		ok(kind == other or math.abs(a[2] - b[2]) > 50 or math.abs(a[1] - b[1]) > (spec.Body.X + o.Body.X) / 2 + 4, `{kind} and {other} stand too close together`)
	end
end
-- a vehicle gets from the depot to the road without hitting anything, and so does everybody who deploys beside it
for _, side in { 1, -1 } do
	local d = Config.Base.Depot
	for kind, spec in Config.Vehicles do
		if spec.Fixed or spec.Wing then continue end
		local half = spec.Body.X / 2 + 1.3
		local x, z = (d.X + d[kind][1]) * side, d[kind][2] * side
		if spec.Air then -- its rotor turns free of everything, and the ground is level
			for _, w in walls do
				local y = World.height(x, z) + 9
				local near, size = w.Part.CFrame:PointToObjectSpace(v3(x, y, z)), w.Part.Size / 2
				local gap = v3(math.max(0, math.abs(near.X) - size.X), math.max(0, math.abs(near.Y) - size.Y - 7), math.max(0, math.abs(near.Z) - size.Z))
				ok(gap.Y > 0 or gap.Magnitude > 27, `{w.Part:GetFullName()} stands within reach of the {kind}'s rotor`)
			end
			local lo, hi = math.huge, -math.huge
			for dx = -5, 5, 5 do for dz = -24, 24, 8 do local h = World.height(x + dx, z + dz) lo, hi = math.min(lo, h), math.max(hi, h) end end
			ok(hi - lo < 1.2, `the {kind} stands on a slope, {hi - lo} from end to end`)
			continue
		end
		for _ = 1, 200 do
			local rx, rz = Rules.byRoad(Config.Road, x, z, 0, 0, 32)
			local to = v3(rx - x, 0, rz - z)
			if to.Magnitude < 33 and math.abs(z) > 0 and select(2, Rules.byRoad(Config.Road, x, z, x, z, 0)) - z < 2 and math.abs(select(2, Rules.byRoad(Config.Road, x, z, x, z, 0)) - z) < 2 then break end
			local y = World.height(x, z)
			for _, w in walls do
				local p = w.At
				if math.abs(p.X - x) < 70 and math.abs(p.Z - z) < 70 and not crushed(w.Part) then
					local near, size = w.Part.CFrame:PointToObjectSpace(v3(x, y + 3, z)), w.Part.Size / 2
					local gap = v3(math.max(0, math.abs(near.X) - size.X), math.max(0, math.abs(near.Y) - size.Y - 2), math.max(0, math.abs(near.Z) - size.Z))
					if gap.Magnitude < half then
						ok(false, `{kind} from the depot runs into {w.Part:GetFullName()} at {x // 1}, {z // 1}`)
					end
				end
			end
			x, z = x + to.Unit.X * 3, z + to.Unit.Z * 3
		end
		ok(math.abs(x) < 640, kind .. " leaves the depot")
	end
	local b, open = Config.Base, 0
	for k = 0, 15 do
		local x, z = (b.X + math.cos(k) * b.Radius * (k % 4 + 1) / 4) * side, (b.Z + math.sin(k) * b.Radius * (k % 4 + 1) / 4) * side
		local clear = true
		for _, q in solid do
			if (q[1].X - x) ^ 2 + (q[1].Z - z) ^ 2 < math.min(q[2] + 1.5, 6) ^ 2 then clear = false break end
		end
		open += if clear then 1 else 0
	end
	ok(open >= 10, `only {open} of 16 places at headquarters are open`)
end
-- the machine guns in the defence lines look out over them
local nests = 0
for i, s in Config.Sectors do
	for _, team in { "Red", "Blue" } do
		for _, spot in map["Works" .. i .. team]:GetChildren() do
			if spot.Name == "Nest" then
				nests += 1
				local blocked = 0
				for turn = -0.8, 0.8, 0.2 do
					local way = (spot.CFrame * rbx.CFrame.Angles(0, turn, 0)).LookVector
					local stopped = false
					for out = 3, 32, 0.5 do
						local p = spot.CFrame.Position + v3(0, 4.14, 0) + way * out
						stopped = stopped or World.height(p.X, p.Z) > p.Y
						for _, w in walls do
							if not stopped and (w.At - p).Magnitude < 40 then
								local near, size = w.Part.CFrame:PointToObjectSpace(p), w.Part.Size / 2
								stopped = math.abs(near.X) < size.X and math.abs(near.Y) < size.Y and math.abs(near.Z) < size.Z
							end
						end
					end
					blocked += if stopped then 1 else 0
				end
				if blocked > 0 then print(`{s.Name} {team}: a machine gun is blocked in {blocked} of 9 directions`) end
				ok(blocked <= 4, `{s.Name} {team}: that machine gun sees nothing`)
			end
		end
	end
end
ok(nests >= 12, "machine guns in the defences: " .. nests)
-- a helicopter finds room to land behind every sector
for i, s in Config.Sectors do
	for _, way in { -1, 1 } do
		local home = Config.Sectors[i + way] or { X = s.X + way * 160, Z = s.Z }
		local long = math.sqrt((home.X - s.X) ^ 2 + (home.Z - s.Z) ^ 2)
		local cx, cz = s.X + (home.X - s.X) / long * 160, s.Z + (home.Z - s.Z) / long * 160
		cx, cz = math.clamp(cx, -705, 705), math.clamp(cz, -465, 465)
		local spot = nil
		for ring = 0, 9 do
			local count = math.max(1, ring * 5)
			for k = 1, count do
				local x, z = cx + math.cos(k / count * math.pi * 2) * ring * 14, cz + math.sin(k / count * math.pi * 2) * ring * 14
				local y = World.height(x, z)
				local fits = math.abs(x) < 660 and math.abs(z) < 420
				for _, off in { { -12, 0 }, { 12, 0 }, { 0, -18 }, { 0, 18 } } do
					fits = fits and math.abs(World.height(x + off[1], z + off[2]) - y) < 2.5
				end
				if fits then
					for _, w in walls do
						local near, size = w.Part.CFrame:PointToObjectSpace(v3(x, y + 13, z)), w.Part.Size / 2
						local gap = v3(math.max(0, math.abs(near.X) - size.X), math.max(0, math.abs(near.Y) - size.Y - 10), math.max(0, math.abs(near.Z) - size.Z))
						if gap.Y == 0 and gap.Magnitude < 25 then fits = false break end
					end
				end
				if fits then spot = ring break end
			end
			if spot then break end
		end
		ok(spot, `nowhere to land behind {s.Name} on the {if way < 0 then "west" else "east"} side`)
		if spot and spot > 4 then print(`landing {spot * 14} studs off behind {s.Name}, {if way < 0 then "west" else "east"}`) end
	end
end
-- a bot tank keeps to the main road: it must pass every sector and have nothing in its way
for _, s in Config.Sectors do
	local x, z = Rules.byRoad(Config.Road, s.X, s.Z, s.X, s.Z, 0)
	ok((x - s.X) ^ 2 + (z - s.Z) ^ 2 < Config.Tank.BotStop ^ 2, s.Name .. " is too far from the road for a tank")
end
-- and a player may cross the trenches: the belly stays clear of the ground all the way over
for _, run in { { -450, -340, -40 }, { -340, -450, -40 }, { -440, -350, 100 }, { -180, -80, -120 }, { -80, -180, -120 } } do
	local x, stop, z = run[1], run[2], run[3]
	local way = math.sign(stop - x)
	local y, pitch, least = World.height(x, z) + Config.Tank.Ride, nil, 99
	while (stop - x) * way > 0 do
		local h = {}
		for i, p in Drive.Probes do h[i] = World.height(x - p * way, z) end
		local middle, slope = Drive.rest(h)
		y += math.clamp((middle + Config.Tank.Ride - y) * 7, -45, 22) / 60
		local want = math.clamp(math.atan(slope), -0.6, 0.6)
		pitch = pitch or want
		pitch += (want - pitch) * 12 / 60
		x += way * 22 / 60
		for f = -11, 11 do
			local belly = y - 1.8 + math.tan(pitch) * f
			least = math.min(least, belly - World.height(x + f * way, z))
		end
	end
	ok(least > -0.6, `the tank digs {least} into the ground crossing at z {z}, way {way}`)
end
local blocked = {}
for i = 2, #Config.Road do
	local a, b = Config.Road[i - 1], Config.Road[i]
	local a3, b3 = v3(a[1], 0, a[2]), v3(b[1], 0, b[2])
	for t = 0, 1, 4 / (b3 - a3).Magnitude do
		local p = a3:Lerp(b3, t)
		local y = if p.Magnitude < 23 then World.height(-40, 6) else World.height(p.X, p.Z) -- on the bridge, not in the stream
		for _, w in walls do
			local q = w.Part
			if (w.At - p).Magnitude < 120 and not crushed(q) then
				local size = q.Size / 2
				local near = q.CFrame:PointToObjectSpace(v3(p.X, y + 3, p.Z))
				local gap = v3(math.max(0, math.abs(near.X) - size.X), math.max(0, math.abs(near.Y) - size.Y), math.max(0, math.abs(near.Z) - size.Z))
				local top = q.CFrame.Position.Y + size.Y
				if top > y + 0.7 and gap.Magnitude < 2.9 or (gap * v3(1, 0, 1)).Magnitude < 6 and gap.Magnitude < 6 and top > y + 2 then
					blocked[q:GetFullName() .. " " .. tostring(q.CFrame.Position)] = tostring(q.Size)
				end
			end
		end
	end
end
for what, size in blocked do print("on the road:", what, size) end
ok(next(blocked) == nil, "the main road is blocked")
if process.args[1] then
	local grid = {}
	for z = -600, 600, 4 do
		for x = -840, 840, 4 do table.insert(grid, math.round(World.height(x, z) * 10) / 10) end
	end
	fs.writeFile(process.args[1], serde.encode("json", { parts = dump, grid = grid, water = World.water() }))
end
print("ok", n, "checks,", parts, "parts on the battlefield,", shadows, "cast shadows")
