--!strict
-- SurfaceGuis for the plaza's SOLD_AuctionBoard (now/next auction + today's top finds) and the
-- office SOLD_Leaderboard (richest dealers). Guis live in PlayerGui and adorn the tagged parts,
-- so they follow parts streaming in and out.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SOLD = ReplicatedStorage:WaitForChild("SOLD")
local Client = SOLD:WaitForChild("Client")
local Format = require(SOLD:WaitForChild("Shared"):WaitForChild("Format"))
local Ui = require(Client:WaitForChild("Ui"))
local Net = require(Client:WaitForChild("Net"))

local C, F = Ui.C, Ui.F
local new = Ui.new

local Boards = {}

local PPS = 40 -- pixels per stud

type Find = { Name: string, Winner: string, Value: number, Rarity: string }
local topFinds: { Find } = {}

type AuctionView = { phaseChip: Frame, phase: TextLabel, unit: TextLabel, timer: TextLabel, bid: TextLabel, finds: Frame, size: Frame, sizeLabel: TextLabel, sizeShown: string? }
type LeaderView = { rows: Frame, made: { { [string]: any } }? }
type GlobalEntry = { Name: string, Worth: number, UserId: number? }

local auctionViews: { [BasePart]: AuctionView } = {}
local leaderViews: { [BasePart]: LeaderView } = {}
local globalViews: { [BasePart]: LeaderView } = {}
local globalTop: { GlobalEntry } = {}
local guis: { [BasePart]: SurfaceGui } = {}

local function surface(part: BasePart, pg: PlayerGui): SurfaceGui
	local g: SurfaceGui = new("SurfaceGui", {
		Name = "SOLD_Board_" .. part.Name,
		Adornee = part,
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = PPS,
		LightInfluence = 0,
		MaxDistance = 300,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = pg,
	})
	new("Frame", { Name = "Bg", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Cream, Parent = g }, { Ui.corner(36), Ui.stroke(C.White, 0, 12) })
	guis[part] = g
	return g
end

local function header(g: SurfaceGui, text: string, color: Color3)
	local h = new("Frame", { Position = UDim2.fromOffset(24, 24), Size = UDim2.new(1, -48, 0, 90), BackgroundColor3 = color, Parent = g }, { Ui.corner(28) })
	new("TextLabel", { Size = UDim2.fromScale(1, 1), Text = text, FontFace = F.Head, TextSize = 64, TextColor3 = C.White, Parent = h }, { Ui.textStroke(Ui.darken(color, 0.35), 4) })
end

---------------------------------------------------------------- auction board
local function buildAuction(part: BasePart, pg: PlayerGui)
	local g = surface(part, pg)
	header(g, "SOLD! AUCTIONS", C.Sky)
	local left = new("Frame", { Position = UDim2.new(0, 24, 0, 134), Size = UDim2.new(0.5, -36, 1, -158), BackgroundColor3 = C.White, Parent = g }, { Ui.corner(28) })
	local phaseChip = new("Frame", { Position = UDim2.fromOffset(20, 20), Size = UDim2.fromOffset(220, 54), BackgroundColor3 = C.Sky, Parent = left }, { Ui.corner() })
	local phase = new("TextLabel", { Size = UDim2.fromScale(1, 1), Text = "NEXT UP", FontFace = F.Head, TextSize = 34, TextColor3 = C.White, Parent = phaseChip })
	local timer = new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 14), Size = UDim2.fromOffset(200, 64), Text = "00:00", FontFace = F.Head, TextSize = 60, TextXAlignment = Enum.TextXAlignment.Right, Parent = left })
	local unit = new("TextLabel", { Position = UDim2.fromOffset(20, 90), Size = UDim2.new(1, -40, 0, 90), Text = "UNIT —", FontFace = F.Head, TextSize = 84, TextXAlignment = Enum.TextXAlignment.Left, Parent = left })
	local size = new("Frame", { Position = UDim2.fromOffset(20, 182), Size = UDim2.fromOffset(0, 48), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.Sky, Visible = false, Parent = left }, { Ui.corner(), Ui.pad(18, 0, 18, 0) })
	local sizeLabel = new("TextLabel", { Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Text = "", FontFace = F.Head, TextSize = 34, TextColor3 = C.White, Parent = size })
	local bid = new("TextLabel", { Position = UDim2.fromOffset(20, 240), Size = UDim2.new(1, -40, 1, -250), Text = "", FontFace = F.Heavy, TextSize = 34, TextColor3 = C.Sub, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Parent = left })

	local right = new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 134), Size = UDim2.new(0.5, -36, 1, -158), BackgroundColor3 = C.White, Parent = g }, { Ui.corner(28) })
	new("TextLabel", { Position = UDim2.fromOffset(20, 12), Size = UDim2.new(1, -40, 0, 50), Text = "TOP FINDS TODAY", FontFace = F.Head, TextSize = 40, TextColor3 = C.Sun, TextXAlignment = Enum.TextXAlignment.Left, Parent = right }, { Ui.textStroke(Ui.darken(C.Sun, 0.4), 2) })
	local finds = new("Frame", { Position = UDim2.fromOffset(20, 70), Size = UDim2.new(1, -40, 1, -84), BackgroundTransparency = 1, Parent = right }, { Ui.list(Enum.FillDirection.Vertical, 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Top) })
	auctionViews[part] = { phaseChip = phaseChip, phase = phase, unit = unit, timer = timer, bid = bid, finds = finds, size = size, sizeLabel = sizeLabel }
