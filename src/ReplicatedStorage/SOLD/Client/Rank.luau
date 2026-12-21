--!strict
-- v5 money sinks: the RANK menu. Left: your rank, the next one (cash + Book items needed, what it
-- unlocks) and RANK UP. Right: Showroom upgrades and Rebirth (two-click confirm). The server checks
-- everything (actions RankUp, UpgradeShowroom, Rebirth); this only shows the numbers it sends.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SOLD = ReplicatedStorage:WaitForChild("SOLD")
local Client = SOLD:WaitForChild("Client")
local Shared = SOLD:WaitForChild("Shared")
local Format = require(Shared:WaitForChild("Format"))
local Config = require(Shared:WaitForChild("Config")) :: any
local Ui = require(Client:WaitForChild("Ui"))
local Net = require(Client:WaitForChild("Net"))
local Audio = require(Client:WaitForChild("Audio"))

local C, F = Ui.C, Ui.F
local new = Ui.new

local ORANGE = Color3.fromRGB(255, 140, 40)
local REBIRTH = Color3.fromRGB(235, 70, 200)
local GREY = Color3.fromRGB(150, 156, 178)

local Rank = {}
local Menus: any = nil

-- "$250M" style for big numbers on buttons
local function short(n: number): string
	local units = { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }
	for _, u in units do
		if n >= u[1] then
			local v = n / u[1]
			local s = if v >= 100 then string.format("%d", math.floor(v)) else string.format("%.1f", math.floor(v * 10) / 10)
			return "$" .. (string.gsub(s, "%.0$", "")) .. u[2]
		end
	end
	return Format.money(n)
end

local function rankName(i: number): string
	local r = Config.Ranks[i]
	return if r then string.upper(r.Name) else "?"
end

-- What reaching rank i unlocks, for the "next rank" line.
local function unlockText(i: number): string
	for _, name in Config.StakesOrder do
		local st = Config.Stakes[name]
		if st.Rank == i then
			return string.format("Unlocks %s UNITS (loot x%d)!", st.Label, st.Mult)
		end
	end
	return string.format("+%d%% income", math.floor(Config.RankBonus * 100 + 0.5))
end

local function bar(parent: Instance, y: number, color: Color3): (Frame, TextLabel)
	local back = new("Frame", { Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, 26), BackgroundColor3 = C.Line, Parent = parent }, { Ui.corner(13) })
	local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = color, Parent = back }, { Ui.corner(13) })
	local lbl = new("TextLabel", { Size = UDim2.fromScale(1, 1), Text = "", FontFace = F.Head, TextSize = 16, TextColor3 = C.White, ZIndex = 2, Parent = back }, { Ui.textStroke(C.Shadow, 1.5) })
	return fill, lbl
end

local function setBar(fill: Frame, lbl: TextLabel, have: number, need: number, text: string)
	local f = if need <= 0 then 1 else math.clamp(have / need, 0, 1)
	Ui.tween(fill, 0.25, { Size = UDim2.fromScale(math.max(f, 0.04), 1) })
	lbl.Text = text
end

