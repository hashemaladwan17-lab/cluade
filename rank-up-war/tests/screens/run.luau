-- Draws the game's own screens without Roblox: the real client modules run on stand-in instances, are clicked through,
-- and what they made is written down for shot.js, which turns it into pictures. 3D pictures are dashed boxes.
--   lune run tests/screens/run <folder> [width height [pad]] && node tests/screens/shot.js <folder>
local fs, luau, rbx, serde, process = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox"), require("@lune/serde"), require("@lune/process")
local OUT, WIDE, TALL = process.args[1] or "/tmp", tonumber(process.args[2]) or 1280, tonumber(process.args[3]) or 720
local V3, CF, V2 = rbx.Vector3, rbx.CFrame, rbx.Vector2

local function signal()
	local s = { fns = {} }
	function s:Connect(f) table.insert(s.fns, f) return { Disconnect = function() end } end
	s.Once = s.Connect
	function s:Fire(...) for _, f in s.fns do f(...) end end
	return s
end
local BASE = { GuiObject = { Frame = 1, TextLabel = 1, TextButton = 1, ImageLabel = 1, ScrollingFrame = 1, ViewportFrame = 1 }, GuiButton = { TextButton = 1 }, Model = { Model = 1 }, BasePart = { Part = 1 } }
local DEF = { Visible = true, ZIndex = 1, LayoutOrder = 0, Rotation = 0, BackgroundTransparency = 0, Position = rbx.UDim2.new(), Size = rbx.UDim2.new(), AnchorPoint = V2.zero, BackgroundColor3 = rbx.Color3.new(1, 1, 1), Enabled = true, TextTransparency = 0, TextStrokeTransparency = 1, CanvasPosition = V2.zero, AbsoluteSize = V2.zero, AbsolutePosition = V2.zero, Selectable = true }
local SIGNALS = {}
for _, n in { "Activated", "MouseEnter", "MouseLeave", "ChildAdded", "ChildRemoved", "DescendantAdded", "OnClientEvent", "AttributeChanged", "CharacterAdded", "InputBegan", "InputChanged", "InputEnded", "Destroying", "AncestryChanged", "HealthChanged", "PromptShown" } do SIGNALS[n] = 1 end
local methods, mt = {}, {}
local function new(class)
	return setmetatable({ _p = { ClassName = class, Name = class }, _c = {}, _a = {}, _s = {} }, mt)
end
mt.__index = function(t, k)
	if methods[k] then return methods[k] end
	if SIGNALS[k] then t._s[k] = t._s[k] or signal() return t._s[k] end
	local v = t._p[k]
	if v == nil then v = DEF[k] end
	if v == nil then for _, c in t._c do if c._p.Name == k then return c end end end
	return v
end
mt.__newindex = function(t, k, v)
	if k == "Parent" then
		local old = t._p.Parent
		if old then table.remove(old._c, table.find(old._c, t)) end
		if v then table.insert(v._c, t) end
		local up = v
		while up do
			if up._s.DescendantAdded then up._s.DescendantAdded:Fire(t) end
			up = up._p.Parent
		end
	end
	t._p[k] = v
end
function methods.IsA(t, c) return t._p.ClassName == c or (BASE[c] and BASE[c][t._p.ClassName] ~= nil) end
function methods.GetChildren(t) return table.clone(t._c) end
function methods.GetDescendants(t) local o = {} local function r(x) for _, c in x._c do table.insert(o, c) r(c) end end r(t) return o end
function methods.FindFirstChild(t, n) for _, c in t._c do if c._p.Name == n then return c end end return nil end
function methods.FindFirstChildOfClass(t, n) for _, c in t._c do if c._p.ClassName == n then return c end end return nil end
function methods.FindFirstChildWhichIsA(t, n) for _, c in t._c do if c:IsA(n) then return c end end return nil end
function methods.WaitForChild(t, n) return assert(methods.FindFirstChild(t, n), "no " .. n) end
function methods.ClearAllChildren(t) for _, c in table.clone(t._c) do c.Parent = nil end end
function methods.GetAttribute(t, n) return t._a[n] end
function methods.SetAttribute(t, n, v) t._a[n] = v end
function methods.Destroy(t) t.Parent = nil end
function methods.FireServer() end
function methods.GetPropertyChangedSignal() return signal() end
function methods.GetAttributeChangedSignal() return signal() end
function methods.WorldToViewportPoint() return V3.new(WIDE * 0.62, TALL * 0.42, 10), true end
function methods.WritePixelsBuffer() end
function methods.PivotTo() end
function methods.Clone(t) local c = new(t.ClassName) for k, v in t._p do if k ~= "Parent" then c._p[k] = v end end for _, k in t._c do k:Clone().Parent = c end return c end
function methods.GetBoundingBox() return CF.new(0, 0, 0), V3.new(0.3, 1, 3) end
function methods.IsDescendantOf() return true end
local function named(class, name, parent) local i = new(class) i.Name = name i.Parent = parent return i end

