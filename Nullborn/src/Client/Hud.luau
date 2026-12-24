--!strict
-- The whole interface: health, demon meter, stolen elements, skills, boss bar, captions and title cards.

local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Elements = require(Shared:WaitForChild("Elements")) :: any

local Hud = {}

local rgb = Color3.fromRGB
local INK, BONE, BLOOD, GOLD = rgb(12, 11, 16), rgb(232, 224, 208), rgb(214, 28, 44), rgb(206, 168, 96)
local TITLE = Font.fromEnum(Enum.Font.Bodoni)
local BLACKLETTER = Font.new("rbxasset://fonts/families/GrenzeGotisch.json", Enum.FontWeight.Bold)
local BODY = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
local V, U = Vector2.new, UDim2.new

local function make(class: string, props: { [string]: any }, parent: Instance?): any
	local i = Instance.new(class :: any) :: any
	if i:IsA("GuiObject") then
		i.BorderSizePixel = 0
	end
	for k, v in props do
		i[k] = v
	end
	i.Parent = parent
	return i
end
local function label(parent: Instance, value: string, size: number, color: Color3, props: { [string]: any }): TextLabel
	local l = make("TextLabel", { BackgroundTransparency = 1, Text = value, TextSize = size, TextColor3 = color, FontFace = BODY }, nil)
	for k, v in props do
		l[k] = v
	end
	l.Parent = parent
	make("UIStroke", { Color = INK, Thickness = 2, Transparency = 0.25 }, l)
	return l
end
local function tween(i: Instance, seconds: number, goal: { [string]: any })
	TweenService:Create(i, TweenInfo.new(seconds, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), goal):Play()
end

-- A slanted bar. Returns the fill and the pale strip that lags behind it.
local function bar(parent: Instance, props: { [string]: any }, color: Color3): (Frame, Frame)
	local back = make("Frame", { BackgroundColor3 = INK, BackgroundTransparency = 0.2, ClipsDescendants = true }, nil)
	for k, v in props do
		back[k] = v
	end
	back.Parent = parent
	make("UIStroke", { Color = rgb(94, 84, 76), Thickness = 2 }, back)
	local ghost = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = BONE, BackgroundTransparency = 0.35 }, back)
	local fill = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color }, back)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), rgb(130, 120, 130)) }, fill)
	return fill, ghost
end

