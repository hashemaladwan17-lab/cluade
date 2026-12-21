--!strict
-- The Mega Vault (v4): a ProximityPrompt on SOLD_Vault.PromptPart opens the Vault screen (keys,
-- OPEN, R$ keys unless PaidRandomRestricted, the drop-rates table). The `Vault` remote plays a
-- full-screen reveal: 6 cards flip one by one, worst first, with bigger effects per tier
-- (Mythic = red flash + shake, Secret = black/white glitch + "SECRET!!" + shake + its own sound),
-- each with a DISPLAY shortcut. The items also float on the vault's Stage, locally.
-- Every client swings the vault Door when OpenedBy/OpenedAt change.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SOLD = ReplicatedStorage:WaitForChild("SOLD")
local Client = SOLD:WaitForChild("Client")
local Shared = SOLD:WaitForChild("Shared")
local Format = require(Shared:WaitForChild("Format"))
local Config = require(Shared:WaitForChild("Config")) :: any
local Items = require(Shared:WaitForChild("Items"))
local Ui = require(Client:WaitForChild("Ui"))
local Net = require(Client:WaitForChild("Net"))
local Audio = require(Client:WaitForChild("Audio"))
local Hud = require(Client:WaitForChild("Hud"))
local ItemArt = require(Client:WaitForChild("ItemArt"))

local C, F = Ui.C, Ui.F
local new = Ui.new

local GOLD = Color3.fromRGB(255, 196, 40)
local VAULT_BLACK = Color3.fromRGB(34, 30, 46)

local Vault = {}

local Menus: any = nil
local me = Net.me()

local function keyPrice(id: string, fallback: number): number
	local p = type(Config.Products) == "table" and Config.Products[id]
	return if type(p) == "table" and type(p.Robux) == "number" then p.Robux else fallback
end

local function tierOf(rarity: string?): number
	return (Ui.RarityOrder :: any)[rarity or ""] or 1
end