local RS, ws, me = named("Service", "RS"), named("Service", "WS"), named("Player", "Hashem")
me.DisplayName = "Hashem"
named("PlayerGui", "PlayerGui", me)
for k, v in { Side = "Red", Skin = "Standard", Squad = 1 } do me:SetAttribute(k, v) end
local cam = named("Camera", "Camera", ws)
cam.ViewportSize, cam.CFrame = V2.new(WIDE, TALL), CF.new(20, 20, 30) * CF.Angles(0, -1.2, 0)
ws.CurrentCamera = cam
local unix = 1798956000 + 86400 * 0 -- a Sunday afternoon in January 2027, a special operation running
ws._p.GetServerTimeNow = function() return unix end
local field = named("Folder", "Soldiers", ws)
named("Folder", "Vehicles", ws)
named("Folder", "Tools", ws)
named("Folder", "Map", ws)
local war, net = named("Folder", "War", RS), named("Folder", "WarNet", RS)
for _, n in { "Combat", "Action", "Fx", "State", "Shot", "Mates", "Squad" } do named("Remote", n, net) end
local battle = named("Folder", "Battle", net)
for k, v in { Phase = "Live", Active = 3, Opens = 0, Owner1 = "Red", Owner2 = "Red", Owner3 = "", Owner4 = "Blue", Owner5 = "Blue", Progress1 = -1, Progress2 = -1, Progress3 = -0.4, Progress4 = 0.7, Progress5 = 1, Hot4 = true, Push3 = -2, Live3 = true, Live4 = true, StockRed = 640, StockBlue = 480, PlayersRed = 9, PlayersBlue = 11, WonRed = 1284, WonBlue = 1310, WeekRed = 48210, WeekBlue = 51935, Post2 = false, LeadRed1 = "Hashem", GoalRed1 = "Blow 4 Hashem" } do battle:SetAttribute(k, v) end
for i = 1, 5 do battle:SetAttribute("Y" .. i, 12) battle:SetAttribute("PostAt" .. i, V3.new(-400 + i * 130, 14, 40)) end
local function soldier(name, team, x, z, hp)
	local m = named("Model", name, field)
	m:SetAttribute("Team", team) m:SetAttribute("Fighter", "Rifle") m:SetAttribute("SafeUntil", unix + 5)
	local h = named("Humanoid", "Humanoid", m) h.Health = hp h.MaxHealth = 100
	for _, p in { "HumanoidRootPart", "Head", "UpperTorso" } do local q = named("Part", p, m) q.Position = V3.new(x, 16, z) q.Size = V3.new(1, 1, 1) q.CFrame = CF.new(x, 16, z) end
	m.PrimaryPart = m:FindFirstChild("HumanoidRootPart")
	return m
end
me.Character = soldier("Hashem", "Red", 20, 30, 60)
soldier("[BOT] Kovac", "Red", 60, 50, 100)

