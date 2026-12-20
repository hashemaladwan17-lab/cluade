--!strict
-- Gadgets during Peek / Bidding: a bar with Magnifier and X-Ray (counts from Profile).
-- Magnifier: tap/click a container, or press it again (or use a gamepad) to pick the container
-- nearest the screen centre within 30 studs. PeekInfo answers render only for you: a
-- rarity-coloured Highlight + floating tag (X-Ray / Flashlight glint) or a value range (Magnifier).
-- Crowbar owners get HoldDuration 0 on container prompts.
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local SOLD = ReplicatedStorage:WaitForChild("SOLD")
local Client = SOLD:WaitForChild("Client")
local Format = require(SOLD:WaitForChild("Shared"):WaitForChild("Format"))
local Ui = require(Client:WaitForChild("Ui"))
local Net = require(Client:WaitForChild("Net"))
local Audio = require(Client:WaitForChild("Audio"))
local Menus = require(Client:WaitForChild("Menus"))

local C, F = Ui.C, Ui.F
local new = Ui.new

local Gadgets = {}

local RANGE = 30

type Mark = { hl: Highlight, bb: BillboardGui, rarity: string?, low: number?, high: number?, glint: boolean }
local marks: { [Model]: Mark } = {}

local pg: PlayerGui
local targeting = false
local hint: TextLabel

---------------------------------------------------------------- containers
local function activeContainers(): { Model }
	local unitId = Net.get("UnitId")
	local out = {}
	for _, m in CollectionService:GetTagged("SOLD_Container") do
		if m:IsA("Model") and m.Parent and m:GetAttribute("UnitId") == unitId and not m:GetAttribute("Opened") then
			table.insert(out, m)
		end
	end
	return out
end

local function containerOf(inst: Instance?): Model?
	while inst and inst ~= workspace do
		if inst:IsA("Model") and CollectionService:HasTag(inst, "SOLD_Container") then
			return inst
		end
		inst = inst.Parent
	end
	return nil
end

local function inRange(m: Model): boolean
	local root = Net.rootPart()
	return root ~= nil and (m:GetPivot().Position - root.Position).Magnitude <= RANGE
end

-- Closest to the middle of the screen, among in-range containers in front of the camera.
local function nearestToCentre(): Model?
	local cam = workspace.CurrentCamera
	local mid = cam.ViewportSize / 2
	local best, bestD = nil, math.huge
	for _, m in activeContainers() do
		if inRange(m) then
			local p, onScreen = cam:WorldToViewportPoint(m:GetPivot().Position)
			local d = (Vector2.new(p.X, p.Y) - mid).Magnitude + (if onScreen then 0 else 5000)
			if p.Z > 0 and d < bestD then
				best, bestD = m, d
			end
		end
	end
	return best
end

---------------------------------------------------------------- PeekInfo rendering
local function clearMarks()
	for m, k in marks do
		k.hl:Destroy()
		k.bb:Destroy()
		marks[m] = nil
	end
end

local function paintMark(m: Model, k: Mark)
	local acc = if k.rarity then Ui.rarity(k.rarity) else nil
	local color = if acc then acc.Color else C.Sun
	k.hl.FillColor = color
	k.hl.OutlineColor = Ui.lighten(color, 0.3)
	local frame = k.bb:FindFirstChild("Tag") :: Frame
	local stroke = frame:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Color = color
	local top = frame:FindFirstChild("Top") :: TextLabel
	local bottom = frame:FindFirstChild("Bottom") :: TextLabel
	top.Text = if acc then acc.Label elseif k.glint then "✨ SOMETHING GOOD" else "🔍"
	top.TextColor3 = color
	if k.low and k.high then
		bottom.Text = Format.money(k.low) .. " – " .. Format.money(k.high)
		bottom.Visible = true
	else
		bottom.Visible = false
	end
	frame.Size = UDim2.fromOffset(200, if bottom.Visible then 66 else 40)
	Ui.pop(frame, 0.6, 0.35)
end

