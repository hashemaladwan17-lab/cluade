--!strict
-- UI kit: near-black panels, thin lines, condensed capitals. Your army's colour marks what is selected,
-- gold marks pay.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Config = require(ReplicatedStorage.War.Config)
local Guns = require(ReplicatedStorage.War.Guns)
local rgb = Color3.fromRGB

local Ui = {}

Ui.C = {
	Ink = rgb(9, 10, 12),
	Panel = rgb(20, 22, 27),
	Line = rgb(58, 62, 70),
	Text = rgb(236, 236, 230),
	Sub = rgb(150, 154, 160),
	Accent = rgb(214, 176, 92),
	Bad = rgb(206, 70, 58),
	Good = rgb(116, 196, 112),
}
Ui.Head = Font.fromEnum(Enum.Font.Oswald)
Ui.Head.Weight = Enum.FontWeight.Bold
Ui.Body = Font.fromEnum(Enum.Font.RobotoCondensed)

function Ui.team(team: any): Color3
	local t = Config.Teams[team or ""]
	return if t then t.Color else Ui.C.Sub
end
function Ui.letter(sector: number): string
	return string.char(64 + sector)
end

function Ui.new(class: string, props: { [string]: any }?, children: { Instance }?): any
	local inst: any = Instance.new(class :: any)
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
	end
	if inst:IsA("TextLabel") or inst:IsA("TextButton") then
		inst.BackgroundTransparency = 1
		inst.TextColor3 = Ui.C.Text
		inst.FontFace = Ui.Body
		inst.TextSize = 18
		inst.Text = ""
	end
	if inst:IsA("GuiButton") then
		inst.AutoButtonColor = false
	end
	local parent = nil
	for k, v in props or {} do
		if k == "Parent" then
			parent = v
		else
			inst[k] = v
		end
	end
	for _, c in children or {} do
		c.Parent = inst
	end
	inst.Parent = parent
	return inst
end