---------------------------------------------------------------- the menu screen
local function buildScreen(body: Frame): (any) -> ()
	-- left: keys + OPEN + buy
	local left = new("Frame", { Size = UDim2.new(0.5, -8, 1, 0), BackgroundColor3 = VAULT_BLACK, Parent = body }, { Ui.corner(18), Ui.stroke(GOLD, 0, 3) })
	new("TextLabel", { Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 56), Text = "🔑", TextSize = 48, Parent = left })
	local keys = new("TextLabel", { Position = UDim2.fromOffset(0, 62), Size = UDim2.new(1, 0, 0, 40), Text = "0 KEYS", FontFace = F.Head, TextSize = 36, TextColor3 = GOLD, Parent = left }, { Ui.textStroke(Color3.new(0, 0, 0), 2) })
	new("TextLabel", { Position = UDim2.fromOffset(10, 102), Size = UDim2.new(1, -20, 0, 22), Text = string.format("1 key = %d items, all yours", Menus.vaultRolls()), TextSize = 17, TextColor3 = C.White, Parent = left })
	local open, openLbl = Ui.button({ Name = "OpenVault", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 130), Size = UDim2.new(1, -40, 0, 74), Radius = 20, Parent = left }, GOLD, "OPEN!", 36)
	local buyRow = new("Frame", { Name = "Buy", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 218), Size = UDim2.new(1, -40, 0, 54), BackgroundTransparency = 1, Parent = left }, { Ui.list(Enum.FillDirection.Horizontal, 10, Enum.HorizontalAlignment.Center) })
	local b1 = Ui.button({ Name = "VaultKey1", Size = UDim2.new(0.5, -5, 1, 0), Radius = 14, LayoutOrder = 1, Parent = buyRow }, C.Mint, "1 KEY  R$" .. keyPrice("VaultKey1", 99), 18)
	local b3 = Ui.button({ Name = "VaultKey3", Size = UDim2.new(0.5, -5, 1, 0), Radius = 14, LayoutOrder = 2, Parent = buyRow }, C.Mint, "3 KEYS  R$" .. keyPrice("VaultKey3", 249), 18)
	local free = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.new(1, -24, 0, 50), Text = "Free keys: day 7 of your streak, the 60 min gift, finishing a book set, codes.", TextSize = 15, TextWrapped = true, TextColor3 = Color3.fromRGB(200, 200, 220), Parent = left })
	for _, pair in { { b1, "VaultKey1" }, { b3, "VaultKey3" } } do
		(pair[1] :: TextButton).Activated:Connect(function()
			Audio.play("Click")
			Menus.act("Robux", { Id = pair[2] })
		end)
	end
	local function paintRestricted()
		buyRow.Visible = me:GetAttribute("PaidRandomRestricted") ~= true
		free.Position = if buyRow.Visible then UDim2.new(0.5, 0, 1, -6) else UDim2.new(0.5, 0, 0, 270)
	end
	me:GetAttributeChangedSignal("PaidRandomRestricted"):Connect(paintRestricted)
	paintRestricted()

	-- right: drop rates (always visible before buying)
	local right = new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.5, -8, 1, 0), BackgroundColor3 = C.Cream, Parent = body }, { Ui.corner(18) })
	new("TextLabel", { Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -32, 0, 34), Text = "DROP RATES", FontFace = F.Head, TextSize = 28, TextXAlignment = Enum.TextXAlignment.Left, Parent = right })
	new("TextLabel", { Position = UDim2.fromOffset(16, 40), Size = UDim2.new(1, -32, 0, 20), Text = "Chance for each of the " .. Menus.vaultRolls() .. " items", TextSize = 15, TextColor3 = C.Sub, TextXAlignment = Enum.TextXAlignment.Left, Parent = right })
	local rows = new("Frame", { Position = UDim2.fromOffset(16, 66), Size = UDim2.new(1, -32, 1, -76), BackgroundTransparency = 1, Parent = right }, { Ui.list(Enum.FillDirection.Vertical, 6, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Top) })
	for i, o in Menus.vaultOdds() do
		local acc = Ui.rarity(o.Rarity)
		local r = new("Frame", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = C.White, Parent = rows }, { Ui.corner(12) })
		Menus.chip(r, acc.Label, acc.Color, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(0, 28) })
		local range = Items.Rarity[o.Rarity]
		if range then
			new("TextLabel", { Position = UDim2.fromOffset(128, 0), Size = UDim2.new(1, -220, 1, 0), Text = Format.money(range.Min) .. "+", TextSize = 15, TextColor3 = C.Sub, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
		end
		new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.fromOffset(90, 40), Text = Menus.pct(o.Pct), FontFace = F.Head, TextSize = 22, TextColor3 = if o.Rarity == "Secret" then C.Ink else acc.Color, TextXAlignment = Enum.TextXAlignment.Right, Parent = r })
	end

	local busy = false
	local count = 0
	open.Activated:Connect(function()
		if busy then
			return
		end
		if count <= 0 then
			Audio.play("Error")
			Ui.shake(left)
			Menus.toast(if buyRow.Visible then "No keys! Get one below, or earn one free." else "No keys! Earn them from streaks, gifts, sets and codes.", C.Danger)
			return
		end
		busy = true
		openLbl.Text = "..."
		Audio.play("VaultDoor")
		Menus.act("OpenVault", {})
		task.delay(1, function()
			busy = false
			openLbl.Text = "OPEN!"
		end)
	end)

	return function(p: any)
		count = tonumber(p and p.VaultKeys) or 0
		keys.Text = if count == 1 then "1 KEY" else count .. " KEYS"
		Ui.paintButton(open, if count > 0 then GOLD else Color3.fromRGB(120, 116, 130))
	end
end

---------------------------------------------------------------- world: door swing + stage
local vaults: { [Model]: { closed: CFrame?, seq: number } } = {}

