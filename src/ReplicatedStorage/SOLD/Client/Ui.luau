--!strict
-- SOLD! v2 UI kit: bright, chunky, rounded. Colours, fonts, phase/rarity accents and
-- the small construction + animation helpers every client module shares.
local TweenService = game:GetService("TweenService")

local rgb = Color3.fromRGB

local C = {
	White = rgb(255, 255, 255),
	Cream = rgb(255, 249, 236),
	Ink = rgb(38, 42, 72), -- main text: deep navy, never pure black
	Sub = rgb(110, 118, 150),
	Line = rgb(226, 230, 244),
	Shadow = rgb(30, 36, 80),

	Sky = rgb(56, 168, 255),
	Mint = rgb(38, 204, 140),
	Tomato = rgb(255, 92, 72),
	Sun = rgb(255, 190, 30),
	Grape = rgb(150, 100, 255),
	Pink = rgb(255, 92, 170),
	Cash = rgb(36, 196, 96),
	Danger = rgb(240, 64, 64),
}

local F = {
	Head = Font.fromEnum(Enum.Font.FredokaOne),
	Body = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold),
	Heavy = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold),
	Medium = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium),
}

export type Accent = { Label: string, Color: Color3 }

-- One accent colour per auction phase (status pill, marker, board).
local Phase: { [string]: Accent } = {
	Intermission = { Label = "NEXT UP", Color = C.Sky },
	Peek = { Label = "PEEK", Color = C.Mint },
	Bidding = { Label = "BIDDING", Color = C.Tomato },
	Opening = { Label = "OPENING", Color = C.Sun },
	Closing = { Label = "CLOSING", Color = C.Grape },
}

-- Bright rarity colours for the v2 look (independent of Items.luau's older palette).
local Rarity: { [string]: Accent } = {
	Common = { Label = "COMMON", Color = rgb(150, 162, 182) },
	Uncommon = { Label = "UNCOMMON", Color = rgb(60, 200, 100) },
	Rare = { Label = "RARE", Color = rgb(40, 150, 255) },
	Epic = { Label = "EPIC", Color = rgb(170, 80, 255) },
	Legendary = { Label = "LEGENDARY", Color = rgb(255, 176, 0) },
	Mythic = { Label = "MYTHIC", Color = rgb(255, 48, 88) },
	Secret = { Label = "SECRET", Color = rgb(22, 18, 34) }, -- near-black; pair with white text/strokes
}
local RarityOrder = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6, Secret = 7 }

-- Unit sizes (v4): chip colours on the pill and the plaza board.
local Size: { [string]: Accent } = {
	Small = { Label = "SMALL", Color = rgb(56, 168, 255) },
	Medium = { Label = "MEDIUM", Color = rgb(150, 100, 255) },
	Large = { Label = "LARGE", Color = rgb(255, 176, 0) },
}

-- Collectible mutations (v3). "None" has no chip.
local Mutation: { [string]: Accent } = {
	Gold = { Label = "GOLD", Color = rgb(255, 196, 20) },
	Diamond = { Label = "DIAMOND", Color = rgb(90, 220, 255) },
	Rainbow = { Label = "RAINBOW", Color = rgb(255, 92, 170) },
}

local Ui = {}
Ui.C, Ui.F, Ui.Phase, Ui.Rarity, Ui.RarityOrder, Ui.Mutation, Ui.Size = C, F, Phase, Rarity, RarityOrder, Mutation, Size

function Ui.mutation(name: string?): Accent?
	return Mutation[name or ""]
end

-- Rainbow colour cycling with time; `offset` staggers parts.
function Ui.rainbow(t: number, offset: number?): Color3
	return Color3.fromHSV((t * 0.25 + (offset or 0)) % 1, 0.75, 1)
end

-- Give an ItemArt model its mutation look (Rainbow parts are tagged for animation by the caller).
function Ui.mutate(model: Instance, mut: string?)
	if mut ~= "Gold" and mut ~= "Diamond" and mut ~= "Rainbow" then
		return
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			if mut == "Gold" then
				d.Color = Mutation.Gold.Color:Lerp(d.Color, 0.15)
				d.Material = Enum.Material.Metal
			elseif mut == "Diamond" then
				d.Color = Mutation.Diamond.Color:Lerp(d.Color, 0.1)
				d.Material = Enum.Material.Glass
				d.Reflectance = 0.25
			else
				d.Material = Enum.Material.SmoothPlastic
			end
		end
	end
