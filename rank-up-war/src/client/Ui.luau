--!strict
-- UI kit: a plain, dark, field-manual look. One accent colour, square corners, condensed type.
local TweenService = game:GetService("TweenService")
local rgb = Color3.fromRGB

local Ui = {}

Ui.C = {
	Ink = rgb(12, 13, 13),
	Panel = rgb(24, 26, 25),
	Line = rgb(74, 78, 74),
	Text = rgb(222, 222, 212),
	Sub = rgb(150, 154, 146),
	Accent = rgb(196, 164, 98),
	Bad = rgb(176, 72, 58),
	Good = rgb(132, 156, 104),
}
Ui.Head = Font.fromEnum(Enum.Font.RobotoCondensed)
Ui.Head.Weight = Enum.FontWeight.Bold
Ui.Body = Font.fromEnum(Enum.Font.RobotoCondensed)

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

return Ui