end

local function paintFinds(v: AuctionView)
	for _, c in v.finds:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	if #topFinds == 0 then
		local row = new("Frame", { Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1, Parent = v.finds })
		new("TextLabel", { Size = UDim2.fromScale(1, 1), Text = "Nothing yet — go find something!", TextSize = 30, TextColor3 = C.Sub, Parent = row })
		return
	end
	for i, f in topFinds do
		local acc = Ui.rarity(f.Rarity)
		local row = new("Frame", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 58), BackgroundColor3 = Ui.lighten(acc.Color, 0.82), Parent = v.finds }, { Ui.corner(16) })
		new("Frame", { Position = UDim2.fromOffset(10, 13), Size = UDim2.fromOffset(32, 32), BackgroundColor3 = acc.Color, Parent = row }, { Ui.corner() })
		new("TextLabel", { Position = UDim2.fromOffset(54, 2), Size = UDim2.new(0.62, -54, 0, 32), Text = f.Name, FontFace = F.Head, TextSize = 28, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
		new("TextLabel", { Position = UDim2.fromOffset(54, 32), Size = UDim2.new(0.62, -54, 0, 22), Text = f.Winner, TextSize = 20, TextColor3 = C.Sub, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
		new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0), Size = UDim2.new(0.38, 0, 1, 0), Text = Format.money(f.Value), FontFace = F.Head, TextSize = 32, TextColor3 = C.Cash, TextXAlignment = Enum.TextXAlignment.Right, Parent = row })
	end
end

local function paintAuction(v: AuctionView)
	local phase = Net.phase()
	local acc = Ui.phase(phase)
	v.phaseChip.BackgroundColor3 = acc.Color
	v.phase.Text = acc.Label
	v.unit.Text = "UNIT " .. tostring(Net.get("UnitId") or "—")
	v.timer.Text = Format.clock(Net.timeLeft())
	-- size chip: only touch it when it changes (SurfaceGui redraws are slow)
	local sz = if Net.get("UnitId") then Net.unitSize() else nil
	if sz ~= v.sizeShown then
		v.sizeShown = sz
		local sacc = sz and Ui.Size[sz]
		v.size.Visible = sacc ~= nil
		if sacc then
			v.size.BackgroundColor3 = sacc.Color
			v.sizeLabel.Text = if sz == "Large" then "LARGE UNIT!" else sacc.Label .. " UNIT"
		end
	end
	local high = Net.get("HighBid") or 0
	if phase == "Opening" or (phase == "Closing" and Net.get("Winner")) then
		v.bid.Text = string.format("SOLD to %s for %s", tostring(Net.get("Winner") or "?"), Format.money(Net.get("Paid") or 0))
		v.bid.TextColor3 = C.Tomato
	elseif phase == "Bidding" and high > 0 then
		v.bid.Text = string.format("High bid %s\n%s", Format.money(high), tostring(Net.get("HighBidder") or ""))
		v.bid.TextColor3 = C.Tomato
	elseif phase == "Bidding" or phase == "Peek" then
		v.bid.Text = "Opening bid " .. Format.money(Net.get("Opening") or 0)
		v.bid.TextColor3 = C.Ink
	else
		v.bid.Text = "Head over and take a peek!"
		v.bid.TextColor3 = C.Sub
	end
end

---------------------------------------------------------------- leaderboard
local function buildLeader(part: BasePart, pg: PlayerGui)
	local g = surface(part, pg)
	header(g, "TOP DEALERS", C.Mint)
	local rows = new("Frame", { Position = UDim2.fromOffset(24, 134), Size = UDim2.new(1, -48, 1, -158), BackgroundTransparency = 1, Parent = g }, { Ui.list(Enum.FillDirection.Vertical, 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Top) })
	leaderViews[part] = { rows = rows }
end

local function stat(p: Player, name: string): number
	local a = p:GetAttribute(name)
	if type(a) == "number" then
		return a
	end
	local ls = p:FindFirstChild("leaderstats")
	local v = ls and ls:FindFirstChild(if name == "UnitsWon" then "Units" elseif name == "NetWorth" then "Worth" else name)
	return if v and v:IsA("ValueBase") then tonumber((v :: any).Value) or 0 else 0
end

local MEDALS = { Color3.fromRGB(255, 196, 0), Color3.fromRGB(170, 180, 200), Color3.fromRGB(220, 140, 80) }

-- Rows are built once per row count and then only their texts change: these big SurfaceGuis can take
-- seconds to re-rasterize, so destroying and rebuilding rows every refresh left the boards blank.
local function rowsFor(v: LeaderView, count: number, make: (i: number) -> { [string]: any }): { { [string]: any } }
	local made = v.made
	if made and #made == count then
		return made
	end
	for _, c in v.rows:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	local out = {}
	for i = 1, count do
		out[i] = make(i)
	end
	v.made = out
	return out
end

local function paintLeader(v: LeaderView)
	local list = Players:GetPlayers()
	table.sort(list, function(a, b)
		return stat(a, "NetWorth") > stat(b, "NetWorth")
	end)
	local rowH = math.max(44, math.floor((v.rows.AbsoluteSize.Y - 8 * 8) / 8))
	local made = rowsFor(v, math.min(#list, 8), function(i)
		local row = new("Frame", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, if rowH > 0 then math.min(rowH, 64) else 56), BackgroundColor3 = C.White, Parent = v.rows }, { Ui.corner(16) })
		local badge = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(42, 42), BackgroundColor3 = MEDALS[i] or C.Line, Parent = row }, { Ui.corner() })
		new("TextLabel", { Size = UDim2.fromScale(1, 1), Text = tostring(i), FontFace = F.Head, TextSize = 26, TextColor3 = if i <= 3 then C.White else C.Ink, Parent = badge })
		return {
			row = row,
			name = new("TextLabel", { Position = UDim2.fromOffset(60, 0), Size = UDim2.new(0.55, -60, 1, 0), Text = "", FontFace = F.Heavy, TextSize = 26, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = row }),
			worth = new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0), Size = UDim2.new(0.45, 0, 0.62, 0), Text = "", FontFace = F.Head, TextSize = 28, TextColor3 = C.Cash, TextXAlignment = Enum.TextXAlignment.Right, Parent = row }),
			sub = new("TextLabel", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -2), Size = UDim2.new(0.45, 0, 0.38, 0), Text = "", TextSize = 17, TextColor3 = C.Sub, TextXAlignment = Enum.TextXAlignment.Right, Parent = row }),
		}
	end)
	for i, m in made do
		local p = list[i]
		m.row.BackgroundColor3 = if p == Players.LocalPlayer then Ui.lighten(C.Mint, 0.75) else C.White
		m.name.Text = p.DisplayName
		m.worth.Text = Format.money(stat(p, "NetWorth"))
		m.sub.Text = string.format("+%s/s · %d units", Format.money(stat(p, "IncomePerSec")), stat(p, "UnitsWon"))
	end
