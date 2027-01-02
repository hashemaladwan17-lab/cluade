--!strict
-- Your squad: who is in it and how they are, what it is after, and what its soldiers call out. Tap the mark key for the
-- spot or the enemy you look at; hold it for everything you can say, and let go over what you mean. A squad's leader
-- also gets a second wheel, J: what headquarters can send him, what it costs and when it is ready.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.War.Config)
local Models = require(ReplicatedStorage.War.Models)
local Rules = require(ReplicatedStorage.War.Rules)
local Chart = require(script.Parent.Chart)
local Gun = require(script.Parent.Gun)
local Ui = require(script.Parent.Ui)
local World = require(script.Parent.World)

local me = Players.LocalPlayer
local net = ReplicatedStorage:WaitForChild("WarNet")
local battle = net:WaitForChild("Battle")
local combat = net:WaitForChild("Combat") :: RemoteEvent
local field = workspace:WaitForChild("Soldiers")
local C, V2, X = Ui.C, Vector2.new, Enum.TextXAlignment

local Squad = {
	note = (function() end) :: (string) -> (), -- a line of text on the screen, set by Hud
}
local gui = Ui.new("ScreenGui", { Name = "WarSquad", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.None, DisplayOrder = 4, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false, Parent = me:WaitForChild("PlayerGui") })

function Squad.mine(): number
	return (me:GetAttribute("Squad") or 1) :: number
end
function Squad.leads(): boolean
	return battle:GetAttribute("Lead" .. World.side() .. Squad.mine()) == me.Name
end
-- What your squad is after: "Take", "Hold", "Mend" or "Blow", and which sector.
function Squad.goal(): (string?, number)
	local kind, sector = ((battle:GetAttribute("Goal" .. World.side() .. Squad.mine()) or "") :: string):match("^(%a+) (%d+)")
	return kind, tonumber(sector) or 0
end

----------------------------------------------------------------------------------------------------
-- The list, bottom left over what you carry
----------------------------------------------------------------------------------------------------
local ROWS = math.max(1, Config.Match.TeamSize // #Config.Squads)
local edge = Ui.new("ScreenGui", { Name = "WarRoster", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 2, Enabled = false, Parent = gui.Parent }) -- clear of a phone's notch
local list = Ui.cluster(edge, V2(0, 1), UDim2.new(0, 8, 1, -8), V2(250, 400))
local sheet = Ui.new("Frame", { Size = UDim2.fromOffset(242, 46 + ROWS * 19), AnchorPoint = V2(0, 1), Position = UDim2.fromOffset(0, 176), BackgroundColor3 = C.Ink, BackgroundTransparency = 0.45, Parent = list }, { Ui.stroke(C.Line) })
local name = Ui.text(sheet, "", 13, { Position = UDim2.fromOffset(8, 3), FontFace = Ui.Head, TextColor3 = C.Good })
local task_ = Ui.text(sheet, "", 12, { Position = UDim2.fromOffset(8, 20), FontFace = Ui.Head })
Ui.fit(function(phone) -- on a phone the left thumb is down there: at the top, under Roblox's own buttons
	local at = V2(0, if phone then 0 else 1)
	list.AnchorPoint, list.Position = at, if phone then UDim2.fromOffset(8, 56) else UDim2.new(0, 8, 1, -8)
	sheet.AnchorPoint, sheet.Position = at, UDim2.fromOffset(0, if phone then 0 else 176)
end)
type Row = { Frame: Frame, Fire: TextLabel, Name: TextLabel, Kind: TextLabel, Fill: Frame }
local rows: { Row } = {}
for i = 1, ROWS do
	local frame = Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 19), Position = UDim2.fromOffset(0, 41 + (i - 1) * 19), BackgroundTransparency = 1, Visible = false, Parent = sheet })
	local track = Ui.new("Frame", { Size = UDim2.fromOffset(44, 3), AnchorPoint = V2(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), BackgroundColor3 = C.Line, Parent = frame })
	rows[i] = {
		Frame = frame,
		Fire = Ui.text(frame, "", 11, { Position = UDim2.fromOffset(8, 2), TextColor3 = C.Sub, FontFace = Ui.Head }),
		Name = Ui.text(frame, "", 13, { Position = UDim2.fromOffset(22, 1), Size = UDim2.fromOffset(104, 17), TextTruncate = Enum.TextTruncate.AtEnd }),
		Kind = Ui.text(frame, "", 11, { Position = UDim2.fromOffset(128, 2), Size = UDim2.fromOffset(62, 15), TextColor3 = C.Sub, TextTruncate = Enum.TextTruncate.AtEnd }),
		Fill = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), Parent = track }),
	}