function Hud.mount(playerGui: Instance, press: (string) -> ()): any
	local gui = make("ScreenGui", { Name = "NullbornHud", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false }, playerGui)
	local cards = make("ScreenGui", { Name = "NullbornCards", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 5, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
	for _, g in { gui, cards } do
		local scale = make("UIScale", {}, nil)
		local frame = make("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, g)
		scale.Parent = frame
		local function fit()
			local s = g.AbsoluteSize
			if s.X > 1 and s.Y > 1 then
				scale.Scale = math.clamp(math.min(s.X / 1280, s.Y / 720), 0.55, 1.5)
				frame.Size = UDim2.fromScale(1 / scale.Scale, 1 / scale.Scale)
			end
		end
		g:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		fit()
	end
	local root, over = gui.Root, cards.Root
	local hud = {}

	-- Red vignette, for being hurt and for the demon form
	local edges: { Frame } = {}
	for i, r in { 0, 90, 180, 270 } do
		local side = i % 2 == 0
		local f = make("Frame", {
			BackgroundColor3 = BLOOD, BackgroundTransparency = 1, AnchorPoint = V(0.5, 0.5),
			Position = UDim2.fromScale(if r == 0 then 0.07 elseif r == 180 then 0.93 else 0.5, if r == 90 then 0.09 elseif r == 270 then 0.91 else 0.5),
			Size = UDim2.fromScale(if side then 1 else 0.14, if side then 0.18 else 1),
		}, root)
		make("UIGradient", { Rotation = r, Transparency = NumberSequence.new(0, 1) }, f)
		table.insert(edges, f)
	end
	local formOn, wasForm = false, false
	local function vignette(value: number, seconds: number)
		for _, f in edges do
			f.BackgroundTransparency = 1 - value
			tween(f, seconds, { BackgroundTransparency = if formOn then 0.62 else 1 })
		end
	end

	-- Bottom left: who you are, health, and the thing inside you
	local rank = label(root, "RECRUIT", 15, GOLD, { Position = U(0, 40, 1, -142), Size = UDim2.fromOffset(400, 18), TextXAlignment = Enum.TextXAlignment.Left })
	label(root, "The Ninth Banner", 27, BONE, { Position = U(0, 40, 1, -126), Size = UDim2.fromOffset(400, 32), FontFace = BLACKLETTER, TextXAlignment = Enum.TextXAlignment.Left })
	local hpFill, hpGhost = bar(root, { Position = U(0, 40, 1, -88), Size = UDim2.fromOffset(330, 18) }, rgb(196, 44, 48))
	local powerFill, powerGhost = bar(root, { Position = U(0, 40, 1, -62), Size = UDim2.fromOffset(250, 9) }, BLOOD)
	powerFill.Size = UDim2.fromScale(0, 1)
	powerGhost.Visible = false
	local powerText = label(root, "Cut spells to feed it", 14, rgb(196, 176, 170), { Position = U(0, 40, 1, -48), Size = UDim2.fromOffset(330, 18), TextXAlignment = Enum.TextXAlignment.Left })

	-- Bottom right: skills. They are buttons, so touch works too.
	local skills: { [string]: any } = {}
	local LIST = { { "Slash", "CLICK", "Slash" }, { "Slam", "E", "Slam" }, { "Dash", "Q", "Dash" }, { "Release", "R", "Fuse" }, { "Form", "G", "Demon" } }
	for i, s in LIST do
		local b = make("TextButton", { AutoButtonColor = false, Text = "", AnchorPoint = V(1, 1), Position = U(1, -40 - (#LIST - i) * 84, 1, -44), Size = UDim2.fromOffset(74, 74), BackgroundColor3 = INK, BackgroundTransparency = 0.2 }, root)
		local line = make("UIStroke", { Color = rgb(110, 98, 86), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
		local shade = make("Frame", { AnchorPoint = V(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = rgb(70, 62, 66), BackgroundTransparency = 0.35 }, b)
		label(b, s[2], if #s[2] > 1 then 13 else 24, BONE, { Position = UDim2.fromOffset(0, 13), Size = U(1, 0, 0, 26) })
		label(b, s[3], 15, GOLD, { Position = U(0, 0, 1, -28), Size = U(1, 0, 0, 20) })
		b.Activated:Connect(function()
			press(s[1])
		end)
		skills[s[1]] = { button = b, line = line, shade = shade }
	end
	-- The two stolen elements sit above the Fuse button
	local gems: { Frame } = {}
	for i = 1, 2 do
		local g = make("Frame", { AnchorPoint = V(0.5, 0.5), Position = U(1, -161 + (i - 1.5) * 38, 1, -146), Size = UDim2.fromOffset(22, 22), Rotation = 45, BackgroundColor3 = INK, BackgroundTransparency = 0.3 }, root)
		make("UIStroke", { Color = BONE, Thickness = 2 }, g)
		gems[i] = g
	end
	local fuseText = label(root, "", 15, BONE, { AnchorPoint = V(0.5, 0.5), Position = U(1, -161, 1, -176), Size = UDim2.fromOffset(260, 20) })

	-- Top: objective and boss
	local objective = label(root, "", 21, BONE, { AnchorPoint = V(0.5, 0), Position = U(0.5, 0, 0, 62), Size = UDim2.fromOffset(620, 26) })
	local boss = make("Frame", { AnchorPoint = V(0.5, 0), Position = U(0.5, 0, 0, 96), Size = UDim2.fromOffset(620, 62), BackgroundTransparency = 1, Visible = false }, root)
	local bossName = label(boss, "", 30, BONE, { Size = U(1, 0, 0, 34), FontFace = BLACKLETTER })
	local bossFill, bossGhost = bar(boss, { Position = UDim2.fromOffset(0, 40), Size = U(1, 0, 0, 14) }, BLOOD)

	-- Combo, right of centre
	local combo = label(root, "", 58, BONE, { AnchorPoint = V(0.5, 0.5), Position = UDim2.fromScale(0.84, 0.4), Size = UDim2.fromOffset(260, 60), FontFace = Font.fromEnum(Enum.Font.Bangers), Rotation = -6 })
	local comboScale = make("UIScale", {}, combo)
	local hits, lastHit = 0, 0

	-- Captions
	local caption = make("CanvasGroup", { AnchorPoint = V(0.5, 1), Position = U(0.5, 0, 1, -170), Size = UDim2.fromOffset(780, 84), BackgroundColor3 = INK, BackgroundTransparency = 0.25, GroupTransparency = 1 }, root)
	make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0), NumberSequenceKeypoint.new(0.8, 0), NumberSequenceKeypoint.new(1, 1) }) }, caption)
	local who = label(caption, "", 16, GOLD, { Position = UDim2.fromOffset(0, 10), Size = U(1, 0, 0, 18) })
	local line = label(caption, "", 22, BONE, { Position = UDim2.fromOffset(60, 30), Size = U(1, -120, 0, 46), TextWrapped = true })
	local captionId = 0

	function hud.say(speaker: string, text: string, seconds: number)
		captionId += 1
		local mine = captionId
		who.Text, line.Text = string.upper(speaker), text
		who.TextColor3 = if speaker == "The voice inside you" then BLOOD else GOLD
		tween(caption, 0.3, { GroupTransparency = 0 })
		task.delay(seconds, function()
			if captionId == mine then
				tween(caption, 0.5, { GroupTransparency = 1 })
			end
		end)
	end
	function hud.objective(text: string)
		objective.Text = text
	end
	function hud.health(ratio: number, lost: boolean)
		tween(hpFill, 0.15, { Size = UDim2.fromScale(ratio, 1) })
		tween(hpGhost, 0.9, { Size = UDim2.fromScale(ratio, 1) })
		if lost then
			vignette(0.55, 0.7)
		end
	end
	function hud.boss(name: string?, ratio: number)
		boss.Visible = name ~= nil
		if name then
			bossName.Text = name
			tween(bossFill, 0.15, { Size = UDim2.fromScale(ratio, 1) })
			tween(bossGhost, 0.8, { Size = UDim2.fromScale(ratio, 1) })
		end
	end
	function hud.hit()
		local now = os.clock()
		hits = if now - lastHit < 2.2 then hits + 1 else 1
		lastHit = now
		if hits > 1 then
			combo.Text = `{hits} HITS`
			combo.TextTransparency = 0
			combo.TextColor3 = if formOn then rgb(255, 84, 92) else BONE
			comboScale.Scale = 1.45
			tween(comboScale, 0.25, { Scale = 1 })
			task.delay(2.2, function()
				if os.clock() - lastHit >= 2.15 then
					combo.Text = ""
				end
			end)
		end
	end
	function hud.cooldown(name: string, seconds: number)
		local shade = skills[name].shade
		shade.Size = UDim2.fromScale(1, 1)
		TweenService:Create(shade, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 0) }):Play()
	end
	function hud.state(state: any, fusionName: string?)
		formOn = state.form
		rank.Text = `{string.upper(state.rank)}   {state.renown} RENOWN`
		powerFill.Size = UDim2.fromScale(state.power / 100, 1)
		local ready = state.power >= 100 and not state.form
		powerText.Text = if state.form then "It is loose" elseif ready then "Press G. Let it out." else "Cut spells to feed it"
		powerText.TextColor3 = if ready or state.form then rgb(255, 70, 80) else rgb(196, 176, 170)
		skills.Form.line.Color = if ready then BLOOD else rgb(110, 98, 86)
		skills.Release.line.Color = if #state.held == 2 then GOLD else rgb(110, 98, 86)
		for i, g in gems do
			local id = state.held[i]
			g.BackgroundColor3 = if id then Elements.get(id).main else INK
			g.BackgroundTransparency = if id then 0 else 0.4
		end
		fuseText.Text = fusionName or ""
		if state.form ~= wasForm then
			wasForm = state.form
			vignette(0.6, 0.8)
		end
	end
	function hud.vignette(value: number, seconds: number)
		vignette(value, seconds)
	end

	-- Full-width name slam for a fusion
	function hud.slam(name: string, a: string, b: string)
		local holder = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, over)
		for i, id in { a, b } do
			local side = if i == 1 then -1 else 1
			local blade = make("Frame", { AnchorPoint = V(0.5, 0.5), Rotation = -6, Position = UDim2.fromScale(0.5 + side * 1.5, 0.3 + side * 0.035), Size = UDim2.fromScale(1.4, 0.07), BackgroundColor3 = Elements.get(id).main }, holder)
			tween(blade, 0.25, { Position = UDim2.fromScale(0.5, 0.3 + side * 0.035) })
			task.delay(0.8, tween, blade, 0.3, { Position = UDim2.fromScale(0.5 - side * 1.6, 0.3 + side * 0.035) })
		end
		local t = label(holder, string.upper(name), 74, Color3.new(1, 1, 1), { AnchorPoint = V(0.5, 0.5), Rotation = -6, Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromScale(1, 0.14), FontFace = Font.fromEnum(Enum.Font.Bangers) })
		local s = make("UIScale", { Scale = 2.2 }, t)
		tween(s, 0.3, { Scale = 1 })
		task.delay(1, holder.Destroy, holder)
	end

	function hud.banner(title: string, subtitle: string)
		local card = make("CanvasGroup", { AnchorPoint = V(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromScale(1, 0.34), BackgroundColor3 = INK, BackgroundTransparency = 0.3, GroupTransparency = 1 }, over)
		make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0), NumberSequenceKeypoint.new(0.7, 0), NumberSequenceKeypoint.new(1, 1) }) }, card)
		label(card, title, 110, BONE, { Position = UDim2.fromScale(0, 0.14), Size = UDim2.fromScale(1, 0.46), FontFace = BLACKLETTER })
		local rule = make("Frame", { AnchorPoint = V(0.5, 0), Position = UDim2.fromScale(0.5, 0.64), Size = UDim2.fromOffset(0, 3), BackgroundColor3 = BLOOD }, card)
		label(card, subtitle, 24, GOLD, { Position = UDim2.fromScale(0, 0.68), Size = UDim2.fromScale(1, 0.14) })
		tween(card, 0.4, { GroupTransparency = 0 })
		tween(rule, 1, { Size = UDim2.fromOffset(520, 3) })
		task.delay(2.6, function()
			tween(card, 0.6, { GroupTransparency = 1 })
			task.wait(0.7)
			card:Destroy()
		end)
	end

	function hud.title(name: string, onPlay: () -> ())
		local card = make("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, over)
		local shade = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK }, card)
		make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.45, 0.35), NumberSequenceKeypoint.new(0.75, 1), NumberSequenceKeypoint.new(1, 1) }) }, shade)
		local LEFT = Enum.TextXAlignment.Left
		label(card, name, 132, BONE, { Position = UDim2.fromScale(0.07, 0.2), Size = UDim2.fromScale(0.8, 0.2), FontFace = BLACKLETTER, TextXAlignment = LEFT })
		make("Frame", { Position = UDim2.fromScale(0.073, 0.42), Size = UDim2.fromOffset(330, 4), BackgroundColor3 = BLOOD }, card)
		label(card, "In Valedorn, magic decides what you are worth.\nYou were born with none.", 27, BONE, { Position = UDim2.fromScale(0.073, 0.45), Size = UDim2.fromScale(0.6, 0.12), FontFace = TITLE, TextXAlignment = LEFT })
		label(card, "Working title. Early look.", 15, rgb(170, 158, 150), { Position = UDim2.fromScale(0.073, 0.92), Size = UDim2.fromScale(0.5, 0.03), TextXAlignment = LEFT })
		local play = make("TextButton", { AutoButtonColor = true, Text = "Draw your sword", TextSize = 28, FontFace = BODY, TextColor3 = BONE, Position = UDim2.fromScale(0.073, 0.66), Size = UDim2.fromOffset(300, 66), BackgroundColor3 = rgb(140, 20, 34), BorderSizePixel = 0 }, card)
		make("UIStroke", { Color = GOLD, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, play)
		local pressed = false
		play.Activated:Connect(function()
			if pressed then
				return
			end
			pressed = true
			tween(card, 0.5, { GroupTransparency = 1 })
			task.delay(0.5, card.Destroy, card)
			gui.Enabled = true
			onPlay()
		end)
	end

	return hud
end

return Hud
