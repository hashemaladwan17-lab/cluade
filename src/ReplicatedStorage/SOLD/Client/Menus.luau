--!strict
-- v3 menus: the left button rail (Bag, Book, Shop, Home) and the one shared panel that hosts
-- whichever menu is open. One menu at a time; Esc / gamepad B / the X close it. The panel sits
-- above the bid dock so bidding is never blocked. Also small helpers the menus share
-- (server actions with error toasts, item art in ViewportFrames, income maths).
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local SOLD = ReplicatedStorage:WaitForChild("SOLD")
local Client = SOLD:WaitForChild("Client")
local Shared = SOLD:WaitForChild("Shared")
local Ui = require(Client:WaitForChild("Ui"))
local Net = require(Client:WaitForChild("Net"))
local Audio = require(Client:WaitForChild("Audio"))
local Hud = require(Client:WaitForChild("Hud"))
local ItemArt = require(Client:WaitForChild("ItemArt"))
local Items = require(Shared:WaitForChild("Items"))
local Format = require(Shared:WaitForChild("Format"))
local Config = require(Shared:WaitForChild("Config")) :: any

local C, F = Ui.C, Ui.F
local new = Ui.new

local Menus = {}

export type Def = {
	Title: string,
	Color: Color3,
	-- builds the menu into `body` once; returns a refresh fn run on open and on every Profile
	Build: (body: Frame) -> (profile: any) -> (),
}

local defs: { [string]: Def } = {}
local built: { [string]: { frame: Frame, refresh: (any) -> () } } = {}
local openName: string? = nil

local gui: ScreenGui
local panel: Frame
local panelBody: Frame
local titleLabel: TextLabel
local titleBand: Frame
local railButtons: { [string]: TextButton } = {}
local first: TextButton? = nil

---------------------------------------------------------------- shared helpers
function Menus.gamepad(): boolean
	return UserInputService:GetLastInputType().Name:find("Gamepad") ~= nil
end

-- Run a server Action; on refusal play Error and toast the reason. Returns success.
function Menus.act(name: string, args: { [string]: any }?, okSound: string?): boolean
	local res = Net.action(name, args)
	if res.ok then
		if okSound then
			Audio.play(okSound)
		end
	else
		Audio.play("Error")
		Hud.toast(res.err or "Couldn't do that right now", C.Danger)
	end
	return res.ok
end

function Menus.toast(text: string, color: Color3?)
	Hud.toast(text, color or C.Sky)
end

function Menus.item(id: string): Items.Item?
	return Items.get(id)
end

-- $/s a collectible earns on a pedestal (mirrors V3: max(1, floor(Value*0.01)) x multiplier).
-- v4: the server sends IncomeMult; the fallback mirrors its formula.
function Menus.multiplier(p: any): number
	if p and type(p.IncomeMult) == "number" then
		return p.IncomeMult
	end
	local disc = if p then tonumber(p.Discovered) or 0 else 0
	local sets = if p then tonumber(p.SetCount) or 0 else 0
	local double = p and type(p.Passes) == "table" and p.Passes.DoubleCash == true
	return (1 + Menus.indexBonus() * disc + Menus.setBonus() * sets + (tonumber(p and p.FriendBoost) or 0)) * (if double then 2 else 1)
end
function Menus.indexBonus(): number
	return tonumber(Config.Progression and Config.Progression.IndexBonus) or 0.01
end
function Menus.setBonus(): number
	return tonumber(Config.Progression and Config.Progression.SetBonus) or 0.05
end
-- Config.Retention.<name>, or nil.
function Menus.retention(name: string): any
	local r = Config.Retention
	return if type(r) == "table" then r[name] else nil