local step, bound = signal(), {}
local input = new("Service")
input.GetLastInputType = nil
input._p.GetLastInputType = function() return "Mouse" end
input._p.GetMouseLocation = function() return V2.new(WIDE * 0.62, TALL * 0.4) end
input._p.MouseEnabled = true
input._p.GetFocusedTextBox = function() return nil end
input._p.GetStringForKeyCode = function(_, k) return k.Name end
local services = {
	Players = { LocalPlayer = me, GetPlayers = function() return { me } end }, ReplicatedStorage = RS, UserInputService = input, MarketplaceService = {},
	RunService = { RenderStepped = step, Heartbeat = signal(), BindToRenderStep = function(_, n, _, f) bound[n] = f end, UnbindFromRenderStep = function() end, IsStudio = function() return true end },
	ContextActionService = { BindActionAtPriority = function() end, UnbindAction = function() end },
	TweenService = { Create = function(_, inst, _, goal) return { Play = function() for k, v in goal do inst[k] = v end end } end },
	GuiService = {}, SoundService = new("SoundService"), ProximityPromptService = new("Service"),
	AssetService = { CreateEditableImage = function(_, o) local i = new("EditableImage") i.Size = o.Size return i end },
}
local clock, loaded, items, later = 100, {}, {}, {}
local Gun = { Alive = true, Slot = 1, Slots = { { Id = "Rifle", Code = "Rifle", Mag = 24, Spare = 150 }, { Id = "Pistol", Code = "Pistol", Mag = 17, Spare = 51 } }, Frags = 2, Bandages = 2, Gadget = 1, Fighter = "Rifle", Kit = "Drone", Used = {}, Stamina = 0.6, Aim = 0, Scoped = false, Quiet = true, patient = function() return nil end, auto = function() return true end, Reading = false }
local enums = setmetatable({}, { __index = function(_, k) items[k] = items[k] or setmetatable({}, { __index = function(t, n) local v = { EnumName = k .. "." .. n, Value = 0 } rawset(t, n, v) v.Name = n return v end }) return items[k] end })
input.PreferredInput = enums.PreferredInput[if process.args[4] == "pad" then "Gamepad" elseif TALL < 500 then "Touch" else "KeyboardAndMouse"]
local function mod(path)
	if loaded[path] then return loaded[path] end
	local folder = path:match("^(%a+)/")
	local parent = setmetatable({}, { __index = function(_, k) if k == "WaitForChild" then return function(_, n) return folder .. "/" .. n end end return folder .. "/" .. k end })
	local e = {
		game = { GetService = function(_, n) return assert(services[n], n) end }, workspace = ws, script = { Parent = parent },
		require = function(p) if type(p) == "table" then p = "shared/" .. p._p.Name end return mod(p) end,
		Instance = { new = new }, Enum = enums, Color3 = rbx.Color3, UDim = rbx.UDim, UDim2 = rbx.UDim2, Vector2 = V2, Vector3 = V3, CFrame = CF, NumberSequence = rbx.NumberSequence, NumberSequenceKeypoint = rbx.NumberSequenceKeypoint, NumberRange = rbx.NumberRange, ColorSequence = rbx.ColorSequence, TweenInfo = { new = function() end },
		Font = { fromEnum = function(n) return { Family = n.EnumName } end }, Content = { fromObject = function(o) return o end },
		typeof = typeof, warn = warn, task = { delay = function() end, spawn = function(f, ...) if path == "client/Base" or path == "client/Advice" then coroutine.wrap(f)(...) else f(...) end end, defer = function(f, ...) if path == "client/Menu" then table.insert(later, { f, ... }) end end, wait = function() if path == "client/Base" or path == "client/Advice" then coroutine.yield() end end },
		os = setmetatable({ clock = function() return clock end }, { __index = os }),
	}
	loaded[path] = luau.load(fs.readFile("src/" .. path .. ".luau"), { debugName = path, environment = e, injectGlobals = true })()
	return loaded[path]