end

---------------------------------------------------------------- global board (WORLD'S RICHEST)
local function buildGlobal(part: BasePart, pg: PlayerGui)
	local g = surface(part, pg)
	header(g, "🌍 WORLD'S RICHEST", C.Sun)
	local rows = new("Frame", { Position = UDim2.fromOffset(24, 134), Size = UDim2.new(1, -48, 1, -158), BackgroundTransparency = 1, Parent = g }, { Ui.list(Enum.FillDirection.Vertical, 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Top) })
	globalViews[part] = { rows = rows }
end

local function paintGlobal(v: LeaderView)
	local loading = v.made ~= nil and v.made[1] ~= nil and v.made[1].loading == true
	if #globalTop == 0 then
		if not loading then
			v.made = nil
			rowsFor(v, 1, function()
				local row = new("Frame", { Size = UDim2.new(1, 0, 0, 60), BackgroundTransparency = 1, Parent = v.rows })
				new("TextLabel", { Size = UDim2.fromScale(1, 1), Text = "Loading the world's richest…", TextSize = 30, TextColor3 = C.Sub, Parent = row })
				return { loading = true }
			end)
		end
		return
	end
	if loading then
		v.made = nil
	end
	local count = math.min(#globalTop, 10)
	local rowH = math.clamp(math.floor((v.rows.AbsoluteSize.Y - 8 * (count - 1)) / math.max(count, 1)), 40, 64)
	local meId = Players.LocalPlayer.UserId
	local made = rowsFor(v, count, function(i)
		local row = new("Frame", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, rowH), BackgroundColor3 = C.White, Parent = v.rows }, { Ui.corner(16) })
		local badge = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(rowH - 12, rowH - 12), BackgroundColor3 = MEDALS[i] or C.Line, Parent = row }, { Ui.corner() })
		new("TextLabel", { Size = UDim2.fromScale(1, 1), Text = tostring(i), FontFace = F.Head, TextSize = 26, TextColor3 = if i <= 3 then C.White else C.Ink, Parent = badge })
		return {
			row = row,
			name = new("TextLabel", { Position = UDim2.fromOffset(rowH + 8, 0), Size = UDim2.new(0.6, -rowH - 8, 1, 0), Text = "", FontFace = F.Heavy, TextSize = 28, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = row }),
			worth = new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0), Size = UDim2.new(0.4, 0, 1, 0), Text = "", FontFace = F.Head, TextSize = 30, TextColor3 = C.Cash, TextXAlignment = Enum.TextXAlignment.Right, Parent = row }),
		}
	end)
	for i, m in made do
		local e = globalTop[i]
		m.row.BackgroundColor3 = if e.UserId == meId then Ui.lighten(C.Sun, 0.75) else C.White
		m.name.Text = e.Name
		m.worth.Text = Format.money(e.Worth)
	end
