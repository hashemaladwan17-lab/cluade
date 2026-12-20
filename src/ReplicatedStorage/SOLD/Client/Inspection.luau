-- Inspection during the preview: SOLD! styled proximity prompts (Look / Appraise) on every
-- object in the lot, the Look card (public hint) and private appraisals sent by the server.
-- Works with keyboard, gamepad and touch: the pill itself is tappable / holdable.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local SOLD = ReplicatedStorage.SOLD
local Ui = require(script.Parent.Ui)
local Hud = require(script.Parent.Hud)
local C, F = Ui.C, Ui.F
local new = Ui.new

local Inspection = {}

local shown: { [ProximityPrompt]: { gui: BillboardGui, bar: Frame, action: TextLabel, refresh: () -> () } } = {}

local function keyText(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): string
	if inputType == Enum.ProximityPromptInputType.Touch then
		return if prompt.HoldDuration > 0 then "HOLD" else "TAP"
	elseif inputType == Enum.ProximityPromptInputType.Gamepad then
		return (prompt.GamepadKeyCode.Name:gsub("^Button", ""))
	end
	return prompt.KeyboardKeyCode.Name
end

local function makePill(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
	local part = prompt.Parent
	if not (part and part:IsA("BasePart")) then
		return
	end
	local isLook = prompt.Name == "SOLD_Look"
	local gui = new("BillboardGui", {
		Name = "SOLD_Prompt",
		Adornee = part,
		AlwaysOnTop = true,
		Size = UDim2.fromOffset(236, 50),
		-- stack the two prompts of one object: Look above, Appraise below
		SizeOffset = Vector2.new(0, if isLook then 0.62 else -0.62),
		StudsOffsetWorldSpace = Vector3.new(0, 1.2, 0),
		Active = true,
		ResetOnSpawn = false,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	local body = Ui.panel({ Size = UDim2.fromScale(1, 1), Parent = gui }, { Ui.corner(12), Ui.stroke(C.Champagne, if isLook then 0.75 else 0.45) })
	local key = new("Frame", { Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(44, 34), BackgroundColor3 = if isLook then C.Ivory else C.Champagne, Parent = body }, { Ui.corner(8) })
	new("TextLabel", { Size = UDim2.fromScale(1, 1), FontFace = F.SansBold, TextSize = 14, TextColor3 = C.NearBlack, Text = keyText(prompt, inputType), Parent = key })
	new("TextLabel", { Position = UDim2.fromOffset(62, 7), Size = UDim2.new(1, -70, 0, 13), FontFace = F.Mono, TextSize = 11, TextColor3 = C.Parchment, Text = string.upper(prompt.ObjectText), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = body })
	local action = new("TextLabel", { Position = UDim2.fromOffset(62, 21), Size = UDim2.new(1, -70, 0, 22), FontFace = F.SansBold, TextSize = 17, Text = prompt.ActionText, TextXAlignment = Enum.TextXAlignment.Left, Parent = body })
	local bar = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -3), Size = UDim2.new(0, 0, 0, 2), BackgroundColor3 = C.Champagne, Parent = body })

	local function refresh()
		if isLook then
			return
		end
		local slot = prompt:GetAttribute("Slot")
		local left = Players.LocalPlayer:GetAttribute("Appraisals") or 0
		if typeof(slot) == "string" and Hud.hasAppraisal(slot) then
			action.Text, action.TextColor3 = "Appraised", C.Champagne
		elseif left <= 0 then
			action.Text, action.TextColor3 = "No appraisals left", C.Slate
		else
			action.Text, action.TextColor3 = string.format("Appraise  ·  %d left", left), C.Ivory
		end
	end
	refresh()

	-- touch / click: the pill is the button
	local hit = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 5, Parent = body })
	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			prompt:InputHoldBegin()
		end
	end)
	hit.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			prompt:InputHoldEnd()
		end
	end)
	shown[prompt] = { gui = gui, bar = bar, action = action, refresh = refresh }
end

function Inspection.start()
	local player = Players.LocalPlayer
	local remotes = SOLD:WaitForChild("Remotes")

	ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
		if prompt.Name:sub(1, 5) == "SOLD_" and not shown[prompt] then
			makePill(prompt, inputType)
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		local s = shown[prompt]
		if s then
			s.gui:Destroy()
			shown[prompt] = nil
		end
	end)
	ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt)
		local s = shown[prompt]
		if s then
			s.bar.Size = UDim2.new(0, 0, 0, 2)
			TweenService:Create(s.bar, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear), { Size = UDim2.new(1, -20, 0, 2) }):Play()
		end
	end)
	ProximityPromptService.PromptButtonHoldEnded:Connect(function(prompt)
		local s = shown[prompt]
		if s then
			TweenService:Create(s.bar, TweenInfo.new(0.15), { Size = UDim2.new(0, 0, 0, 2) }):Play()
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt, who)
		if who ~= player or prompt.Name ~= "SOLD_Look" then
			return
		end
		local slot = prompt:GetAttribute("Slot")
		local hint = prompt:GetAttribute("Hint")
		if typeof(slot) == "string" and typeof(hint) == "string" then
			Hud.card("LOOK", prompt.ObjectText, hint)
			Hud.addNote(slot, prompt.ObjectText, hint, "look")
		end
	end)

	remotes:WaitForChild("Clue").OnClientEvent:Connect(function(clue, left: number)
		Hud.card("APPRAISAL", clue.Label, clue.Text)
		Hud.addNote(clue.Slot, clue.Label, clue.Text, "appraisal")
		for _, s in shown do
			s.refresh()
		end
	end)
	player:GetAttributeChangedSignal("Appraisals"):Connect(function()
		for _, s in shown do
			s.refresh()
		end
	end)
end

return Inspection