local function doorOf(m: Model): (PVInstance?, CFrame?, Vector3?)
	local d = m:FindFirstChild("Door")
	if not d then
		return nil, nil, nil
	end
	if d:IsA("BasePart") then
		return d, d.CFrame, d.Size
	elseif d:IsA("Model") then
		local _, size = d:GetBoundingBox()
		return d, d:GetPivot(), size
	end
	return nil, nil, nil
end

-- Hinge on the door's -width edge, axis = its most vertical axis; the thinnest axis is the face.
local function swingCF(closed: CFrame, size: Vector3, angle: number): CFrame
	local axes = { { closed.RightVector, size.X, Vector3.xAxis }, { closed.UpVector, size.Y, Vector3.yAxis }, { closed.LookVector, size.Z, -Vector3.zAxis } }
	table.sort(axes, function(a, b)
		return a[2] < b[2]
	end)
	local o1, o2 = axes[2], axes[3]
	local up, wide = o1, o2
	if math.abs(o2[1]:Dot(Vector3.yAxis)) > math.abs(o1[1]:Dot(Vector3.yAxis)) then
		up, wide = o2, o1
	end
	local hinge = closed.Position - (wide[1] :: Vector3) * ((wide[2] :: number) / 2)
	local hingeCF = CFrame.new(hinge)
	return hingeCF * CFrame.fromAxisAngle(up[1] :: Vector3, angle) * hingeCF:Inverse() * closed
end

local function swing(m: Model)
	local v = vaults[m]
	local door, cf, size = doorOf(m)
	if not v or not door or not cf or not size then
		return
	end
	v.closed = v.closed or cf
	v.seq += 1
	local seq = v.seq
	local closed = v.closed :: CFrame
	Audio.playAt("VaultDoor", closed.Position)
	local t0 = os.clock()
	local OPEN_T, HOLD, CLOSE_T = 1.6, 7, 1.4
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		if seq ~= v.seq or not door.Parent then
			conn:Disconnect()
			return
		end
		local t = os.clock() - t0
		local a: number
		if t < OPEN_T then
			a = math.sin(t / OPEN_T * math.pi / 2)
		elseif t < OPEN_T + HOLD then
			a = 1
		elseif t < OPEN_T + HOLD + CLOSE_T then
			a = 1 - math.sin((t - OPEN_T - HOLD) / CLOSE_T * math.pi / 2)
		else
			a = 0
		end
		door:PivotTo(swingCF(closed, size, math.rad(105) * a))
		if t >= OPEN_T + HOLD + CLOSE_T then
			conn:Disconnect()
			if t - (OPEN_T + HOLD + CLOSE_T) < 1 then
				Audio.playAt("VaultDoor", closed.Position, { pitch = 0.8 })
			end
		end
	end)
end

