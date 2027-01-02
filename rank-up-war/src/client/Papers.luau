--!strict
-- A paper you found, held up to read: see Config.Papers. It goes away when you walk on, are hit, or press the key again.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.War.Config)
local Gun = require(script.Parent.Gun)
local Ui = require(script.Parent.Ui)
local World = require(script.Parent.World)

local V2 = Vector2.new
local INK, SHEET = Color3.fromRGB(44, 42, 52), Color3.fromRGB(226, 219, 199)
local Papers = { Hand = Font.fromEnum(Enum.Font.PatrickHand) }

local gui = Ui.new("ScreenGui", { Name = "WarPaper", ResetOnSpawn = false, DisplayOrder = 3, Enabled = false, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
local holder = Ui.cluster(gui, V2(0.5, 0.5), UDim2.fromScale(0.5, 0.47), V2(400, 330))
local sheet = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = SHEET, Rotation = -0.8, Parent = holder }, { Ui.stroke(Color3.fromRGB(150, 138, 112)) })
local function line(size: number, props: { [string]: any }): TextLabel
	props.TextColor3, props.TextStrokeTransparency = INK, 1
	return Ui.text(sheet, "", size, props)
end
local title = line(21, { Position = UDim2.fromOffset(28, 20), FontFace = Ui.Head })
local words = line(20, { Position = UDim2.fromOffset(28, 56), Size = UDim2.fromOffset(344, 226), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
local foot = line(13, { Position = UDim2.fromOffset(28, 296), TextTransparency = 0.3 })

local shown, from, health = "", Vector3.zero, 0
local function well(): number
	local body = Gun.body()
	local h = body and body:FindFirstChildOfClass("Humanoid")
	return if h then h.Health else 0
end

-- fresh: found just now
function Papers.show(id: string, fresh: boolean, found: number)
	if gui.Enabled and shown == id then
		gui.Enabled = false
		return
	end
	for _, p in Config.Papers do
		if p.Id == id then
			title.Text, words.Text, words.FontFace = string.upper(p.Name), p.Text, if p.Print then Ui.Body else Papers.Hand
			foot.Text = ("%sPAPER %d OF %d. ALL OF THEM ARE UNDER RECORD"):format(if fresh then "NEW.  " else "", found, #Config.Papers)
			shown, from, health, gui.Enabled = id, World.eye(), well(), true
			World.sound("Gear", nil, 1.5)
		end
	end
end

RunService.Heartbeat:Connect(function()
	if gui.Enabled then
		local now = well()
		gui.Enabled = Gun.Alive and not Gun.Reading and now >= health and (World.eye() - from).Magnitude < 7
		health = now
	end
end)

return Papers