end
;(net:WaitForChild("Squad") :: UnreliableRemoteEvent).OnClientEvent:Connect(function(members: { { any } })
	for i, row in rows do
		local m = members[i]
		row.Frame.Visible = m ~= nil
		if m then
			local health = m[4] :: number
			row.Fire.Text, row.Kind.Text = tostring(m[2]), string.upper(Config.Fighters[m[3]].Name)
			row.Name.Text = m[1] .. (if m[5] == 1 then "  *" else "") -- the star is the leader's
			row.Name.TextColor3 = if health < 0 then C.Bad elseif m[1] == me.Name then C.Good else C.Text
			row.Fill.Size = UDim2.fromScale(math.clamp(health / Config.Health.Max, 0, 1), 1)
			row.Fill.BackgroundColor3 = if health < 35 then C.Bad else C.Text
			if health < 0 then
				row.Kind.Text, row.Kind.TextColor3 = "DOWN", C.Bad
			else
				row.Kind.TextColor3 = C.Sub
			end
		end
	end
end)

local GOALS = { Take = "TAKE", Hold = "HOLD", Mend = "REPAIR THE POST AT", Blow = "BLOW UP THE POST AT" }
function Squad.goalText(): string
	local kind, sector = Squad.goal()
	return if kind and Config.Sectors[sector] then ("%s %s, %s"):format(GOALS[kind], Ui.letter(sector), string.upper(Config.Sectors[sector].Name)) else ""
end

----------------------------------------------------------------------------------------------------
-- Calls: a mark in the world for each, and a line of text (see Main)
----------------------------------------------------------------------------------------------------
type Mark = { Frame: Frame, Ring: UIStroke, Text: TextLabel, Kind: string, By: string, At: Vector3, Until: number }
local marks: { Mark } = {}
for i = 1, 6 do
	local frame = Ui.new("Frame", { Size = UDim2.fromOffset(16, 16), AnchorPoint = V2(0.5, 0.5), BackgroundTransparency = 1, Visible = false, Parent = gui })
	local ring = Ui.stroke(C.Good, 2)
	Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = frame }, { Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }), ring })
	marks[i] = { Frame = frame, Ring = ring, Text = Ui.text(frame, "", 12, { AnchorPoint = V2(0.5, 0), Size = UDim2.fromOffset(180, 16), Position = UDim2.fromScale(0.5, 1.2), TextXAlignment = X.Center }), Kind = "", By = "", At = Vector3.zero, Until = 0 }
end
function Squad.call(info: any)
	local call = Config.Calls[info.Kind]
	if not call then
		return
	end
	World.sound("Click")
	if call.Aims then
		Chart.mark(info.At)
	end
	if call.Lasts <= 0 then
		return
	end
	local best = marks[1] -- his last one of this kind, or else the oldest
	for _, m in marks do
		if m.By == info.By and (m.Kind == info.Kind or call.Order and Config.Calls[m.Kind].Order) then
			best = m
			break
		elseif m.Until < best.Until then
			best = m
		end
	end
	best.Kind, best.By, best.At, best.Until = info.Kind, info.By, info.At, os.clock() + call.Lasts
	best.Ring.Color = if info.Kind == "Enemy" then C.Bad elseif call.Needs then C.Accent else C.Good