end
for _, n in { "Config", "Rules", "Models", "Guns", "Dress" } do named("Module", n, war) end
local Config = mod("shared/Config")
Gun.weapon = function() return Config.Weapons[Gun.Slots[Gun.Slot].Id] end
loaded["client/Gun"] = Gun
loaded["client/World"] = { side = function() return me:GetAttribute("Side") end, eye = function() return cam.CFrame.Position end, sound = function() end, Shake = 0, Pressed = 0 }
loaded["client/Sky"] = { clock = function() return "0840" end, text = function() return "0840  SNOW" end, hour = function() return 8.7 end }
-- a man of plain parts and a gun that is none: what stands in the 3D pictures is not drawn anyway
local function body()
	local m = new("Model")
	for n, at in { Head = { 0, 3.6, 0 }, UpperTorso = { 0, 2.2, 0 }, RightHand = { 1.2, 1, 0 }, RightUpperLeg = { 0.5, 0.4, 0 }, LeftLowerArm = { -1.2, 1.5, 0 }, LeftLowerLeg = { -0.5, -1, 0 } } do
		local p = named("Part", n, m) p.Size = V3.new(1, 1, 1) p.Position = V3.new(at[1], at[2], at[3]) p.CFrame = CF.new(at[1], at[2], at[3])
	end
	return m
end
Gun.also = function() end
Gun.read = function(on) Gun.Reading = on end
loaded["shared/Models"] = { soldier = body, gear = function() return nil end, hasGun = function() return true end, hasWear = function() return true end, hasVehicle = function() return true end }
loaded["shared/Dress"] = { figure = body }
loaded["shared/Guns"] = { model = function() return new("Model") end, points = function()
	return { Optic = V3.new(0, 0.5, 0), Muzzle = V3.new(0, 0.1, -2.2), Barrel = V3.new(0, 0.1, -1.6), Guard = V3.new(0, 0, -1), Grip = V3.new(0, -0.3, -0.9), Mag = V3.new(0, -0.6, -0.2), Stock = V3.new(0, 0, 1.3), Laser = V3.new(0.2, 0.1, -1.1), Light = V3.new(-0.2, 0.1, -1.2) }
end }

local Chart, Hud, Down, Squad = mod("client/Chart"), mod("client/Hud"), mod("client/Down"), mod("client/Squad")
local Menu = mod("client/Menu") mod("client/Zones") mod("client/Base") local Advice = mod("client/Advice")
Chart.photo(buffer.create(480 * 320 * 2))
local mates = buffer.create(24)
for i, n in { 60, 50, 1, -300, 90, 2, -20, -30, 3, 20, 30, 1 } do buffer.writei16(mates, (i - 1) * 2, n) end
net.Mates.OnClientEvent:Fire(mates)
net.Squad.OnClientEvent:Fire({ { "Hashem", 1, "Rifle", 60, 1 }, { "[BOT] Kovac", 1, "Smg", 100, 0 }, { "[BOT] Lindqvist", 1, "Lmg", 30, 0 }, { "[BOT] Orsini", 2, "Sniper", -1, 0 }, { "Somebody_Longname", 2, "Shotgun", 80, 0 } })

local function clean(v)
	local t = typeof(v)
	if t == "UDim2" then return { v.X.Scale, v.X.Offset, v.Y.Scale, v.Y.Offset } elseif t == "Vector2" then return { v.X, v.Y } elseif t == "Color3" then return { v.R * 255, v.G * 255, v.B * 255 } elseif t == "UDim" then return { v.Scale, v.Offset }
	elseif t == "NumberSequence" then local o = {} for _, k in v.Keypoints do table.insert(o, { k.Time, k.Value }) end return o
	elseif t == "table" and v.EnumName then return v.EnumName elseif t == "table" and v.Family then return v.Family elseif t == "number" or t == "string" or t == "boolean" then return v end
	return nil
end
local function dump(i)
	local o, kids = {}, {}
	for k, v in DEF do o[k] = clean(v) end
	for k, v in i._p do if k ~= "Parent" then o[k] = clean(v) end end
	for _, c in i._c do table.insert(kids, dump(c)) end
	return { p = o, c = kids }
end
local shots = {}
local function shot(name)
	clock += 2
	for _ = 1, 2 do
		for _, d in later do d[1](table.unpack(d, 2)) end
		table.clear(later)
		bound.WarMenuCam(0.016)
	end
	for _, d in later do d[1](table.unpack(d, 2)) end
	table.clear(later)
	for _ = 1, 40 do step:Fire(0.1) end
	shots[name] = dump(me.PlayerGui)
