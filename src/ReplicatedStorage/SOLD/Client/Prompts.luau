--!strict
-- Container ProximityPrompts restyled to match the HUD: a white rounded pill with a coloured
-- key badge and a hold-progress bar. Prompts on SOLD_Container models are switched to
-- Style.Custom locally; tapping the pill works on touch screens.
local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Client = ReplicatedStorage:WaitForChild("SOLD"):WaitForChild("Client")
local Ui = require(Client:WaitForChild("Ui"))
local Net = require(Client:WaitForChild("Net"))
local Audio = require(Client:WaitForChild("Audio"))

local C, F = Ui.C, Ui.F
local new = Ui.new

local Prompts = {}

local GAMEPAD_NAMES: { [string]: string } = { ButtonX = "X", ButtonY = "Y", ButtonA = "A", ButtonB = "B", ButtonR1 = "R1", ButtonL1 = "L1" }

local function customise(model: Instance)
	local function apply(d: Instance)
		if d:IsA("ProximityPrompt") then
			d.Style = Enum.ProximityPromptStyle.Custom
		end
	end
	for _, d in model:GetDescendants() do
		apply(d)
	end
	model.DescendantAdded:Connect(apply)
end

local function keyText(prompt: ProximityPrompt, input: Enum.ProximityPromptInputType): string
	if input == Enum.ProximityPromptInputType.Gamepad then
		local n = prompt.GamepadKeyCode.Name
		return GAMEPAD_NAMES[n] or n
	elseif input == Enum.ProximityPromptInputType.Touch then
		return "TAP"
	end
	return prompt.KeyboardKeyCode.Name
end

local function show(prompt: ProximityPrompt, input: Enum.ProximityPromptInputType, pg: PlayerGui): () -> ()
	local conns: { RBXScriptConnection } = {}
	local bb: BillboardGui = new("BillboardGui", {
		Name = "SOLD_Prompt",
		AlwaysOnTop = true,
		LightInfluence = 0,
		Size = UDim2.fromOffset(250, 72),
		StudsOffset = Vector3.new(0, 1.5, 0),
		Adornee = prompt.Parent,
		ResetOnSpawn = false,
		Active = true,
		Parent = pg,
	})
	local btn: TextButton = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.White, Text = "", Parent = bb }, { Ui.corner(), Ui.stroke(C.Sun, 0, 4) })
	local badge = new("Frame", { Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(56, 56), BackgroundColor3 = C.Sun, Parent = btn }, { Ui.corner() })
	new("TextLabel", { Size = UDim2.fromScale(1, 1), Text = keyText(prompt, input), FontFace = F.Head, TextSize = 24, TextColor3 = C.White, Parent = badge }, { Ui.textStroke(Ui.darken(C.Sun, 0.4), 2) })
	new("TextLabel", { Position = UDim2.fromOffset(74, 8), Size = UDim2.new(1, -86, 0, 32), Text = if Net.get("WinnerId") == Net.me().UserId then prompt.ActionText else "Winner only", FontFace = F.Head, TextSize = 28, TextColor3 = C.Ink, TextXAlignment = Enum.TextXAlignment.Left, Parent = btn })
	new("TextLabel", { Position = UDim2.fromOffset(74, 38), Size = UDim2.new(1, -86, 0, 22), Text = prompt.ObjectText, FontFace = F.Body, TextSize = 18, TextColor3 = C.Sub, TextXAlignment = Enum.TextXAlignment.Left, Parent = btn })
	local barBg = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.new(1, -40, 0, 6), BackgroundColor3 = C.Line, Visible = false, Parent = btn }, { Ui.corner() })
	local bar = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.Sun, Parent = barBg }, { Ui.corner() })
	Ui.pop(btn, 0.5, 0.3)

	local holdTween: Tween? = nil
	table.insert(conns, prompt.PromptButtonHoldBegan:Connect(function()
		barBg.Visible = true
		bar.Size = UDim2.fromScale(0, 1)
		holdTween = TweenService:Create(bar, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) })
		holdTween:Play()
	end))
	table.insert(conns, prompt.PromptButtonHoldEnded:Connect(function()
		if holdTween then
			holdTween:Cancel()
		end
		barBg.Visible = false
	end))
	table.insert(conns, prompt.Triggered:Connect(function()
		Ui.bounce(btn, 0.15)
		Audio.play("Click")
	end))
	-- touch / mouse: press and hold on the pill itself
	if input == Enum.ProximityPromptInputType.Touch or UserInputService.MouseEnabled then
		table.insert(conns, btn.InputBegan:Connect(function(io)
			if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
				prompt:InputHoldBegin()
			end
		end))
		table.insert(conns, btn.InputEnded:Connect(function(io)
			if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
				prompt:InputHoldEnd()
			end
		end))
	end

	return function()
		for _, c in conns do
			c:Disconnect()
		end
		bb:Destroy()
	end
end

function Prompts.start()
	local pg = Net.me():WaitForChild("PlayerGui") :: PlayerGui
	for _, m in CollectionService:GetTagged("SOLD_Container") do
		customise(m)
	end
	CollectionService:GetInstanceAddedSignal("SOLD_Container"):Connect(customise)

	ProximityPromptService.PromptShown:Connect(function(prompt, input)
		if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
			return
		end
		local hide = show(prompt, input, pg)
		local done = false
		local function once()
			if not done then
				done = true
				hide()
			end
		end
		prompt.PromptHidden:Once(once)
		prompt.Destroying:Once(once) -- containers are cleared at Closing
	end)
end

return Prompts
