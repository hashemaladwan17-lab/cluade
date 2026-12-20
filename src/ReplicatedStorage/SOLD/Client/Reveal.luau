-- The cinematic reveal. When the hammer falls every player watches the winning unit open:
-- the door rolls up, then each find is unveiled in place, cheapest first, so the best is last.
-- Drama scales with rarity (hold time, light, flash). Runs on the shared timing in
-- Shared.Items.Reveal so it ends when the server moves on. Anyone can skip.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local SOLD = ReplicatedStorage.SOLD
local Items = require(SOLD.Shared.Items)
local Format = require(SOLD.Shared.Format)
local Ui = require(script.Parent.Ui)
local Hud = require(script.Parent.Hud)
local ItemArt = require(script.Parent.ItemArt)
local ZoneController = require(script.Parent.ZoneController)
local C, F = Ui.C, Ui.F
local new, panel = Ui.new, Ui.panel
local V = Vector3.new

local Reveal = {}

local function tween(obj: Instance, t: number, props: { [string]: any }, style: Enum.EasingStyle?)
	local tw = TweenService:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), props)
	tw:Play()
	return tw
end

-- Camera moves are driven by a CFrameValue so one tween can't fight another.
local camValue = Instance.new("CFrameValue")
local camConn: RBXScriptConnection? = nil
local function camTo(cf: CFrame, t: number)
	if t <= 0 then
		camValue.Value = cf
		return
	end
	tween(camValue, t, { Value = cf }, Enum.EasingStyle.Sine)
end

---------------------------------------------------------------- overlay
local ov: { [string]: any } = {}
local function buildOverlay()
	local gui = new("ScreenGui", { Name = "SOLD_Reveal", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 20, Enabled = false, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
	local inner = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })
	Ui.autoscale(gui)
	ov.gui = gui
	ov.top = new("Frame", { Size = UDim2.new(1, 0, 0, 0), BackgroundColor3 = C.NearBlack, Parent = gui })
	ov.bottom = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 0), BackgroundColor3 = C.NearBlack, Parent = gui })
	ov.flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Champagne, BackgroundTransparency = 1, ZIndex = 0, Parent = gui })
	-- header: lot + winner
	ov.kicker = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 22), Size = UDim2.fromOffset(800, 16), FontFace = F.Mono, TextSize = 14, TextColor3 = C.Champagne, TextTransparency = 1, Parent = inner })
	ov.head = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 40), Size = UDim2.fromOffset(900, 40), FontFace = F.Serif, TextSize = 36, TextTransparency = 1, Parent = inner })
	-- running tally, top right
	ov.tally = new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 26), Size = UDim2.fromOffset(300, 40), FontFace = F.Mono, TextSize = 14, TextColor3 = C.Parchment, TextXAlignment = Enum.TextXAlignment.Right, TextTransparency = 1, RichText = true, Parent = inner })
	-- item card, bottom centre
	local card = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -40), Size = UDim2.fromOffset(700, 120), BackgroundTransparency = 1, Parent = inner })
	ov.card = card
	ov.rarity = new("TextLabel", { Size = UDim2.new(1, 0, 0, 18), FontFace = F.SansBold, TextSize = 15, TextTransparency = 1, Parent = card })
	ov.name = new("TextLabel", { Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, 0, 0, 52), FontFace = F.Serif, TextSize = 50, TextTransparency = 1, Parent = card })
	ov.value = new("TextLabel", { Position = UDim2.fromOffset(0, 78), Size = UDim2.new(1, 0, 0, 34), FontFace = F.Mono, TextSize = 28, TextColor3 = C.Champagne, TextTransparency = 1, Parent = card })
	ov.rule = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 20), Size = UDim2.fromOffset(0, 2), BackgroundColor3 = C.Champagne, Parent = card })
	-- result card, centre
	local res = panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(460, 270), Visible = false, Parent = inner },
		{ Ui.corner(22), Ui.stroke(C.Champagne, 0.4), Ui.pad(30, 26) })
	ov.res = res
	ov.resKicker = new("TextLabel", { Size = UDim2.new(1, 0, 0, 16), FontFace = F.Mono, TextSize = 13, TextColor3 = C.Champagne, Parent = res })
	ov.resName = new("TextLabel", { Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, 0, 0, 44), FontFace = F.Serif, TextSize = 40, TextTruncate = Enum.TextTruncate.AtEnd, Parent = res })
	local rows = {}
	for i, label in { "PAID", "CONTENTS" } do
		new("TextLabel", { Position = UDim2.fromOffset(0, 66 + i * 30), Size = UDim2.new(0.5, 0, 0, 24), FontFace = F.Mono, TextSize = 14, TextColor3 = C.Parchment, Text = label, TextXAlignment = Enum.TextXAlignment.Left, Parent = res })
		rows[i] = new("TextLabel", { Position = UDim2.new(0.5, 0, 0, 66 + i * 30), Size = UDim2.new(0.5, 0, 0, 24), FontFace = F.SansBold, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Right, Parent = res })
	end
	ov.resPaid, ov.resTotal = rows[1], rows[2]
	new("Frame", { Position = UDim2.fromOffset(0, 162), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = C.Champagne, BackgroundTransparency = 0.6, Parent = res })
	ov.resProfitLabel = new("TextLabel", { Position = UDim2.fromOffset(0, 176), Size = UDim2.new(0.5, 0, 0, 40), FontFace = F.Mono, TextSize = 14, TextColor3 = C.Parchment, TextXAlignment = Enum.TextXAlignment.Left, Parent = res })
	ov.resProfit = new("TextLabel", { Position = UDim2.new(0.4, 0, 0, 172), Size = UDim2.new(0.6, 0, 0, 44), FontFace = F.SansBold, TextSize = 36, TextXAlignment = Enum.TextXAlignment.Right, Parent = res })
	-- skip
	ov.skip = new("TextButton", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -24), Size = UDim2.fromOffset(96, 36), BackgroundColor3 = C.NearBlack, BackgroundTransparency = 0.3, FontFace = F.Mono, TextSize = 13, TextColor3 = C.Parchment, Text = "SKIP  ›", Parent = inner },
		{ Ui.corner(18), Ui.stroke(C.Parchment, 0.7) })