end
-- "$1,000 + 2 Magnifiers" for a reward table {Cash, Magnifier, XRay, VaultKey}.
function Menus.rewardText(r: any): string
	if type(r) ~= "table" then
		return "?"
	end
	local parts = {}
	local function add(key: string, one: string, many: string)
		local n = tonumber(r[key])
		if n and n > 0 then
			table.insert(parts, if key == "Cash" then Format.money(n) else (n .. " " .. (if n == 1 then one else many)))
		end
	end
	add("Cash", "", "")
	add("Magnifier", "Magnifier", "Magnifiers")
	add("XRay", "X-Ray", "X-Rays")
	add("VaultKey", "Vault Key", "Vault Keys")
	return if #parts > 0 then table.concat(parts, " + ") else "?"
end
function Menus.incomeOf(value: number, p: any): number
	return math.floor(math.max(1, math.floor(value * 0.01)) * Menus.multiplier(p))
end

-- First free pedestal slot in the profile, or nil when all are taken.
function Menus.freeSlot(p: any): number?
	local slots = tonumber(p and p.Slots) or 8
	local used: { [number]: boolean } = {}
	for _, it in (p and type(p.Items) == "table" and p.Items or {}) :: any do
		local s = tonumber(it.Slot) or 0
		if s > 0 then
			used[s] = true
		end
	end
	for s = 1, slots do
		if not used[s] then
			return s
		end
	end
	return nil
end