-- The opened items float in a row over the Stage for a while (local only).
local function stageShow(rolls: { any })
	local m: Model? = nil
	for vm in vaults do
		m = vm
	end
	local stage = m and m:FindFirstChild("Stage")
	if not stage or not stage:IsA("BasePart") then
		return
	end
	local folder = new("Folder", { Name = "SOLD_VaultStage", Parent = workspace })
	local top = stage.CFrame * CFrame.new(0, stage.Size.Y / 2 + 1.6, 0)
	local width = math.max(stage.Size.X - 2, 6)
	local models: { { any } } = {}
	for i, r in rolls do
		local it = Items.get(tostring(r.ItemId))
		local x = (i - (#rolls + 1) / 2) * (width / math.max(#rolls, 1))
		local base = top * CFrame.new(x, 0, 0)
		local ok, model, h = pcall(ItemArt.build, if it then it.Art else tostring(r.ItemId), base)
		if ok and model then
			Ui.mutate(model, r.Mutation)
			pcall(function()
				model:ScaleTo(math.clamp(2 / math.max(h or 1, 0.3), 0.5, 2))
			end)
			model.Parent = folder
			if tierOf(r.Rarity) >= 4 then
				local acc = Ui.rarity(r.Rarity)
				new("Highlight", { Adornee = model, FillColor = if r.Rarity == "Secret" then C.White else acc.Color, FillTransparency = 0.7, OutlineColor = acc.Color, Parent = folder })
			end
			table.insert(models, { model, base })
		end
	end
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		local t = os.clock() - t0
		for i, pair in models do
			if pair[1].Parent then
				pair[1]:PivotTo(pair[2] * CFrame.new(0, math.sin(t * 2 + i) * 0.25, 0) * CFrame.Angles(0, t * 1.2 + i, 0))
			end
		end
		if t > 25 then
			conn:Disconnect()
			folder:Destroy()
		end
	end)
end

local function addVault(inst: Instance)
	if not inst:IsA("Model") or vaults[inst] then
		return
	end
	local m = inst :: Model
	vaults[m] = { seq = 0 }
	task.spawn(function()
		local pp = m:WaitForChild("PromptPart", 30)
		if pp and pp:IsA("BasePart") and not pp:FindFirstChild("SOLD_VaultPrompt") then
			local prompt = new("ProximityPrompt", {
				Name = "SOLD_VaultPrompt",
				ActionText = "Open Mega Vault",
				ObjectText = "MEGA VAULT",
				HoldDuration = 0,
				MaxActivationDistance = 16,
				RequiresLineOfSight = false,
				KeyboardKeyCode = Enum.KeyCode.E,
				Parent = pp,
			})
			prompt.Triggered:Connect(function()
				Menus.open("Vault")
			end)
		end
	end)
	local lastAt = m:GetAttribute("OpenedAt")
	m:GetAttributeChangedSignal("OpenedAt"):Connect(function()
		local at = m:GetAttribute("OpenedAt")
		if at == lastAt then
			return
		end
		lastAt = at
		swing(m)
		local by = m:GetAttribute("OpenedBy")
		if type(by) == "string" and by ~= me.DisplayName then
			Hud.feed(string.format('<b>%s</b> opened the <font color="#%s"><b>MEGA VAULT</b></font>!', (by:gsub("[<>&]", "")), GOLD:ToHex()), GOLD)
		end
	end)
end

---------------------------------------------------------------- the reveal
local revealGui: ScreenGui? = nil
local revealing = false
local pendingRolls: { any }? = nil -- a reveal that arrived mid-reveal; shown next so no key is spent unseen

local function screenShake(target: GuiObject, power: number, time: number)
	local base = target.Position
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < time do
			local k = 1 - (os.clock() - t0) / time
			target.Position = base + UDim2.fromOffset(math.random(-power, power) * k, math.random(-power, power) * k)
			task.wait(0.03)
		end
		target.Position = base
	end)
end

local function flash(root: Frame, color: Color3, t: number)
	local f = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, BackgroundTransparency = 0.15, ZIndex = 50, Parent = root })
	Ui.tween(f, t, { BackgroundTransparency = 1 })
	task.delay(t + 0.05, function()
		f:Destroy()
	end)
end

local function bigText(root: Frame, text: string, color: Color3, stroke: Color3, hold: number)
	local l = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.22), Size = UDim2.fromOffset(1000, 130), Text = text, FontFace = F.Head, TextSize = 110, TextColor3 = color, Rotation = -5, ZIndex = 60, Parent = root }, { Ui.textStroke(stroke, 8) })
	Ui.pop(l, 0.2, 0.5)
	task.delay(hold, function()
		if l.Parent then
			Ui.tween(l, 0.3, { TextTransparency = 1 })
			local s = l:FindFirstChildOfClass("UIStroke")
			if s then
				Ui.tween(s, 0.3, { Transparency = 1 })
			end
			task.wait(0.32)
			l:Destroy()
		end
	end)
end

type Card = { holder: Frame, face: Frame, back: Frame, front: Frame, display: TextButton, displayLbl: TextLabel }