end
local function click(root, text)
	for _, i in root:GetDescendants() do
		if i.ClassName == "TextButton" and ((i.Text or ""):gsub("  •", "") == text) then i.Activated:Fire() return end
	end
	error("no button " .. text)
end

-- in the field
battle:SetAttribute("RadarAtRed", V3.new(-636, 60, -190))
battle:SetAttribute("RadarAtBlue", V3.new(636, 60, 190))
battle:SetAttribute("RadarRed", true)
if TALL < 500 then -- what lies under the right thumb
	local list = {}
	for at, text in { Fire = "FIRE", Aim = "AIM", Run = "RUN", Crouch = "CROUCH", Reload = "RELOAD", Swap = "SWAP\nGUN", Frag = "GRENADE\n2", Bandage = "BANDAGE\n2", Gadget = "FPV\nDRONE\n1", Mark = "MARK", More = "MORE", Jump = "(jump)" } do table.insert(list, { At = at, Text = text, Do = function() end }) end
	mod("client/Touch").set(list)
	me.PlayerGui.WarTouch.Enabled = true
end
Hud.briefing()
for _, i in me.PlayerGui:GetDescendants() do if i._p.MaxVisibleGraphemes then i.TextTransparency = 0 end end
Hud.kill({ By = "Hashem", ByTeam = "Red", Who = "[BOT] Hale", Team = "Blue", Weapon = "Rifle", Head = true, Metres = 84 })
Hud.kill({ By = "[BOT] Orlov", ByTeam = "Blue", Who = "[BOT] Kovac", Team = "Red", Weapon = "Drone", Metres = 20 })
Hud.headline("PROMOTED: SERGEANT", "Level 11, 250 pay", 5, "Red")
Hud.pay("ENEMY DOWN, HEADSHOT", 10)
Hud.note("Resupplied")
local frag = new("Part") -- a grenade to his left
frag.Name, frag.Position = "Frag", cam.CFrame * V3.new(-12, -4, -4)
frag:SetAttribute("Side", "Blue")
field.ChildAdded:Fire(frag)
Squad.call({ Kind = "Enemy", By = "[BOT] Kovac", At = V3.new(90, 20, 90) })
Gun.Slots[1].Mag = 6 -- time to be told how to reload
for _ = 1, 50 do Advice.look() end
bound.WarMenuCam(0.016) step:Fire(0.016)
shots.play = dump(me.PlayerGui)
Gun.Used.Reload = true
clock += 30
for _ = 1, 3 do Advice.look() end
assert(mod("client/Options").get("Learned") == 8, "he knows how to reload by now")
input.InputBegan:Fire({ KeyCode = enums.KeyCode.M }, false)
shot("map")
input.InputBegan:Fire({ KeyCode = enums.KeyCode.M }, false)
Squad.key(true)
shot("wheel")
Squad.key(false)
battle:SetAttribute("ReadyDropRed", unix + 84)
Squad.request(true)
shot("support")
Squad.request(false)
Gun.more(true)
shot("more")
Gun.more(false)
for _, at in { { 0.3, 0.2 }, { -0.5, 0.8 }, { 0.1, -0.3 }, { 0.6, 0.4 } } do -- shots on the board 50 metres off
	local board = named("Part", "Target")
	board:SetAttribute("Metres", 50)
	board.CFrame = CF.new()
	Gun.hit({ Instance = board, Position = V3.new(at[1], at[2], 0) })
end
shot("range")
Gun.body = function() return me.Character end
mod("client/Papers").show("Ledger", true, 5)
shot("paper")
me.PlayerGui.WarPaper.Enabled = false
Gun.Alive = false
Down.show({ By = "[BOT] Orlov", Wait = 6, Window = 60 })
shot("down")
Down.Open = false