local function mark(m: Model): Mark
	local k = marks[m]
	if k then
		return k
	end
	local hl: Highlight = new("Highlight", { Name = "SOLD_PeekHighlight", Adornee = m, FillTransparency = 0.6, OutlineTransparency = 0, DepthMode = Enum.HighlightDepthMode.AlwaysOnTop, Parent = m })
	local bb: BillboardGui = new("BillboardGui", { Name = "SOLD_PeekTag", Adornee = m, AlwaysOnTop = true, LightInfluence = 0, Size = UDim2.fromOffset(200, 70), StudsOffsetWorldSpace = Vector3.new(0, m:GetExtentsSize().Y / 2 + 1.6, 0), MaxDistance = 90, ResetOnSpawn = false, Parent = pg })
	local tag = new("Frame", { Name = "Tag", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(200, 40), BackgroundColor3 = C.White, Parent = bb }, { Ui.corner(14), Ui.stroke(C.Sun, 0, 3) })
	new("TextLabel", { Name = "Top", Size = UDim2.new(1, 0, 0, 40), Text = "", FontFace = F.Head, TextSize = 22, Parent = tag })
	new("TextLabel", { Name = "Bottom", Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 28), Text = "", FontFace = F.Head, TextSize = 20, TextColor3 = C.Cash, Parent = tag })
	local nk: Mark = { hl = hl, bb = bb, glint = false, rarity = nil, low = nil, high = nil }
	marks[m] = nk
	m.Destroying:Once(function()
		bb:Destroy()
		marks[m] = nil
	end)
	return nk
end

local function onPeekInfo(d: any)
	if type(d) ~= "table" or typeof(d.Container) ~= "Instance" then
		return
	end
	local m = d.Container :: Instance
	if not m:IsA("Model") or not m.Parent then
		return
	end
	local k = mark(m)
	if type(d.Rarity) == "string" then
		k.rarity = d.Rarity
	end
	if d.Kind == "Flashlight" then
		k.glint = true
		if not m:FindFirstChild("SOLD_Glint", true) then
			local part = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
			if part then
				new("ParticleEmitter", {
					Name = "SOLD_Glint",
					Texture = "rbxasset://textures/particles/sparkles_main.dds",
					Color = ColorSequence.new(C.White, C.Sun),
					LightEmission = 1,
					Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) }),
					Lifetime = NumberRange.new(0.6, 1.1),
					Speed = NumberRange.new(1, 3),
					SpreadAngle = Vector2.new(180, 180),
					Rate = 6,
					Parent = part,
				})
			end
		end
	end
	if type(d.Low) == "number" and type(d.High) == "number" then
		k.low, k.high = d.Low, d.High
	end
	paintMark(m, k)
	Audio.playAt("Gadget", m:GetPivot().Position)
end

---------------------------------------------------------------- using gadgets
local function setTargeting(on: boolean)
	targeting = on
	hint.Visible = on
end

local function useMagnifier(target: Model?)
	setTargeting(false)
	local m = target or nearestToCentre()
	if not m then
		Audio.play("Error")
		Menus.toast("Get within " .. math.floor(RANGE * 0.28) .. " m of a container in the unit!", C.Danger)
		return
	end
	if not inRange(m) then
		Audio.play("Error")
		Menus.toast("Too far away — step closer to that one.", C.Danger)
		return
	end
	Menus.act("Use", { Id = "Magnifier", Container = m }, "Click")
end

local function count(id: string): number
	return tonumber(Net.profile and Net.profile[id]) or 0
end

local function pressMagnifier()
	if count("Magnifier") <= 0 then
		Audio.play("Error")
		Menus.open("Shop")
		return
	end
	if targeting or Menus.gamepad() then
		useMagnifier(nil)
	else
		Audio.play("Click")
		setTargeting(true)
		task.delay(8, function()
			if targeting then
				setTargeting(false)
			end
		end)
	end
end

local function pressXRay()
	if count("XRay") <= 0 then
		Audio.play("Error")
		Menus.open("Shop")
		return
	end
	setTargeting(false)
	Menus.act("Use", { Id = "XRay" }, "Gadget")
end

---------------------------------------------------------------- crowbar
local function crowbar(): boolean
	local p = Net.profile
	return p ~= nil and type(p.Gadgets) == "table" and p.Gadgets.Crowbar == true
end

local function applyCrowbar(m: Instance)
	if not crowbar() then
		return
	end
	for _, d in m:GetDescendants() do
		if d:IsA("ProximityPrompt") then
			d.HoldDuration = 0
		end
	end
end

