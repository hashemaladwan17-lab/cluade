--!strict
-- HUD and spellbook. It draws the state it is given and reports button presses; it decides nothing.
-- Call UI.mount once, then render(state) whenever the state changes (a few times a second is fine).

local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Elements = require(script.Parent.Elements)
local VFX = require(script.Parent.VFX)

export type Spell = {
	id: string,
	name: string,
	element: string,
	element2: string?,
	unlocked: boolean,
	mastery: number,
	masteryProgress: number, -- 0 to 1
	cooldown: number, -- full length in seconds
	note: string?, -- what a fusion does
	readyAt: number?, -- workspace:GetServerTimeNow() when it can be cast again
}

export type State = {
	mana: number,
	manaPerSecond: number,
	manaPerTrain: number,
	ascensions: number,
	ascendCost: number,
	canAscend: boolean?, -- set it when ascending needs more than mana
	multiplier: number,
	nextMultiplier: number,
	spells: { Spell },
	equipped: { string | false }, -- always four entries
	fusionCost: number,
	target: { name: string, hp: number, maxHp: number, element: string }?,
	goal: string,
	regions: { { name: string, unlocked: boolean } },
}

export type Callbacks = {
	train: () -> (),
	cast: (slot: number) -> (),
	equip: (slot: number, spellId: string) -> (),
	combine: (elementA: string, elementB: string) -> (),
	ascend: () -> (),
	travel: (region: number) -> (), -- 0 is the academy
	sound: (name: string) -> (),
}

export type Handle = {
	render: (state: State) -> (),
	notify: (text: string) -> (),
	fusionReveal: (spellName: string, elementA: string, elementB: string, note: string?) -> (),
	banner: (title: string, subtitle: string, victory: boolean?) -> (),
	open: (panelName: string) -> (),
	title: (onPlay: () -> ()) -> (),
}

local UI = {}

local rgb = Color3.fromRGB
local INK, NIGHT, LINE = rgb(22, 16, 40), rgb(42, 32, 72), rgb(104, 84, 156)
local PAGE, PAGE_DARK, PAGE_TEXT = rgb(244, 233, 208), rgb(222, 204, 168), rgb(58, 38, 50)
local GOLD, WHITE = rgb(244, 196, 92), rgb(250, 246, 255)

local TITLE = Font.fromEnum(Enum.Font.Fondamento)
local BODY = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
local SLOT_KEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four }

