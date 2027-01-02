--!strict
-- You are down: wait for a teammate, call a medic, go straight back in, or give up and choose again.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Ui = require(script.Parent.Ui)
local World = require(script.Parent.World)

local me = Players.LocalPlayer
local combat = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Combat") :: RemoteEvent
local field = workspace:WaitForChild("Soldiers")
local C, V2 = Ui.C, Vector2.new

local Down = {
	Open = false,
	Where = 0, -- where you deploy: -3 the airfield, -2 headquarters, -1 with your squad, 0 behind the front, 1..5 a sector you hold
	ReadyAt = 0, -- when you may deploy again
}
local ends, window = 0, 1
local body: Model? = nil -- the one that fell

local gui = Ui.new("ScreenGui", { Name = "WarDown", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 4, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false, Parent = me:WaitForChild("PlayerGui") })
local dark = Ui.new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0.25, BackgroundColor3 = Color3.fromRGB(20, 2, 3), Modal = true, Parent = gui })
local column = Ui.cluster(gui, V2(0.5, 0.5), UDim2.fromScale(0.5, 0.56), V2(380, 330), 0.95)

local function panel(y: number, h: number): Frame
	return Ui.new("Frame", { Size = UDim2.fromOffset(380, h), Position = UDim2.fromOffset(0, y), BackgroundColor3 = C.Ink, BackgroundTransparency = 0.12, Parent = column }, {
		Ui.stroke(C.Line),
		Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = C.Bad }),
	})
end
local keys: { { Label: TextLabel, Name: string, Pad: Enum.KeyCode } } = {}
local function key(parent: Instance, name: string, pad: Enum.KeyCode)
	table.insert(keys, { Name = name, Pad = pad, Label = Ui.new("TextLabel", { TextSize = 12, FontFace = Ui.Head, TextColor3 = C.Ink, BackgroundColor3 = C.Text, BackgroundTransparency = 0, AnchorPoint = V2(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Parent = parent }) })
end

local hope = panel(0, 96)
Ui.text(hope, "YOU CAN STILL BE REVIVED", 13, { Position = UDim2.fromOffset(16, 8), FontFace = Ui.Head })
local timer = Ui.text(hope, "", 13, { Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, -16, 0, 17), TextXAlignment = Enum.TextXAlignment.Right, FontFace = Ui.Head })
local track = Ui.new("Frame", { Size = UDim2.new(1, -32, 0, 2), Position = UDim2.fromOffset(16, 28), BackgroundColor3 = C.Line, Parent = hope })
local left = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Bad, Parent = track })
Ui.text(hope, "NEAREST TEAMMATE", 10, { Position = UDim2.fromOffset(16, 38), TextColor3 = C.Sub })
local mate = Ui.text(hope, "", 16, { Position = UDim2.fromOffset(16, 50), FontFace = Ui.Head, Size = UDim2.fromOffset(200, 20), TextTruncate = Enum.TextTruncate.AtEnd })
local away = Ui.text(hope, "", 12, { Position = UDim2.fromOffset(16, 72), TextColor3 = C.Good })

local choice = panel(130, 176)
Ui.text(choice, "YOU ARE DOWN", 28, { Position = UDim2.fromOffset(16, 12), FontFace = Ui.Head })
local by = Ui.text(choice, "", 13, { Position = UDim2.fromOffset(16, 44), TextColor3 = C.Sub })

function Down.redeploy()
	if os.clock() >= Down.ReadyAt then
		combat:FireServer("Deploy", Down.Where)
	end
end
local called = false
local function call()
	if Down.Open and not called then
		called = true
		combat:FireServer("Medic")
	end
end
local function giveUp()
	if Down.Open then
		combat:FireServer("GiveUp")
		Down.Open = false
	end
end
local medic = Ui.button(hope, "      CALL MEDIC", UDim2.fromOffset(132, 34), false, call)
medic.Position, medic.TextSize = UDim2.new(1, -148, 0, 46), 14
key(medic, "F", Enum.KeyCode.ButtonX)
local again = Ui.button(choice, "", UDim2.new(1, -32, 0, 36), false, Down.redeploy)
again.Position, again.TextSize = UDim2.fromOffset(16, 72), 15
key(again, "ENTER", Enum.KeyCode.ButtonA)
local quit = Ui.button(choice, "GIVE UP", UDim2.new(1, -32, 0, 30), false, giveUp)
quit.Position, quit.TextSize = UDim2.fromOffset(16, 114), 14
key(quit, "BACKSPACE", Enum.KeyCode.ButtonB)
Ui.text(choice, "Redeploy: back to your last deployment point.  Give up: choose another.", 11, { Position = UDim2.fromOffset(16, 152), TextColor3 = C.Sub })

UserInputService.InputBegan:Connect(function(input, taken)
	if taken or not Down.Open then
		return
	elseif input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonX then
		call()
	elseif input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.ButtonA then
		Down.redeploy()
	elseif input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.ButtonB then
		giveUp()
	end
end)

function Down.show(info: any)
	Down.Open, called, body = true, false, me.Character
	Down.ReadyAt = os.clock() + info.Wait
	ends, window = os.clock() + info.Window, info.Window
	by.Text = if info.By then "Killed by " .. info.By else "Killed in action"
	for _, k in keys do
		k.Label.Text = if Ui.input() == "Pad" then Ui.pad(k.Pad) else k.Name
		k.Label.Size, k.Label.Visible = UDim2.fromOffset(#k.Label.Text * 7 + 12, 18), Ui.input() ~= "Touch"
	end
end

-- Every frame while you have no living body. `at`: where you fell.
function Down.update(at: Vector3?, live: boolean)
	local now = os.clock()
	if now > ends or not live then
		Down.Open = false
	end
	gui.Enabled = Down.Open
	if not Down.Open then
		return
	end
	timer.Text = ("%d:%02d"):format((ends - now) // 60, (ends - now) % 60)
	left.Size = UDim2.fromScale((ends - now) / window, 1)
	dark.BackgroundTransparency = 0.3 + 0.08 * math.sin(now * 5)
	local best, bestAt = nil, math.huge
	for _, m in if at then field:GetChildren() else {} do
		local h, root = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart") :: BasePart?
		if h and root and h.Health > 0 and m:GetAttribute("Team") == World.side() then
			local d = (root.Position - at :: Vector3).Magnitude
			if d < bestAt then
				best, bestAt = m, d
			end
		end
	end
	mate.Text = if best then string.upper(best.Name) else "NOBODY NEAR"
	away.Text = if best then ("%d M AWAY"):format(bestAt * 0.28) else ""
	medic.Text = if called then "      CALLED" else "      CALL MEDIC"
	local wait = math.ceil(Down.ReadyAt - now)
	again.Text = if wait > 0 then "REDEPLOY IN " .. wait else "REDEPLOY"
end
-- Back on your feet, in a new body. (The news of a death can arrive a moment before the death does.)
function Down.hide()
	if me.Character ~= body then
		Down.Open, gui.Enabled = false, false
	end
end

return Down
