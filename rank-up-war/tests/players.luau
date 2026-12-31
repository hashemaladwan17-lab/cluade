--!strict
-- Several real players on one server: do they see each other, fight, save each other, share a truck, and does
-- cheating fail? Not part of the game. Put this file in a TEST COPY of the place twice, as a Script in
-- ServerScriptService and as a LocalScript in StarterPlayerScripts. Then, from a plugin or Studio's MCP server:
--   print(game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(3, {}))
-- This opens FOUR more Studio windows, so never run it while someone is using the PC.
-- It takes about three minutes and prints PLAYERS lines on the server; the last one says how many checks failed.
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
	function told.deploy()
		combat:FireServer("Deploy", 0)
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
	function told.hold(prompt: ProximityPrompt)
		prompt:InputHoldBegin()
		task.wait(prompt.HoldDuration + 0.4)
		prompt:InputHoldEnd()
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
		for _, name in { "Deploy", "Squad", "Mark", "Medic", "GiveUp", "Fire", "Hit", "Reload", "Swap", "Frag", "Bandage", "Pose", "Look", "Gadget", "Detonate", "Recall", "TankAim", "TankFire", "TankShot", "TankHit", "TankLeave", "__index", "" } do
			for i = 1, #bad do
				combat:FireServer(name, bad[i], bad[(i + 3) % #bad + 1], bad[(i + 7) % #bad + 1])
				task.wait(0.03)
			end
		end
		for _, name in { "Buy", "Equip", "Primary", "Setup", "Daily", "Gift", "Quest", "Season", "Robux", "" } do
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
Config.Match.TeamSize = 0 -- no bots until the end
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
	wait("three players", 60, function()
		return #Players:GetPlayers() >= 3 and here[Players:GetPlayers()[1]] and here[Players:GetPlayers()[2]] and here[Players:GetPlayers()[3]]
	end)
	wait("the battle", 60, function()
		return Combat.Live
	end)
	for _, u in table.clone(Soldiers.Units) do
		if not u.Player then
			Soldiers.remove(u)
		end
	end

	-- one alone, and two of the other army
	local sides: { [string]: { Player } } = { Red = {}, Blue = {} }
	for _, p in Players:GetPlayers() do
		table.insert(sides[wait("an army for " .. p.Name, 20, function()
			return p:GetAttribute("Side")
		end)], p)
	end
	check("the armies are as even as three players can be", #sides.Red > 0 and #sides.Blue > 0, #sides.Red .. " and " .. #sides.Blue)
	local pair = if #sides.Red == 2 then sides.Red else sides.Blue
	local alone = (if #sides.Red == 2 then sides.Blue else sides.Red)[1]
	local a, b = pair[1], pair[2]

	part("seeing each other", function()
		for _, p in { alone, a, b } do
			check(p.Name .. " deploys", field(p) ~= nil)
		end
		local p, q = open(24)
		move(alone, p)
		move(a, q)
		move(b, q * CFrame.new(5, 0, 0))
		ask(a, "pose", "Crouch", 0)
		task.wait(1)
		for _, who in { alone, b } do
			local seen = ask(who, "look", a.Name)
			check(who.Name .. " sees " .. a.Name .. " where the server has them", seen and (seen.At - unitOf(a).Root.Position).Magnitude < 2, seen and seen.At - unitOf(a).Root.Position)
			check(who.Name .. " sees them crouch, armed, in the right army", seen and seen.Pose == "Crouch" and seen.Gun and seen.Team == unitOf(a).Team, seen and seen.Pose)
		end
		ask(a, "pose", "Stand", 0)
	end)

	part("shooting", function()
		local p, q = open(24)
		move(alone, p)
		move(a, q)
		move(b, q * CFrame.new(6, 0, 0))
		local target = field(a)
		local before = target.Humanoid.Health
		ask(alone, "shoot", a.Name, 1, 0.2, "fair")
		check("a round that hits hurts", target.Humanoid.Health < before, before - target.Humanoid.Health)
		check("and the one who shot sees it", math.abs(ask(alone, "look", a.Name).Health - target.Humanoid.Health) < 1)

		before = target.Humanoid.Health
		ask(alone, "shoot", a.Name, 5, 0.1, "claim")
		check("a hit without a round does nothing", target.Humanoid.Health == before)
		ask(b, "shoot", a.Name, 2, 0.2, "fair")
		check("your own army can't hurt you", target.Humanoid.Health == before)

		local wall = Instance.new("Part")
		wall.Anchored, wall.Size, wall.CFrame = true, V(12, 14, 1), p:Lerp(q, 0.5) * CFrame.new(0, 2, 0)
		wall.Parent = workspace
		ask(alone, "shoot", a.Name, 2, 0.2, "fair")
		check("nobody shoots through a wall", target.Humanoid.Health == before)
		wall:Destroy()

		local shooter = field(alone)
		local slot = shooter.Slots[shooter.Slot]
		slot.Mag = Config.Weapons[slot.Id].Mag
		local had = slot.Mag
		target.SafeUntil = os.clock() + 60 -- this one is about the rate of fire alone
		ask(alone, "shoot", a.Name, 40, 0, "fair")
		check("forty rounds at once: only a handful leave the gun", had - slot.Mag <= 5, had - slot.Mag)
		target.SafeUntil = 0
	end)

	part("going down and getting up", function()
		local p, q = open(24)
		move(alone, p)
		move(a, q)
		move(b, q * CFrame.new(4, 0, 0))
		local old = field(a)
		wait("the kill", 30, function()
			local gun = field(alone)
			gun.Slots[gun.Slot].Mag = math.max(gun.Slots[gun.Slot].Mag, 1)
			if old.Alive then
				ask(alone, "shoot", a.Name, 1, 0.3, "fair")
			end
			return not old.Alive
		end)
		check("they fall", not old.Alive)
		check("the kill counts", unitOf(alone).Stats.Kills >= 1)
		task.wait(1.5)
		local torso = old.Model:FindFirstChild("UpperTorso")
		local prompt = torso and torso:FindFirstChild("Revive")
		check("a teammate can pick them up", prompt ~= nil)
		check("the teammate stands close enough", (torso.Position - unitOf(b).Root.Position).Magnitude < Config.Revive.Reach, (torso.Position - unitOf(b).Root.Position).Magnitude)
		ask(b, "hold", prompt)
		task.wait(1)
		local new = alive(a)
		check("and they are back on their feet, wounded", new and new ~= old and new.Humanoid.Health <= Config.Revive.Health + 1, new and new.Humanoid.Health)
		local seen = ask(alone, "look", a.Name)
		check("the enemy sees that too", seen and seen.Health > 0)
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
		for player, name in { [a] = "Drive", [b] = "Man the gun" } do
			local at = prompts[name].Parent :: any
			local spot = if at:IsA("Attachment") then at.WorldPosition else at.Position
			local out = (spot - truck:GetPivot().Position) * V(1, 0, 1)
			move(player, CFrame.new(spot + (if out.Magnitude > 0.1 then out.Unit * 3 else V(5, 0, 0)) + V(0, 2, 0)))
			ask(player, "hold", prompts[name])
			task.wait(1)
			check(player.Name .. ": " .. name, unitOf(player).Riding == truck and unitOf(player).Humanoid.Sit)
		end
		local seen = ask(alone, "look", a.Name)
		check("the enemy sees the driver in it", seen and (seen.At - truck:GetPivot().Position).Magnitude < 12)
		check("the driver's machine moves it", (truck.PrimaryPart :: BasePart):GetNetworkOwner() == a)
		check("nobody else can take a seat that is taken", not prompts.Drive.Enabled and not prompts["Man the gun"].Enabled)

		send(a, "leave") -- in the middle of the ride
		wait("the driver gone", 20, function()
			return a.Parent == nil
		end)
		task.wait(2)
		check("the driver leaves the game: their seat is free again", prompts.Drive.Enabled)
		check("their soldier is gone", (workspace :: any).Soldiers:FindFirstChild(a.Name) == nil)
		check("and the gunner still sits there", unitOf(b).Riding == truck)
	end)

	part("someone joins a battle that is going on", function()
		local before = #Players:GetPlayers()
		StudioTestService:AddPlayers(1)
		local fresh: Player = wait("the new player", 60, function()
			for p in here do
				if p.Parent and p ~= alone and p ~= a and p ~= b then
					return p
				end
			end
			return nil
		end)
		check("they are in", #Players:GetPlayers() == before + 1)
		wait("their army", 20, function()
			return fresh:GetAttribute("Side")
		end)
		check("they deploy", field(fresh) ~= nil)
		task.wait(3)
		check("they see who was there before", ask(fresh, "look", alone.Name) ~= nil)
		check("and are seen", ask(alone, "look", fresh.Name) ~= nil)
	end)

	part("cheating", function()
		local p = open(24)
		move(alone, p)
		local r = field(alone).Root
		local at = r.Position
		ask(alone, "jump", V(0, 6, 300))
		task.wait(5.5)
		check("jumping 300 studs away: put back", (r.Position - at).Magnitude < 60, (r.Position - at).Magnitude)

		move(alone, p)
		at = r.Position
		send(alone, "glide", V(0, 0, 0), 60, 7)
		task.wait(1)
		local lowest = math.huge
		for _ = 1, 60 do
			task.wait(0.1)
			lowest = math.min(lowest, r.Position.Y - at.Y)
		end
		check("hanging in the air: put back", lowest < 15, lowest)

		task.wait(3)
		move(alone, p)
		at = r.Position
		ask(alone, "glide", V(-70, 0, 0), 0, 6)
		check("running at 70 studs a second for 6 s: put back", (r.Position - at).Magnitude < 260, (r.Position - at).Magnitude)

		field(alone)
		local count = #errors
		local coins = Combat.Live
		ask(alone, "junk")
		check("nonsense in every request: no error on the server", #errors == count, errors[count + 1])
		check("and the battle goes on", Combat.Live == coins)
	end)

	part("two full armies for a minute", function()
		Config.Match.TeamSize = 12
		task.wait(30)
		local frames, began = 0, os.clock()
		local worst = 0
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