local function buildScreen(body: Frame): (any) -> ()
	---------------------------------------------------------------- left: rank
	local left = new("Frame", { Size = UDim2.new(0.5, -8, 1, 0), BackgroundColor3 = C.Cream, Parent = body }, { Ui.corner(18), Ui.stroke(ORANGE, 0, 3) })
	local cur = new("TextLabel", { Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 22), Text = "", TextSize = 17, TextColor3 = C.Sub, Parent = left })
	local name = new("TextLabel", { Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 50), Text = "", FontFace = F.Head, TextSize = 44, TextColor3 = ORANGE, Parent = left }, { Ui.textStroke(C.White, 3) })
	local perk = new("TextLabel", { Position = UDim2.fromOffset(0, 76), Size = UDim2.new(1, 0, 0, 22), Text = "", FontFace = F.Heavy, TextSize = 18, TextColor3 = C.Cash, Parent = left })
	new("Frame", { Position = UDim2.new(0, 16, 0, 106), Size = UDim2.new(1, -32, 0, 2), BackgroundColor3 = C.Line, Parent = left })
	local nextLbl = new("TextLabel", { Position = UDim2.fromOffset(16, 114), Size = UDim2.new(1, -32, 0, 28), Text = "", FontFace = F.Head, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, Parent = left })
	local unlock = new("TextLabel", { Position = UDim2.fromOffset(16, 142), Size = UDim2.new(1, -32, 0, 22), Text = "", FontFace = F.Heavy, TextSize = 17, TextColor3 = C.Grape, TextXAlignment = Enum.TextXAlignment.Left, Parent = left })
	new("TextLabel", { Position = UDim2.fromOffset(16, 168), Size = UDim2.new(1, -32, 0, 20), Text = "💵 Cash", TextSize = 15, TextColor3 = C.Sub, TextXAlignment = Enum.TextXAlignment.Left, Parent = left })
	local cashFill, cashLbl = bar(left, 188, C.Cash)
	new("TextLabel", { Position = UDim2.fromOffset(16, 220), Size = UDim2.new(1, -32, 0, 20), Text = "📖 Different items found", TextSize = 15, TextColor3 = C.Sub, TextXAlignment = Enum.TextXAlignment.Left, Parent = left })
	local bookFill, bookLbl = bar(left, 240, C.Grape)
	local up, upLbl = Ui.button({ Name = "RankUp", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.new(1, -32, 0, 70), Radius = 20, Parent = left }, ORANGE, "RANK UP!", 32)

	---------------------------------------------------------------- right: showroom + rebirth
	local right = new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.5, -8, 1, 0), BackgroundTransparency = 1, Parent = body }, { Ui.list(Enum.FillDirection.Vertical, 12) })

	local show = new("Frame", { Size = UDim2.new(1, 0, 0, 140), BackgroundColor3 = C.Cream, LayoutOrder = 1, Parent = right }, { Ui.corner(18), Ui.stroke(C.Sky, 0, 3) })
	local showTitle = new("TextLabel", { Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -32, 0, 30), Text = "", FontFace = F.Head, TextSize = 24, TextColor3 = C.Sky, TextXAlignment = Enum.TextXAlignment.Left, Parent = show })
	new("TextLabel", { Position = UDim2.fromOffset(16, 38), Size = UDim2.new(1, -32, 0, 22), Text = string.format("Fancier showroom: +%d%% income per level", math.floor(Config.ShowroomUp.Bonus * 100 + 0.5)), TextSize = 16, TextColor3 = C.Sub, TextXAlignment = Enum.TextXAlignment.Left, Parent = show })
	local showBtn, showLbl = Ui.button({ Name = "UpgradeShowroom", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -32, 0, 58), Radius = 18, Parent = show }, C.Sky, "UPGRADE", 24)

	local reb = new("Frame", { Size = UDim2.new(1, 0, 1, -152), BackgroundColor3 = Color3.fromRGB(46, 30, 66), LayoutOrder = 2, Parent = right }, { Ui.corner(18), Ui.stroke(REBIRTH, 0, 3) })
	local rebTitle = new("TextLabel", { Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -32, 0, 32), Text = "REBIRTH", FontFace = F.Head, TextSize = 28, TextColor3 = REBIRTH, TextXAlignment = Enum.TextXAlignment.Left, Parent = reb }, { Ui.textStroke(Color3.new(0, 0, 0), 2) })
	local rebNeed = new("TextLabel", { Position = UDim2.fromOffset(16, 40), Size = UDim2.new(1, -32, 0, 22), Text = "", FontFace = F.Heavy, TextSize = 17, TextColor3 = C.White, TextXAlignment = Enum.TextXAlignment.Left, Parent = reb })
	local rebGain = new("TextLabel", { Position = UDim2.fromOffset(16, 62), Size = UDim2.new(1, -32, 0, 22), Text = "", FontFace = F.Heavy, TextSize = 17, TextColor3 = C.Sun, TextXAlignment = Enum.TextXAlignment.Left, Parent = reb })
	new("TextLabel", { Position = UDim2.fromOffset(16, 84), Size = UDim2.new(1, -32, 0, 40), Text = "Resets your cash and rank. You KEEP your items, Book, gadgets and keys.", TextWrapped = true, TextSize = 15, TextColor3 = Color3.fromRGB(210, 200, 230), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Parent = reb })
	local rebBtn, rebLbl = Ui.button({ Name = "Rebirth", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -32, 0, 56), Radius = 18, Parent = reb }, REBIRTH, "REBIRTH", 24)

	---------------------------------------------------------------- state + buttons
	local last: any = nil
	local canRank, canShow, canReb = false, false, false
	local confirmUntil = 0

	local function refresh(p: any)
		if type(p) ~= "table" then
			return
		end
		last = p
		local rank = tonumber(p.Rank) or 1
		local rebirths = tonumber(p.Rebirths) or 0
		local cash = Net.cash() -- live (income ticks don't send a new snapshot)
		local disc = tonumber(p.Discovered) or 0
		local max = #Config.Ranks
		cur.Text = string.format("RANK %d / %d", rank, max) .. (if rebirths > 0 then string.format("   ·   REBIRTH %d", rebirths) else "")
		name.Text = rankName(rank)
		perk.Text = string.format("Income x%g", math.floor((tonumber(p.IncomeMult) or 1) * 100 + 0.5) / 100)
		local nxt = Config.Ranks[rank + 1]
		local cost = tonumber(p.RankCost) or 0
		if nxt then
			nextLbl.Text = "NEXT: " .. rankName(rank + 1)
			unlock.Text = unlockText(rank + 1)
			setBar(cashFill, cashLbl, cash, cost, Format.money(math.min(cash, cost)) .. " / " .. Format.money(cost))
			setBar(bookFill, bookLbl, disc, nxt.Need, string.format("%d / %d", math.min(disc, nxt.Need), nxt.Need))
			canRank = cash >= cost and disc >= nxt.Need
			upLbl.Text = if canRank then "RANK UP!" else "RANK UP  " .. short(cost)
		else
			nextLbl.Text = "TOP RANK!"
			unlock.Text = "Rebirth for a permanent income boost"
			setBar(cashFill, cashLbl, 1, 1, "MAX")
			setBar(bookFill, bookLbl, disc, math.max(disc, 1), tostring(disc))
			canRank = false
			upLbl.Text = "MAX RANK"
		end
		Ui.paintButton(up, if canRank then ORANGE else GREY)

		local lv = tonumber(p.ShowroomLv) or 0
		local scost = tonumber(p.ShowroomCost) or 0
		showTitle.Text = string.format("SHOWROOM  LV %d / %d", lv, Config.ShowroomUp.Max)
		if lv >= Config.ShowroomUp.Max then
			canShow = false
			showLbl.Text = "MAXED OUT"
		else
			canShow = cash >= scost
			showLbl.Text = "UPGRADE  " .. short(scost)
		end
		Ui.paintButton(showBtn, if canShow then C.Sky else GREY)

		local rcost = tonumber(p.RebirthCost) or 0
		rebTitle.Text = if rebirths > 0 then string.format("REBIRTH %d", rebirths + 1) else "REBIRTH"
		rebNeed.Text = string.format("Needs %s + %s", rankName(max), short(rcost))
		local now = 1 + Config.Rebirth.Bonus * rebirths
		rebGain.Text = string.format("Income x%g  >>  x%g forever  +  %d Vault Keys", now, now + Config.Rebirth.Bonus, Config.Rebirth.Keys)
		canReb = rank >= max and cash >= rcost
		if os.clock() > confirmUntil then
			rebLbl.Text = if canReb then "REBIRTH!" else "REBIRTH  " .. short(rcost)
		end
		Ui.paintButton(rebBtn, if canReb then REBIRTH else GREY)
	end

	Net.me():GetAttributeChangedSignal("Cash"):Connect(function()
		if last and Menus.isOpen("Rank") then
			refresh(last)
		end
	end)

	local function deny(frame: GuiObject, msg: string)
		Audio.play("Error")
		Ui.shake(frame)
		Menus.toast(msg, C.Danger)
	end

	up.Activated:Connect(function()
		local p = last
		local rank = p and tonumber(p.Rank) or 1
		local nxt = Config.Ranks[rank + 1]
		if not nxt then
			return deny(up, "You're the top rank! Rebirth for more income.")
		end
		if not canRank then
			if (tonumber(p and p.Discovered) or 0) < nxt.Need then
				return deny(up, string.format("Find %d different items for your Book first!", nxt.Need))
			end
			return deny(up, "Not enough cash yet. Win more auctions!")
		end
		if Menus.act("RankUp", {}, "Reward") then
			Ui.pop(name, 1.4, 0.4)
		end
	end)
	showBtn.Activated:Connect(function()
		if not canShow then
			return deny(showBtn, "Not enough cash yet.")
		end
		Menus.act("UpgradeShowroom", {}, "Buy")
	end)
	rebBtn.Activated:Connect(function()
		if not canReb then
			return deny(rebBtn, string.format("Reach %s and save up first!", rankName(#Config.Ranks)))
		end
		-- two clicks: the first arms it for 3 s
		if os.clock() > confirmUntil then
			confirmUntil = os.clock() + 3
			Audio.play("Click")
			rebLbl.Text = "SURE? CLICK AGAIN"
			task.delay(3.05, function()
				if last then
					refresh(last)
				end
			end)
			return
		end
		confirmUntil = 0
		if Menus.act("Rebirth", {}, "Reward") then
			Ui.pop(rebTitle, 1.5, 0.5)
		end
	end)

	return refresh
end

---------------------------------------------------------------- register
function Rank.register(M: any)
	Menus = M
	Menus.register("Rank", { Title = "RANK UP", Color = ORANGE, Build = buildScreen })
	local dot: Frame? = nil
	Menus.addRail("Rank", "⭐", "RANK", ORANGE, 4, function()
		Menus.toggle("Rank")
	end, function(btn)
		local face = btn:FindFirstChild("Face") :: Frame
		dot = new("Frame", { Name = "Dot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = C.Danger, Visible = false, ZIndex = 5, Parent = face }, { Ui.corner(), Ui.stroke(C.White, 0, 3) })
	end)
	-- red dot when a rank up is affordable
	local function paintDot()
		local p = Net.profile
		if not (dot and type(p) == "table") then
			return
		end
		local rank = tonumber(p.Rank) or 1
		local nxt = Config.Ranks[rank + 1]
		local cost = tonumber(p.RankCost) or 0
		;(dot :: Frame).Visible = nxt ~= nil and Net.cash() >= cost and (tonumber(p.Discovered) or 0) >= nxt.Need
	end
	Net.onProfile(paintDot)
	Net.me():GetAttributeChangedSignal("Cash"):Connect(paintDot)
end

return Rank