local function makeCard(parent: Frame, i: number, r: any): Card
	local acc = Ui.rarity(r.Rarity)
	local secret = r.Rarity == "Secret"
	local holder = new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(160, 270), BackgroundTransparency = 1, Parent = parent })
	local face = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(1, 0, 0, 214), BackgroundTransparency = 1, Parent = holder })
	-- back: gold vault card
	local back = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = VAULT_BLACK, Parent = face }, { Ui.corner(18), Ui.stroke(GOLD, 0, 4) })
	new("TextLabel", { Size = UDim2.fromScale(1, 1), Text = "?", FontFace = F.Head, TextSize = 90, TextColor3 = GOLD, Parent = back }, { Ui.textStroke(Color3.new(0, 0, 0), 3) })
	-- front
	local front = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = if secret then acc.Color else C.White, Visible = false, Parent = face }, { Ui.corner(18), Ui.stroke(if secret then C.White else acc.Color, 0, 5) })
	local band = new("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = acc.Color, Parent = front }, { Ui.corner(18) })
	new("TextLabel", { Size = UDim2.fromScale(1, 1), Text = acc.Label, FontFace = F.Head, TextSize = 20, TextColor3 = C.White, Parent = band }, { Ui.textStroke(Ui.darken(acc.Color, 0.4), 1.5) })
	local vpf: ViewportFrame = new("ViewportFrame", { Position = UDim2.fromOffset(8, 34), Size = UDim2.new(1, -16, 0, 104), BackgroundTransparency = 1, Ambient = Color3.fromRGB(200, 200, 200), LightColor = Color3.fromRGB(150, 150, 150), Parent = front })
	Menus.art(vpf, tostring(r.ItemId), r.Mutation)
	local mut = Ui.mutation(r.Mutation)
	if mut then
		Menus.chip(front, mut.Label, mut.Color, { Position = UDim2.fromOffset(6, 36), ZIndex = 3 })
	end
	new("TextLabel", { Position = UDim2.fromOffset(6, 138), Size = UDim2.new(1, -12, 0, 42), Text = tostring(r.Name or "?"), FontFace = F.Head, TextSize = 18, TextWrapped = true, TextColor3 = if secret then C.White else C.Ink, Parent = front })
	new("TextLabel", { Position = UDim2.fromOffset(6, 180), Size = UDim2.new(1, -12, 0, 28), Text = Format.money(tonumber(r.Value) or 0), FontFace = F.Head, TextSize = 22, TextColor3 = C.Cash, Parent = front }, { Ui.textStroke(C.White, if secret then 2 else 0) })
	if tierOf(r.Rarity) >= 5 then
		-- rotating glow ring behind the card
		local glow = new("Frame", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 16, 1, 16), BackgroundColor3 = C.White, ZIndex = 0, Visible = false, Parent = face }, { Ui.corner(24) })
		new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, acc.Color), ColorSequenceKeypoint.new(0.5, if secret then C.White else Ui.lighten(acc.Color, 0.6)), ColorSequenceKeypoint.new(1, acc.Color) }), Parent = glow })
	end
	local display, displayLbl = Ui.button({ Name = "Display", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(1, -8, 0, 46), Radius = 14, Parent = holder }, C.Mint, "DISPLAY", 20)
	display.Visible = false
	return { holder = holder, face = face, back = back, front = front, display = display, displayLbl = displayLbl }
end