end

function Ui.phase(name: string?): Accent
	return Phase[name or ""] or { Label = "SOLD!", Color = C.Sky }
end
function Ui.rarity(name: string?): Accent
	return Rarity[name or ""] or Rarity.Common
end

function Ui.darken(c: Color3, f: number): Color3
	return c:Lerp(rgb(0, 0, 0), f)
end
function Ui.lighten(c: Color3, f: number): Color3
	return c:Lerp(C.White, f)
end

-- new("Frame", { props }, { children })
function Ui.new(class: string, props: { [string]: any }?, children: { Instance }?): any
	local inst = Instance.new(class)
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
	end
	if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
		local t = inst :: TextLabel
		t.BackgroundTransparency = 1
		t.TextColor3 = C.Ink
		t.FontFace = F.Body
		t.TextSize = 18
	end
	if inst:IsA("GuiButton") then
		(inst :: GuiButton).AutoButtonColor = false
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
		inst.Parent = (props :: any).Parent
	end
	return inst
end

function Ui.corner(r: number?): UICorner
	-- nil = pill
	return Ui.new("UICorner", { CornerRadius = if r then UDim.new(0, r) else UDim.new(1, 0) })
end

function Ui.stroke(color: Color3, transp: number?, thick: number?): UIStroke
	return Ui.new("UIStroke", { Color = color, Transparency = transp or 0, Thickness = thick or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

function Ui.textStroke(color: Color3?, thick: number?): UIStroke
	return Ui.new("UIStroke", { Color = color or C.Ink, Thickness = thick or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual })
end

function Ui.pad(l: number, t: number?, r: number?, b: number?): UIPadding
	return Ui.new("UIPadding", {
		PaddingLeft = UDim.new(0, l),
		PaddingTop = UDim.new(0, t or l),
		PaddingRight = UDim.new(0, r or l),
		PaddingBottom = UDim.new(0, b or t or l),
	})
end

function Ui.list(dir: Enum.FillDirection, gap: number, halign: Enum.HorizontalAlignment?, valign: Enum.VerticalAlignment?): UIListLayout
	return Ui.new("UIListLayout", {
		FillDirection = dir,
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = halign or Enum.HorizontalAlignment.Center,
		VerticalAlignment = valign or Enum.VerticalAlignment.Center,
	})
end

-- A chunky card with a soft drop shadow. `props` position/size the card; returns (holder, body).
-- Put content in `body`. The holder carries Position/Size/AnchorPoint/Visible.
function Ui.card(props: { [string]: any }, radius: number?, color: Color3?): (Frame, Frame)
	local r = radius or 18
	local holder = Ui.new("Frame", { BackgroundTransparency = 1, Size = props.Size, Position = props.Position, AnchorPoint = props.AnchorPoint, Name = props.Name, ZIndex = props.ZIndex, AutomaticSize = props.AutomaticSize })
	Ui.new("Frame", {
		Name = "Shadow",
		BackgroundColor3 = C.Shadow,
		BackgroundTransparency = 0.82,
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, 5),
		Parent = holder,
	}, { Ui.corner(r) })
	local body = Ui.new("Frame", {
		Name = "Body",
		BackgroundColor3 = color or C.White,
		Size = UDim2.fromScale(1, 1),
		Parent = holder,
	}, { Ui.corner(r) })
	if props.Parent then
		holder.Parent = props.Parent
	end
	return holder, body
end

-- Back-compat helper (v1 name): a plain rounded white panel.
function Ui.panel(props: { [string]: any }, children: { Instance }?): Frame
	local p = Ui.new("Frame", props, children)
	if props.BackgroundColor3 == nil then
		p.BackgroundColor3 = C.White
	end
	Ui.corner(16).Parent = p
	return p
end

function Ui.tween(inst: Instance, t: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local tw = TweenService:Create(inst, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

-- UIScale child used for pop/bounce animations (created once per object).
function Ui.scaler(gui: GuiObject): UIScale
	local s = gui:FindFirstChild("PopScale") :: UIScale?
	if not s then
		s = Ui.new("UIScale", { Name = "PopScale", Parent = gui })
	end
	return s :: UIScale
end

-- Springy "pop in" from `from` scale to 1.
function Ui.pop(gui: GuiObject, from: number?, t: number?)
	local s = Ui.scaler(gui)
	s.Scale = from or 0.6
	Ui.tween(s, t or 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
end

-- Quick squash on press.
function Ui.bounce(gui: GuiObject, amount: number?)
	local s = Ui.scaler(gui)
	s.Scale = 1 - (amount or 0.08)
	Ui.tween(s, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
end

-- Horizontal shake (for refusals / outbid).
function Ui.shake(gui: GuiObject)
	local base = gui.Position
	task.spawn(function()
		for i, dx in { 10, -8, 6, -4, 2, 0 } do
			gui.Position = base + UDim2.fromOffset(dx, 0)
			task.wait(0.035)
			if i == 6 then
				gui.Position = base
			end
		end
	end)
end

-- Tick a number label from `from` to `to`. Returns nothing; the helper value is cleaned up itself.
function Ui.tickNumber(label: TextLabel, from: number, to: number, t: number, fmt: (number) -> string)
	local v = Instance.new("NumberValue")
	v.Value = from
	label.Text = fmt(from)
	local conn = v.Changed:Connect(function(x)
		label.Text = fmt(x)
	end)
	local tw = TweenService:Create(v, TweenInfo.new(t, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Value = to })
	tw.Completed:Once(function()
		conn:Disconnect()
		label.Text = fmt(to)
		v:Destroy()
	end)
	tw:Play()
end

-- A chunky 3D-ish button: coloured face over a darker "lip". Returns (button, label).
function Ui.button(props: { [string]: any }, color: Color3, text: string, textSize: number?): (TextButton, TextLabel)
	local btn: TextButton = Ui.new("TextButton", {
		Name = props.Name or "Button",
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		BackgroundColor3 = Ui.darken(color, 0.25),
		Text = "",
		Selectable = true,
	}, { Ui.corner(props.Radius or 16) })
	local face = Ui.new("Frame", {
		Name = "Face",
		BackgroundColor3 = color,
		Size = UDim2.new(1, 0, 1, -5),
		Active = false,
	}, { Ui.corner(props.Radius or 16), Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(C.White, Color3.fromRGB(225, 225, 225)) }) })
	face.Parent = btn
	local label: TextLabel = Ui.new("TextLabel", {
		Name = "Label",
		Size = UDim2.fromScale(1, 1),
		Text = text,
		FontFace = F.Head,
		TextColor3 = C.White,
		TextSize = textSize or 26,
		TextScaled = false,
		Parent = face,
	}, { Ui.textStroke(Ui.darken(color, 0.45), 2) })
	btn.MouseButton1Down:Connect(function()
		face.Position = UDim2.fromOffset(0, 3)
	end)
	local function up()
		face.Position = UDim2.fromOffset(0, 0)
	end
	btn.MouseButton1Up:Connect(up)
	btn.MouseLeave:Connect(up)
	btn.Activated:Connect(function()
		Ui.bounce(btn, 0.06)
	end)
	if props.Parent then
		btn.Parent = props.Parent
	end
	return btn, label
end

-- Recolour a Ui.button.
function Ui.paintButton(btn: TextButton, color: Color3)
	btn.BackgroundColor3 = Ui.darken(color, 0.25)
	local face = btn:FindFirstChild("Face") :: Frame
	face.BackgroundColor3 = color
	local stroke = face:FindFirstChild("Label") and (face :: any).Label:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = Ui.darken(color, 0.45)
	end
end

-- Scale a whole ScreenGui with the screen so layouts read the same on phone, tablet, PC and TV.
-- Returns the UIScale and the connection (kept for the life of the gui).
function Ui.autoscale(gui: ScreenGui): UIScale
	local scale = Ui.new("UIScale", { Parent = gui })
	local cam = workspace.CurrentCamera
	local function fit()
		local v = cam.ViewportSize
		scale.Scale = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.55, 1.4)
	end
	fit()
	cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	return scale
end

-- A ScreenGui inside the safe area (notches / rounded corners), scaled, not reset on respawn.
function Ui.screen(name: string, order: number?): ScreenGui
	local Players = game:GetService("Players")
	local gui = Ui.new("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = order or 0,
	})
	Ui.autoscale(gui)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

return Ui
