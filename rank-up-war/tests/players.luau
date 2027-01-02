--!strict
-- Two real players on one server: do they choose an army, take a sector, blow up a command post, see each other,
-- fight, save each other, share a truck, and does cheating fail? Not part of the game. Put this file in a TEST COPY of the place twice, as a Script in
-- ServerScriptService and as a LocalScript in StarterPlayerScripts. Then, from a plugin or Studio's MCP server:
--   print(game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, {}))
-- This opens THREE more Studio windows (a server and two players; when one leaves, another joins), so four in all.
-- It takes about seven minutes and prints PLAYERS lines on the server; the last one says how many checks failed.
local LogService = game:GetService("LogService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StudioTestService = game:GetService("StudioTestService" :: any) :: any

local Config = require(ReplicatedStorage:WaitForChild("War"):WaitForChild("Config")) :: any
local V = Vector3.new

local errors: { string } = {}
LogService.MessageOut:Connect(function(text, kind)
	if kind == Enum.MessageType.MessageError then
		table.insert(errors, text)
	end
end)

----------------------------------------------------------------------------------------------------
-- Each player's machine: does what the server part tells it, and answers.
----------------------------------------------------------------------------------------------------
if RunService:IsClient() then
	local me = Players.LocalPlayer
	local line = ReplicatedStorage:WaitForChild("PlayersTest") :: RemoteEvent
	local net = ReplicatedStorage:WaitForChild("WarNet")
	local combat, action = net:WaitForChild("Combat") :: RemoteEvent, net:WaitForChild("Action") :: RemoteEvent
	local field = workspace:WaitForChild("Soldiers")
	local shot = 500000 -- far from the ids the gun uses

	local function root(): BasePart
		return ((me.Character :: Model):FindFirstChild("HumanoidRootPart")) :: BasePart
	end
	local told: any = {}
	function told.deploy(where: number?)
		combat:FireServer("Deploy", where or 0)
	end
	function told.enlist(team: string)
		combat:FireServer("Enlist", team)
	end
	function told.battle(name: string): any -- what this player's screen knows about the war
		return ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Battle"):GetAttribute(name)
	end
	function told.pose(kind: string, lean: number)
		combat:FireServer("Pose", kind, lean)
	end
	function told.look(name: string): any -- what this player sees of another soldier
		local m = field:FindFirstChild(name)
		local h, r = m and m:FindFirstChildOfClass("Humanoid"), m and m:FindFirstChild("HumanoidRootPart") :: BasePart?
		return if m and h and r then { At = r.Position, Team = m:GetAttribute("Team"), Pose = m:GetAttribute("Pose"), Health = h.Health, Gun = m:FindFirstChild("Gun") ~= nil } else nil
	end
	-- `how`: "fair", or "claim" for a hit without a round
	function told.shoot(name: string, times: number, gap: number, how: string)
		local m = field:FindFirstChild(name) :: Model
		local w = Config.Weapons[(me.Character :: Model):GetAttribute("Weapon") :: string]
		for _ = 1, times do
			local part = m:FindFirstChild("UpperTorso") :: BasePart
			local from = ((me.Character :: Model):FindFirstChild("Head") :: BasePart).Position
			local to = part.Position - from
			shot += 1
			local id = shot
			local dirs = {}
			for i = 1, w.Pellets do
				dirs[i] = to.Unit
			end
			if how == "fair" then
				combat:FireServer("Fire", id, from, dirs)
			end
			task.delay(to.Magnitude / w.Velocity, function()
				combat:FireServer("Hit", id, 1, { Part = part, At = part.Position })
			end)
			if gap > 0 then
				task.wait(gap)
			end
		end
		task.wait(0.5)
	end
	-- A prompt is only offered for something on the screen, so look at it, as a player would.
	function told.hold(prompt: ProximityPrompt): string
		local shown, triggered = 0, false
		local one = prompt.PromptShown:Connect(function()
			shown += 1
		end)
		local two = prompt.Triggered:Connect(function()
			triggered = true
		end)
		RunService:BindToRenderStep("PlayersTest", Enum.RenderPriority.Last.Value, function()
			local cam, at = workspace.CurrentCamera, prompt.Parent :: any
			if at then
				cam.CFrame = CFrame.lookAt(cam.CFrame.Position, if at:IsA("Attachment") then at.WorldPosition else at.Position)
			end
		end)
		task.wait(0.6)
		prompt:InputHoldBegin()
		task.wait(prompt.HoldDuration + 0.6)
		prompt:InputHoldEnd()
		task.wait(0.2)
		RunService:UnbindFromRenderStep("PlayersTest")
		one:Disconnect()
		two:Disconnect()
		return `shown {shown} times, enabled {prompt.Enabled}, triggered {triggered}`
	end
	function told.jump(by: Vector3)
		root().CFrame += by
	end
	function told.glide(by: Vector3, up: number, seconds: number) -- faster than anyone runs, or through the air
		local ends = os.clock() + seconds
		root().CFrame += V(0, up, 0)
		while os.clock() < ends do
			local dt = RunService.Heartbeat:Wait()
			local r = root()
			r.CFrame += by * dt
			r.AssemblyLinearVelocity = Vector3.zero
		end
	end
	function told.junk() -- every request there is, with everything that should not be in it
		local bad: { any } = { false, 0 / 0, math.huge, -1, 1e9, "Red", V(0 / 0, 0, 0), {}, { Part = workspace, At = 3 }, { 1, 2, "x" }, workspace, CFrame.identity }
		for _, name in { "Deploy", "Enlist", "Squad", "Call", "Goal", "Medic", "GiveUp", "Fire", "Hit", "Reload", "Swap", "Frag", "Bandage", "Pose", "Look", "Rail", "Gadget", "Detonate", "Recall", "TankAim", "TankFire", "TankShot", "TankHit", "TankLeave", "TankRound", "TankSeat", "TankHatch", "TankSmoke", "TankFix", "__index", "" } do
			for i = 1, #bad do
				combat:FireServer(name, bad[i], bad[(i + 3) % #bad + 1], bad[(i + 7) % #bad + 1])
				task.wait(0.03)
			end
		end
		for _, name in { "Buy", "Equip", "Primary", "Setup", "Look", "Daily", "Gift", "Order", "Season", "Robux", "" } do
			for _, b in bad do
				action:FireServer(name, b)
				task.wait(0.25)
			end
		end
	end
	function told.errors(): any
		return errors
	end
	function told.leave()
		StudioTestService:LeaveTest()
	end
	line.OnClientEvent:Connect(function(id: number, name: string, ...: any)
		local fine, answer = pcall(told[name], ...)
		line:FireServer(id, fine, answer)
	end)
	line:FireServer(0)
	return
end

----------------------------------------------------------------------------------------------------
-- The server: sets the scene, asks, and checks.
----------------------------------------------------------------------------------------------------
local War = game:GetService("ServerScriptService"):WaitForChild("War")
local Combat = require(War:WaitForChild("Combat") :: any) :: any
local Soldiers = require(War:WaitForChild("Soldiers") :: any) :: any
local Rules = require((ReplicatedStorage :: any).War:WaitForChild("Rules") :: any) :: any
local Net = require(War:WaitForChild("Net") :: any) :: any
Config.Match.TeamSize = 0 -- no bots until the end
local mayJoin = Rules.mayJoin
Rules.mayJoin = function(mine: number, theirs: number): boolean -- but room for players
	return mayJoin(mine, theirs, 12)
end
Config.Truck.BotAfter, Config.Tank.BotAfter = 1e9, 1e9

local line = Instance.new("RemoteEvent")
line.Name = "PlayersTest"
line.Parent = ReplicatedStorage

local answers: { [number]: { any } } = {}
local here: { [Player]: boolean } = {}
local asked = 0
line.OnServerEvent:Connect(function(player: Player, id: any, fine: any, answer: any)
	if id == 0 then
		here[player] = true
	else
		answers[id] = { fine, answer }
	end
end)
local function send(player: Player, name: string, ...: any): number
	asked += 1
	line:FireClient(player, asked, name, ...)
	return asked
end
local function ask(player: Player, name: string, ...: any): any
	local id, ends = send(player, name, ...), os.clock() + 60
	while not answers[id] and os.clock() < ends do
		task.wait(0.05)
	end
	local a = answers[id]
	if not a or not a[1] then
		error(`{player.Name} could not {name}: {a and a[2] or "no answer"}`)
	end
	return a[2]
end
local function wait(what: string, seconds: number, test: () -> any): any
	local ends = os.clock() + seconds
	while os.clock() < ends do
		local got = test()
		if got then
			return got
		end
		task.wait(0.1)
	end
	error("waited in vain for " .. what)
end

local passed, failed = 0, 0
local function check(what: string, good: any, detail: any?)
	if good then
		passed += 1
	else
		failed += 1
	end
	print("PLAYERS", if good then "ok  " else "FAIL", what, if detail ~= nil then tostring(detail) else "")
end
local function part(title: string, fn: () -> ())
	print("PLAYERS ----", title)
	local fine, err = pcall(fn)
	if not fine then
		check(title .. " ran to its end", false, err)
	end
end

local function unitOf(player: Player): any
	return Soldiers.forPlayer(player)
end
local function alive(player: Player): any
	local u = unitOf(player)
	return if u and u.Alive then u else nil
end
local function field(player: Player): any -- on the field, one way or another
	if not alive(player) then
		wait(player.Name .. " in the field", 40, function()
			if not alive(player) then
				ask(player, "deploy")
				task.wait(1)
			end
			return alive(player)
		end)
		task.wait(1)
	end
	local u = alive(player)
	u.SafeUntil = 0
	return u
end
-- The game puts back whoever covers ground too fast, but not a man in a vehicle, so for a moment he is in one.
local function move(player: Player, at: CFrame)
	local u = field(player)
	player:RequestStreamAroundAsync(at.Position, 5)
	u.Riding = workspace.Terrain
	task.wait(1.2)
	u.Model:PivotTo(at)
	u.Riding = nil
	task.wait(1)
end
-- Two places on open ground that see each other.
local function open(apart: number): (CFrame, CFrame)
	for _ = 1, 400 do
		local x, z = math.random(-600, 600), math.random(-380, 380)
		local a = workspace:Raycast(V(x, 220, z), V(0, -400, 0), Combat.Cover)
		local b = workspace:Raycast(V(x + apart, 220, z), V(0, -400, 0), Combat.Cover)
		if a and b and a.Instance == workspace.Terrain and b.Instance == workspace.Terrain and math.abs(a.Position.Y - b.Position.Y) < 2 and a.Normal.Y > 0.95 and b.Normal.Y > 0.95 then
			local p, q = a.Position + V(0, 4, 0), b.Position + V(0, 4, 0)
			if Combat.clear(p, q) and Combat.clear(p - V(0, 2.5, 0), q - V(0, 2.5, 0)) then
				return CFrame.lookAt(p, V(q.X, p.Y, q.Z)), CFrame.lookAt(q, V(p.X, q.Y, p.Z))
			end
		end
	end
	error("no open ground")
end

task.spawn(function()
	local function ready(except: Player?): { Player }
		local list = {}
		for p in here do
			if p.Parent and p ~= except and p:GetAttribute("Side") then
				table.insert(list, p)
			end
		end
		return list
	end
	wait("two players", 60, function()
		return #ready() >= 2
	end)
	wait("the battle", 60, function()
		return Combat.Live
	end)
	for _, u in table.clone(Soldiers.Units) do
		if not u.Player then
			Soldiers.remove(u)
		end
	end
	local two = ready()
	local a, b = two[1], two[2]
	local battle, map = Net.Battle, workspace:WaitForChild("Map")
	local function fall(player: Player, where: number) -- dies, and comes back where they asked to
		Combat.hurt(field(player), 1000, nil, "Frag", false, 0, V(0, 0, 0))
		wait(player.Name .. " to come back", 60, function()
			ask(player, "deploy", where)
			task.wait(1)
			return alive(player)
		end)
		task.wait(1)
		alive(player).SafeUntil = 0
	end
	local function from(player: Player, i: number): number
		local s = Config.Sectors[i]
		return ((alive(player).Root.Position - V(s.X, 0, s.Z)) * V(1, 0, 1)).Magnitude
	end

	part("choosing an army", function()
		check("nobody is in one yet", a:GetAttribute("Side") == "" and b:GetAttribute("Side") == "", a:GetAttribute("Side"))
		ask(a, "deploy")
		task.wait(1)
		check("nobody deploys without one", unitOf(a) == nil)
		ask(a, "enlist", "Red")
		ask(b, "enlist", "Blue")
		task.wait(0.5)
		check("each gets the one they chose", a:GetAttribute("Side") == "Red" and b:GetAttribute("Side") == "Blue", a:GetAttribute("Side"))
		ask(a, "enlist", "Blue")
		task.wait(0.5)
		check("no changing sides straight away", a:GetAttribute("Side") == "Red")
		check("both are counted", battle:GetAttribute("PlayersRed") == 1 and battle:GetAttribute("PlayersBlue") == 1)
		ask(a, "deploy", -2)
		wait("a soldier at headquarters", 20, function()
			return alive(a)
		end)
		local base = Config.Base
		local off = ((alive(a).Root.Position - V(base.X, 0, base.Z)) * V(1, 0, 1)).Magnitude
		check("deploying at headquarters", off < base.Radius + 6, off)
	end)

	part("taking a sector, and its command post", function()
		local war = Config.War
		local slow, dug = war.CaptureTime, war.DugIn
		war.CaptureTime, war.DugIn = 4, 5
		local s = Config.Sectors[3]
		move(b, (open(4)))
		if from(b, 3) < 150 then
			fall(b, -2)
		end
		move(a, CFrame.new(s.X - 14, battle:GetAttribute("Y3") + 8, s.Z + 14))
		wait("the sector", 60, function()
			return battle:GetAttribute("Owner3") == "Red"
		end)
		war.CaptureTime = slow
		task.wait(0.5)
		check("one soldier alone in it takes it, and the front moves on", battle:GetAttribute("Active") == 4, battle:GetAttribute("Active"))
		check("the other player sees that", ask(b, "battle", "Owner3") == "Red" and ask(b, "battle", "Active") == 4)
		wait("the defences", 15, function()
			return map:FindFirstChild("Works3Red")
		end)
		check("the army that holds it digs in", map:FindFirstChild("Works3Blue") == nil)
		war.DugIn = dug

		local radio = (map :: any).Post3.Radio
		local beside = radio.CFrame + V(-4, 3, 0)
		move(a, CFrame.new(s.X - 200, battle:GetAttribute("Y3") + 30, s.Z)) -- out of the way
		move(b, beside)
		local stock = battle:GetAttribute("StockRed")
		local how = ask(b, "hold", radio.Blow)
		move(b, beside + V(90, 10, -60))
		task.wait(Config.Post.Fuse)
		check("the enemy blows up the command post", battle:GetAttribute("Post3") == false, how)
		check("supplies burn with it", battle:GetAttribute("StockRed") < stock, stock - battle:GetAttribute("StockRed"))
		fall(b, -2)
		fall(a, 3)
		check("nobody deploys there now", from(a, 3) > Config.Match.CaptureRadius, from(a, 3))
		move(a, beside)
		how = ask(a, "hold", radio.Repair)
		task.wait(0.5)
		check("the owner repairs it", battle:GetAttribute("Post3") == true, how)
		fall(a, 3)
		check("and deploys there again", from(a, 3) <= Config.Match.CaptureRadius, from(a, 3))
	end)

	part("seeing each other", function()
		check(a.Name .. " deploys", field(a) ~= nil)
		check(b.Name .. " deploys", field(b) ~= nil)
		local p, q = open(24)
		move(a, p)
		move(b, q)
		ask(b, "pose", "Crouch", 0)
		task.wait(1)
		local seen = ask(a, "look", b.Name)
		check("the other stands where the server has them", seen and (seen.At - unitOf(b).Root.Position).Magnitude < 2, seen and seen.At - unitOf(b).Root.Position)
		check("crouched, armed, in the right army", seen and seen.Pose == "Crouch" and seen.Gun and seen.Team == unitOf(b).Team, seen and seen.Pose)
		ask(b, "pose", "Stand", 0)
	end)

	part("shooting", function()
		local p, q = open(24)
		move(a, p)
		move(b, q)
		local target = field(b)
		local before = target.Humanoid.Health
		ask(a, "shoot", b.Name, 1, 0.2, "fair")
		check("a round that hits hurts", target.Humanoid.Health < before, before - target.Humanoid.Health)
		check("and the one who shot sees it", math.abs(ask(a, "look", b.Name).Health - target.Humanoid.Health) < 1)

		before = target.Humanoid.Health
		ask(a, "shoot", b.Name, 5, 0.1, "claim")
		check("a hit without a round does nothing", target.Humanoid.Health == before)

		local wall = Instance.new("Part")
		wall.Anchored, wall.Size, wall.CFrame = true, V(12, 14, 1), p:Lerp(q, 0.5) * CFrame.new(0, 2, 0)
		wall.Parent = workspace
		ask(a, "shoot", b.Name, 2, 0.2, "fair")
		check("nobody shoots through a wall", target.Humanoid.Health == before)
		wall:Destroy()

		local shooter = field(a)
		local slot = shooter.Slots[shooter.Slot]
		slot.Mag = Config.Weapons[slot.Id].Mag
		local had = slot.Mag
		target.SafeUntil = os.clock() + 60 -- this one is about the rate of fire alone
		ask(a, "shoot", b.Name, 40, 0, "fair")
		check("forty rounds at once: only a handful leave the gun", had - slot.Mag <= 5, had - slot.Mag)
		target.SafeUntil = 0

		wait("the kill", 30, function()
			slot.Mag = math.max(slot.Mag, 1)
			if target.Alive then
				ask(a, "shoot", b.Name, 1, 0.3, "fair")
			end
			return not target.Alive
		end)
		check("they fall, and the kill counts", shooter.Stats.Kills >= 1, shooter.Stats.Kills)
		task.wait(1)
		check("the shooter sees them down", ask(a, "look", b.Name).Health <= 0)
	end)

	part("cheating", function()
		local p = open(24)
		move(a, p)
		local r = field(a).Root
		local at = r.Position
		ask(a, "jump", V(0, 6, if at.Z > 0 then -300 else 300)) -- not off the map: there a body is gone before anyone can put it back
		task.wait(5.5)
		check("jumping 300 studs away: put back", (r.Position - at).Magnitude < 60, (r.Position - at).Magnitude)

		move(a, p)
		at = r.Position
		send(a, "glide", V(0, 0, 0), 60, 7)
		task.wait(1)
		local lowest = math.huge
		for _ = 1, 60 do
			task.wait(0.1)
			lowest = math.min(lowest, r.Position.Y - at.Y)
		end
		check("hanging in the air: put back", lowest < 15, lowest)

		task.wait(3)
		move(a, p)
		at = r.Position
		ask(a, "glide", V(-70, 0, 0), 0, 6)
		check("running at 70 studs a second for 6 s: put back", (r.Position - at).Magnitude < 260, (r.Position - at).Magnitude)

		field(a)
		local count, live = #errors, Combat.Live
		ask(a, "junk")
		check("nonsense in every request: no error on the server", #errors == count, errors[count + 1])
		check("and the battle goes on", Combat.Live == live)

		local lost = field(a)
		-- the ground goes away under them; a body that is just put down there is back a moment later
		workspace.Terrain:FillBlock(CFrame.new(lost.Root.Position - V(0, 108, 0)), V(24, 220, 24), Enum.Material.Air)
		wait("whoever falls out of the world to count as fallen", 6, function()
			return not lost.Alive
		end)
		check("they can deploy again", field(a) ~= lost and field(a).Root.Position.Y > -60)
	end)

	-- one leaves, and the next to join gets the same army as the one who stays
	local c: Player = b
	part("leaving and joining a battle that is going on", function()
		send(b, "leave")
		wait("the first to leave", 30, function()
			return b.Parent == nil
		end)
		task.wait(1)
		check("their soldier is gone", (workspace :: any).Soldiers:FindFirstChild(b.Name) == nil)
		StudioTestService:AddPlayers(1)
		c = wait("someone new", 60, function()
			return ready(a)[1]
		end)
		ask(c, "enlist", a:GetAttribute("Side"))
		wait("their army", 10, function()
			return c:GetAttribute("Side") == a:GetAttribute("Side")
		end)
		check("they deploy", field(c) ~= nil)
		task.wait(3)
		check("they see who was there before", ask(c, "look", a.Name) ~= nil)
		check("and are seen", ask(a, "look", c.Name) ~= nil)
	end)

	part("going down and getting up", function()
		local p = open(24)
		move(a, p)
		move(c, p * CFrame.new(0, 0, -4))
		local old = field(c)
		local before = old.Humanoid.Health
		ask(a, "shoot", c.Name, 2, 0.2, "fair")
		check("your own army can't hurt you", old.Humanoid.Health == before)
		Combat.hurt(old, 1000, nil, "Frag", false, 0, V(0, 0, 0))
		check("they fall", not old.Alive)
		task.wait(1.5)
		local torso = old.Model:FindFirstChild("UpperTorso")
		local prompt = torso and torso:FindFirstChild("Revive")
		check("a teammate can pick them up", prompt ~= nil)
		check("and stands close enough", (torso.Position - unitOf(a).Root.Position).Magnitude < Config.Revive.Reach, (torso.Position - unitOf(a).Root.Position).Magnitude)
		local how = ask(a, "hold", prompt)
		task.wait(1)
		local new = alive(c)
		check("they are back on their feet, wounded", new and new ~= old and new.Humanoid.Health <= Config.Revive.Health + 1, if new then new.Humanoid.Health else how)
		check("the one who helped sees that too", ask(a, "look", c.Name).Health > 0)
	end)

	part("one truck, two players", function()
		local truck = wait("the truck", 40, function()
			for _, m in (workspace :: any).Vehicles:GetChildren() do
				if m:GetAttribute("Kind") == "Truck" and m:GetAttribute("Side") == a:GetAttribute("Side") then
					return m
				end
			end
			return nil
		end)
		local prompts: { [string]: ProximityPrompt } = {}
		for _, d in truck:GetDescendants() do
			if d:IsA("ProximityPrompt") then
				prompts[d.ActionText] = d
			end
		end
		for player, name in { [c] = "Drive", [a] = "Man the gun" } do
			local at = prompts[name].Parent :: any
			local spot = if at:IsA("Attachment") then at.WorldPosition else at.Position
			local out = (spot - truck:GetPivot().Position) * V(1, 0, 1)
			move(player, CFrame.new(spot + (if out.Magnitude > 0.1 then out.Unit * 3 else V(5, 0, 0)) + V(0, 2, 0)))
			local how = ask(player, "hold", prompts[name])
			task.wait(1)
			check(player.Name .. ": " .. name, unitOf(player).Riding == truck and unitOf(player).Humanoid.Sit, how)
		end
		local seen = ask(a, "look", c.Name)
		check("the gunner sees the driver in it", seen and (seen.At - truck:GetPivot().Position).Magnitude < 12)
		check("the driver's machine moves it", (truck.PrimaryPart :: BasePart):GetNetworkOwner() == c)
		check("a taken seat can't be taken", not prompts.Drive.Enabled and not prompts["Man the gun"].Enabled)

		send(c, "leave") -- in the middle of the ride
		wait("the driver gone", 30, function()
			return c.Parent == nil
		end)
		task.wait(2)
		check("the driver leaves the game: their seat is free again", prompts.Drive.Enabled)
		check("and the gunner still sits there", unitOf(a).Riding == truck)
	end)

	part("two full armies for a minute", function()
		Config.Match.TeamSize = 12
		for i in Config.Sectors do
			battle:GetAttributeChangedSignal("Post" .. i):Connect(function()
				print("PLAYERS note bots:", if battle:GetAttribute("Post" .. i) then "repaired" else "blew up", "the command post in sector", i)
			end)
		end
		task.wait(30)
		local frames, worst, began = 0, 0, os.clock()
		while os.clock() - began < 60 do
			worst = math.max(worst, RunService.Heartbeat:Wait())
			frames += 1
		end
		local units = 0
		for _ in Soldiers.Units do
			units += 1
		end
		check("the server keeps 55 frames a second or more", frames / 60 > 55, `{math.floor(frames / 60)} a second, the slowest {math.floor(worst * 1000)} ms, {units} soldiers`)
	end)

	for _, p in Players:GetPlayers() do
		local fine, theirs = pcall(ask, p, "errors")
		check(p.Name .. " had no errors", fine and #theirs == 0, if fine then theirs[1] else theirs)
	end
	check("the server had no errors", #errors == 0, errors[1])
	local result = `{passed} checks passed, {failed} failed`
	print("PLAYERS done:", result)
	StudioTestService:EndTest(result)
end)
