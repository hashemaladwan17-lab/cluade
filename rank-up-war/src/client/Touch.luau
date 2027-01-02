--!strict
-- Buttons for the right thumb, on a screen without keys. A thumb that holds one still turns the view by sliding, so you
-- can fire and follow your target at once. The buttons ContextActionService makes swallow the thumb, and it makes seven.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Ui = require(script.Parent.Ui)
local C = Ui.C

-- Do: pressed or let go. Now: what it says at the moment, and whether it is "on" or there is "none" left.
export type Button = { At: string, Text: string, Do: (boolean, ...any) -> (), Now: (() -> (string, string?))? }
type Shown = { Ring: TextLabel, Edge: UIStroke, Button: Button, By: InputObject? }

-- From the bottom right corner to the middle of each, and its radius, on a screen 390 high. On foot Roblox's own jump
-- button lies where "Jump" is; in a vehicle that one is gone.
local PLACES: { [string]: { number } } = {
	Jump = { 60, 55, 35 }, Fire = { 152, 92, 38 }, Aim = { 62, 138, 30 },
	Crouch = { 232, 48, 25 }, Reload = { 234, 112, 25 }, Run = { 298, 60, 25 },
	Swap = { 146, 168, 24 }, Frag = { 208, 174, 25 }, Bandage = { 50, 197, 24 },
	Gadget = { 50, 250, 24 }, Mark = { 106, 218, 24 }, More = { 168, 226, 22 },
}

local Touch = { Covered = false } -- by a page over the field
local gui = Ui.new("ScreenGui", { Name = "WarTouch", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 3, Enabled = false, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
local shown: { Shown } = {}

local function release(one: Shown)
	local by = one.By
	if by then
		one.By, one.Ring.BackgroundTransparency = nil, 0.55
		one.Button.Do(false, by)
	end
end
function Touch.clear()
	local old = shown
	shown = {}
	for _, one in old do
		release(one)
		one.Ring:Destroy()
	end
end
function Touch.set(buttons: { Button })
	Touch.clear()
	local cam = workspace.CurrentCamera
	local tall = if cam and cam.ViewportSize.Y > 10 then cam.ViewportSize.Y else 720
	local size = if tall < 500 then tall / 390 else 1.5 -- Roblox makes its jump button larger from 500 on too
	for _, b in buttons do
		local at = PLACES[b.At]
		local ring = Ui.new("TextLabel", { Text = b.Text, TextSize = 10.5 * size, FontFace = Ui.Head, TextStrokeTransparency = 0.6, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -at[1] * size, 1, -at[2] * size), Size = UDim2.fromOffset(at[3] * 2 * size, at[3] * 2 * size), BackgroundColor3 = C.Ink, BackgroundTransparency = 0.55, Parent = gui }, { Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		local one: Shown = { Ring = ring, Edge = Ui.stroke(C.Text, 1.5), Button = b, By = nil }
		one.Edge.Transparency, one.Edge.Parent = 0.45, ring
		ring.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch and input.UserInputState == Enum.UserInputState.Begin and not one.By then
				one.By, ring.BackgroundTransparency = input, 0.15
				b.Do(true, input)
			end
		end)
		table.insert(shown, one)
	end
end
UserInputService.InputEnded:Connect(function(input) -- wherever the thumb has slid to by then
	for _, one in shown do
		if one.By == input then
			release(one)
			break
		end
	end
end)

local last = 0
RunService.Heartbeat:Connect(function()
	if os.clock() < last + 0.1 then
		return
	end
	last = os.clock()
	gui.Enabled = #shown > 0 and not Touch.Covered and Ui.input() == "Touch"
	for _, one in if gui.Enabled then shown else {} do
		if one.Button.Now then
			local text, is = one.Button.Now()
			one.Ring.Text, one.Ring.TextTransparency = text, if is == "none" then 0.6 else 0
			one.Edge.Color = if is == "on" then C.Accent else C.Text
		end
	end
end)

return Touch
