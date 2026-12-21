--!strict
-- World effects for the active unit: roll-up door rattles, and the item reveal popup
-- (ItemArt model rising + spinning out of the opened container, rarity glow, sparkle burst
-- for Rare+, name/value billboard, positional sound) on every Reveal event.
-- Each reveal owns exactly one RenderStepped connection and a folder; both die with it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local SOLD = ReplicatedStorage:WaitForChild("SOLD")
local Client = SOLD:WaitForChild("Client")
local Shared = SOLD:WaitForChild("Shared")
local Format = require(Shared:WaitForChild("Format"))
local Ui = require(Client:WaitForChild("Ui"))
local Net = require(Client:WaitForChild("Net"))
local Audio = require(Client:WaitForChild("Audio"))
local ItemArt = require(Client:WaitForChild("ItemArt"))

local C, F = Ui.C, Ui.F
local new = Ui.new

local Reveal = {}

local HOLD = 4 -- seconds the item floats before fading
local MAX_LIVE = 6

local items: any = nil
pcall(function()
	items = require(Shared:WaitForChild("Items", 5) :: any)
end)

-- Catalog art id for an item (the server may send ids the client catalog doesn't know yet).
local function artFor(itemId: string): string
	if items and items.get then
		local ok, it = pcall(items.get, itemId)
		if ok and it and it.Art then
			return it.Art
		end
	end
	return itemId
end

local REVEAL_SFX = { Common = "RevealCommon", Uncommon = "RevealUncommon", Rare = "RevealRare", Epic = "RevealEpic", Legendary = "RevealLegendary", Mythic = "RevealMythic", Secret = "RevealSecret" }
local OPEN_SFX = { Box = "BoxOpen", Tote = "BoxOpen", Sheet = "BoxOpen", Crate = "CrateOpen", Trunk = "CrateOpen", Safe = "CrateOpen" }

local live: { () -> () } = {} -- cleanup fns, oldest first

local function anchorPart(cf: CFrame, parent: Instance): Part
	return new("Part", {
		Name = "Anchor",
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Transparency = 1,
		Size = Vector3.new(0.2, 0.2, 0.2),
		CFrame = cf,
		Parent = parent,
	})
end

local function sparkles(parent: BasePart, color: Color3, rate: number): ParticleEmitter
	return new("ParticleEmitter", {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Color = ColorSequence.new(Ui.lighten(color, 0.4), color),
		LightEmission = 0.8,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new(0, 1),
		Lifetime = NumberRange.new(0.8, 1.6),
		Speed = NumberRange.new(8, 18),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -14, 0),
		Drag = 2,
		Rate = rate,
		Parent = parent,
	})
end

local function billboard(parent: BasePart, height: number, data: { [string]: any }, acc: Ui.Accent): (BillboardGui, Frame)
	local bb: BillboardGui = new("BillboardGui", {
		Name = "Label",
		AlwaysOnTop = true,
		LightInfluence = 0,
		Size = UDim2.fromOffset(320, 140),
		StudsOffsetWorldSpace = Vector3.new(0, height + 2.2, 0),
		MaxDistance = 140,
		Parent = parent,
	})
	local root = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = bb })
	local chips = new("Frame", { Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, Parent = root }, { Ui.list(Enum.FillDirection.Horizontal, 6, Enum.HorizontalAlignment.Center) })
	local mut = Ui.mutation(data.Mutation)
	local function chip(order: number, a: Ui.Accent, w: number)
		local f = new("Frame", { LayoutOrder = order, Size = UDim2.fromOffset(w, 32), BackgroundColor3 = a.Color, Parent = chips }, { Ui.corner() })
		new("TextLabel", { Size = UDim2.fromScale(1, 1), Text = a.Label, FontFace = F.Head, TextSize = 20, TextColor3 = C.White, Parent = f }, { Ui.textStroke(Ui.darken(a.Color, 0.4), 1.5) })
		return f
	end
	if mut then
		Ui.stroke(C.White, 0, 3).Parent = chip(1, mut, 120)
	end
	chip(2, acc, 150)
	new("TextLabel", {
		Position = UDim2.fromOffset(0, 34),
		Size = UDim2.new(1, 0, 0, 50),
		Text = tostring(data.Name or "?"),
		FontFace = F.Head,
		TextSize = 34,
		TextScaled = false,
		TextWrapped = true,
		TextColor3 = C.White,
		Parent = root,
	}, { Ui.textStroke(Ui.darken(acc.Color, 0.35), 3) })
	local value: TextLabel = new("TextLabel", {
		Position = UDim2.fromOffset(0, 86),
		Size = UDim2.new(1, 0, 0, 44),
		Text = "$0",
		FontFace = F.Head,
		TextSize = 40,
		TextColor3 = C.Cash,
		Parent = root,
	}, { Ui.textStroke(C.White, 4) })
	Ui.pop(root, 0.3, 0.5)
	Ui.tickNumber(value, 0, tonumber(data.Value) or 0, 1.2, Format.money)
	return bb, root
