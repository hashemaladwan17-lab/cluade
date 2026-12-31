--!strict
-- One player and the tank: climbing in, changing places, driving, firing, armour, a track that comes off, repairs, smoke,
-- resupply and the end of it. Not part of the game. Put this file in a TEST COPY of the place twice, as a Script in
-- ServerScriptService and as a LocalScript in StarterPlayerScripts, then press Play. One window, about two minutes.
-- It prints CREW lines on the server; the last one says how many checks failed.
local LogService = game:GetService("LogService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("War"):WaitForChild("Config")) :: any
local V = Vector3.new

local errors: { string } = {}
LogService.MessageOut:Connect(function(text, kind)
	if kind == Enum.MessageType.MessageError then
		table.insert(errors, text)
	end
end)

if RunService:IsClient() then
	local me = Players.LocalPlayer
	local line = ReplicatedStorage:WaitForChild("CrewTest") :: RemoteEvent
	local combat = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Combat") :: RemoteEvent
	local told: any = {}
	function told.request(...: any)
		combat:FireServer(...)
		task.wait(0.4)
	end
	function told.hold(prompt: ProximityPrompt)
		RunService:BindToRenderStep("CrewTest", Enum.RenderPriority.Last.Value, function()
			local cam, at = workspace.CurrentCamera, prompt.Parent :: any
			if at then
				cam.CFrame = CFrame.lookAt(cam.CFrame.Position, if at:IsA("Attachment") then at.WorldPosition else at.Position)
			end
		end)
		task.wait(0.6)
		prompt:InputHoldBegin()
		task.wait(prompt.HoldDuration + 0.6)
		prompt:InputHoldEnd()
		RunService:UnbindFromRenderStep("CrewTest")
		task.wait(0.8)
	end
	function told.drive(seconds: number) -- as if W were held
		RunService:BindToRenderStep("CrewTest", Enum.RenderPriority.Last.Value, function()
			me:Move(V(0, 0, -1), true)
		end)
		task.wait(seconds)
		RunService:UnbindFromRenderStep("CrewTest")
	end
	function told.screen(): any
		local gui, cam = me:WaitForChild("PlayerGui"):FindFirstChild("WarTank") :: ScreenGui?, workspace.CurrentCamera
		return { Panel = gui ~= nil and gui.Enabled, Eye = cam.CFrame.Position, Fov = cam.FieldOfView, Errors = errors }
	end
	line.OnClientEvent:Connect(function(id: number, name: string, ...: any)
		local fine, answer = pcall(told[name], ...)
		line:FireServer(id, fine, answer)
	end)
	line:FireServer(0)
	return
end

local War = game:GetService("ServerScriptService"):WaitForChild("War")
local Combat = require(War:WaitForChild("Combat") :: any) :: any
local Soldiers = require(War:WaitForChild("Soldiers") :: any) :: any
local Rules = require((ReplicatedStorage :: any).War:WaitForChild("Rules") :: any) :: any
Config.Match.TeamSize = 0 -- no bots on foot
Rules.mayJoin = function(): boolean -- but room for the player
	return true
end
Config.Truck.First, Config.Tank.BotAfter = 1e9, 1e9
local stops = Config.Tank.BotStop
Config.Tank.BotStop = 1e9 -- a bot at the wheel stays where it is, until this is put back

local line = Instance.new("RemoteEvent")
line.Name = "CrewTest"
line.Parent = ReplicatedStorage
local answers: { [number]: { any } } = {}
local a: Player = nil :: any
local asked, passed, failed = 0, 0, 0
line.OnServerEvent:Connect(function(player: Player, id: any, fine: any, answer: any)
	if id == 0 then
		a = player
	else
		answers[id] = { fine, answer }
	end
end)
local function ask(name: string, ...: any): any
	asked += 1
	local id, ends = asked, os.clock() + 30
	line:FireClient(a, id, name, ...)
	while not answers[id] and os.clock() < ends do
		task.wait(0.05)
	end
	local got = answers[id]
	if not got or not got[1] then
		error(`the player could not {name}: {got and got[2] or "no answer"}`)
	end
	return got[2]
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
local function check(what: string, good: any, detail: any?)
	passed += if good then 1 else 0
	failed += if good then 0 else 1
	print("CREW", if good then "ok  " else "FAIL", what, if detail ~= nil then tostring(detail) else "")
end

task.spawn(function()
	local fine, err = pcall(function()
		wait("the battle", 90, function()
			return a and Combat.Live
		end)
		task.wait(1)
		if (a:GetAttribute("Side") or "") == "" then
			ask("request", "Enlist", "Red")
		end
		local side = wait("an army", 10, function()
			local s = a:GetAttribute("Side")
			return if s ~= "" then s else nil
		end)
		local unit = wait("a soldier", 60, function()
			ask("request", "Deploy", -2)
			local u = Soldiers.forPlayer(a)
			return if u and u.Alive then u else nil
		end)
		local tank: Model = wait("the tank", 60, function()
			for _, m in (workspace :: any).Vehicles:GetChildren() do
				if m:GetAttribute("Kind") == "Tank" and m:GetAttribute("Side") == side then
					return m
				end
			end
			return nil
		end)
		local body = tank.PrimaryPart :: BasePart
		local function is(name: string): any
			return tank:GetAttribute(name)
		end
		local function seated(role: string): boolean
			return (tank:FindFirstChild(role) :: Seat).Occupant == unit.Humanoid and unit.Riding == tank and is(role .. "Is") == a.Name
		end
		local function away(from: Vector3): number
			return ((body.Position - from) * V(1, 0, 1)).Magnitude
		end

		unit.Riding = workspace.Terrain -- so that nobody takes the move for cheating
		unit.Model:PivotTo(body.CFrame * CFrame.new(-10, 2, 0))
		task.wait(1)
		unit.Riding = nil
		local door: ProximityPrompt
		for _, d in tank:GetDescendants() do
			if d:IsA("ProximityPrompt") and d.ActionText == "Climb in" then
				door = d
			end
		end
		ask("hold", door)
		check("climbing in: you are the driver", seated("Driver"), is("DriverIs"))
		check("bots take the other places", is("GunnerIs") == "Bot" and is("CommanderIs") == "Bot")
		check("your machine moves it", body:GetNetworkOwner() == a)
		local screen = ask("screen")
		check("the panel is up", screen.Panel)
		check("you look at it from behind", (screen.Eye - body.Position).Magnitude > 12, (screen.Eye - body.Position).Magnitude)

		local at = body.Position
		ask("request", "TankSeat", "Gunner")
		task.wait(0.8)
		check("changing places: you are the gunner", seated("Gunner"), is("GunnerIs"))
		check("and the tank stayed where it was", away(at) < 6, away(at))
		screen = ask("screen")
		check("you look through the sight", (screen.Eye - body.Position).Magnitude < 12 and screen.Fov < 60, `{(screen.Eye - body.Position).Magnitude} {screen.Fov}`)
		local supply, before = Config.Repair.Supply, is("HE")
		Config.Repair.Supply = 0 -- or the depot puts it back at once
		ask("request", "TankFire", 0, 0.05)
		ask("request", "TankFire", 0, 0.05)
		check("one shell out, and no second before it is loaded", is("HE") == before - 1, is("HE"))
		ask("request", "TankRound", "AP")
		check("the other shell goes in", is("Round") == "AP")
		ask("request", "TankSeat", "Driver")
		task.wait(1)
		check("back to the wheel", seated("Driver"))
		Config.Repair.Supply = supply
		task.wait(5)
		check("standing at the depot it is loaded again", is("HE") == Config.Tank.Shells.HE, is("HE"))

		at = body.Position
		ask("drive", 3)
		check("it drives", away(at) > 15, away(at))
		task.wait(2)

		ask("request", "TankSeat", "Commander")
		task.wait(0.8)
		check("the commander's place", seated("Commander"))
		local health = unit.Humanoid.Health
		Combat.hurt(unit, 10, nil, "Rifle", false, 0, V(0, 0, 0))
		check("nothing gets at him with the hatch shut", unit.Humanoid.Health == health)
		local head = unit.Head.Position.Y - body.Position.Y
		ask("request", "TankHatch", true)
		task.wait(0.4)
		check("the hatch opens and he stands up", unit.Out and unit.Head.Position.Y - body.Position.Y > head + 2, unit.Head.Position.Y - body.Position.Y - head)
		Combat.hurt(unit, 10, nil, "Rifle", false, 0, V(0, 0, 0))
		check("now he can be hit", unit.Humanoid.Health < health, unit.Humanoid.Health)
		ask("request", "TankHatch", false)
		at = body.Position
		Config.Tank.BotStop = stops
		task.wait(8)
		check("with nobody at the wheel a bot drives", away(at) > 20, away(at))
		Config.Tank.BotStop = 1e9
		ask("request", "TankSeat", "Driver")
		task.wait(3)
		Config.Repair.Supply = 0 -- no help from a depot from here on

		-- hits from an enemy who isn't there
		local enemy = { Name = "Test", Team = if side == "Red" then "Blue" else "Red", Root = workspace.Terrain, Head = workspace.Terrain, Model = workspace, Alive = true, Stats = { Kills = 0, Deaths = 0 }, Hurt = {} }
		local function hit(spot: Vector3, weapon: string)
			Combat.onBlast(body.CFrame * spot, enemy, weapon)
		end
		local half = body.Size / 2
		hit(V(-half.X - 0.5, -1, 2), "Rocket")
		check("a rocket in the side takes the track off", is("TrackL") == 0 and is("TrackR") == 1, is("TrackL"))
		check("and costs half of its health", math.abs(is("Health") - 0.5) < 0.06, is("Health"))
		task.wait(1)
		at = body.Position
		ask("drive", 2)
		check("it can't move any more", away(at) < 2, away(at))
		ask("request", "TankFix")
		check("the crew is at work", is("Fix") == "TrackL")
		task.wait(Config.Repair.Inside + 0.5)
		check("the track is on again", is("TrackL") > 0.5, is("TrackL"))
		at = body.Position
		ask("drive", 3)
		check("and it drives", away(at) > 10, away(at))
		ask("request", "TankSmoke")
		check("one lot of smoke less", is("Smoke") == Config.Tank.Smoke - 1)
		local eye = body.Position + V(0, 6, 0)
		check("and it hides the tank", Combat.smoked(eye, eye + body.CFrame.LookVector * 200))
		hit(V(0, 0, half.Z + 0.5), "Rocket")
		hit(V(0, 0, half.Z + 0.5), "Rocket")
		check("two rockets from behind are the end", is("Health") == 0 and not unit.Alive, is("Health"))
		task.wait(1)
		local seen = ask("screen")
		check("no errors on your machine", #seen.Errors == 0, seen.Errors[1])
	end)
	check("it ran to its end", fine, err)
	check("no errors on the server", #errors == 0, errors[1])
	print("CREW done:", passed, "passed,", failed, "failed")
end)
