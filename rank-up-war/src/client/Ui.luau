--!strict
-- UI kit: near-black panels, thin lines, condensed capitals. Your army's colour marks what is selected,
-- gold marks pay.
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

-- Designed at 1280x720 and scaled to the screen around its own anchor point.
local scales: { UIScale } = {}
local function rescale()
	local cam = workspace.CurrentCamera
	local view = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	for _, u in scales do
		u.Scale = math.clamp(math.min(view.X / 1280, view.Y / 720), 0.5, 1.8)
	end
end
function Ui.cluster(parent: Instance, anchor: Vector2, pos: UDim2, size: Vector2): Frame
	local f = Ui.new("Frame", { BackgroundTransparency = 1, AnchorPoint = anchor, Position = pos, Size = UDim2.fromOffset(size.X, size.Y), Parent = parent })
	table.insert(scales, Ui.new("UIScale", { Parent = f }))
	rescale()
	return f
end
local function watch()
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	end
	rescale()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watch)
watch()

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

-- Something you turn by dragging across `on`: `get` tells where it stands, `set` takes the new yaw and pitch.
function Ui.turn(on: GuiButton, get: () -> (number, number), set: (number, number) -> ())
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
