--!strict
-- One player and the squad: who leads it, orders, calls for ammunition and a medic, objectives, chat channels, and what the
-- T key does for each class: box, mines, smoke, recon drone. Not part of the game. Put this file in a TEST COPY of the place twice, as a Script in
-- ServerScriptService and as a LocalScript in StarterPlayerScripts, then press Play. One window, about three minutes.
-- It prints SQUAD lines on the server; the last one says how many checks failed.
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
	local line = ReplicatedStorage:WaitForChild("SquadTest") :: RemoteEvent
	local combat = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Combat") :: RemoteEvent
	local told: any = {}
	function told.request(...: any)
		combat:FireServer(...)
		task.wait(0.4)
	end
	function told.hold(prompt: ProximityPrompt)
		RunService:BindToRenderStep("SquadTest", Enum.RenderPriority.Last.Value, function()
			local cam, at = workspace.CurrentCamera, prompt.Parent :: any
			if at then
				cam.CFrame = CFrame.lookAt(cam.CFrame.Position, if at:IsA("Attachment") then at.WorldPosition else at.Position)
			end
		end)
		task.wait(0.6)
		prompt:InputHoldBegin()
		task.wait(prompt.HoldDuration + 0.6)
		prompt:InputHoldEnd()
		RunService:UnbindFromRenderStep("SquadTest")
		task.wait(0.8)
	end
	function told.screen(): any
		local gui = me:WaitForChild("PlayerGui"):FindFirstChild("WarRoster") :: ScreenGui?
		local rows, text = 0, ""
		for _, l in if gui then gui:GetDescendants() else {} do
			if l:IsA("TextLabel") and l.Visible and l.Text ~= "" and (l.Parent :: any).Visible then
				rows += if l.Text == "1" or l.Text == "2" then 1 else 0
				text ..= l.Text .. " | "
			end
		end
		local tabs = game:GetService("TextChatService"):FindFirstChildOfClass("ChannelTabsConfiguration")
		return { On = gui ~= nil and gui.Enabled, Rows = rows, Text = text, Tabs = tabs ~= nil and tabs.Enabled, Errors = errors }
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
local Squads = require(War:WaitForChild("Squads") :: any) :: any
local Campaign = require(War:WaitForChild("Campaign") :: any) :: any
local Posts = require(War:WaitForChild("Posts") :: any) :: any
local Rules = require((ReplicatedStorage :: any).War:WaitForChild("Rules") :: any) :: any
local battle = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Battle")
Config.Supply.Every = 0
local line = Instance.new("RemoteEvent")
line.Name = "SquadTest"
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
	print("SQUAD", if good then "ok  " else "FAIL", what, if detail ~= nil then tostring(detail) else "")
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
		task.wait(3)
		local squad = a:GetAttribute("Squad")
		check("you have a squad and lead it", squad and Squads.leads(a) and battle:GetAttribute("Lead" .. side .. squad) == a.Name)
		local mates: { any } = {}
		wait("a full squad", 30, function() -- one may still be on his way in
			table.clear(mates)
			for _, u in Soldiers.Units do
				if u ~= unit and u.Team == side and u.Squad == squad then
					table.insert(mates, u)
				end
			end
			return #mates >= 3
		end)
		check("three bots fight with you", #mates == 3, #mates)
		local function of(fighter: string): any
			return wait(fighter .. " in the squad", 20, function()
				for _, u in Soldiers.Units do
					if u ~= unit and u.Alive and u.Team == side and u.Squad == squad and u.Fighter == fighter then
						return u
					end
				end
				return nil
			end)
		end
		for _, fighter in { "Smg", "Lmg" } do
			check("one of them is the " .. Config.Fighters[fighter].Name, of(fighter))
		end
		task.spawn(function() -- nobody gets hurt meanwhile
			while task.wait(0.05) do
				for _, u in Soldiers.Units do
					if u.Team == side then
						u.SafeUntil = os.clock() + 5
					end
				end
			end
		end)

		local chat, mine, theirs = game:GetService("TextChatService"), 0, 0
		for _, channel in chat:GetChildren() do
			for _, source in if channel:IsA("TextChannel") then channel:GetChildren() else {} do
				if source:IsA("TextSource") and source.UserId == a.UserId then
					mine += if channel.Name:find(Config.Teams[side].Name, 1, true) then 1 else 0
					theirs += if channel.Name:find(Config.Teams[if side == "Red" then "Blue" else "Red"].Name, 1, true) then 1 else 0
				end
			end
		end
		check("chat: your army's channel and your squad's, none of the enemy's", mine == 2 and theirs == 0, `{mine} {theirs}`)
		local screen = ask("screen")
		check("the list shows four", screen.On and screen.Rows >= 4, screen.Text)
		check("the chat has tabs", screen.Tabs)

		-- somewhere flat and quiet, with the squad around you
		local ground = unit.Root.Position
		local function bring(u: any, x: number, z: number)
			u.Model:PivotTo(CFrame.new(ground + V(x, 1, z)))
		end
		local down = V(0.5, -0.6, 0).Unit
		ask("request", "Call", "Go1", down)
		local first, second = nil, nil
		for _, u in mates do
			first = if u.Fire == 1 then u else first
			second = if u.Fire == 2 then u else second
		end
		check("an order to fireteam 1 alone", first and second and Squads.order(first) and not Squads.order(second))
		task.wait(1)
		ask("request", "Call", "Follow", down)
		check("follow me: both fireteams", Squads.order(first) and Squads.order(second) and Squads.order(second).Who == unit)
		local lmg = of("Lmg")
		bring(lmg, 30, 10)
		task.wait(1.1)
		unit.Frags, unit.Slots[1].Spare = 0, 0
		ask("request", "Call", "Ammo", down)
		local box = wait("ammunition", 25, function()
			return (workspace :: any).Tools:FindFirstChild("Box")
		end)
		check("the support gunner brings a box", (box:GetPivot().Position - unit.Root.Position).Magnitude < 25, (box:GetPivot().Position - unit.Root.Position).Magnitude)
		bring(unit, (box:GetPivot().Position - ground).X + 3, (box:GetPivot().Position - ground).Z)
		ask("hold", box:FindFirstChild("Resupply", true))
		check("and you fill up at it", unit.Frags > 0 and unit.Slots[1].Spare > 0, unit.Frags)
		local medic = of("Smg")
		bring(medic, -25, 15)
		unit.Humanoid.Health = 40
		task.wait(1)
		ask("request", "Call", "Medic", down)
		wait("the medic", 25, function()
			return unit.Humanoid.Health > 60
		end)
		check("the medic comes and treats you", true, unit.Humanoid.Health)
		task.wait(1)
		ask("request", "Call", "Follow", down)
		ask("request", "Deploy", 0) -- does nothing while you live
		task.wait(12)
		local near = 0
		for _, u in mates do
			near += if u.Alive and (u.Root.Position - unit.Root.Position).Magnitude < 60 then 1 else 0
		end
		check("your bots stay with you", near >= 2, near)

		-- an objective of your own
		for i = 1, #Config.Sectors do
			local kind = Rules.objective(Campaign.Owner, Campaign.Active, Posts.Up, side, i)
			if kind and i ~= Campaign.Active then
				ask("request", "Goal", i)
				check("the leader sets the objective", battle:GetAttribute("Goal" .. side .. squad) == `{kind} {i} {a.Name}`, battle:GetAttribute("Goal" .. side .. squad))
				break
			end
		end

		-- the T key
		local function gadget(id: string, count: number, dir: Vector3)
			unit.Setup.Gadget, unit.Gadget = id, count
			unit.BusyUntil = 0
			ask("request", "Gadget", dir)
		end
		gadget("Mines", 3, down)
		local lying = wait("a mine", 5, function()
			return (workspace :: any).Tools:FindFirstChild("Mine")
		end)
		check("a mine is laid, two are left", unit.Gadget == 2, unit.Gadget)
		local victim: any = nil
		for _, m in (workspace :: any).Vehicles:GetChildren() do
			if m:GetAttribute("Side") ~= side and not Config.Vehicles[m:GetAttribute("Kind")].Fixed and not Config.Vehicles[m:GetAttribute("Kind")].Air then
				victim = m
			end
		end
		if victim then
			task.wait(Config.Mine.Arm)
			local spot, before = lying:GetPivot().Position, victim:GetAttribute("Health") :: number
			bring(unit, -60, 0)
			victim:PivotTo(CFrame.new(spot + V(0, Config.Vehicles[victim:GetAttribute("Kind") :: string].Ride + 1, 0)))
			wait("the mine to go off", 6, function()
				return lying.Parent == nil
			end)
			check("an enemy vehicle sets it off", (victim:GetAttribute("Health") :: number) < before, `{victim.Name} {before} to {victim:GetAttribute("Health")}`)
		else
			print("SQUAD      no enemy vehicle on the field to try the mine with")
		end
		gadget("Smoke", 2, V(1, 0.1, 0).Unit)
		task.wait(5)
		local eye = unit.Head.Position
		local hidden = false
		for z = -12, 12, 3 do
			hidden = hidden or Combat.smoked(eye, eye + V(110, 0, z))
		end
		check("a smoke grenade hides what is behind it", hidden and unit.Gadget == 1, unit.Gadget)
		gadget("Scout", 1, V(0, 0, 1))
		local drone = wait("the drone", 5, function()
			local d = (workspace :: any).Soldiers:FindFirstChild("Drone")
			return if d and d:GetAttribute("Scout") then d else nil
		end)
		local enemy: any = nil
		for _, u in Soldiers.Units do
			enemy = if u.Team ~= side and u.Alive and not u.Player and not u.Riding then u else enemy
		end
		local at = drone:GetPivot().Position
		enemy.Model:PivotTo(CFrame.new(at + V(0, 2, 14)))
		task.wait(1)
		check("the recon drone puts an enemy on the maps", enemy.Seen and enemy.Seen.Until > os.clock() and enemy.Seen.By == unit)
		ask("request", "Recall")
		check("and comes back", drone.Parent == nil)
		screen = ask("screen")
		check("no errors on your machine", #screen.Errors == 0, screen.Errors[1])
	end)
	check("it ran to its end", fine, err)
	check("no errors on the server", #errors == 0, errors[1])
	print("SQUAD done:", passed, "passed,", failed, "failed")
end)
