--!strict
-- UI kit: colours, fonts, and helpers that keep every panel readable from phone to TV.
local TweenService = game:GetService("TweenService")
local rgb = Color3.fromRGB

local Ui = {}

Ui.C = {
	Ink = rgb(16, 20, 32),
	Panel = rgb(26, 32, 50),
	Card = rgb(40, 48, 72),
	CardHi = rgb(58, 68, 98),
	White = rgb(255, 255, 255),
	Sub = rgb(170, 182, 210),
	Gold = rgb(255, 200, 40),
	Green = rgb(62, 208, 110),
	Red = rgb(245, 74, 66),
	Blue = rgb(54, 146, 255),
}
Ui.Head = Font.fromEnum(Enum.Font.FredokaOne)
Ui.Body = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)

function Ui.new(class: string, props: { [string]: any }?, children: { Instance }?): any
	local inst: any = Instance.new(class :: any)
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
	end
	if inst:IsA("TextLabel") or inst:IsA("TextButton") then
		inst.BackgroundTransparency = 1
		inst.TextColor3 = Ui.C.White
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

function Ui.corner(r: number): UICorner
	return Ui.new("UICorner", { CornerRadius = UDim.new(0, r) })
end
function Ui.stroke(color: Color3, thick: number?, text: boolean?): UIStroke
	return Ui.new("UIStroke", { Color = color, Thickness = thick or 2, ApplyStrokeMode = if text then Enum.ApplyStrokeMode.Contextual else Enum.ApplyStrokeMode.Border })
end
function Ui.list(dir: Enum.FillDirection, gap: number, h: Enum.HorizontalAlignment?, v: Enum.VerticalAlignment?): UIListLayout
	return Ui.new("UIListLayout", { FillDirection = dir, Padding = UDim.new(0, gap), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = h or Enum.HorizontalAlignment.Center, VerticalAlignment = v or Enum.VerticalAlignment.Center })
end

function Ui.text(parent: Instance?, text: string, size: number, props: { [string]: any }?): TextLabel
	local label = Ui.new("TextLabel", { Text = text, TextSize = size, Size = UDim2.new(1, 0, 0, size + 4), Parent = parent })
	for k, v in props or {} do
		(label :: any)[k] = v
	end
	return label
end
-- Chunky title text that reads over any background.
function Ui.title(parent: Instance?, text: string, size: number, props: { [string]: any }?): TextLabel
	local label = Ui.text(parent, text, size, props)
	label.FontFace = Ui.Head
	Ui.stroke(Ui.C.Ink, math.max(2, size / 14), true).Parent = label
	return label
end

-- Designed at 1280x720 and scaled to the screen around its own anchor point.
local scales: { UIScale } = {}
local function rescale()
	local cam = workspace.CurrentCamera
	local view = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local s = math.clamp(math.min(view.X / 1280, view.Y / 720), 0.55, 1.6)
	for _, u in scales do
		u.Scale = s * (u:GetAttribute("K") or 1) :: number
	end
end
function Ui.cluster(parent: Instance, anchor: Vector2, pos: UDim2, size: Vector2): Frame
	local f = Ui.new("Frame", { BackgroundTransparency = 1, AnchorPoint = anchor, Position = pos, Size = UDim2.fromOffset(size.X, size.Y), Parent = parent })
	local u = Instance.new("UIScale")
	u.Parent = f
	table.insert(scales, u)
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

function Ui.tween(inst: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?): Tween
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

function Ui.button(parent: Instance, text: string, color: Color3, size: UDim2, onClick: () -> ()): TextButton
	local b = Ui.new("TextButton", { Text = text, TextSize = 20, BackgroundTransparency = 0, BackgroundColor3 = color, Size = size, Parent = parent, FontFace = Ui.Head }, { Ui.corner(10) })
	Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(rgb(255, 255, 255), rgb(196, 200, 214)), Parent = b })
	local scale = Ui.new("UIScale", { Parent = b })
	b.MouseEnter:Connect(function()
		Ui.tween(scale, 0.1, { Scale = 1.04 })
	end)
	b.MouseLeave:Connect(function()
		Ui.tween(scale, 0.1, { Scale = 1 })
	end)
	b.Activated:Connect(function()
		scale.Scale = 0.92
		Ui.tween(scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
		onClick()
	end)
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