end

local function fadeText(labels: { TextLabel }, visible: boolean, t: number)
	for _, l in labels do
		tween(l, t, { TextTransparency = if visible then 0 else 1 })
	end
end

---------------------------------------------------------------- world helpers
local function unitModel(name: string): Model?
	local world = workspace:FindFirstChild("SOLD_World")
	local units = world and world:FindFirstChild("Storage") and world.Storage:FindFirstChild("Units")
	return units and units:FindFirstChild(name) :: Model?
end

local function slotObjects(unit: Model): { [string]: Instance }
	local out = {}
	for _, d in unit:GetDescendants() do
		local slot = d:GetAttribute("Slot")
		if typeof(slot) == "string" and CollectionService:HasTag(d, "SOLD_Inspectable") then
			out[slot] = d
		end
	end
	return out
end

local function partsOf(inst: Instance): { BasePart }
	local out = {}
	if inst:IsA("BasePart") then
		table.insert(out, inst)
	end
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(out, d)
		end
	end
	return out
end

-- top of a container's body (not its lid), where finds rise from
local function topOf(inst: Instance): number
	local body = if inst:IsA("Model") then inst.PrimaryPart else inst
	if body and body:IsA("BasePart") then
		return body.Position.Y + body.Size.Y / 2
	end
	local cf, size = (inst :: any):GetBoundingBox()
	return cf.Position.Y + size.Y / 2
end

---------------------------------------------------------------- the sequence
local playing = 0
local cleanup: (() -> ())? = nil

local function finish()
	if cleanup then
		local f = cleanup
		cleanup = nil
		f()
	end
end