function Ui.stroke(color: Color3, thick: number?): UIStroke
	return Ui.new("UIStroke", { Color = color, Thickness = thick or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end
function Ui.list(dir: Enum.FillDirection, gap: number, h: Enum.HorizontalAlignment?, v: Enum.VerticalAlignment?): UIListLayout
	return Ui.new("UIListLayout", { FillDirection = dir, Padding = UDim.new(0, gap), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = h or Enum.HorizontalAlignment.Left, VerticalAlignment = v or Enum.VerticalAlignment.Top })
end

-- Left-aligned text with a soft shadow, so it reads over snow or sky.
function Ui.text(parent: Instance?, text: string, size: number, props: { [string]: any }?): TextLabel
	local label = Ui.new("TextLabel", { Text = text, TextSize = size, Size = UDim2.new(1, 0, 0, size + 4), TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0.75, Parent = parent })
	for k, v in props or {} do
		(label :: any)[k] = v
	end
	return label
end

-- Designed at 1280x720 and scaled to the screen around its own anchor point. On a phone that would be too small to read,
-- so there it grows as far as it fits, up to `most` (1 is the size it was drawn at).
local clusters: { { Scale: UIScale, Parent: GuiBase2d, Size: Vector2, Most: number } } = {}
local function room(): Vector2
	local cam = workspace.CurrentCamera
	return if cam and cam.ViewportSize.X > 10 then cam.ViewportSize else Vector2.new(1280, 720)
end
-- What somebody plays with: "Keys" and a mouse, a "Pad" or "Touch".
function Ui.input(): string
	local kind = UserInputService.PreferredInput
	return if kind == Enum.PreferredInput.Touch then "Touch" elseif kind == Enum.PreferredInput.Gamepad then "Pad" else "Keys"
end
-- Texts name what they ask you to press by what it does, "<Mark>": on a keyboard, a gamepad, and as a button on the screen.
local KEYS: { [string]: { any } } = {
	Gadget = { "T", Enum.KeyCode.DPadLeft, "gadget button" },
	Aim = { "Right mouse button", Enum.KeyCode.ButtonL2, "AIM" },
	Run = { "Shift", Enum.KeyCode.ButtonL3, "RUN" },
	Crouch = { "C", Enum.KeyCode.ButtonB, "CROUCH" },
	Reload = { "R", Enum.KeyCode.ButtonX, "RELOAD" },
	Swap = { "X", Enum.KeyCode.ButtonY, "SWAP GUN" },
	Frag = { "G", Enum.KeyCode.ButtonR1, "GRENADE" },
	Bandage = { "H", Enum.KeyCode.DPadUp, "BANDAGE" },
	Mark = { "V", Enum.KeyCode.DPadRight, "MARK" },
	Orders = { "J", Enum.KeyCode.DPadRight, "MARK" }, -- without a key of its own it is one of the things the mark button opens
	Map = { "M", Enum.KeyCode.ButtonSelect, "tap the small map" },
	Fix = { "R", Enum.KeyCode.DPadUp, "REPAIR" },
	Leave = { "F", Enum.KeyCode.ButtonY, "GET OUT" },
}
local PAD: { [string]: string } = { DPadUp = "D-pad up", DPadDown = "D-pad down", DPadLeft = "D-pad left", DPadRight = "D-pad right", ButtonL3 = "left stick in", ButtonSelect = "View" }
function Ui.pad(code: Enum.KeyCode): string
	return PAD[code.Name] or (UserInputService:GetStringForKeyCode(code):gsub("^Button", ""))
end
function Ui.keys(text: string): string
	local with = Ui.input()
	return (text:gsub("<(%a+)>", function(what)
		local key = KEYS[what]
		return if not key then "<" .. what .. ">" elseif with == "Pad" then Ui.pad(key[2]) elseif with == "Touch" then key[3] else key[1]
	end))
end
function Ui.phone(): boolean
	return room().Y < 500
end
local function rescale()
	local view, phone = room(), Ui.phone()
	local plain = math.clamp(math.min(view.X / 1280, view.Y / 720), 0.5, 1.8)
	for _, c in clusters do
		local area = c.Parent.AbsoluteSize -- less than the screen where a phone has a notch
		area = if area.X > 10 then area else view
		c.Scale.Scale = if phone then math.max(plain, math.min(c.Most, (area.X - 8) / c.Size.X, (area.Y - 8) / c.Size.Y)) else plain
	end
end
function Ui.cluster(parent: GuiBase2d, anchor: Vector2, pos: UDim2, size: Vector2, most: number?): Frame
	local f = Ui.new("Frame", { BackgroundTransparency = 1, AnchorPoint = anchor, Position = pos, Size = UDim2.fromOffset(size.X, size.Y), Parent = parent })
	table.insert(clusters, { Scale = Ui.new("UIScale", { Parent = f }), Parent = parent, Size = size, Most = most or 0.72 })
	rescale()
	return f
end
function Ui.resize(cluster: Frame, size: Vector2) -- a page that is laid out anew
	cluster.Size = UDim2.fromOffset(size.X, size.Y)
	for _, c in clusters do
		c.Size = if c.Scale.Parent == cluster then size else c.Size
	end
	rescale()
end
-- Called now, and again whenever a phone turns out to be one or a window is pulled smaller.
local fits: { (boolean) -> () } = {}
function Ui.fit(fn: (boolean) -> ())
	table.insert(fits, fn)
	fn(Ui.phone())
end
local was = Ui.phone()
local function resized()
	if Ui.phone() ~= was then
		was = not was
		for _, fn in fits do
			fn(was)
		end
	end
	rescale()
	task.defer(rescale) -- the areas inside the notch follow a moment later
end
local function watch()
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(resized)
	end
	resized()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watch)
watch()

-- On a gamepad one button of a page is always the chosen one: of those in `root` the one closest to where the last one
-- was, or `first`. Without a root there is none.
GuiService.AutoSelectGuiEnabled = false -- its button opens the map here
local chosen = Vector2.zero
function Ui.focus(root: Instance?, first: GuiButton?)
	local now = GuiService.SelectedObject
	if not root or Ui.input() ~= "Pad" then
		GuiService.SelectedObject = nil
		return
	elseif now and now:IsDescendantOf(root) then
		chosen = now.AbsolutePosition
		return
	end
	local best, near = first, math.huge
	local function seek(at: Instance)
		for _, child in at:GetChildren() do
			if child:IsA("GuiObject") and child.Visible then
				local d = (child.AbsolutePosition - chosen).Magnitude
				if child:IsA("GuiButton") and child.Selectable and d < near then
					best, near = child, d
				end
				seek(child)
			end
		end
	end
	if not first then
		seek(root)
	end
	GuiService.SelectedObject = best
end

function Ui.tween(inst: Instance, time: number, goal: { [string]: any }): Tween
	local t = TweenService:Create(inst, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

function Ui.button(parent: Instance, text: string, size: UDim2, strong: boolean, onClick: () -> ()): TextButton
	local fill = if strong then Ui.C.Accent else Ui.C.Panel
	local b = Ui.new("TextButton", { Text = text, TextSize = 18, FontFace = Ui.Head, TextColor3 = if strong then Ui.C.Ink else Ui.C.Text, BackgroundTransparency = if strong then 0 else 0.2, BackgroundColor3 = fill, Size = size, Parent = parent }, { Ui.stroke(if strong then Ui.C.Accent else Ui.C.Line) })
	b.MouseEnter:Connect(function()
		Ui.tween(b, 0.1, { BackgroundColor3 = fill:Lerp(Color3.new(1, 1, 1), 0.16) })
	end)
	b.MouseLeave:Connect(function()
		Ui.tween(b, 0.15, { BackgroundColor3 = fill })
	end)
	b.Activated:Connect(onClick)
	return b
end

local function shown(on: GuiObject): boolean
	local at: Instance? = on
	while at and at:IsA("GuiObject") do
		if not at.Visible then
			return false
		end
		at = at.Parent
	end
	return at ~= nil and at:IsA("ScreenGui") and at.Enabled
end

-- Something you turn by dragging across `on`, or with the right stick: `get` tells where it stands, `set` takes the
-- new yaw and pitch.
function Ui.turn(on: GuiButton, get: () -> (number, number), set: (number, number) -> ())
	local stick, turning = Vector3.zero, false
	UserInputService.InputChanged:Connect(function(input)
		if input.KeyCode ~= Enum.KeyCode.Thumbstick2 then
			return
		end
		stick = input.Position
		if turning then
			return
		end
		turning = true
		while stick.Magnitude > 0.2 and shown(on) do
			local dt = RunService.RenderStepped:Wait()
			local yaw, pitch = get()
			set(yaw - stick.X * dt * 2.5, pitch - stick.Y * dt * 1.5)
		end
		turning = false
	end)
	on.InputBegan:Connect(function(input)
		local touch = input.UserInputType == Enum.UserInputType.Touch
		if not touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		local function point(): Vector2
			return if touch then Vector2.new(input.Position.X, input.Position.Y) else UserInputService:GetMouseLocation()
		end
		local from, yaw, pitch = point(), get()
		while input.UserInputState ~= Enum.UserInputState.End and on.Visible and on:IsDescendantOf(game) do
			local by = point() - from
			set(yaw - by.X * 0.008, pitch + by.Y * 0.006)
			RunService.RenderStepped:Wait()
		end
	end)
end

-- A number to set: a line to drag along, and a button at either end for a thumb or a gamepad.
function Ui.slider(parent: Instance, at: Vector2, long: number, low: number, high: number, step: number, get: () -> number, set: (number) -> ())
	local track = Ui.new("TextButton", { Size = UDim2.fromOffset(long, 30), Position = UDim2.fromOffset(at.X + 38, at.Y), Parent = parent })
	local line = Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 3), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), BackgroundColor3 = Ui.C.Line, Parent = track })
	local fill = Ui.new("Frame", { BackgroundColor3 = Ui.C.Accent, Parent = line })
	local knob = Ui.new("Frame", { Size = UDim2.fromOffset(8, 20), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Ui.C.Text, Parent = track })
	local function put(n: number)
		set(math.clamp(math.round(n / step) * step, low, high))
		local share = (get() - low) / (high - low)
		fill.Size, knob.Position = UDim2.fromScale(share, 1), UDim2.fromScale(share, 0.5)
	end
	put(get())
	for i, sign in { "-", "+" } do
		Ui.button(parent, sign, UDim2.fromOffset(30, 30), false, function()
			put(get() + (if i == 1 then -1 else 1) * math.max(step, (high - low) / 20))
		end).Position = UDim2.fromOffset(at.X + (i - 1) * (long + 46), at.Y)
	end
	track.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		while input.UserInputState ~= Enum.UserInputState.End and track:IsDescendantOf(game) do
			local x = if input.UserInputType == Enum.UserInputType.Touch then input.Position.X else UserInputService:GetMouseLocation().X
			put(low + math.clamp((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1) * (high - low))
			RunService.RenderStepped:Wait()
		end
	end)