---------------------------------------------------------------- start
function Gadgets.start()
	pg = Net.me():WaitForChild("PlayerGui") :: PlayerGui
	local gui = Ui.screen("SOLD_Gadgets", 4)
	local bar = new("Frame", { Name = "Bar", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -14), Size = UDim2.fromOffset(2 * 96 + 10, 92), BackgroundTransparency = 1, Visible = false, Parent = gui }, {
		Ui.list(Enum.FillDirection.Horizontal, 10, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Bottom),
	})
	hint = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 84), Size = UDim2.fromOffset(560, 40), BackgroundTransparency = 0, BackgroundColor3 = C.White, Text = "🔍 Tap a container (or 🔍 again for the nearest)", FontFace = F.Head, TextSize = 22, Visible = false, Parent = gui }, { Ui.corner(), Ui.stroke(C.Sky, 0, 3) })

	local function gadgetButton(order: number, icon: string, name: string, color: Color3, key: string): (TextButton, TextLabel)
		local btn, lbl = Ui.button({ Name = name, Size = UDim2.fromOffset(96, 88), Radius = 22, LayoutOrder = order, Parent = bar }, color, icon, 36)
		lbl.Size = UDim2.new(1, 0, 1, -22)
		local face = btn:FindFirstChild("Face") :: Frame
		new("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.new(1, 0, 0, 20), Text = name, FontFace = F.Head, TextSize = 16, TextColor3 = C.White, Parent = face }, { Ui.textStroke(Ui.darken(color, 0.45), 1.5) })
		local countChip = new("TextLabel", { Name = "Count", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 4, 0, -6), Size = UDim2.fromOffset(38, 26), BackgroundTransparency = 0, BackgroundColor3 = C.Ink, Text = "0", FontFace = F.Head, TextSize = 17, TextColor3 = C.White, ZIndex = 3, Parent = btn }, { Ui.corner(), Ui.stroke(C.White, 0, 2) })
		if UserInputService.KeyboardEnabled then
			new("TextLabel", { Position = UDim2.fromOffset(-4, -6), Size = UDim2.fromOffset(26, 24), BackgroundTransparency = 0, BackgroundColor3 = C.White, Text = key, FontFace = F.Head, TextSize = 15, ZIndex = 3, Parent = btn }, { Ui.corner(8) })
		end
		btn.MouseEnter:Connect(function()
			Audio.play("Hover")
		end)
		return btn, countChip
	end
	local magBtn, magCount = gadgetButton(1, "🔍", "MAGNIFY", C.Sky, "G")
	local xrBtn, xrCount = gadgetButton(2, "👁", "X-RAY", C.Grape, "X")
	magBtn.Activated:Connect(pressMagnifier)
	xrBtn.Activated:Connect(pressXRay)

	-- click/tap a container while targeting
	UserInputService.InputBegan:Connect(function(io, processed)
		if not targeting or processed then
			return
		end
		if io.UserInputType ~= Enum.UserInputType.MouseButton1 and io.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		local cam = workspace.CurrentCamera
		local ray = cam:ViewportPointToRay(io.Position.X, io.Position.Y)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = activeContainers() :: { any }
		local hit = workspace:Raycast(ray.Origin, ray.Direction * 200, params)
		local m = containerOf(hit and hit.Instance)
		if m then
			useMagnifier(m)
		end
	end)

	Net.onProfile(function(p)
		magCount.Text = tostring(tonumber(p.Magnifier) or 0)
		xrCount.Text = tostring(tonumber(p.XRay) or 0)
		for _, m in CollectionService:GetTagged("SOLD_Container") do
			applyCrowbar(m)
		end
	end)
	CollectionService:GetInstanceAddedSignal("SOLD_Container"):Connect(function(m)
		applyCrowbar(m)
		m.DescendantAdded:Connect(function(d)
			if d:IsA("ProximityPrompt") and crowbar() then
				d.HoldDuration = 0
			end
		end)
	end)

	local function bind(on: boolean)
		if on then
			ContextActionService:BindAction("SOLD_Magnifier", function(_, st)
				if st == Enum.UserInputState.Begin then
					pressMagnifier()
				end
				return Enum.ContextActionResult.Sink
			end, false, Enum.KeyCode.G, Enum.KeyCode.DPadDown)
			ContextActionService:BindAction("SOLD_XRay", function(_, st)
				if st == Enum.UserInputState.Begin then
					pressXRay()
				end
				return Enum.ContextActionResult.Sink
			end, false, Enum.KeyCode.X, Enum.KeyCode.DPadRight)
		else
			ContextActionService:UnbindAction("SOLD_Magnifier")
			ContextActionService:UnbindAction("SOLD_XRay")
		end
	end

	Net.state()
	local shown = false
	local function onPhase()
		local phase = Net.phase()
		local on = phase == "Peek" or phase == "Bidding"
		if phase == "Intermission" or phase == "Closing" then
			clearMarks()
		end
		if on ~= shown then
			shown = on
			bar.Visible = on
			bind(on)
			if on then
				Ui.pop(bar, 0.6, 0.35)
			else
				setTargeting(false)
			end
		end
	end
	Net.watch({ "Phase" }, onPhase)
	onPhase()

	Net.remote("PeekInfo").OnClientEvent:Connect(function(d)
		local ok, err = pcall(onPeekInfo, d)
		if not ok then
			warn("[SOLD] PeekInfo: " .. tostring(err))
		end
	end)
end

return Gadgets