end
-- The post your squad is to blow up or repair, when its sector isn't the one everybody fights over.
local post = Ui.sign(gui, "", 20)
local postText = Ui.text(post.Frame, "", 12, { AnchorPoint = V2(0.5, 0), Size = UDim2.fromOffset(160, 16), Position = UDim2.fromScale(0.5, 1), TextXAlignment = X.Center })

----------------------------------------------------------------------------------------------------
-- The wheel
----------------------------------------------------------------------------------------------------
-- It serves the calls, what headquarters can send, and on a gamepad or a touch screen also what those have no key for
-- (see Gun.also). Now: what stands under the name at the moment, and whether you can have it.
type Choice = { Name: string, Text: string, Do: () -> (), Now: (() -> (string, boolean))? }
local wheel = Ui.new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Ink, BackgroundTransparency = 0.55, Modal = true, Visible = false, ZIndex = 5, Parent = gui }) -- Modal frees the mouse
local round = Ui.cluster(wheel, V2(0.5, 0.5), UDim2.fromScale(0.5, 0.5), V2(576, 400), 0.95)
local middle = Ui.text(round, "", 14, { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(150, 60), TextXAlignment = X.Center, TextWrapped = true, TextColor3 = C.Sub })
local options: { { Button: TextButton, Edge: UIStroke } } = {}
local choices: { Choice }, hint = {}, ""
local picked: Choice? = nil
local stick = V2(0, 0) -- of a gamepad
local function close(take: Choice?)
	wheel.Visible, Gun.Choosing = false, false
	ContextActionService:UnbindAction("WarWheel")
	if take and Gun.Alive then
		take.Do()
	end
end
for i = 1, #Config.CallOrder.Leader + 1 do
	local b = Ui.button(round, "", UDim2.fromOffset(146, 36), false, function()
		close(choices[i])
	end)
	b.AnchorPoint, b.TextSize = V2(0.5, 0.5), 14
	options[i] = { Button = b, Edge = b:FindFirstChildOfClass("UIStroke") :: UIStroke }