-- the menu, as somebody new and as somebody who has been here a while
local function saved(old: boolean)
	local medals, stats = {}, {}
	if old then
		for i, m in Config.Medals do
			local grade = (i * 7) % 4
			medals[m.Id] = if grade > 0 then grade else nil
			stats[m.Id] = if grade == 3 then m.Goals[3] + 11 else ((if grade > 0 then m.Goals[grade] else 0) + m.Goals[grade + 1]) // 2
		end
		for k, v in { Papers = 5, Kills = 3120, Deaths = 1877, Assists = 912, Shots = 41210, Hits = 11820, Headshots = 800, Operations = 91 } do stats[k] = v end
		for i, id in Config.PrimaryOrder do stats["Kills." .. id], stats["Minutes." .. id] = 1400 // i, 1900 // i end
	end
	local function list(pool, n) -- {done, half way, paid}
		local out = {}
		for i = 1, n do local q = pool[i * 3 - 2] table.insert(out, { Id = q.Id, N = if i == 1 then q.Goal elseif i == 2 then q.Goal // 2 else q.Goal, Claimed = i == 3 }) end
		return { List = out }
	end
	local skins = {}
	for _, id in Config.SkinOrder do skins[id] = old or id == "Standard" end
	return {
		Xp = if old then 148000 else 0, Coins = if old then 1204885 else 250, Primary = "Rifle", Skin = "Standard", Owned = skins, Sale = { Config.SkinOrder[3] }, Passes = {}, Once = {}, Saved = true, Today = 5,
		Daily = { Day = if old then 5 else 4, Streak = if old then 5 else 0 }, Gifts = { Claimed = if old then 1 else 0, Seconds = if old then 1900 else 0 },
		Season = { N = 0, Xp = if old then 76000 else 0, Free = if old then 9 else 0, Gold = 0 }, Setups = {}, Looks = {}, Army = "Red",
		Quests = list(Config.Orders.Quests, 3), Weekly = list(Config.Orders.Weekly, 3), Special = list(Config.Orders.Special, 1), Medals = medals, Stats = stats, Papers = if old then { Letter = true, School = true, Leaflet = true, Crew = true, Ledger = true } else {}, Served = if old then { Week = (unix // 86400 + 3) // 7, Red = 2640 } else {},
	}
end
local event = mod("shared/Rules").event(Config, unix)
battle:SetAttribute("Event", event.Id)
clock += 10
for _, who in { "old", "new" } do
	net.State.OnClientEvent:Fire(saved(who == "old"))
	for _, t in { "DEPLOYMENT", "FIGHTERS", "LOADOUT", "EQUIPMENT", "MISSIONS", "CAMPAIGN", "RECORD", "STORE", "SETTINGS" } do
		click(me.PlayerGui.WarMenu, t)
		shot(who .. "-" .. t:lower())
	end
end
-- the bench opens from a gun of the loadout, and the first page a new player sees
click(me.PlayerGui.WarMenu, "LOADOUT")
for _, i in me.PlayerGui.WarMenu:GetDescendants() do if i.ClassName == "TextButton" and (i.Text or ""):find("^YOU CARRY THIS") then i.Activated:Fire() break end end
shot("bench")
-- over the field, with O
Gun.Alive = true
bound.WarMenuCam(0.016)
input.InputBegan:Fire({ KeyCode = enums.KeyCode.O }, false)
shot("field-settings")
input.InputBegan:Fire({ KeyCode = enums.KeyCode.O }, false)
me.Character:SetAttribute("Weapon", "Rifle")
Menu.visit("ARMOURY")
for _, t in { "DEPLOYMENT", "FIGHTERS", "LOADOUT", "EQUIPMENT" } do
	click(me.PlayerGui.WarMenu, t)
	shot("armoury-" .. t:lower())
end
click(me.PlayerGui.WarMenu, "LEAVE AS YOU ARE")
Gun.Alive = false
bound.WarMenuCam(0.016)
clock += 5
me:SetAttribute("Side", "")
net.State.OnClientEvent:Fire(saved(false))
shot("enlist")
fs.writeFile(OUT .. "/screens.json", serde.encode("json", { W = WIDE, H = TALL, shots = shots }))
print("drawn")