-- Mega Vault drop rates, rarest last: { {Rarity, Pct} }. Config.Vault.Odds wins; fallback = V4_PLAN.
local DEFAULT_ODDS = { Uncommon = 10, Rare = 45, Epic = 32.5, Legendary = 10.3, Mythic = 2, Secret = 0.2 }
function Menus.vaultOdds(): { { Rarity: string, Pct: number } }
	local v = Config.Vault
	local odds = if type(v) == "table" and type(v.Odds) == "table" then v.Odds else DEFAULT_ODDS
	local out = {}
	for _, r in { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" } do
		local pct = tonumber(odds[r])
		if pct and pct > 0 then
			table.insert(out, { Rarity = r, Pct = pct })
		end
	end
	return out
end
function Menus.vaultRolls(): number
	local v = Config.Vault
	return if type(v) == "table" and type(v.Rolls) == "number" then v.Rolls else 6
end
function Menus.pct(n: number): string
	local s = string.format("%.2f", n):gsub("0+$", ""):gsub("%.$", "")
	return s .. "%"
end

-- Put item art in a ViewportFrame (built once, framed to fit). Silhouette = undiscovered.
function Menus.art(vpf: ViewportFrame, itemId: string, mut: string?, silhouette: boolean?)
	local it = Items.get(itemId)
	local ok, model = pcall(ItemArt.build, if it then it.Art else itemId, CFrame.new())
	if not ok or not model then
		return
	end
	Ui.mutate(model, mut)
	if mut == "Rainbow" then
		for i, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Color = Ui.rainbow(0, i * 0.07)
			end
		end
	end
	if silhouette then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Color = C.Ink
				d.Material = Enum.Material.SmoothPlastic
			elseif d:IsA("Decal") or d:IsA("Texture") or d:IsA("SurfaceGui") then
				d:Destroy()
			end
		end
		vpf.Ambient, vpf.LightColor = Color3.new(0, 0, 0), Color3.new(0, 0, 0)
	end
	local cf, size = model:GetBoundingBox()
	local cam = new("Camera", { FieldOfView = 30, Parent = vpf })
	local dist = math.max(size.X, size.Y, size.Z) / (2 * math.tan(math.rad(15))) + size.Z * 0.5
	local target = cf.Position
	cam.CFrame = CFrame.lookAt(target + Vector3.new(dist * 0.55, dist * 0.35, dist * 0.8), target)
	vpf.CurrentCamera = cam
	model.Parent = vpf
end

-- Label + pill chip helpers used across menus.
function Menus.label(props: { [string]: any }): TextLabel
	return new("TextLabel", props)
end

function Menus.chip(parent: Instance, text: string, color: Color3, props: { [string]: any }?): Frame
	local f = new("Frame", { BackgroundColor3 = color, Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, Parent = parent }, { Ui.corner(), Ui.pad(8, 0, 8, 0) })
	for k, v in props or {} do
		(f :: any)[k] = v
	end
	new("TextLabel", { Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Text = text, FontFace = F.Head, TextSize = 15, TextColor3 = C.White, Parent = f })
	return f
end

---------------------------------------------------------------- open / close
local function bindClose(on: boolean)
	if on then
		ContextActionService:BindActionAtPriority("SOLD_MenuClose", function(_, st)
			if st == Enum.UserInputState.Begin then
				Menus.close()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.Escape, Enum.KeyCode.ButtonB, Enum.KeyCode.Backspace)
	else
		ContextActionService:UnbindAction("SOLD_MenuClose")
	end
end

local function paintRail()
	for name, b in railButtons do
		local face = b:FindFirstChild("Face") :: Frame?
		local stroke = face and face:FindFirstChild("Open") :: UIStroke?
		if stroke then
			stroke.Enabled = name == openName
		end
	end
end

function Menus.close()
	if not openName then
		return
	end
	local was = openName
	openName = nil
	bindClose(false)
	Audio.play("Click", { pitch = 0.85 })
	local b = built[was]
	Ui.tween(Ui.scaler(panel), 0.18, { Scale = 0.85 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.18, function()
		if openName == nil then
			panel.Visible = false
		end
		if b then
			b.frame.Visible = openName == was
		end
	end)
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil
	end
	paintRail()
end

function Menus.open(name: string)
	local def = defs[name]
	if not def then
		return
	end
	if openName == name then
		return
	end
	for n, b in built do
		b.frame.Visible = n == name
	end
	if not built[name] then
		local frame = new("Frame", { Name = name, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = panelBody })
		built[name] = { frame = frame, refresh = def.Build(frame) }
	end
	openName = name
	titleLabel.Text = def.Title
	titleBand.BackgroundColor3 = def.Color
	panel.Visible = true
	Ui.pop(panel, 0.8, 0.3)
	Audio.play("Click")
	bindClose(true)
	paintRail()
	built[name].refresh(Net.profile)
	if Menus.gamepad() then
		task.defer(function()
			for _, d in built[name].frame:GetDescendants() do
				if d:IsA("GuiButton") and d.Selectable and d.Visible then
					GuiService.SelectedObject = d
					break
				end
			end
		end)
	end
end

function Menus.toggle(name: string)
	if openName == name then
		Menus.close()
	else
		Menus.open(name)
	end
end

function Menus.isOpen(name: string?): boolean
	return if name then openName == name else openName ~= nil
end

function Menus.register(name: string, def: Def)
	defs[name] = def
end

---------------------------------------------------------------- build
local RAIL = {
	{ "Inventory", "🎒", "BAG", C.Sky },
	{ "Collection", "📖", "BOOK", C.Grape },
	{ "Shop", "🛒", "SHOP", C.Sun },
	{ "Home", "🏠", "HOME", C.Mint },
}

local rail: Frame? = nil
type Extra = { name: string, icon: string, text: string, color: Color3, order: number, fn: () -> (), cb: (TextButton, TextLabel) -> () }
local extras: { Extra } = {}

local function railButton(name: string, icon: string, text: string, color: Color3, order: number): (TextButton, TextLabel)
	local btn, lbl = Ui.button({ Name = name, Size = UDim2.fromOffset(70, 70), Radius = 20, LayoutOrder = order, Parent = rail }, color, icon, 30)
	lbl.Size = UDim2.new(1, 0, 1, -16)
	local face = btn:FindFirstChild("Face") :: Frame
	local sub = new("TextLabel", { Name = "Sub", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -3), Size = UDim2.new(1, 0, 0, 16), Text = text, FontFace = F.Head, TextSize = 14, TextColor3 = C.White, Parent = face }, { Ui.textStroke(Ui.darken(color, 0.45), 1.5) })
	btn.MouseEnter:Connect(function()
		Audio.play("Hover")
	end)
	return btn, sub
end

-- Extra rail buttons (Daily, Gift...) from other modules; works before or after the rail is built.
-- cb(button, subLabel) runs once the button exists.
function Menus.addRail(name: string, icon: string, text: string, color: Color3, order: number, fn: () -> (), cb: (TextButton, TextLabel) -> ())
	if rail then
		local b, sub = railButton(name, icon, text, color, order)
		b.Activated:Connect(fn)
		cb(b, sub)
	else
		table.insert(extras, { name = name, icon = icon, text = text, color = color, order = order, fn = fn, cb = cb })
	end
end

local function buildRail()
	rail = new("Frame", { Name = "Rail", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 84), Size = UDim2.fromOffset(76, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = gui }, {
		Ui.list(Enum.FillDirection.Vertical, 10, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top),
	})
	for _, e in extras do
		local b, sub = railButton(e.name, e.icon, e.text, e.color, e.order)
		b.Activated:Connect(e.fn)
		e.cb(b, sub)
	end
	extras = {}
	for i, r in RAIL do
		local name, icon, text, color = r[1] :: string, r[2] :: string, r[3] :: string, r[4] :: Color3
		local btn = railButton(name, icon, text, color, i)
		local face = btn:FindFirstChild("Face") :: Frame
		local open = Ui.stroke(C.White, 0, 4)
		open.Name, open.Enabled, open.Parent = "Open", false, face
		btn.Activated:Connect(function()
			if name == "Home" then
				Audio.play("Click")
				Menus.close()
				Menus.act("Home", {})
			else
				Menus.toggle(name)
			end
		end)
		railButtons[name] = btn
		if i == 1 then
			first = btn
		end
	end
	-- gamepad: D-pad left jumps into the rail
	ContextActionService:BindAction("SOLD_Rail", function(_, st)
		if st == Enum.UserInputState.Begin and first then
			GuiService.SelectedObject = first
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.DPadLeft)
end

local function buildPanel()
	local holder, body = Ui.card({ Name = "Panel", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 30, 0, 82), Size = UDim2.fromOffset(800, 470), Parent = gui }, 26)
	holder.Visible = false
	panel = holder
	Ui.stroke(C.Line, 0, 3).Parent = body
	titleBand = new("Frame", { BackgroundColor3 = C.Sky, Size = UDim2.new(1, 0, 0, 58), Parent = body }, { Ui.corner(26) })
	-- square off the band's bottom corners
	local strip = new("Frame", { BackgroundColor3 = C.Sky, Position = UDim2.new(0, 0, 1, -20), Size = UDim2.new(1, 0, 0, 20), Parent = titleBand })
	titleBand:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
		strip.BackgroundColor3 = titleBand.BackgroundColor3
	end)
	titleLabel = new("TextLabel", { Position = UDim2.fromOffset(24, 4), Size = UDim2.new(1, -100, 0, 44), Text = "", FontFace = F.Head, TextSize = 34, TextColor3 = C.White, TextXAlignment = Enum.TextXAlignment.Left, Parent = titleBand }, { Ui.textStroke(C.Shadow, 2) })
	local close = Ui.button({ Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 6), Size = UDim2.fromOffset(46, 46), Radius = 23 }, C.Tomato, "X", 24)
	close.Parent = body
	close.Activated:Connect(Menus.close)
	panelBody = new("Frame", { Name = "Content", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 62), Size = UDim2.new(1, -32, 1, -76), Parent = body })
end

function Menus.start()
	gui = Ui.screen("SOLD_Menus", 6)
	buildRail()
	buildPanel()
	-- every menu module registers itself and is started from here
	for _, n in { "Inventory", "CollectionBook", "Shop", "Vault", "Rank" } do
		local ok, err = pcall(function()
			require(Client:WaitForChild(n) :: ModuleScript).register(Menus)
		end)
		if not ok then
			warn("[SOLD] " .. n .. " failed: " .. tostring(err))
		end
	end
	Net.onProfile(function(p)
		if openName and built[openName] then
			built[openName].refresh(p)
		end
	end)
end

return Menus