local function play(data)
	finish()
	playing += 1
	local token = playing
	local function alive()
		return token == playing
	end
	local unit = unitModel(data.Unit)
	if not unit then
		-- should not happen (the unit is persistent), but never strand the camera
		Hud.toast(string.format("SOLD to %s for %s", data.WinnerName, Format.money(data.Price)), C.Champagne)
		return
	end
	local lot: Items.Lot? = nil
	for _, l in Items.Lots do
		if l.Id == data.LotId then
			lot = l
		end
	end
	local slotDefs = {}
	for _, s in (lot and lot.Slots or {}) do
		slotDefs[s.Id] = s
	end
	local objects = slotObjects(unit)
	local cam = workspace.CurrentCamera
	local player = Players.LocalPlayer

	-- local-only changes we must undo
	local touched: { [BasePart]: { ltm: number, cf: CFrame } } = {}
	local arts: { Model } = {}
	local spinners: { { model: Model, base: CFrame, h: number } } = {}
	local function hide(p: BasePart, t: number, lift: number?)
		if not touched[p] then
			touched[p] = { ltm = p.LocalTransparencyModifier, cf = p.CFrame }
		end
		tween(p, t, { LocalTransparencyModifier = 1 })
		if lift then
			tween(p, t, { CFrame = p.CFrame + V(0, lift, 0) })
		end
	end

	local spinConn = RunService.RenderStepped:Connect(function(dt)
		for _, s in spinners do
			s.model:PivotTo(s.model:GetPivot() * CFrame.Angles(0, dt * 0.6, 0))
		end
	end)
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "SOLD_RevealGrade"
	grade.Parent = Lighting
	local prevType, prevFov = cam.CameraType, cam.FieldOfView

	cleanup = function()
		playing += 1
		spinConn:Disconnect()
		if camConn then
			camConn:Disconnect()
			camConn = nil
		end
		for _, a in arts do
			a:Destroy()
		end
		for p, s in touched do
			p.LocalTransparencyModifier = s.ltm
			p.CFrame = s.cf
		end
		grade:Destroy()
		cam.CameraType = if prevType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else prevType
		cam.FieldOfView = prevFov
		ov.gui.Enabled = false
		ov.res.Visible = false
		ZoneController.setOverride(nil)
		Hud.setCinematic(false)
		local profit = data.Total - data.Price
		Hud.card("SOLD", data.WinnerName .. " · " .. Format.money(data.Price), string.format("Contents %s  ·  %s %s", Format.money(data.Total), if profit >= 0 then "profit" else "loss", Format.signed(profit)))
	end

	-- start
	Hud.setCinematic(true)
	ZoneController.setOverride("Storage")
	ov.gui.Enabled = true
	ov.res.Visible = false
	for _, l in { ov.kicker, ov.head, ov.tally, ov.rarity, ov.name, ov.value } do
		l.TextTransparency = 1
	end
	ov.rule.Size = UDim2.fromOffset(0, 2)
	ov.flash.BackgroundTransparency = 1
	ov.top.Size = UDim2.new(1, 0, 0, 0)
	ov.bottom.Size = UDim2.new(1, 0, 0, 0)
	tween(ov.top, 0.8, { Size = UDim2.new(1, 0, 0.1, 0) })
	tween(ov.bottom, 0.8, { Size = UDim2.new(1, 0, 0.1, 0) })

	local door = unit:GetPivot()
	local doorParts: { BasePart } = {}
	for _, c in unit:GetChildren() do
		if c:IsA("BasePart") and (c.Name == "Door" or c.Name == "Rib" or c.Name == "BottomBar" or c.Name == "Hasp") then
			table.insert(doorParts, c)
		end
	end
	-- the unit's door line: centre of its header
	local header = unit:FindFirstChild("Header") :: BasePart?
	local doorPos = if header then V(header.Position.X, 0, header.Position.Z) else door.Position
	local inward = V(0, 0, -1)
	do
		local trunk = objects.Trunk
		if trunk then
			local d = ((trunk :: any):GetPivot().Position - doorPos) * V(1, 0, 1)
			inward = d.Unit
		end
	end

	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 50
	local aisle = doorPos - inward * 15 + V(0, 5.5, 0)
	camValue.Value = CFrame.lookAt(aisle, doorPos + V(0, 4.5, 0))
	camConn = RunService.RenderStepped:Connect(function()
		cam.CFrame = camValue.Value
	end)
	ov.kicker.Text = string.format("LOT %03d  ·  %s", data.Serial, string.upper(data.Title))
	ov.head.Text = string.format("Sold to %s for %s", data.WinnerName, Format.money(data.Price))
	fadeText({ ov.kicker, ov.head }, true, 0.8)
	camTo(CFrame.lookAt(doorPos - inward * 10 + V(0, 5, 0), doorPos + V(0, 4, 0)), 2)
	task.wait(0.5)
	for _, p in doorParts do
		hide(p, 1.3, 2.6)
	end
	task.wait(1.7)
	if not alive() then
		return
	end
	local overview = CFrame.lookAt(doorPos + inward * 0.6 + V(0, 8.6, 0), doorPos + inward * 12 + V(0, 2.2, 0))
	camTo(overview, 1.8)
	tween(grade, 1.8, { Contrast = 0.08, Brightness = 0.02 })
	task.wait(Items.Reveal.Intro - 2.2)
	if not alive() then
		return
	end
	fadeText({ ov.head }, false, 0.5)
	ov.tally.Text = string.format("PAID  %s\nCONTENTS  <font color=\"#ECE4D4\">$0</font>", Format.money(data.Price))
	fadeText({ ov.tally }, true, 0.5)

	-- items, cheapest first (server already sorted)
	local running = 0
	for _, entry in data.Items do
		if not alive() then
			return
		end
		local item = Items.get(entry.Id)
		local def = slotDefs[entry.Slot]
		local obj = objects[entry.Slot]
		if not (item and def and obj) then
			task.wait(Items.Reveal.PerItem + 1)
			continue
		end
		local rarity = Items.Rarity[item.Rarity]
		local baseAttr = obj:GetAttribute("SlotBase")
		local base: CFrame = if typeof(baseAttr) == "CFrame" then baseAttr else CFrame.new((obj :: any):GetPivot().Position)
		local inside = def.Mode == "Inside"
		if inside then
			base = CFrame.new(base.Position.X, topOf(obj), base.Position.Z) * base.Rotation
		end

		-- build the art hidden, so it can fade in
		local art, h = ItemArt.build(item.Art, base)
		local targets: { [BasePart]: number } = {}
		for _, p in partsOf(art) do
			targets[p] = p.Transparency
			p.Transparency = 1
		end
		-- rarity light: the better the find, the warmer and brighter its glow
		local glowPart = Instance.new("Part")
		glowPart.Anchored, glowPart.CanCollide, glowPart.CanQuery, glowPart.CanTouch = true, false, false, false
		glowPart.Transparency, glowPart.Size = 1, V(0.2, 0.2, 0.2)
		glowPart.CFrame = base * CFrame.new(0, h * 0.6 + 1.5, -2)
		glowPart.Parent = art
		local glow = Instance.new("PointLight")
		glow.Color = rarity.Color
		glow.Range = 10 + rarity.Order * 2
		glow.Brightness = 0
		glow.Shadows = false
		glow.Parent = glowPart
		art.Parent = workspace
		table.insert(arts, art)

		-- camera: frame the item, closer for small finds
		local focus = base.Position + V(0, h * 0.55 + (if inside then 1 else 0), 0)
		local dir = def.Cam.Unit
		local dist = if inside then math.max(3.6, h * 3.2) else math.max(def.Cam.Magnitude * 0.85, h * 1.25)
		local shot = CFrame.lookAt(focus + dir * dist, focus)
		camTo(shot, 1)
		if rarity.Order >= 4 then
			tween(grade, 1, { Brightness = -0.06, Contrast = 0.18 })
		end
		task.wait(0.6)
		if not alive() then
			return
		end

		-- unveil
		if inside then
			for _, p in partsOf(obj) do
				if p.Name == "Lid" or p.Name == "Handle" then
					hide(p, 0.5, 0.6)
				end
			end
		else
			for _, p in partsOf(obj) do
				hide(p, 0.55, if obj.Name == "DustSheet" then 1.4 else nil)
			end
		end
		task.wait(0.2)
		for p, t in targets do
			tween(p, 0.6, { Transparency = t })
		end
		if inside then
			art:PivotTo(art:GetPivot() - V(0, 0.6, 0))
			local lifted = art:GetPivot() + V(0, 0.6 + math.max(0.4, 1.2 - h * 0.3), 0)
			local cfv = Instance.new("CFrameValue")
			cfv.Value = art:GetPivot()
			cfv.Changed:Connect(function(v)
				art:PivotTo(v)
			end)
			tween(cfv, 0.9, { Value = lifted }, Enum.EasingStyle.Back)
			task.delay(1, function()
				cfv:Destroy()
				if art.Parent then
					table.insert(spinners, { model = art, base = lifted, h = h })
				end
			end)
		end
		tween(glow, 0.8, { Brightness = 0.6 + rarity.Order * 0.55 })
		if rarity.Order >= 4 then
			ov.flash.BackgroundColor3 = rarity.Color
			ov.flash.BackgroundTransparency = 0.55
			tween(ov.flash, 1.2, { BackgroundTransparency = 1 })
			tween(grade, 1.4, { Brightness = 0.03, Contrast = 0.1 })
		end

		-- card
		ov.rarity.Text = rarity.Label .. "  ·  " .. string.upper(item.Category)
		ov.rarity.TextColor3 = rarity.Color
		ov.name.Text = item.Name
		ov.value.Text = Format.money(0)
		ov.rule.BackgroundColor3 = rarity.Color
		fadeText({ ov.rarity, ov.name, ov.value }, true, 0.35)
		tween(ov.rule, 0.5, { Size = UDim2.fromOffset(60 + rarity.Order * 30, 2) })
		local counter = Instance.new("NumberValue")
		counter.Changed:Connect(function(v)
			ov.value.Text = Format.money(v)
		end)
		tween(counter, 0.35 + rarity.Order * 0.2, { Value = entry.Value }, Enum.EasingStyle.Quart)
		task.delay(1.5, function()
			counter:Destroy()
		end)
		running += entry.Value
		ov.tally.Text = string.format("PAID  %s\nCONTENTS  <font color=\"#ECE4D4\">%s</font>", Format.money(data.Price), Format.money(running))

		task.wait(Items.Reveal.PerItem - 0.8 + rarity.Hold)
		if not alive() then
			return
		end
		fadeText({ ov.rarity, ov.name, ov.value }, false, 0.3)
		tween(ov.rule, 0.3, { Size = UDim2.fromOffset(0, 2) })
		tween(glow, 0.6, { Brightness = 0.3 + rarity.Order * 0.2 })
	end

	-- outro: everything at once, then the numbers
	camTo(overview * CFrame.new(0, -0.6, 1.2), 1.6)
	fadeText({ ov.kicker, ov.tally }, false, 0.6)
	task.wait(1)
	if not alive() then
		return
	end
	local profit = data.Total - data.Price
	local mine = data.WinnerId == player.UserId
	ov.resKicker.Text = if mine then "YOUR LOT" else "SOLD TO"
	ov.resName.Text = data.WinnerName
	ov.resPaid.Text = Format.money(data.Price)
	ov.resTotal.Text = Format.money(data.Total)
	ov.resProfitLabel.Text = if profit >= 0 then "PROFIT" else "LOSS"
	ov.resProfit.Text = Format.signed(profit)
	ov.resProfit.TextColor3 = if profit >= 0 then Color3.fromRGB(150, 196, 132) else C.Signal
	ov.res.Visible = true
	task.wait(Items.Reveal.Outro - 1.6)
	if not alive() then
		return
	end
	tween(ov.top, 0.5, { Size = UDim2.new(1, 0, 0, 0) })
	tween(ov.bottom, 0.5, { Size = UDim2.new(1, 0, 0, 0) })
	task.wait(0.5)
	if alive() then
		finish()
	end
end

function Reveal.start()
	buildOverlay()
	ov.skip.Activated:Connect(finish)
	SOLD:WaitForChild("Remotes"):WaitForChild("Reveal").OnClientEvent:Connect(function(data)
		task.spawn(play, data)
	end)
	-- respawning mid-reveal resets the camera; finish cleanly instead of fighting it
	Players.LocalPlayer.CharacterAdded:Connect(function()
		finish()
	end)
end

return Reveal