end
wheel.Activated:Connect(function() -- beside them all: a finger's way out, and a click on what the mouse points to
	close(if Ui.input() == "Touch" then nil else picked)
end)
local function open(what: { Choice }, text: string)
	choices, hint = what, text
	for i, o in options do
		local a, c = math.rad((i - 1) * 360 / math.max(1, #what)), what[i]
		o.Button.Visible = c ~= nil
		if c then
			o.Button.Text = c.Name
			o.Button.Position = UDim2.new(0.5, math.sin(a) * 224, 0.5, -math.cos(a) * 156)
			o.Button.Size = UDim2.fromOffset(146, if c.Now then 46 else 36)
		end
	end
	picked, stick = nil, Vector2.zero
	wheel.Visible, Gun.Choosing = true, true
	ContextActionService:BindActionAtPriority("WarWheel", function(_, _, input)
		stick = V2(input.Position.X, -input.Position.Y)
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.KeyCode.Thumbstick2)
end

local function call(say: string)
	local cam = workspace.CurrentCamera
	if cam then
		combat:FireServer("Call", say, cam.CFrame.LookVector.Unit)
	end
end
-- What headquarters can send the leader of a squad; the server decides, this only shows how things stand.
local function need(kind: string): (string, boolean)
	local q, side = Config.Requests[kind], World.side()
	local wait = ((battle:GetAttribute("Ready" .. kind .. side) or 0) :: number) - workspace:GetServerTimeNow()
	local cost = Rules.cost(Config, battle:GetAttribute("Event"), kind)
	local stock = (battle:GetAttribute("Stock" .. side) or 0) :: number
	if wait > 0 then
		return ("READY IN %d S"):format(math.ceil(wait)), false
	elseif q.Plane and Config.Weather[(battle:GetAttribute("Weather") or "Clear") :: string].Grounded then
		return "NOT IN THIS WEATHER", false
	elseif stock < cost then
		return ("%d SUPPLIES, YOU HAVE %d"):format(cost, stock), false
	end
	return ("%d SUPPLIES"):format(cost), true
end
local function requests()
	local list: { Choice } = {}
	for _, kind in Config.RequestOrder do
		local q = Config.Requests[kind]
		if not q.Plane or Models.hasVehicle(World.side(), q.Plane) then
			table.insert(list, { Name = q.Name, Text = q.Text, Do = function()
				local cam = workspace.CurrentCamera
				if cam then
					combat:FireServer("Request", kind, cam.CFrame.LookVector.Unit)
				end
			end, Now = function()
				return need(kind)
			end })
		end
	end
	open(list, "From headquarters, to where you look")
end
function Squad.request(down: boolean)
	if not (Gun.Alive and not Gun.Reading) then
		return
	elseif down and not Squad.leads() then
		Squad.note("Headquarters only takes that from the leader of a squad")
	elseif down and not wheel.Visible then
		requests()
	elseif not down and wheel.Visible then
		close(picked)
	end
end
UserInputService.InputBegan:Connect(function(input, taken) -- works on foot, in a vehicle and behind a drone alike
	if input.KeyCode == Enum.KeyCode.J and not taken then
		Squad.request(true)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.J then
		Squad.request(false)
	end
end)

local function calls()
	local list: { Choice } = {}
	for i, id in if Squad.leads() then Config.CallOrder.Leader else Config.CallOrder.Others do
		list[i] = { Name = Config.Calls[id].Name, Text = Config.Calls[id].Text, Do = function()
			call(id)
		end }
	end
	if Squad.leads() then
		table.insert(list, 7, { Name = "HEADQUARTERS", Text = "Ask for aircraft, supplies or smoke", Do = requests })
	end
	open(list, if Squad.leads() then "Your bots do what you order" else "Tell your squad")
end
local also: { Choice } = {}
for i, a in { { "Salute", "SALUTE", "Salute. Your own side returns it" }, { "LeanRight", "LEAN RIGHT", "Lean out to the right, and back again" }, { "Mode", "FIRE MODE", "Automatic or one round at a time" }, { "Light", "LIGHT", "The lamp on your gun, if it has one" }, { "Settings", "SETTINGS", "Sound, controls and picture" }, { "Laser", "LASER", "The laser on your gun, if it has one" }, { "Inspect", "LOOK AT YOUR GUN", "Turn it over in your hands" }, { "LeanLeft", "LEAN LEFT", "Lean out to the left, and back again" }, { "Soldiers", "SOLDIERS", "Everybody on this front, on and off" } } do
	also[i] = { Name = a[2], Text = a[3], Do = function()
		Gun.also(a[1])
	end }
end

local pressed = 0 -- since when the key is down, 0 while it is up
function Squad.key(down: boolean)
	if down and Gun.Alive and not Gun.Reading then
		pressed = os.clock()
	elseif not down and pressed > 0 then
		pressed = 0
		if not wheel.Visible then
			call("Mark")
		elseif Ui.input() ~= "Touch" then -- a finger taps what it wants
			close(picked)
		end
	end
end
Gun.mark = Squad.key
function Gun.more(down: boolean)
	if down and Gun.Alive and not Gun.Reading and not wheel.Visible then
		open(also, "What else you can do")
	elseif not down and wheel.Visible and Ui.input() ~= "Touch" then
		close(picked)
	end
end

RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	gui.Enabled = Gun.Alive and not Gun.Reading and cam ~= nil
	edge.Enabled = gui.Enabled and Gun.Flying ~= "Drone"
	if not (Gun.Alive and cam) then
		if wheel.Visible then
			close()
		end
		pressed = 0
		return
	end
	if pressed > 0 and not wheel.Visible and os.clock() - pressed > 0.22 then
		calls()
	end
	if wheel.Visible then
		local centre = cam.ViewportSize / 2
		local scale = (round:FindFirstChildOfClass("UIScale") :: UIScale).Scale
		local to = if stick.Magnitude > 0.5 then stick * 200 elseif UserInputService.MouseEnabled then (UserInputService:GetMouseLocation() - centre) / scale else Vector2.zero
		local best = nil
		if to.Magnitude > 45 then
			best = math.round(math.deg(math.atan2(to.X, -to.Y)) % 360 / (360 / #choices)) % #choices + 1
		end
		picked = if best then choices[best] else nil
		for i, o in options do
			local c, able = choices[i], true
			if c and c.Now then
				local now
				now, able = c.Now()
				o.Button.Text = c.Name .. "\n" .. now
			end
			o.Edge.Color = if i == best then C.Good else C.Line
			o.Button.TextColor3 = if not able then C.Sub elseif i == best then C.Good else C.Text
		end
		middle.Text = if picked then picked.Text else hint
	end
	local number = Squad.mine()
	name.Text = Config.Squads[number] .. (if Squad.leads() then ", YOU LEAD" else "")
	task_.Text = Squad.goalText()

	local eye = cam.CFrame.Position
	for _, m in marks do
		local on = os.clock() < m.Until
		if on then
			local at, call = m.At, Config.Calls[m.Kind]
			if not call.Aims then -- over the man himself, while he can be seen
				local who = field:FindFirstChild(m.By)
				local head = who and who:FindFirstChild("Head") :: BasePart?
				at = if head then head.Position + Vector3.new(0, 3, 0) else at
			end
			local spot, seen = cam:WorldToViewportPoint(at)
			on = seen and not (m.By == me.Name and not call.Aims)
			m.Frame.Position = UDim2.fromOffset(spot.X, spot.Y)
			m.Text.Text = ("%s  %d M"):format(if call.Needs then call.Tag .. " FOR " .. string.upper(m.By) else call.Tag, (at - eye).Magnitude * 0.28)
		end
		m.Frame.Visible = on
	end
	local kind, sector = Squad.goal()
	local stands = battle:GetAttribute("PostAt" .. sector) :: Vector3?
	post.Frame.Visible = false
	if stands and (kind == "Blow" or kind == "Mend") and not Gun.Scoped and Gun.Aim < 0.5 then
		local spot, seen = cam:WorldToViewportPoint(stands + Vector3.new(0, 9, 0))
		post.Frame.Visible = seen
		post.Frame.Position = UDim2.fromOffset(spot.X, spot.Y)
		post.Letter.Text = Ui.letter(sector)
		Ui.paint(post, battle:GetAttribute("Owner" .. sector))
		postText.Text = ("%s  %d M"):format(if kind == "Blow" then "BLOW UP" else "REPAIR", (stands - eye).Magnitude * 0.28)
	end
end)

----------------------------------------------------------------------------------------------------
-- Signs over your own army's mines and ammunition
----------------------------------------------------------------------------------------------------
local tools = workspace:WaitForChild("Tools")
local function sign(model: Instance)
	task.wait() -- its parts come right after it
	local old, body = model:FindFirstChild("Sign"), model:FindFirstChildWhichIsA("BasePart")
	if old then
		old:Destroy()
	end
	if body and model:GetAttribute("Team") == World.side() then
		local mine = model.Name == "Mine"
		Ui.new("BillboardGui", { Name = "Sign", Adornee = body, Size = UDim2.fromOffset(70, 16), StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = if mine then 70 else 130, Parent = model }, {
			Ui.text(nil, if mine then "MINE" else "AMMUNITION", 12, { Size = UDim2.fromScale(1, 1), TextXAlignment = X.Center, FontFace = Ui.Head, TextColor3 = if mine then C.Bad else C.Accent }),
		})
	end
end
local function signs()
	for _, model in tools:GetChildren() do
		task.spawn(sign, model)
	end
end
tools.ChildAdded:Connect(sign)
me:GetAttributeChangedSignal("Side"):Connect(signs)
signs()

return Squad