local function flip(card: Card, r: any, root: Frame, stage: Frame)
	local tier = tierOf(r.Rarity)
	-- suspense before the big ones
	if tier >= 5 then
		Audio.play("Tick", { pitch = 0.8 })
		screenShake(card.face, 4, 0.6)
		task.wait(0.7)
	end
	Audio.play("CardFlip")
	Ui.tween(card.face, 0.14, { Size = UDim2.new(0, 0, 0, 214) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.wait(0.15)
	card.back.Visible, card.front.Visible = false, true
	local glow = card.face:FindFirstChild("Glow") :: Frame?
	if glow then
		glow.Visible = true
	end
	Ui.tween(card.face, 0.22, { Size = UDim2.new(1, 0, 0, 214) }, Enum.EasingStyle.Back)
	Ui.pop(card.face, if tier >= 4 then 1.35 else 1.12, 0.4)
	local acc = Ui.rarity(r.Rarity)
	if r.Rarity == "Secret" then
		Audio.play("RevealSecret")
		Audio.play("Boom")
		Audio.duck(8)
		-- black/white glitch
		for i = 1, 8 do
			local f = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = if i % 2 == 0 then C.White else Color3.new(0, 0, 0), BackgroundTransparency = 0.1, ZIndex = 50, Parent = root })
			stage.Position = UDim2.new(0.5, math.random(-24, 24), 0.55, math.random(-10, 10))
			task.wait(0.06)
			f:Destroy()
		end
		stage.Position = UDim2.fromScale(0.5, 0.55)
		screenShake(stage, 22, 1.2)
		bigText(root, "SECRET!!", C.White, Color3.new(0, 0, 0), 2.6)
		Audio.play("Cheer")
		task.wait(1.4)
	elseif r.Rarity == "Mythic" then
		Audio.play("RevealMythic")
		Audio.play("Boom")
		Audio.duck(7)
		flash(root, acc.Color, 0.8)
		screenShake(stage, 14, 0.8)
		bigText(root, "MYTHIC!", acc.Color, Ui.darken(acc.Color, 0.5), 2)
		Audio.play("Cheer")
		task.wait(1)
	elseif r.Rarity == "Legendary" then
		Audio.play("RevealLegendary")
		Audio.duck(6)
		flash(root, acc.Color, 0.5)
		bigText(root, "LEGENDARY!", acc.Color, Ui.darken(acc.Color, 0.5), 1.4)
		task.wait(0.6)
	else
		local sfx = ({ Common = "RevealCommon", Uncommon = "RevealUncommon", Rare = "RevealRare", Epic = "RevealEpic" } :: any)[r.Rarity] or "RevealCommon"
		Audio.play(sfx)
	end
end

