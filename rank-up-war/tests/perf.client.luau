--!strict
-- Names what makes a frame slow. Not part of the game: put it in a TEST COPY of the place as a LocalScript in
-- StarterPlayerScripts, press Play, deploy near the fighting, then leave it alone for about five minutes.
-- It prints lines that start with PERF, and ends with "PERF done".
--   1. The battle as it is: every slow frame, which part of the frame grew, and what happened in it.
--   2. One thing after another taken off the screen: what each costs.
--   3. One soldier built, made limp, stood up again and removed, over and over: what each step costs.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats") :: any

local WATCH = 150 -- seconds of battle
local SLOW = 0.024 -- a frame longer than this is slow

local me = Players.LocalPlayer
local field = workspace:WaitForChild("Soldiers")
local fx = workspace:WaitForChild("Fx")

local function say(...: any)
	print("PERF", ...)
end
local function mean(list: { number }): number
	local sum = 0
	for _, n in list do
		sum += n
	end
	return sum / math.max(1, #list)
end
local function at(list: { number }, share: number): number -- share 0.5 is the median, 1 the largest
	local sorted = table.clone(list)
	table.sort(sorted)
	return sorted[math.max(1, math.ceil(#sorted * share))] or 0
end

----------------------------------------------------------------------------------------------------
-- Every frame, cut in five. Draw: render scripts, the engine getting the picture ready, and whatever arrived
-- from the server. Pose: animation. Move: physics. Beat: after physics. Rest: mostly waiting for the screen.
----------------------------------------------------------------------------------------------------
local PARTS = { "Draw", "Pose", "Move", "Beat", "Rest" }
type Frame = { Time: number, Cut: { number }, Did: { [string]: number } }
local did: { [string]: number } = {}
local function count(what: string)
	did[what] = (did[what] or 0) + 1
end
local frames: { Frame } = {}
local edge: { number } = {}
RunService.PreRender:Connect(function()
	local now = os.clock()
	if #edge == 5 then
		local cut = {}
		for i = 1, 5 do
			cut[i] = (if i < 5 then edge[i + 1] else now) - edge[i]
		end
		table.insert(frames, { Time = now - edge[1], Cut = cut, Did = did })
		did = {}
	end
	edge = { now }
end)
for _, signal in { RunService.PreAnimation, RunService.PreSimulation, RunService.PostSimulation, RunService.Heartbeat } do
	signal:Connect(function()
		table.insert(edge, os.clock())
	end)
end

local function follow(m: Instance)
	m:GetAttributeChangedSignal("Down"):Connect(function()
		if m:GetAttribute("Down") then
			count("soldier falls")
		end
	end)
	m:GetAttributeChangedSignal("SafeUntil"):Connect(function()
		count("soldier gets up")
	end)
end
for _, m in field:GetChildren() do
	follow(m)
end
field.ChildAdded:Connect(function(m)
	count(if m:IsA("Model") and m.Name ~= "Drone" then "soldier appears" else "grenade or drone")
	follow(m)
end)
field.ChildRemoved:Connect(function(m)
	if m:IsA("Model") and m.Name ~= "Drone" then
		count("soldier removed")
	end
end)
field.DescendantAdded:Connect(function(d)
	if d.Name == "Gun" and d:IsA("Model") then
		count("gun put in hands")
	elseif d.Name == "Friend" then
		count("teammate marker made")
	end
end)
workspace.DescendantAdded:Connect(function(d)
	count(if d:IsDescendantOf(fx) then "effect parts" else "other parts")
end)
local net = ReplicatedStorage:WaitForChild("WarNet")
;(net:WaitForChild("Fx") :: RemoteEvent).OnClientEvent:Connect(function(name)
	count("event " .. tostring(name))
end)
;(net:WaitForChild("Shot") :: UnreliableRemoteEvent).OnClientEvent:Connect(function()
	count("shot")
end)

-- The map goes on arriving for a while after you deploy. That is not what a battle costs.
local function settle()
	local came, quiet, began = 0, 0, os.clock()
	local map = workspace:WaitForChild("Map")
	local watch = map.DescendantAdded:Connect(function()
		came += 1
	end)
	while quiet < 8 and os.clock() < began + 150 do
		came = 0
		task.wait(1)
		quiet = if came < 20 then quiet + 1 else 0
	end
	watch:Disconnect()
	say(("the map had arrived after %d s: %d objects in it here"):format(os.clock() - began - quiet, #map:GetDescendants()))
end

local function battle()
	frames = {}
	local most = 0
	local ends = os.clock() + WATCH
	while os.clock() < ends do
		task.wait(1)
		most = math.max(most, #fx:GetDescendants() + #workspace.Terrain:GetDescendants())
	end
	local list = frames
	local times: { number }, slow: { Frame }, fine: { Frame } = {}, {}, {}
	for i, f in list do
		table.insert(times, f.Time)
		-- what caused a slow frame may have arrived just before it
		local seen: { [string]: number } = {}
		for back = 0, 2 do
			for what, n in if list[i - back] then list[i - back].Did else {} do
				seen[what] = (seen[what] or 0) + n
			end
		end
		table.insert(if f.Time > SLOW then slow else fine, { Time = f.Time, Cut = f.Cut, Did = seen })
	end
	table.sort(times, function(a: number, b: number)
		return a > b
	end)
	local worst = table.move(times, 1, math.max(1, #times // 100), 1, {})
	say(("battle: %d frames, average %.1f fps, 1%% low %.1f fps, slowest %.0f ms, %d slow frames, up to %d effect objects at once"):format(#list, 1 / mean(times), 1 / mean(worst), times[1] * 1000, #slow, most))
	for i, name in PARTS do
		local a, b = {}, {}
		for _, f in slow do
			table.insert(a, f.Cut[i])
		end
		for _, f in fine do
			table.insert(b, f.Cut[i])
		end
		say(("  %s: %.1f ms in slow frames, %.1f ms in the others"):format(name, mean(a) * 1000, mean(b) * 1000))
	end
	local all: { [string]: { Slow: number, Fine: number } } = {}
	for _, group in { slow, fine } do
		for _, f in group do
			for what in f.Did do
				local e = all[what] or { Slow = 0, Fine = 0 }
				all[what] = e
				if group == slow then
					e.Slow += 1
				else
					e.Fine += 1
				end
			end
		end
	end
	for what, e in all do
		say(("  with %s: %.0f%% of slow frames, %.0f%% of the others"):format(what, e.Slow / math.max(1, #slow) * 100, e.Fine / math.max(1, #fine) * 100))
	end
	table.sort(slow, function(a: Frame, b: Frame)
		return a.Time > b.Time
	end)
	for i = 1, math.min(12, #slow) do
		local f = slow[i]
		local cut, done = {}, {}
		for n, name in PARTS do
			table.insert(cut, ("%s %.0f"):format(name, f.Cut[n] * 1000))
		end
		for what, n in f.Did do
			table.insert(done, what .. " x" .. n)
		end
		say(("  %.0f ms: %s | %s"):format(f.Time * 1000, table.concat(cut, ", "), table.concat(done, ", ")))
	end
end

----------------------------------------------------------------------------------------------------
-- What each kind of thing costs
----------------------------------------------------------------------------------------------------
local function measure(what: string)
	task.wait(1.5)
	frames = {}
	local cpu, gpu = {}, {}
	for _ = 1, 40 do
		task.wait(0.1)
		table.insert(cpu, Stats.RenderCPUFrameTime)
		table.insert(gpu, Stats.RenderGPUFrameTime)
	end
	local draw, moves = {}, {}
	for _, f in frames do
		table.insert(draw, f.Cut[1])
		table.insert(moves, f.Cut[3])
	end
	say(("%s: render CPU %.1f, GPU %.1f, draw step %.1f, soldiers moved and physics %.1f ms; scene %d calls %.2fM triangles; shadows %d calls %.2fM; interface %d + %d in the world"):format(what, mean(cpu), mean(gpu), mean(draw) * 1000, mean(moves) * 1000, Stats.SceneDrawcallCount, Stats.SceneTriangleCount / 1e6, Stats.ShadowsDrawcallCount, Stats.ShadowsTriangleCount / 1e6, Stats.UI2DDrawcallCount, Stats.UI3DDrawcallCount))
end

local function hide(list: { Instance })
	for i, thing in list do
		thing.Parent = nil
		if i % 40 == 0 then
			task.wait()
		end
	end
end

local function strip()
	measure("everything on")
	Lighting.GlobalShadows = false
	measure("no shadows")
	Lighting.GlobalShadows = true
	for what, folder in { soldiers = field, vehicles = workspace:FindFirstChild("Vehicles"), map = workspace:FindFirstChild("Map") } :: { [string]: Instance } do
		local cast: { BasePart } = {}
		for _, p in folder:GetDescendants() do
			if p:IsA("BasePart") and p.CastShadow then
				p.CastShadow = false
				table.insert(cast, p)
			end
		end
		measure(("no shadows from the %s (%d parts)"):format(what, #cast))
		for _, p in cast do
			p.CastShadow = true
		end
		task.wait(1)
	end
	local vehicles = workspace:FindFirstChild("Vehicles")
	if vehicles then
		local all = vehicles:GetChildren()
		hide(all)
		measure(("without the %d vehicles"):format(#all))
		for _, v in all do
			v.Parent = vehicles
		end
		task.wait(1)
	end
	local zones = workspace:FindFirstChild("Zones")
	if zones then
		zones.Parent = nil
		measure("without zone walls")
	end
	fx.ChildAdded:Connect(function(p)
		task.defer(p.Destroy, p)
	end)
	fx:ClearAllChildren()
	for _, e in workspace.Terrain:GetDescendants() do -- where the newer versions keep them
		if e:IsA("ParticleEmitter") then
			e.Lifetime = NumberRange.new(0)
		elseif e:IsA("Light") then
			e.Brightness = 0
		end
	end
	measure("without shooting effects")
	for _, gui in me:WaitForChild("PlayerGui"):GetChildren() do
		if gui:IsA("ScreenGui") then
			gui.Enabled = false
		end
	end
	measure("without the interface")
	local mine = me.Character
	local others = {}
	local parts = 0
	for _, m in field:GetChildren() do
		if m ~= mine then
			table.insert(others, m)
			for _, p in m:GetDescendants() do
				parts += if p:IsA("BasePart") then 1 else 0
			end
		end
	end
	hide(others)
	field.ChildAdded:Connect(function(m)
		task.defer(function()
			m.Parent = nil
		end)
	end)
	measure(("without the %d other soldiers (%d parts)"):format(#others, parts))
	local cam = workspace.CurrentCamera
	local gun = cam and cam:FindFirstChild("View")
	if gun then
		gun.Parent = nil
		measure("without the gun in your hands (if it came back, this line means nothing)")
	end
	-- the map, by kind of thing, the kinds with most parts first
	local map = workspace:FindFirstChild("Map")
	local kinds: { [string]: { Things: { Instance }, Parts: number } } = {}
	for _, thing in if map then map:GetChildren() else {} do
		local name = thing.Name:gsub("[%d_ ]+.*$", "")
		local kind = kinds[name] or { Things = {}, Parts = 0 }
		kinds[name] = kind
		table.insert(kind.Things, thing)
		for _, p in thing:GetDescendants() do
			kind.Parts += if p:IsA("BasePart") then 1 else 0
		end
	end
	local order = {}
	for name in kinds do
		table.insert(order, name)
	end
	table.sort(order, function(a, b)
		return kinds[a].Parts > kinds[b].Parts
	end)
	for i = 1, math.min(9, #order) do
		local kind = kinds[order[i]]
		hide(kind.Things)
		measure(("without %s (%d of them, %d parts)"):format(order[i], #kind.Things, kind.Parts))
	end
end

----------------------------------------------------------------------------------------------------
-- What one soldier costs
----------------------------------------------------------------------------------------------------
local spent: { [string]: { Call: { number }, After: { number } } } = {}
local usual = 0
local function step(what: string, fn: () -> ())
	RunService.Heartbeat:Wait()
	local before = os.clock()
	fn()
	local call = os.clock() - before
	frames = {}
	for _ = 1, 6 do
		RunService.Heartbeat:Wait()
	end
	local peak = 0
	for _, f in frames do
		peak = math.max(peak, f.Cut[1])
	end
	local e = spent[what] or { Call = {}, After = {} }
	spent[what] = e
	table.insert(e.Call, call)
	table.insert(e.After, math.max(0, peak - usual))
	task.wait(0.15)
end

local function soldier()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local source = assets and assets:FindFirstChild("Soldiers") and (assets :: any).Soldiers:GetChildren()[1] :: Model
	local guns = assets and assets:FindFirstChild("Guns")
	local cam = workspace.CurrentCamera
	if not (source and guns and cam) then
		say("no soldier model to test with")
		return
	end
	for _, thing in { source, guns:FindFirstChild("Rifle") or guns:GetChildren()[1] } do
		local parts, meshes = 0, 0
		for _, p in thing:GetDescendants() do
			parts += if p:IsA("BasePart") then 1 else 0
			meshes += if p:IsA("MeshPart") then 1 else 0
		end
		say(("%s: %d objects, %d parts, %d of them meshes"):format(thing.Name, #thing:GetDescendants(), parts, meshes))
	end
	frames = {}
	task.wait(2)
	local draw = {}
	for _, f in frames do
		table.insert(draw, f.Cut[1])
	end
	usual = at(draw, 0.5)
	local spot = cam.CFrame * CFrame.new(0, 0, -16)
	local function make(): Model
		local m = source:Clone()
		local h = m:FindFirstChildOfClass("Humanoid") :: Humanoid
		h.BreakJointsOnDeath, h.RequiresNeck = false, false
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored, p.CanCollide = p.Name == "HumanoidRootPart", false
			end
		end
		m:PivotTo(spot)
		return m
	end
	local function joints(m: Model): { Motor6D }
		local list = {}
		for _, j in m:GetDescendants() do
			if j:IsA("Motor6D") then
				table.insert(list, j)
			end
		end
		return list
	end
	for _ = 1, 8 do
		local m: Model
		step("build a soldier", function()
			m = make()
			m.Parent = workspace
		end)
		step("change health", function()
			(m:FindFirstChildOfClass("Humanoid") :: Humanoid).Health = 60
		end)
		step("add a marker over the head", function()
			local gui = Instance.new("BillboardGui")
			gui.Size = UDim2.fromOffset(18, 18)
			gui.Parent = m:FindFirstChild("Head")
		end)
		local gun: Model
		step("put a gun in the hands", function()
			gun = ((guns:FindFirstChild("Rifle") or guns:GetChildren()[1]) :: Model):Clone()
			local hand = m:FindFirstChild("UpperTorso") :: BasePart
			gun:PivotTo(hand.CFrame)
			for _, p in gun:GetDescendants() do
				if p:IsA("BasePart") then
					p.Anchored, p.CanCollide = false, false
					local w = Instance.new("WeldConstraint")
					w.Part0, w.Part1, w.Parent = hand, p, p
				end
			end
			gun.Parent = m
		end)
		step("joints off", function()
			for _, j in joints(m) do
				j.Enabled = false
			end
		end)
		step("joints on", function()
			for _, j in joints(m) do
				j.Enabled = true
			end
		end)
		step("move 300 studs", function()
			m:PivotTo(spot * CFrame.new(300, 0, 0))
		end)
		step("move back", function()
			m:PivotTo(spot)
		end)
		step("new humanoid", function()
			(m:FindFirstChildOfClass("Humanoid") :: Humanoid):Destroy()
			local h = (source:FindFirstChildOfClass("Humanoid") :: Humanoid):Clone()
			h.Parent = m
		end)
		step("destroy the joints", function()
			for _, j in joints(m) do
				j:Destroy()
			end
		end)
		step("remove the soldier", function()
			m:Destroy()
		end)
	end
	for what, e in spent do
		say(("%s: %.1f ms to do, then %.1f ms more to draw (worst %.1f and %.1f)"):format(what, at(e.Call, 0.5) * 1000, at(e.After, 0.5) * 1000, at(e.Call, 1) * 1000, at(e.After, 1) * 1000))
	end
end

repeat
	task.wait(1)
until me.Character and me.Character:IsDescendantOf(workspace)
settle()
say("watching the battle for " .. WATCH .. " s")
battle()
strip()
soldier()
say("done")