end

-- What a vest does, in words.
function Ui.vest(id: string): string
	local v = Config.Vests[id]
	local armour, speed = math.round((1 - v.Torso) * 100), math.round((v.Speed - 1) * 100)
	return if armour == 0 then "Neither slows nor exposes you" else ("Body hits %+d%%, speed %+d%%"):format(-armour, speed)
end

-- A sector's sign: a diamond in its owner's colour with its letter.
export type Sign = { Frame: Frame, Back: Frame, Letter: TextLabel }
function Ui.sign(parent: Instance, letter: string, px: number): Sign
	local frame = Ui.new("Frame", { Size = UDim2.fromOffset(px, px), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Parent = parent })
	local back = Ui.new("Frame", { Size = UDim2.fromScale(0.72, 0.72), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = 45, Parent = frame }, { Ui.stroke(Ui.C.Text, 1) })
	local label = Ui.text(frame, letter, px * 0.58 // 1, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, FontFace = Ui.Head, ZIndex = 2 })
	return { Frame = frame, Back = back, Letter = label }
end
function Ui.paint(sign: Sign, owner: any, hot: boolean?)
	local held = Config.Teams[owner or ""] ~= nil
	local blink = hot and os.clock() % 0.7 < 0.35 -- under attack
	sign.Back.BackgroundColor3 = if held and not blink then Ui.team(owner) else Ui.C.Ink
end

-- The badge of a rank, drawn from its numbers in Config.Ranks: bars at the bottom, chevrons or stars over them.
function Ui.rank(parent: Instance, rank: number, px: number, pos: UDim2): Frame
	local r = Config.Ranks[rank]
	local f = Ui.new("Frame", { Size = UDim2.fromOffset(px, px), Position = pos, BackgroundColor3 = rgb(38, 42, 34), Parent = parent }, { Ui.stroke(Ui.C.Line) })
	local gold, thick = Ui.C.Accent, math.max(2, px * 0.075 // 1)
	local step = px * 0.17
	local y = px / 2 + ((r.Bars - 1) * step + math.max(r.Chevrons, if r.Stars > 0 then 2 else 0) * step) / 2
	for _ = 1, r.Bars do
		Ui.new("Frame", { Size = UDim2.fromOffset(px * 0.56, thick), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px / 2, y), BackgroundColor3 = gold, Parent = f })
		y -= step
	end
	for _ = 1, r.Chevrons do
		for _, side in { -1, 1 } do
			Ui.new("Frame", { Size = UDim2.fromOffset(px * 0.34, thick), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px / 2 + side * px * 0.14, y), Rotation = side * 28, BackgroundColor3 = gold, Parent = f })
		end
		y -= step
	end
	if r.Stars > 0 then
		Ui.text(f, string.rep("★", r.Stars), px * 0.3 // 1, { Size = UDim2.fromOffset(px, px * 0.34), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(0, y - step * 0.5), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = gold })
	elseif r.Chevrons + r.Bars == 0 then
		Ui.new("Frame", { Size = UDim2.fromOffset(px * 0.56, 1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Ui.C.Sub, Parent = f }) -- nothing on it yet
	end
	return f
end

-- A medal on its ribbon. Every medal has a ribbon of its own; the metal is the grade, 0 while it is not earned.
local METAL = { [0] = rgb(44, 47, 52), rgb(150, 102, 62), rgb(178, 182, 188), rgb(212, 170, 82) }
local CLOTH = { rgb(112, 40, 36), rgb(44, 66, 98), rgb(62, 82, 52), rgb(196, 186, 160), rgb(52, 52, 58), rgb(150, 112, 50) }
function Ui.medal(parent: Instance, index: number, grade: number, pos: UDim2)
	local f = Ui.new("Frame", { Size = UDim2.fromOffset(40, 62), Position = pos, BackgroundTransparency = 1, Parent = parent })
	local a, b = CLOTH[index % #CLOTH + 1], CLOTH[(index * 2 + index // #CLOTH + 1) % #CLOTH + 1]
	for i, c in { a, b, if a == b then Ui.C.Text else a, b, a } do -- five stripes
		Ui.new("Frame", { Size = UDim2.fromOffset(6, 28), Position = UDim2.fromOffset(5 + (i - 1) * 6, 0), BackgroundColor3 = if grade == 0 then c:Lerp(METAL[0], 0.75) else c, Parent = f })
	end
	local disc = Ui.new("Frame", { Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(5, 30), BackgroundColor3 = METAL[grade], Parent = f }, { Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }), Ui.stroke(METAL[grade]:Lerp(Color3.new(0, 0, 0), 0.4), 2) })
	Ui.text(disc, "★", 20, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = METAL[grade]:Lerp(Color3.new(0, 0, 0), if grade == 0 then -0.25 else 0.45) })