end

local function readGlobal(sv: StringValue)
	local ok, data = pcall(function()
		return game:GetService("HttpService"):JSONDecode(sv.Value)
	end)
	if not ok or type(data) ~= "table" then
		return
	end
	local out: { GlobalEntry } = {}
	for _, e in data do
		if type(e) == "table" then
			table.insert(out, { Name = tostring(e.Name or "?"), Worth = tonumber(e.Worth) or 0, UserId = tonumber(e.UserId) })
		end
	end
	table.sort(out, function(a: GlobalEntry, b: GlobalEntry)
		return a.Worth > b.Worth
	end)
	globalTop = out
	for _, v in globalViews do
		paintGlobal(v)
	end
end

---------------------------------------------------------------- lifecycle
local function track(tag: string, build: (BasePart, PlayerGui) -> (), pg: PlayerGui)
	local function add(inst: Instance)
		if inst:IsA("BasePart") and not guis[inst] then
			build(inst, pg)
		end
	end
	for _, i in CollectionService:GetTagged(tag) do
		add(i)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst)
		if inst:IsA("BasePart") and guis[inst] then
			guis[inst]:Destroy()
			guis[inst] = nil
			auctionViews[inst] = nil
			leaderViews[inst] = nil
			globalViews[inst] = nil
		end
	end)
end

function Boards.start()
	local pg = Net.me():WaitForChild("PlayerGui") :: PlayerGui
	track("SOLD_AuctionBoard", buildAuction, pg)
	track("SOLD_Leaderboard", buildLeader, pg)
	track("SOLD_GlobalBoard", function(part, g)
		buildGlobal(part, g)
		task.defer(paintGlobal, globalViews[part])
	end, pg)
	task.spawn(function()
		local sv = SOLD:WaitForChild("GlobalTop")
		if sv:IsA("StringValue") then
			readGlobal(sv)
			sv.Changed:Connect(function()
				readGlobal(sv)
			end)
		end
	end)

	task.spawn(function()
		local n = 0
		while true do
			pcall(function()
				for _, v in auctionViews do
					paintAuction(v)
				end
				if n % 8 == 0 then
					for _, v in leaderViews do
						paintLeader(v)
					end
				end
			end)
			n += 1
			task.wait(0.25)
		end
	end)

	local function refreshFinds()
		for _, v in auctionViews do
			paintFinds(v)
		end
	end
	refreshFinds()
	CollectionService:GetInstanceAddedSignal("SOLD_AuctionBoard"):Connect(function()
		task.defer(refreshFinds)
	end)

	Net.remote("Reveal").OnClientEvent:Connect(function(d: any)
		if type(d) ~= "table" then
			return
		end
		table.insert(topFinds, { Name = tostring(d.Name or "?"), Winner = tostring(d.Winner or "?"), Value = tonumber(d.Value) or 0, Rarity = tostring(d.Rarity or "Common") })
		table.sort(topFinds, function(a: Find, b: Find)
			return a.Value > b.Value
		end)
		while #topFinds > 5 do
			table.remove(topFinds)
		end
		refreshFinds()
	end)
end

return Boards
