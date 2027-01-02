--!strict
-- What to press, told the first time you need it and never again once you have done it. See Config.Advice; what you
-- know by now is kept among your settings, where all of this can be turned off.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)
local Gun = require(script.Parent.Gun)
local Options = require(script.Parent.Options)
local Ui = require(script.Parent.Ui)
local World = require(script.Parent.World)

local me = Players.LocalPlayer
local battle = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Battle")
local C = Ui.C

local gui = Ui.new("ScreenGui", { Name = "WarAdvice", ResetOnSpawn = false, DisplayOrder = 2, Parent = me:WaitForChild("PlayerGui") })
local card = Ui.cluster(gui, Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0.82), Vector2.new(560, 44))
local plate = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Ink, BackgroundTransparency = 1, Parent = card })
local bar = Ui.new("Frame", { Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = C.Accent, BackgroundTransparency = 1, Parent = plate })
local line = Ui.text(plate, "", 16, { Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -28, 1, 0), RichText = true, TextTransparency = 1, TextStrokeTransparency = 1, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Center })
local function show(on: boolean)
	Ui.tween(plate, 0.3, { BackgroundTransparency = if on then 0.3 else 1 })
	Ui.tween(bar, 0.3, { BackgroundTransparency = if on then 0 else 1 })
	Ui.tween(line, 0.3, { TextTransparency = if on then 0 else 1, TextStrokeTransparency = if on then 0.75 else 1 })
end
Ui.fit(function(phone) -- there the lower corners belong to the thumbs
	card.Position = UDim2.fromScale(0.5, if phone then 0.67 else 0.82)
	Ui.resize(card, Vector2.new(if phone then 410 else 560, 44))
end)

local since, place = 0, 0 -- seconds in the field, and studs to where your squad is wanted
-- When each of them is worth saying.
local WHEN: { [string]: () -> boolean } = {
	Bandage = function()
		local h = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
		return h ~= nil and h.Health < h.MaxHealth * 0.7 and Gun.Bandages > 0
	end,
	Cover = function()
		return World.Pressed > 0.45
	end,
	Swap = function()
		local s = Gun.Slots[1]
		return Gun.Slot == 1 and s.Mag == 0 and s.Spare == 0
	end,
	Reload = function()
		local s, w = Gun.Slots[Gun.Slot], Gun.weapon()
		return s.Spare > 0 and s.Mag <= w.Mag * 0.35 and not Gun.Busy
	end,
	Breath = function()
		return Gun.Scoped and Gun.Aim > 0.9
	end,
	Aim = function()
		return place < 220 or World.Pressed > 0.1
	end,
	Take = function()
		local i = battle:GetAttribute("Active") :: number
		return place < Config.Match.CaptureRadius and battle:GetAttribute("Owner" .. i) ~= World.side()
	end,
	Run = function()
		return place > 140
	end,
	Gadget = function()
		return since > 45 and Gun.Gadget > 0 and World.Pressed < 0.3
	end,
	Map = function()
		return since > 30
	end,
	Frag = function()
		return since > 60 and Gun.Frags > 0 and World.Pressed > 0.15
	end,
	Mark = function()
		return since > 75
	end,
	Glint = function()
		return os.clock() - World.Flashed < 3
	end,
}

local function knows(i: number): boolean
	return bit32.btest(Options.get("Learned"), bit32.lshift(1, i - 1))
end
local function learn(i: number)
	Options.set("Learned", bit32.bor(Options.get("Learned"), bit32.lshift(1, i - 1)))
end
local function fits(id: string): boolean
	return Gun.Alive and not Gun.Flying and not Gun.Reading and not Gun.Choosing and WHEN[id]()
end
local said: { [string]: number } = {} -- how often, since he joined

local now, from, until_ = 0, 0, 0 -- the one on the screen, since when, and how long it stays without being heeded
local quiet = 0 -- nothing new before then
local STEP = 0.25
local function look()
	local root = me.Character and me.Character.PrimaryPart
	since = if Gun.Alive and root then since + STEP else 0
	if since == 0 or Options.get("Advice") == 0 then
		if now ~= 0 then
			now = 0
			show(false)
		end
		return
	end
	local goal = Config.Sectors[battle:GetAttribute("Active") :: number]
	place = (((root :: BasePart).Position - Vector3.new(goal.X, 0, goal.Z)) * Vector3.new(1, 0, 1)).Magnitude
	for i, a in Config.Advice do
		if not knows(i) and (if a.By then Gun.Used[a.By] else now == i and os.clock() - from > 9) then
			learn(i)
		end
	end
	if now ~= 0 then
		local id = Config.Advice[now].Id
		if fits(id) then
			until_ = math.max(until_, os.clock() + 3)
		end
		local learned = knows(now)
		if learned then
			bar.BackgroundColor3 = C.Good
		end
		if learned and os.clock() - from > 1.5 or os.clock() > math.min(until_, from + 20) then
			now, quiet = 0, os.clock() + 5
			show(false)
		end
	elseif since > 9 and os.clock() > quiet then -- after the orders
		for i, a in Config.Advice do
			if not knows(i) and (said[a.Id] or 0) < 3 and fits(a.Id) then
				now, from, until_ = i, os.clock(), os.clock() + 4
				said[a.Id] = (said[a.Id] or 0) + 1
				bar.BackgroundColor3 = C.Accent
				line.Text = a.Text:format(string.lower(Config.Gadgets[Gun.Kit].Name)):gsub("<(%a+)>", function(key)
					return `<font color="#{C.Accent:ToHex()}"><b>{Ui.keys("<" .. key .. ">")}</b></font>`
				end)
				show(true)
				break
			end
		end
	end
end
task.spawn(function()
	while true do
		task.wait(STEP)
		look()
	end
end)

return { look = look }