end

-- A gun with what is fitted to it (see Rules.code), seen from its left side.
function Ui.gun(parent: Instance, code: string, skinId: string, size: UDim2, pos: UDim2): ViewportFrame?
	local source = Guns.model(code)
	if not source then
		return nil
	end
	local vf = Ui.new("ViewportFrame", { Size = size, Position = pos, BackgroundTransparency = 1, Ambient = rgb(150, 150, 146), LightColor = rgb(255, 246, 230), LightDirection = Vector3.new(-1, -1.4, -0.4), Parent = parent })
	local model = source:Clone()
	model:PivotTo(CFrame.identity)
	local skin = Config.Skins[skinId]
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and skin and skin.Price ~= 0 then
			p.Color = p.Color:Lerp(skin.Tint, 0.55)
		end
	end
	model.Parent = vf
	local cf, box = model:GetBoundingBox()
	local long = math.max(box.X, box.Y, box.Z)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 24
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(long * 1.55, long * 0.22, -long * 0.3), cf.Position)
	cam.Parent = vf
	vf.CurrentCamera = cam
	return vf
end

function Ui.comma(n: number): string
	local s = tostring(math.floor(n))
	while true do
		local out, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
		s = out
		if k == 0 then
			return s
		end
	end
end

-- Markers that would cover each other step aside. `placed` holds the ones already drawn this frame.
function Ui.apart(placed: { Vector2 }, at: Vector2, size: Vector2, step: Vector2): Vector2
	local i = 1
	while i <= #placed do
		local gap = placed[i] - at
		if math.abs(gap.X) < size.X and math.abs(gap.Y) < size.Y then
			at += step
			i = 1
		else
			i += 1
		end
	end
	table.insert(placed, at)
	return at
end

return Ui
