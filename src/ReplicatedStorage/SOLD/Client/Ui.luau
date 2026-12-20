-- Tiny UI construction helpers shared by the HUD, inspection prompts and the reveal.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Palette = require(ReplicatedStorage.SOLD.Shared.Palette)
local C, F = Palette.Colors, Palette.Fonts

local Ui = {}
Ui.C, Ui.F = C, F

-- new("Frame", { props }, { children })
function Ui.new(class: string, props: { [string]: any }?, children: { Instance }?): any
	local inst = Instance.new(class)
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
	end
	if inst:IsA("TextLabel") or inst:IsA("TextButton") then
		inst.BackgroundTransparency = 1
		inst.TextColor3 = C.Ivory
		inst.FontFace = F.Sans
		inst.TextSize = 16
	end
	if inst:IsA("GuiButton") then
		inst.AutoButtonColor = false
	end
	for k, v in props or {} do
		if k ~= "Parent" then
			(inst :: any)[k] = v
		end
	end
	for _, c in children or {} do
		c.Parent = inst
	end
	if props and props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

function Ui.corner(r: number): UICorner
	return Ui.new("UICorner", { CornerRadius = UDim.new(0, r) })
end

function Ui.stroke(color: Color3, transp: number, thick: number?): UIStroke
	return Ui.new("UIStroke", { Color = color, Transparency = transp, Thickness = thick or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

function Ui.pad(l: number, t: number?, r: number?, b: number?): UIPadding
	return Ui.new("UIPadding", {
		PaddingLeft = UDim.new(0, l),
		PaddingTop = UDim.new(0, t or l),
		PaddingRight = UDim.new(0, r or l),
		PaddingBottom = UDim.new(0, b or t or l),
	})
end

-- A dark glass panel: the base of every SOLD! surface.
function Ui.panel(props: { [string]: any }, children: { Instance }?): Frame
	local p = Ui.new("Frame", props, children)
	if props.BackgroundColor3 == nil then
		p.BackgroundColor3 = C.NearBlack
	end
	if props.BackgroundTransparency == nil then
		p.BackgroundTransparency = 0.12
	end
	return p
end

-- Scale a whole ScreenGui with the screen so layouts read the same on phone, tablet, PC and TV.
function Ui.autoscale(gui: ScreenGui)
	local scale = Ui.new("UIScale", { Parent = gui })
	local cam = workspace.CurrentCamera
	local function fit()
		local v = cam.ViewportSize
		scale.Scale = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.6, 1.3)
	end
	fit()
	cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	return scale
end

return Ui