local function playReveal(rolls: { any })
	if revealing then
		pendingRolls = rolls
		return
	end
	revealing = true
	if Menus.isOpen() then
		Menus.close()
	end
	local gui = revealGui :: ScreenGui
	local root = new("Frame", { Name = "Reveal", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })
	local dim = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(4, 4), BackgroundColor3 = Color3.fromRGB(16, 12, 26), BackgroundTransparency = 1, Parent = root })
	Ui.tween(dim, 0.3, { BackgroundTransparency = 0.2 })
	local title = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 20), Size = UDim2.fromOffset(800, 60), Text = "MEGA VAULT", FontFace = F.Head, TextSize = 56, TextColor3 = GOLD, Parent = root }, { Ui.textStroke(Color3.new(0, 0, 0), 4) })
	Ui.pop(title, 0.4, 0.5)
	local stage = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromOffset(1200, 290), BackgroundTransparency = 1, Parent = root }, { Ui.list(Enum.FillDirection.Horizontal, 14, Enum.HorizontalAlignment.Center) })

	-- worst first, best last
	local sorted = table.clone(rolls)
	table.sort(sorted, function(a, b)
		local ta, tb = tierOf(a.Rarity), tierOf(b.Rarity)
		if ta ~= tb then
			return ta < tb
		end
		return (tonumber(a.Value) or 0) < (tonumber(b.Value) or 0)
	end)
	local cards: { Card } = {}
	for i, r in sorted do
		cards[i] = makeCard(stage, i, r)
		Ui.pop(cards[i].holder, 0.3, 0.3 + i * 0.05)
	end
	stageShow(rolls)
	task.wait(0.8)
	local total = 0
	for i, r in sorted do
		flip(cards[i], r, root, stage)
		total += tonumber(r.Value) or 0
		task.wait(0.45)
	end

	-- totals + actions
	local sum = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.55, 160), Size = UDim2.fromOffset(700, 50), Text = "$0", FontFace = F.Head, TextSize = 46, TextColor3 = C.Cash, Parent = root }, { Ui.textStroke(C.White, 3) })
	Ui.tickNumber(sum, 0, total, 1.2, function(n)
		return "TOTAL " .. Format.money(n)
	end)
	Audio.play("CashRegister")
	local btns = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(560, 66), BackgroundTransparency = 1, Parent = root }, { Ui.list(Enum.FillDirection.Horizontal, 16, Enum.HorizontalAlignment.Center) })
	local keysLeft = tonumber(Net.profile and Net.profile.VaultKeys) or 0
	local again, againLbl = Ui.button({ Name = "Again", Size = UDim2.fromOffset(260, 64), LayoutOrder = 1, Parent = btns }, GOLD, "OPEN ANOTHER", 24)
	local done = Ui.button({ Name = "Done", Size = UDim2.fromOffset(200, 64), LayoutOrder = 2, Parent = btns }, C.Sky, "AWESOME!", 26)
	local function paintAgain()
		keysLeft = tonumber(Net.profile and Net.profile.VaultKeys) or 0
		againLbl.Text = string.format("OPEN ANOTHER (%d)", keysLeft)
		again.Visible = keysLeft > 0
	end
	paintAgain()
	local pconn = Net.ProfileChanged:Connect(paintAgain)

	for i, r in sorted do
		local c = cards[i]
		c.display.Visible = true
		Ui.pop(c.display, 0.5)
		c.display.Activated:Connect(function()
			local uid = r.Uid
			local p = Net.profile
			if c.displayLbl.Text == "ON SHOW" or not uid then
				return
			end
			if not (p and type(p.Items) == "table" and p.Items[uid]) then
				Audio.play("Error")
				Hud.toast("That one was auto-sold (bag full).", C.Danger)
				return
			end
			local slot = Menus.freeSlot(p)
			if not slot then
				Audio.play("Error")
				Hud.toast("All pedestals are full! Take one down or buy more in the Shop.", C.Danger)
				return
			end
			if Menus.act("Display", { Uid = uid, Slot = slot }, "Display") then
				c.displayLbl.Text = "ON SHOW"
				Ui.paintButton(c.display, C.Sub)
			end
		end)
	end

	local closed = false
	local function shut()
		if closed then
			return
		end
		closed = true
		pconn:Disconnect()
		Ui.tween(Ui.scaler(stage), 0.25, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		Ui.tween(dim, 0.25, { BackgroundTransparency = 1 })
		task.delay(0.27, function()
			root:Destroy()
			revealing = false
			local nextRolls = pendingRolls
			pendingRolls = nil
			if nextRolls then
				task.spawn(playReveal, nextRolls)
			end
		end)
	end
	done.Activated:Connect(function()
		Audio.play("Click")
		shut()
	end)
	again.Activated:Connect(function()
		Audio.play("VaultDoor")
		shut()
		task.delay(0.3, function()
			Menus.act("OpenVault", {})
		end)
	end)
end

---------------------------------------------------------------- register
function Vault.register(M: any)
	Menus = M
	Menus.register("Vault", { Title = "MEGA VAULT", Color = Color3.fromRGB(214, 150, 20), Build = buildScreen })

	revealGui = Ui.screen("SOLD_VaultReveal", 8)

	for _, v in CollectionService:GetTagged("SOLD_Vault") do
		addVault(v)
	end
	CollectionService:GetInstanceAddedSignal("SOLD_Vault"):Connect(addVault)

	task.spawn(function()
		Net.remote("Vault").OnClientEvent:Connect(function(d: any)
			if type(d) ~= "table" or type(d.Rolls) ~= "table" then
				return
			end
			local rolls = {}
			for _, r in d.Rolls do
				if type(r) == "table" then
					table.insert(rolls, r)
				end
			end
			if #rolls > 0 then
				task.spawn(function()
					local ok, err = pcall(playReveal, rolls)
					if not ok then
						revealing = false
						if revealGui then
							revealGui:ClearAllChildren()
							Ui.autoscale(revealGui)
						end
						warn("[SOLD] vault reveal failed: " .. tostring(err))
					end
				end)
			end
		end)
	end)
end

return Vault