end

-- Where the item pops out: top of the container, or the unit interior as a fallback.
local function spawnPoint(data: { [string]: any }): Vector3?
	local cont = if typeof(data.Container) == "Instance" then data.Container :: Instance else nil
	if cont and cont:IsA("Model") and cont.Parent then
		local cf, size = cont:GetBoundingBox()
		return cf.Position + Vector3.new(0, size.Y / 2 + 0.3, 0)
	end
	local interior = Net.unitPart(data.UnitId, "Interior")
	if interior then
		return interior.Position - Vector3.new(0, interior.Size.Y / 2 - 2, 0)
	end
	return nil
end

local function play(data: { [string]: any })
	local pos = spawnPoint(data)
	if not pos then
		return
	end
	local rarity = tostring(data.Rarity or "Common")
	local acc = Ui.rarity(rarity)
	local tier = (Ui.RarityOrder :: any)[rarity] or 1

	-- cap concurrent reveals
	while #live >= MAX_LIVE do
		local oldest = table.remove(live, 1)
		if oldest then
			oldest()
		end
	end

	local folder = new("Folder", { Name = "SOLD_Reveal", Parent = workspace })
	local cam = workspace.CurrentCamera
	local look = cam.CFrame.Position
	local base = CFrame.lookAt(pos, Vector3.new(look.X, pos.Y, look.Z))

	-- build the art and normalise its size: tiny things grow, huge things shrink a touch
	local ok, model, height = pcall(ItemArt.build, artFor(tostring(data.ItemId or "")), base)
	if not ok or not model then
		folder:Destroy()
		return
	end
	model.WorldPivot = base
	local mutation = tostring(data.Mutation or "None")
	Ui.mutate(model, mutation)
	local mutAcc = Ui.mutation(mutation)
	local h = math.max(height or 1, 0.3)
	local scale = math.clamp(2.6 / h, 0.55, 2.2)
	pcall(function()
		model:ScaleTo(scale)
	end)
	h *= scale
	model.Parent = folder

	local hl = new("Highlight", {
		Adornee = model,
		FillColor = if mutAcc then mutAcc.Color else acc.Color,
		FillTransparency = if tier >= 3 or mutAcc then 0.6 else 0.85,
		OutlineColor = Ui.lighten(if mutAcc then mutAcc.Color else acc.Color, 0.3),
		OutlineTransparency = 0,
		DepthMode = Enum.HighlightDepthMode.Occluded,
		Parent = folder,
	})

	local anchor = anchorPart(base, folder)
	local bb = billboard(anchor, h, data, acc)

	local emitter: ParticleEmitter? = nil
	if tier >= 3 or mutAcc then
		emitter = sparkles(anchor, if mutAcc then mutAcc.Color else acc.Color, if tier >= 5 or mutAcc then 25 else 0)
		emitter:Emit(if tier >= 5 then 80 elseif tier >= 4 or mutAcc then 50 else 30)
	end
	if tier >= 4 then
		new("PointLight", { Color = acc.Color, Brightness = 3, Range = 16, Parent = anchor })
	end
	local pillar: Part? = nil
	if tier >= 5 then
		-- a soft column of light shooting up from the find
		pillar = new("Part", {
			Shape = Enum.PartType.Cylinder,
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Material = Enum.Material.Neon,
			Color = if rarity == "Secret" then C.White else acc.Color,
			Transparency = 0.55,
			Size = Vector3.new(40, 3, 3),
			CFrame = CFrame.new(pos + Vector3.new(0, 20, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Parent = folder,
		})
	end

	-- sounds: lid, then the rarity sting at the item
	local openSfx = OPEN_SFX[tostring(if typeof(data.Container) == "Instance" then (data.Container :: Instance):GetAttribute("Kind") else "")]
	Audio.playAt(openSfx or "BoxOpen", pos)
	task.delay(0.15, function()
		Audio.playAt(REVEAL_SFX[rarity] or "RevealCommon", pos, { volume = 1.2 })
		if tier >= 5 then
			Audio.play("Cheer")
		end
		if tier >= 6 then
			Audio.play("Boom")
		end
	end)
	if tier >= 3 or mutAcc then
		Audio.duck(HOLD + 1)
	end

	-- motion: rise with an overshoot, spin, bob; then fade + shrink
	local parts = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, { d, d.Transparency })
		end
	end
	local t0 = os.clock()
	local rise = 2.2 + (if tier >= 4 then 1 else 0)
	local conn: RBXScriptConnection
	local done = false
	local function cleanup()
		if done then
			return
		end
		done = true
		conn:Disconnect()
		folder:Destroy()
		local i = table.find(live, cleanup)
		if i then
			table.remove(live, i)
		end
	end
	table.insert(live, cleanup)

	local spinSpeed = if tier >= 4 then 2.2 else 1.4
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local up = TweenService:GetValue(math.clamp(t / 0.8, 0, 1), Enum.EasingStyle.Back, Enum.EasingDirection.Out) * rise
		local bob = math.sin(t * 2.4) * 0.15
		local fade = math.clamp((t - HOLD) / 0.6, 0, 1)
		local cf = base * CFrame.new(0, up + bob - fade * 0.8, 0) * CFrame.Angles(0, t * spinSpeed, 0)
		model:PivotTo(cf)
		if mutation == "Rainbow" and fade == 0 then
			for i, p in parts do
				(p[1] :: BasePart).Color = Ui.rainbow(t, i * 0.07)
			end
		end
		anchor.CFrame = base * CFrame.new(0, up, 0)
		if fade > 0 then
			for _, p in parts do
				(p[1] :: BasePart).Transparency = p[2] + (1 - p[2]) * fade
			end
			hl.FillTransparency = 0.6 + 0.4 * fade
			hl.OutlineTransparency = fade
			if emitter then
				emitter.Rate = 0
			end
			if pillar then
				pillar.Transparency = 0.55 + 0.45 * fade
			end
			bb.Enabled = fade < 0.5
		end
		if pillar and fade == 0 then
			pillar.Size = Vector3.new(40, 3 + math.sin(t * 6) * 0.4, 3 + math.sin(t * 6) * 0.4)
		end
		if t > HOLD + 0.7 then
			cleanup()
		end
	end)
end

-- Door rattles at the active unit when it rolls up (Peek) and down (Closing).
local function doorSound(name: string)
	local door = Net.unitPart(Net.get("UnitId"), "Door")
	if door then
		Audio.playAt(name, door)
	end
end

function Reveal.start()
	Net.state()
	local prev = Net.phase()
	Net.watch({ "Phase" }, function()
		local phase = Net.phase()
		if phase == prev then
			return
		end
		prev = phase
		if phase == "Peek" then
			doorSound("DoorUp")
		elseif phase == "Closing" then
			doorSound("DoorDown")
		end
	end)

	Net.remote("Reveal").OnClientEvent:Connect(function(data: any)
		if type(data) ~= "table" then
			return
		end
		local ok, err = pcall(play, data)
		if not ok then
			warn("[SOLD] reveal failed: " .. tostring(err))
		end
	end)
end

return Reveal