local QUICK = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local OPEN = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local function make(class: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(class) :: any
	for k, v in props do
		inst[k] = v
	end
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
	end
	inst.Parent = parent
	return inst
end

local function round(parent: Instance, radius: number)
	make("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

local function stroke(parent: Instance, color: Color3, width: number): UIStroke
	return make("UIStroke", { Color = color, Thickness = width, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, parent)
end

local function text(parent: Instance, value: string, size: number, color: Color3, props: { [string]: any }): TextLabel
	local label = make("TextLabel", {
		BackgroundTransparency = 1,
		Text = value,
		TextSize = size,
		TextColor3 = color,
		FontFace = BODY,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, nil)
	for k, v in props do
		label[k] = v
	end
	label.Parent = parent
	return label
end

local clickSound: () -> () = function() end

local function button(parent: Instance, props: { [string]: any }, onPress: () -> ()): TextButton
	local b = make("TextButton", { AutoButtonColor = true, FontFace = BODY, TextSize = 20, TextColor3 = WHITE, BackgroundColor3 = NIGHT }, nil)
	for k, v in props do
		b[k] = v
	end
	local pop = make("UIScale", {}, b)
	b.Activated:Connect(function()
		clickSound()
		pop.Scale = 0.93
		TweenService:Create(pop, OPEN, { Scale = 1 }):Play()
		onPress()
	end)
	b.Parent = parent
	return b
end

-- Fills a frame with one element's colour, or a diagonal split for a fusion.
local function paint(frame: GuiObject, element: string, element2: string?)
	local gradient = frame:FindFirstChildOfClass("UIGradient") or make("UIGradient", { Rotation = 45 }, frame)
	local a, b = Elements.get(element).main, Elements.get(element2 or element)
	frame.BackgroundColor3 = WHITE
	local second = if element2 then b.main else b.dark
	local mid = if element2 then 0.5 else 0.7;
	(gradient :: UIGradient).Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, a),
		ColorSequenceKeypoint.new(mid - 0.01, a),
		ColorSequenceKeypoint.new(mid + 0.01, second),
		ColorSequenceKeypoint.new(1, second),
	})
end

local function elementsText(spell: Spell): string
	return if spell.element2 then `{spell.element} + {spell.element2}` else spell.element
end

local function samePair(spell: Spell, a: string, b: string): boolean
	return (spell.element == a and spell.element2 == b) or (spell.element == b and spell.element2 == a)
end

function UI.mount(playerGui: Instance, callbacks: Callbacks): Handle
	clickSound = function()
		callbacks.sound("Click")
	end
	local latest: State? = nil
	local selected: string? = nil
	local pair: { string } = {}

	local gui = make("ScreenGui", {
		Name = "SpellboundUI",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, nil)

	-- One full-screen layer per scale, so the HUD and the book can shrink differently on phones.
	local function layer(name: string): (Frame, UIScale)
		local f = make("Frame", { Name = name, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) }, gui)
		return f, make("UIScale", {}, f)
	end
	local hud, hudScale = layer("Hud")
	local modal, modalScale = layer("Modal")
	-- Full-bleed art (fusion reveal and title) covers the top bar area too.
	local overlay = make("ScreenGui", { Name = "SpellboundOverlay", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 5, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
	local splash = make("Frame", { Name = "Splash", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5 }, overlay)

	local function fit()
		local size = gui.AbsoluteSize
		if size.X < 1 or size.Y < 1 then
			return
		end
		local function set(f: Frame, s: UIScale, value: number)
			s.Scale = value
			f.Size = UDim2.fromScale(1 / value, 1 / value) -- keeps edge-anchored items at the real edges
		end
		set(hud, hudScale, math.clamp(math.min(size.X / 1280, size.Y / 720), 0.62, 1.3))
		set(modal, modalScale, math.clamp(math.min(size.X / 1000, size.Y / 640), 0.4, 1.3))
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	------------------------------------------------------------------------------------------------
	-- HUD
	------------------------------------------------------------------------------------------------
	local manaCard = make("Frame", { Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(270, 92), BackgroundColor3 = INK, BackgroundTransparency = 0.1 }, hud)
	round(manaCard, 14)
	stroke(manaCard, LINE, 2)
	text(manaCard, "MANA", 15, GOLD, { Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(100, 16), TextXAlignment = Enum.TextXAlignment.Left })
	local manaText = text(manaCard, "0", 38, WHITE, { Position = UDim2.fromOffset(16, 25), Size = UDim2.new(1, -32, 0, 36), TextXAlignment = Enum.TextXAlignment.Left })
	local rateText = text(manaCard, "", 16, rgb(190, 176, 226), { Position = UDim2.fromOffset(16, 64), Size = UDim2.new(1, -32, 0, 18), TextXAlignment = Enum.TextXAlignment.Left })

	local goalCard = make("Frame", { Position = UDim2.fromOffset(16, 116), Size = UDim2.fromOffset(270, 58), BackgroundColor3 = rgb(74, 48, 18), BackgroundTransparency = 0.05 }, hud)
	round(goalCard, 12)
	stroke(goalCard, GOLD, 2)
	text(goalCard, "NEXT", 13, GOLD, { Position = UDim2.fromOffset(16, 6), Size = UDim2.fromOffset(100, 14), TextXAlignment = Enum.TextXAlignment.Left })
	local goalText = text(goalCard, "", 17, WHITE, { Position = UDim2.fromOffset(16, 20), Size = UDim2.new(1, -28, 0, 34), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.None })

	local targetCard = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 16), Size = UDim2.fromOffset(380, 56), BackgroundColor3 = INK, BackgroundTransparency = 0.1, Visible = false }, hud)
	round(targetCard, 12)
	stroke(targetCard, rgb(190, 60, 84), 2)
	local targetName = text(targetCard, "", 18, WHITE, { Position = UDim2.fromOffset(14, 6), Size = UDim2.new(0.6, -14, 0, 20), TextXAlignment = Enum.TextXAlignment.Left })
	local targetHp = text(targetCard, "", 16, rgb(255, 190, 200), { Position = UDim2.new(0.6, 0, 0, 6), Size = UDim2.new(0.4, -14, 0, 20), TextXAlignment = Enum.TextXAlignment.Right })
	local track = make("Frame", { Position = UDim2.new(0, 14, 0, 32), Size = UDim2.new(1, -28, 0, 12), BackgroundColor3 = rgb(70, 24, 44) }, targetCard)
	round(track, 6)
	local hpFill = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(255, 84, 104) }, track)
	round(hpFill, 6)

	-- Repeats an action while a button or key is held, so nobody has to tap hundreds of times.
	local held: { [string]: boolean } = {}
	local function hold(name: string, action: () -> ())
		if held[name] then
			return
		end
		held[name] = true
		task.spawn(function()
			while held[name] do
				action()
				task.wait(0.2)
			end
		end)
	end
	local function release(name: string)
		held[name] = nil
	end
	local function holdButton(b: TextButton, name: string, action: () -> ())
		b.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				hold(name, action)
				local changed: RBXScriptConnection
				changed = input.Changed:Connect(function() -- fires even if the finger slides off the button
					if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
						release(name)
						changed:Disconnect()
					end
				end)
			end
		end)
	end
	UserInputService.WindowFocusReleased:Connect(function()
		table.clear(held)
	end)
	local tryCast: (slot: number) -> ()

	local slots: { { button: TextButton, badge: Frame, name: TextLabel, shade: Frame, timer: TextLabel } } = {}
	local bar = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(4 * 92 + 3 * 10, 92), BackgroundTransparency = 1 }, hud)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, bar)
	for i = 1, 4 do
		local b = button(bar, { Size = UDim2.fromOffset(92, 92), LayoutOrder = i, Text = "", BackgroundColor3 = INK, ClipsDescendants = true }, function() end)
		holdButton(b, "slot" .. i, function()
			tryCast(i)
		end)
		round(b, 14)
		stroke(b, LINE, 2)
		local badge = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(40, 40), Rotation = 45, Visible = false }, b)
		round(badge, 7)
		local name = text(b, "Empty", 14, WHITE, { Position = UDim2.new(0, 5, 1, -30), Size = UDim2.new(1, -10, 0, 26), TextWrapped = true, TextScaled = true })
		make("UITextSizeConstraint", { MaxTextSize = 14, MinTextSize = 9 }, name)
		local shade = make("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.35, ZIndex = 3 }, b)
		round(shade, 14)
		local timer = text(b, "", 26, WHITE, { Size = UDim2.fromScale(1, 1), ZIndex = 4 })
		text(b, tostring(i), 14, GOLD, { Position = UDim2.fromOffset(7, 5), Size = UDim2.fromOffset(16, 16), Visible = UserInputService.KeyboardEnabled })
		slots[i] = { button = b, badge = badge, name = name, shade = shade, timer = timer }
	end

	local train = button(hud, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -120), Size = UDim2.fromOffset(250, 58), BackgroundColor3 = rgb(126, 64, 226), Text = "" }, function() end)
	holdButton(train, "train", callbacks.train)
	round(train, 29)
	stroke(train, rgb(206, 164, 255), 2)
	text(train, "Hold to train", 23, WHITE, { Position = UDim2.fromOffset(0, 7), Size = UDim2.new(1, 0, 0, 24) })
	local trainGain = text(train, "", 16, rgb(236, 220, 255), { Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 0, 18) })

	local toast = text(hud, "", 22, WHITE, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 88), Size = UDim2.fromOffset(520, 40), TextTransparency = 1 })
	local toastStroke = make("UIStroke", { Color = INK, Thickness = 3, Transparency = 1 }, toast)

	------------------------------------------------------------------------------------------------
	-- Panels
	------------------------------------------------------------------------------------------------
	-- The core scripts may not be ready yet, hence pcall.
	local function playerList(shown: boolean)
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, shown)
	end
	local openPanel: Frame? = nil
	local function show(panel: Frame?)
		if openPanel then
			openPanel.Visible = false
		end
		openPanel = if panel ~= openPanel then panel else nil
		if openPanel then
			local scale = openPanel:FindFirstChildOfClass("UIScale") :: UIScale
			scale.Scale = 0.85
			openPanel.Visible = true
			TweenService:Create(scale, OPEN, { Scale = 1 }):Play()
		end
		hud.Visible = openPanel == nil
		playerList(openPanel == nil) -- it would cover the Close button
	end
	local function panel(width: number, height: number, color: Color3): Frame
		local f = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(width, height), BackgroundColor3 = color, Visible = false, Active = true }, modal)
		round(f, 18)
		make("UIScale", {}, f)
		local close = button(f, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(76, 44), Text = "Close", BackgroundColor3 = rgb(156, 48, 74), ZIndex = 5 }, function()
			show(nil)
		end)
		round(close, 10)
		return f
	end

	-- Spellbook: spells on the left page, fusion on the right page.
	local book = panel(940, 600, rgb(66, 30, 98))
	stroke(book, GOLD, 4)
	local function page(x: number): Frame
		local f = make("Frame", { Position = UDim2.fromOffset(x, 22), Size = UDim2.fromOffset(446, 556), BackgroundColor3 = PAGE }, book)
		round(f, 8)
		return f
	end
	local left, right = page(22), page(472)
	text(left, "Spellbook", 34, PAGE_TEXT, { FontFace = TITLE, Position = UDim2.fromOffset(20, 10), Size = UDim2.fromOffset(300, 40), TextXAlignment = Enum.TextXAlignment.Left })
	local list = make("ScrollingFrame", { Position = UDim2.fromOffset(14, 56), Size = UDim2.new(1, -28, 0, 378), BackgroundTransparency = 1, ScrollBarThickness = 6, ScrollBarImageColor3 = PAGE_TEXT, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, left)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	local equipHint = text(left, "Pick a spell, then choose its slot", 18, PAGE_TEXT, { Position = UDim2.fromOffset(20, 442), Size = UDim2.new(1, -40, 0, 24), TextXAlignment = Enum.TextXAlignment.Left })
	local refresh: () -> ()
	for i = 1, 4 do
		local b = button(left, { Position = UDim2.fromOffset(20 + (i - 1) * 103, 476), Size = UDim2.fromOffset(95, 56), Text = `Slot {i}`, BackgroundColor3 = NIGHT }, function()
			if selected then
				callbacks.equip(i, selected)
			end
		end)
		round(b, 10)
	end

	text(right, "Fusion", 34, PAGE_TEXT, { FontFace = TITLE, Position = UDim2.fromOffset(20, 10), Size = UDim2.fromOffset(300, 40), TextXAlignment = Enum.TextXAlignment.Left })
	text(right, "Choose two elements to fuse", 18, PAGE_TEXT, { Position = UDim2.fromOffset(20, 52), Size = UDim2.new(1, -40, 0, 22), TextXAlignment = Enum.TextXAlignment.Left })
	local picks: { [string]: UIStroke } = {}
	for i, id in Elements.ORDER do
		local col, row = (i - 1) % 3, (i - 1) // 3
		local b = button(right, { Position = UDim2.fromOffset(20 + col * 138, 88 + row * 100), Size = UDim2.fromOffset(130, 90), Text = "", BackgroundColor3 = PAGE_DARK }, function()
			local at = table.find(pair, id)
			if at then
				table.remove(pair, at)
			else
				if #pair == 2 then
					table.remove(pair, 1)
				end
				table.insert(pair, id)
			end
			refresh()
		end)
		round(b, 12)
		local gem = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 13), Size = UDim2.fromOffset(34, 34), Rotation = 45 }, b)
		round(gem, 6)
		paint(gem, id)
		text(b, id, 18, PAGE_TEXT, { Position = UDim2.new(0, 0, 1, -30), Size = UDim2.new(1, 0, 0, 24) })
		picks[id] = stroke(b, PAGE_TEXT, 0)
	end
	local preview = make("Frame", { Position = UDim2.fromOffset(20, 296), Size = UDim2.new(1, -40, 0, 160), BackgroundColor3 = INK }, right)
	round(preview, 14)
	local fused = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 22), Size = UDim2.fromOffset(50, 50), Rotation = 45, Visible = false }, preview)
	round(fused, 9)
	local fusedName = text(preview, "", 26, WHITE, { FontFace = TITLE, Position = UDim2.fromOffset(10, 90), Size = UDim2.new(1, -20, 0, 32) })
	local fusedNote = text(preview, "", 17, rgb(200, 186, 232), { Position = UDim2.fromOffset(10, 124), Size = UDim2.new(1, -20, 0, 22) })
	local fuse = button(right, { Position = UDim2.fromOffset(20, 472), Size = UDim2.new(1, -40, 0, 60), Text = "Fuse", TextSize = 24, BackgroundColor3 = rgb(126, 64, 226) }, function()
		if #pair == 2 then
			callbacks.combine(pair[1], pair[2])
		end
	end)
	round(fuse, 14)

	-- Ascension
	local ascend = panel(500, 340, INK)
	stroke(ascend, GOLD, 3)
	text(ascend, "Ascension", 36, GOLD, { FontFace = TITLE, Position = UDim2.fromOffset(24, 14), Size = UDim2.fromOffset(340, 44), TextXAlignment = Enum.TextXAlignment.Left })
	local ascendInfo = text(ascend, "", 20, WHITE, { Position = UDim2.fromOffset(24, 76), Size = UDim2.new(1, -48, 0, 110), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top })
	local ascendTrack = make("Frame", { Position = UDim2.fromOffset(24, 204), Size = UDim2.new(1, -48, 0, 18), BackgroundColor3 = NIGHT }, ascend)
	round(ascendTrack, 9)
	local ascendFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GOLD }, ascendTrack)
	round(ascendFill, 9)
	local ascendButton = button(ascend, { Position = UDim2.fromOffset(24, 246), Size = UDim2.new(1, -48, 0, 66), Text = "", TextSize = 24 }, callbacks.ascend)
	round(ascendButton, 14)

	-- Travel
	local travel = panel(460, 388, INK)
	stroke(travel, rgb(120, 200, 255), 3)
	text(travel, "Travel", 36, rgb(170, 222, 255), { FontFace = TITLE, Position = UDim2.fromOffset(24, 14), Size = UDim2.fromOffset(300, 44), TextXAlignment = Enum.TextXAlignment.Left })
	local travelButtons: { TextButton } = {}
	for i = 0, 3 do
		local b = button(travel, { Position = UDim2.fromOffset(24, 76 + i * 74), Size = UDim2.new(1, -48, 0, 64), Text = "Academy", TextSize = 22, BackgroundColor3 = rgb(26, 74, 118) }, function()
			local place = latest and latest.regions[i]
			if i == 0 or (place and place.unlocked) then
				show(nil)
				callbacks.travel(i)
			else
				callbacks.sound("Error")
			end
		end)
		round(b, 12)
		travelButtons[i] = b
	end

	local panels: { [string]: Frame } = { Spellbook = book, Travel = travel, Ascend = ascend }
	for i, entry in { { "Spellbook", book, rgb(66, 30, 98) }, { "Travel", travel, rgb(26, 74, 118) }, { "Ascend", ascend, rgb(128, 88, 22) } } :: { { any } } do
		local b = button(hud, { Position = UDim2.fromOffset(16, 186 + (i - 1) * 58), Size = UDim2.fromOffset(150, 52), Text = entry[1], BackgroundColor3 = entry[3] }, function()
			show(entry[2])
		end)
		round(b, 12)
		stroke(b, GOLD, 2)
	end

	------------------------------------------------------------------------------------------------
	-- Rendering
	------------------------------------------------------------------------------------------------
	local rows: { [string]: { button: TextButton, badge: Frame, name: TextLabel, info: TextLabel, fill: Frame, outline: UIStroke } } = {}

	local function rowFor(spell: Spell)
		local row = rows[spell.id]
		if row then
			return row
		end
		local b = button(list, { Size = UDim2.new(1, -12, 0, 62), Text = "", BackgroundColor3 = PAGE_DARK }, function()
			selected = spell.id
			refresh()
		end)
		round(b, 10)
		local badge = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 32, 0.5, 0), Size = UDim2.fromOffset(28, 28), Rotation = 45 }, b)
		round(badge, 5)
		paint(badge, spell.element, spell.element2)
		local name = text(b, "", 20, PAGE_TEXT, { Position = UDim2.fromOffset(64, 7), Size = UDim2.new(1, -76, 0, 22), TextXAlignment = Enum.TextXAlignment.Left })
		local info = text(b, "", 15, PAGE_TEXT, { Position = UDim2.fromOffset(64, 29), Size = UDim2.new(1, -76, 0, 16), TextXAlignment = Enum.TextXAlignment.Left })
		local progress = make("Frame", { Position = UDim2.new(0, 64, 1, -13), Size = UDim2.new(1, -76, 0, 6), BackgroundColor3 = rgb(190, 168, 132) }, b)
		round(progress, 3)
		local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = rgb(126, 64, 226) }, progress)
		round(fill, 3)
		local created = { button = b, badge = badge, name = name, info = info, fill = fill, outline = stroke(b, rgb(126, 64, 226), 0) }
		rows[spell.id] = created
		return created
	end

	local function find(id: string | false | nil): Spell?
		if latest and id then
			for _, spell in latest.spells do
				if spell.id == id then
					return spell
				end
			end
		end
		return nil
	end

	function tryCast(slot: number)
		local spell = latest and find(latest.equipped[slot])
		if spell and workspace:GetServerTimeNow() >= (spell.readyAt or 0) then
			callbacks.cast(slot)
		end
	end

	local function updateCooldowns()
		local state = latest
		if not state then
			return
		end
		local now = workspace:GetServerTimeNow()
		for i, slot in slots do
			local spell = find(state.equipped[i])
			local remaining = if spell and spell.readyAt then math.max(0, spell.readyAt - now) else 0
			local full = if spell then math.max(spell.cooldown, 0.01) else 1
			slot.shade.Size = UDim2.fromScale(1, math.clamp(remaining / full, 0, 1))
			slot.timer.Text = if remaining > 0 then string.format("%.1f", remaining) else ""
		end
	end

	function refresh()
		local state = latest
		if not state then
			return
		end
		local n = VFX.compact
		manaText.Text = n(state.mana)
		rateText.Text = `+{n(state.manaPerSecond)} per second   x{n(state.multiplier)}`
		trainGain.Text = `+{n(state.manaPerTrain)}`

		goalText.Text = state.goal
		for i, place in state.regions do
			local b = travelButtons[i]
			if b then
				b.Text = if place.unlocked then place.name else `Defeat the boss of {state.regions[i - 1].name}`
				b.TextSize = if place.unlocked then 22 else 17
				b.BackgroundColor3 = if place.unlocked then rgb(26, 74, 118) else NIGHT
				b.TextTransparency = if place.unlocked then 0 else 0.35
			end
		end

		local target = state.target
		targetCard.Visible = target ~= nil
		if target then
			targetName.Text = `{target.name}  ({target.element})`
			hpFill.BackgroundColor3 = Elements.get(target.element).main
			targetHp.Text = `{n(math.max(0, target.hp))} / {n(target.maxHp)}`
			TweenService:Create(hpFill, QUICK, { Size = UDim2.fromScale(math.clamp(target.hp / math.max(target.maxHp, 1), 0, 1), 1) }):Play()
		end

		for i, slot in slots do
			local spell = find(state.equipped[i])
			slot.badge.Visible = spell ~= nil
			slot.name.Text = if spell then spell.name else "Empty"
			if spell then
				paint(slot.badge, spell.element, spell.element2)
			end
		end
		updateCooldowns()

		for order, spell in state.spells do
			local row = rowFor(spell)
			row.button.LayoutOrder = if spell.unlocked then order else order + 1000
			row.button.BackgroundTransparency = if spell.unlocked then 0 else 0.55
			row.name.Text = if spell.unlocked then spell.name else "Undiscovered"
			row.info.Text = if spell.unlocked then `Mastery {spell.mastery}   {spell.note or elementsText(spell)}` else elementsText(spell)
			row.fill.Size = UDim2.fromScale(math.clamp(spell.masteryProgress, 0, 1), 1)
			row.outline.Thickness = if spell.id == selected then 3 else 0
		end
		local chosen = find(selected)
		equipHint.Text = if not chosen
			then "Pick a spell, then choose its slot"
			elseif not chosen.unlocked then "Discover this spell first"
			else `Put {chosen.name} in:`

		for id, outline in picks do
			outline.Thickness = if table.find(pair, id) then 4 else 0
		end
		fused.Visible = #pair == 2
		if #pair == 2 then
			paint(fused, pair[1], pair[2])
			local known: Spell? = nil
			for _, spell in state.spells do
				if spell.unlocked and samePair(spell, pair[1], pair[2]) then
					known = spell
				end
			end
			fusedName.Text = if known then known.name else "Unknown spell"
			fusedNote.Text = if known then known.note or "Already in your spellbook" else `{pair[1]} + {pair[2]}`
			fuse.Text = if known then "Discovered" else `Fuse for {n(state.fusionCost)} mana`
			fuse.BackgroundColor3 = if not known and state.mana >= state.fusionCost then rgb(126, 64, 226) else rgb(120, 110, 130)
		else
			fusedName.Text = "Choose two"
			fusedNote.Text = `{#pair} of 2 chosen`
			fuse.Text = "Fuse"
			fuse.BackgroundColor3 = rgb(120, 110, 130)
		end

		local enoughMana = state.mana >= state.ascendCost
		local ready = if state.canAscend ~= nil then state.canAscend else enoughMana
		ascendInfo.Text = `Ascensions: {state.ascensions}\nMana and damage bonus: x{n(state.multiplier)}, next x{n(state.nextMultiplier)}\n\nYou keep your fusions and regions. Mana and mastery start over, and the bonus is permanent.`
		ascendFill.Size = UDim2.fromScale(math.clamp(state.mana / math.max(state.ascendCost, 1), 0, 1), 1)
		ascendButton.Text = if ready then "Ascend now" elseif enoughMana then "Defeat a boss first" else `Needs {n(state.ascendCost)} mana`
		ascendButton.BackgroundColor3 = if ready then rgb(184, 126, 28) else NIGHT
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		local slot = table.find(SLOT_KEYS, input.KeyCode)
		if slot then
			hold("slot" .. slot, function()
				tryCast(slot)
			end)
		elseif input.KeyCode == Enum.KeyCode.F then
			hold("train", callbacks.train)
		elseif input.KeyCode == Enum.KeyCode.B then
			show(book)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		local slot = table.find(SLOT_KEYS, input.KeyCode)
		if slot then
			release("slot" .. slot)
		elseif input.KeyCode == Enum.KeyCode.F then
			release("train")
		end
	end)

	gui.Parent = playerGui
	fit()
	task.spawn(function()
		while gui.Parent do
			updateCooldowns()
			task.wait(0.1)
		end
	end)

	local toastId = 0
	local handle = {}

	function handle.render(state: State)
		latest = state
		refresh()
	end

	function handle.notify(message: string)
		toastId += 1
		local id = toastId
		toast.Text = message
		toast.TextTransparency = 0
		toastStroke.Transparency = 0
		task.delay(2.2, function()
			if id == toastId then
				local out = TweenInfo.new(0.4)
				TweenService:Create(toast, out, { TextTransparency = 1 }):Play()
				TweenService:Create(toastStroke, out, { Transparency = 1 }):Play()
			end
		end)
	end

	-- Anime-style cut-in for a new fusion: two colour blades slam together, then the name lands.
	function handle.fusionReveal(spellName: string, elementA: string, elementB: string, note: string?)
		show(nil)
		table.clear(pair)
		refresh()
		splash:ClearAllChildren()
		local dim = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK, BackgroundTransparency = 0.35 }, splash)
		local slam = TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		for i, id in { elementA, elementB } do
			local side = if i == 1 then -1 else 1
			local blade = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + side * 1.5, 0.5 + side * 0.09), Size = UDim2.fromScale(1.5, 0.18), Rotation = -7, BackgroundColor3 = Elements.get(id).main }, splash)
			stroke(blade, Elements.get(id).light, 4)
			TweenService:Create(blade, slam, { Position = UDim2.fromScale(0.5, 0.5 + side * 0.09) }):Play()
		end
		local title = text(splash, spellName, 20, WHITE, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.8, 0.2), Rotation = -7, TextScaled = true, FontFace = Font.fromEnum(Enum.Font.Bangers), ZIndex = 3, Visible = false })
		make("UIStroke", { Color = INK, Thickness = 5 }, title)
		if note then
			local caption = text(splash, note, 26, WHITE, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.74), Size = UDim2.fromScale(0.8, 0.07), TextScaled = true, ZIndex = 3 })
			make("UIStroke", { Color = INK, Thickness = 3 }, caption)
		end
		local pop = make("UIScale", { Scale = 2.4 }, title)
		task.delay(0.24, function()
			if title.Parent then
				title.Visible = true
				TweenService:Create(pop, OPEN, { Scale = 1 }):Play()
			end
		end)
		task.delay(2.4, function()
			if dim.Parent then -- a newer reveal may already have replaced this one
				splash:ClearAllChildren()
			end
		end)
	end

	-- Name card for entering a region, a boss victory or an ascension.
	local bannerCard: Frame? = nil
	function handle.banner(titleText: string, subtitle: string, victory: boolean?)
		if victory and openPanel then
			show(nil)
		end
		if bannerCard then
			bannerCard:Destroy()
		end
		local color = if victory then GOLD else WHITE
		local card = make("CanvasGroup", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromScale(0.75, 0.24), BackgroundTransparency = 1, GroupTransparency = 1, ZIndex = 4 }, gui)
		bannerCard = card
		for _, line in { { titleText, 0, 0.62, TITLE, color }, { subtitle, 0.68, 0.24, BODY, WHITE } } :: { { any } } do
			local label = text(card, line[1], 20, line[5], { Position = UDim2.fromScale(0, line[2]), Size = UDim2.fromScale(1, line[3]), TextScaled = true, FontFace = line[4] })
			make("UIStroke", { Color = INK, Thickness = 3 }, label)
		end
		local rule = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.64), Size = UDim2.new(0, 0, 0, 3), BackgroundColor3 = color }, card)
		TweenService:Create(card, TweenInfo.new(0.35), { GroupTransparency = 0 }):Play()
		TweenService:Create(rule, TweenInfo.new(0.7, Enum.EasingStyle.Quint), { Size = UDim2.new(0.6, 0, 0, 3) }):Play()
		task.delay(if victory then 3.4 else 2.2, function()
			if card.Parent then
				TweenService:Create(card, TweenInfo.new(0.5), { GroupTransparency = 1 }):Play()
				task.wait(0.5)
				card:Destroy()
				if bannerCard == card then
					bannerCard = nil
				end
			end
		end)
	end

	function handle.open(panelName: string)
		local wanted = panels[panelName]
		if wanted and wanted ~= openPanel then
			show(wanted)
		end
	end

	function handle.title(onPlay: () -> ())
		hud.Visible = false
		playerList(false)
		local screen = make("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 6 }, overlay)
		local shade = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK }, screen)
		make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.75), NumberSequenceKeypoint.new(0.5, 0.7), NumberSequenceKeypoint.new(1, 0.1) }) }, shade)
		for _, line in { { "Spellbound", 0.2, 0.2, WHITE }, { "Ascension", 0.38, 0.13, GOLD } } :: { { any } } do
			local label = text(screen, line[1], 20, line[4], { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, line[2]), Size = UDim2.fromScale(0.8, line[3]), TextScaled = true, FontFace = TITLE })
			make("UIStroke", { Color = INK, Thickness = 4 }, label)
		end
		text(screen, "Six elements. Fifteen fusions. One torn spellbook.", 22, WHITE, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromScale(0.8, 0.05), TextScaled = true })
		local play: TextButton
		play = button(screen, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.75), Size = UDim2.fromScale(0.26, 0.12), Text = "Play", TextScaled = true, FontFace = TITLE, BackgroundColor3 = rgb(126, 64, 226) }, function()
			play.Active = false
			play.Interactable = false
			TweenService:Create(screen, TweenInfo.new(0.5), { GroupTransparency = 1 }):Play()
			task.delay(0.5, function()
				screen:Destroy()
				hud.Visible = true
				playerList(true)
			end)
			onPlay()
		end)
		make("UICorner", { CornerRadius = UDim.new(0.3, 0) }, play)
		make("UIPadding", { PaddingTop = UDim.new(0.16, 0), PaddingBottom = UDim.new(0.16, 0) }, play)
		stroke(play, GOLD, 3)
	end

	return handle
end

return UI
