--!strict
-- v4 retention UI: the popup queue (one popup at a time), Welcome-back (offline earnings),
-- the 7-day Daily streak popup + rail button with a red dot, the playtime Gift rail button with
-- a countdown, the Friends boost pill + friend-join toast, and big-find announcements
-- (Legendary toast, Mythic banner, Secret full-screen banner). The server decides every reward.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local SOLD = ReplicatedStorage:WaitForChild("SOLD")
local Client = SOLD:WaitForChild("Client")
local Format = require(SOLD:WaitForChild("Shared"):WaitForChild("Format"))
local Ui = require(Client:WaitForChild("Ui"))
local Net = require(Client:WaitForChild("Net"))
local Audio = require(Client:WaitForChild("Audio"))
local Hud = require(Client:WaitForChild("Hud"))
local Menus = require(Client:WaitForChild("Menus"))

local C, F = Ui.C, Ui.F
local new = Ui.new
local me = Net.me()
local GOLD = Color3.fromRGB(255, 196, 40)

local Retention = {}

local gui: ScreenGui

local function esc(s: string): string
	return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function duration(sec: number): string
	sec = math.max(0, math.floor(sec))
	if sec >= 3600 then
		return string.format("%dh %dm", sec // 3600, (sec % 3600) // 60)
	elseif sec >= 60 then
		return string.format("%dm", sec // 60)
	end
	return sec .. "s"
end

---------------------------------------------------------------- popup queue
-- build(body, close) fills a card; close() dismisses it and shows the next one.
type Popup = { key: string, title: string, color: Color3, height: number, build: (Frame, () -> ()) -> () }
local queue: { Popup } = {}
local showing: string? = nil

local function nextPopup()
	if showing or #queue == 0 then
		return
	end
	local p = table.remove(queue, 1) :: Popup
	showing = p.key
	local root = new("Frame", { Name = "Popup", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })
	local dim = new("TextButton", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(4, 4), BackgroundColor3 = C.Shadow, BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Selectable = false, Parent = root })
	Ui.tween(dim, 0.3, { BackgroundTransparency = 0.55 })
	local holder, body = Ui.card({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(620, p.height), Parent = root }, 28)
	local head = new("Frame", { BackgroundColor3 = p.color, Size = UDim2.new(1, 0, 0, 70), Parent = body }, { Ui.corner(28) })
	new("Frame", { BackgroundColor3 = p.color, Position = UDim2.new(0, 0, 1, -28), Size = UDim2.new(1, 0, 0, 28), Parent = head })
	new("TextLabel", { Size = UDim2.fromScale(1, 1), Text = p.title, FontFace = F.Head, TextSize = 42, TextColor3 = C.White, Parent = head }, { Ui.textStroke(Ui.darken(p.color, 0.4), 3) })
	local content = new("Frame", { Position = UDim2.fromOffset(20, 80), Size = UDim2.new(1, -40, 1, -96), BackgroundTransparency = 1, Parent = body })
	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		Ui.tween(Ui.scaler(holder), 0.22, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		Ui.tween(dim, 0.22, { BackgroundTransparency = 1 })
		task.delay(0.25, function()
			root:Destroy()
			showing = nil
			task.delay(0.4, nextPopup)
		end)
	end
	local x = Ui.button({ Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Size = UDim2.fromOffset(46, 46), Radius = 23, Parent = body }, C.Tomato, "X", 24)
	x.Activated:Connect(function()
		Audio.play("Click")
		close()
	end)
	p.build(content, close)
	Ui.pop(holder, 0.5, 0.45)
	Audio.play("Toast")
end

local function enqueue(p: Popup)
	if showing == p.key then
		return
	end
	for _, q in queue do
		if q.key == p.key then
			return
		end
	end
	table.insert(queue, p)
	-- let the first seconds of a session breathe before popups appear
	task.delay(if time() < 6 then 6 - time() else 0, nextPopup)
end

---------------------------------------------------------------- welcome back
local function welcome(d: any)
	local amount = tonumber(d.Amount) or 0
	if amount <= 0 then
		return
	end
	enqueue({
		key = "Welcome",
		title = "WELCOME BACK!",
		color = C.Cash,
		height = 330,
		build = function(body, close)
			new("TextLabel", { Size = UDim2.new(1, 0, 0, 30), Text = "While you were away (" .. duration(tonumber(d.Away) or 0) .. ") your showroom earned", TextSize = 20, TextWrapped = true, Parent = body })
			local big = new("TextLabel", { Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 80), Text = "$0", FontFace = F.Head, TextSize = 72, TextColor3 = C.Cash, Parent = body }, { Ui.textStroke(C.White, 4) })
			Ui.tickNumber(big, 0, amount, 1.4, Format.money)
			new("TextLabel", { Position = UDim2.fromOffset(0, 118), Size = UDim2.new(1, 0, 0, 24), Text = "Display more finds to earn more while you're gone!", TextSize = 16, TextColor3 = C.Sub, Parent = body })
			local btn = Ui.button({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(260, 68), Parent = body }, C.Cash, "COLLECT", 32)
			btn.Activated:Connect(function()
				Audio.play("CashRegister")
				close()
			end)
		end,
	})
end

---------------------------------------------------------------- daily streak
local DEFAULT_DAILY = { { Cash = 1000 }, { Magnifier = 2 }, { Cash = 5000 }, { XRay = 1 }, { Cash = 15000 }, { Magnifier = 3, XRay = 1 }, { VaultKey = 1 } }
local dailyDot: Frame? = nil
local dailyClaimable = false
local dailyDay = 0
local shownDailyThisSession = false

local function untilUtcMidnight(): number
	return 86400 - (os.time() % 86400)
end

local function dailyPopup()
	enqueue({
		key = "Daily",
		title = "DAILY STREAK",
		color = C.Sun,
		height = 380,
		build = function(body, close)
			local days = Menus.retention("Daily")
			if type(days) ~= "table" or #days == 0 then
				days = DEFAULT_DAILY
			end
			local claimable = dailyClaimable
			local today = if claimable then math.max(dailyDay, 1) else dailyDay
			new("TextLabel", { Size = UDim2.new(1, 0, 0, 26), Text = if claimable then "Come back every day for bigger rewards. Miss a day and it starts over!" else "Got today's reward! Next one in " .. duration(untilUtcMidnight()), TextSize = 18, TextWrapped = true, TextColor3 = C.Sub, Parent = body })
			local row = new("Frame", { Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 150), BackgroundTransparency = 1, Parent = body }, { Ui.list(Enum.FillDirection.Horizontal, 6, Enum.HorizontalAlignment.Center) })
			for i = 1, math.min(#days, 7) do
				local got = i < today or (i == today and not claimable)
				local isToday = i == today
				local key = type(days[i]) == "table" and (tonumber(days[i].VaultKey) or 0) > 0
				local color = if key then GOLD elseif isToday then C.Sun else C.Cream
				local tile = new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(76, if isToday then 150 else 132), BackgroundColor3 = if got then Ui.lighten(C.Mint, 0.6) else color, Parent = row }, { Ui.corner(14), Ui.stroke(if isToday then C.Tomato else C.Line, 0, if isToday then 4 else 2) })
				new("TextLabel", { Size = UDim2.new(1, 0, 0, 26), Text = "DAY " .. i, FontFace = F.Head, TextSize = 17, TextColor3 = if isToday or key then C.White else C.Ink, Parent = tile }, { Ui.textStroke(C.Shadow, if isToday or key then 1.5 else 0) })
				new("TextLabel", { Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 40), Text = if key then "🔑" elseif days[i].Cash then "💵" elseif days[i].XRay then "👁" else "🔍", TextSize = 30, Parent = tile })
				new("TextLabel", { Position = UDim2.fromOffset(3, 68), Size = UDim2.new(1, -6, 0, 52), Text = if key then "VAULT KEY" else Menus.rewardText(days[i]), FontFace = F.Heavy, TextSize = 13, TextWrapped = true, TextColor3 = C.Ink, Parent = tile })
				if got then
					new("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -2), Size = UDim2.new(1, 0, 0, 18), Text = "GOT IT", FontFace = F.Head, TextSize = 14, TextColor3 = Ui.darken(C.Mint, 0.4), Parent = tile })
				end
			end
			local btn, lbl = Ui.button({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(300, 68), Parent = body }, if claimable then C.Cash else C.Sub, if claimable then "CLAIM DAY " .. today else "SEE YOU TOMORROW", if claimable then 30 else 24)
			local busy = false
			btn.Activated:Connect(function()
				if not claimable then
					close()
					return
				end
				if busy then
					return
				end
				busy = true
				lbl.Text = "..."
				if Menus.act("ClaimDaily", {}, "Reward") then
					Hud.toast(Menus.rewardText(days[today]), C.Cash, "DAY " .. today .. " CLAIMED!", 4)
					close()
				else
					busy = false
					lbl.Text = "CLAIM DAY " .. today
				end
			end)
		end,
	})
end

---------------------------------------------------------------- playtime gifts
local DEFAULT_GIFTS = { { Minutes = 5, Reward = { Cash = 750 } }, { Minutes = 15, Reward = { Magnifier = 1 } }, { Minutes = 30, Reward = { XRay = 1 } }, { Minutes = 60, Reward = { VaultKey = 1 } } }

local function gifts(): { any }
	local g = Menus.retention("Gifts")
	return if type(g) == "table" and #g > 0 then g else DEFAULT_GIFTS
end
local function giftSeconds(g: any): number
	return (tonumber(g.Minutes) or 0) * 60 + (tonumber(g.Seconds) or 0)
end
local function giftReward(g: any): any
	return if type(g.Reward) == "table" then g.Reward else g
end
local function giftClaimed(p: any, i: number): boolean
	local gc = p and p.GiftsClaimed
	return type(gc) == "table" and (gc[i] == true or gc[tostring(i)] == true)
end
local function sessionElapsed(p: any): number
	local start = tonumber(p and p.SessionStart)
	return if start then os.time() - start else time()
end
-- Next unclaimed tier: (index, seconds left) or nil when all are done.
local function nextGift(p: any): (number?, number)
	for i, g in gifts() do
		if not giftClaimed(p, i) then
			return i, math.max(0, giftSeconds(g) - sessionElapsed(p))
		end
	end
	return nil, 0
end

local function buildGift(btn: TextButton, sub: TextLabel)
	local face = btn:FindFirstChild("Face") :: Frame
	local glow = Ui.stroke(GOLD, 0, 4)
	glow.Enabled, glow.Parent = false, face
	local pulse = TweenService:Create(Ui.scaler(btn), TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.1 })
	local pulsing = false
	local announced: { [number]: boolean } = {}
	task.spawn(function()
		while btn.Parent do
			local p = Net.profile
			local i, left = nextGift(p)
			local ready = i ~= nil and left <= 0
			if not i then
				sub.Text = "DONE"
			elseif ready then
				sub.Text = "OPEN!"
				if not announced[i] then
					announced[i] = true
					Hud.toast("Tap the GIFT button to open it.", C.Pink, "GIFT READY!", 4)
				end
			else
				sub.Text = Format.clock(left)
			end
			glow.Enabled = ready
			if ready ~= pulsing then
				pulsing = ready
				if ready then
					pulse:Play()
				else
					pulse:Cancel()
					Ui.scaler(btn).Scale = 1
				end
			end
			task.wait(1)
		end
	end)
end

local giftBusy = false
local function claimGift()
	local p = Net.profile
	local i, left = nextGift(p)
	if not i then
		Audio.play("Click")
		Hud.toast("You opened every gift this session. Come back next time!", C.Sky)
		return
	end
	local reward = Menus.rewardText(giftReward(gifts()[i]))
	if left > 0 then
		Audio.play("Click")
		Hud.toast(string.format("Next gift in %s: %s", Format.clock(left), reward), C.Pink, "GIFT " .. i .. "/" .. #gifts(), 3.5)
		return
	end
	if giftBusy then
		return
	end
	giftBusy = true
	if Menus.act("ClaimGift", { Tier = i }, "Reward") then
		Hud.toast(reward, C.Pink, "GIFT OPENED!", 4)
	end
	giftBusy = false
end

---------------------------------------------------------------- friends
local function buildFriends()
	local pill = new("Frame", { Name = "Friends", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 92), Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.Pink, Visible = false, Parent = gui }, { Ui.corner(), Ui.pad(10, 0, 10, 0) })
	local lbl = new("TextLabel", { Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Text = "", FontFace = F.Head, TextSize = 17, TextColor3 = C.White, Parent = pill })
	local function paint()
		local b = tonumber(me:GetAttribute("FriendBoost")) or 0
		pill.Visible = b > 0
		lbl.Text = string.format("FRIENDS +%d%%", math.floor(b * 100 + 0.5))
		if b > 0 then
			Ui.pop(pill, 1.2, 0.3)
		end
	end
	me:GetAttributeChangedSignal("FriendBoost"):Connect(paint)
	paint()
	Players.PlayerAdded:Connect(function(p)
		local ok, friend = pcall(function()
			return me:IsFriendsWith(p.UserId)
		end)
		if ok and friend then
			Hud.toast(p.DisplayName .. " joined! Friends in the server boost your income.", C.Pink, "FRIEND JOINED", 4.5)
		end
	end)
end

---------------------------------------------------------------- announcements
local bannerQueue: { any } = {}
local bannerBusy = false

local function playBanner(d: any)
	local rarity = tostring(d.Rarity)
	local acc = Ui.rarity(rarity)
	local mut = Ui.mutation(d.Mutation)
	local who = tostring(d.Name or "Someone")
	local item = (if mut then mut.Label .. " " else "") .. tostring(d.ItemName or "?")
	local where = if d.Global then "IN ANOTHER SERVER" else ""
	if rarity == "Secret" then
		-- full screen, for everyone
		local root = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 20, Parent = gui })
		local dim = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(4, 4), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.25, ZIndex = 20, Parent = root })
		local col = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(1100, 300), BackgroundTransparency = 1, ZIndex = 21, Parent = root })
		local big = new("TextLabel", { Size = UDim2.new(1, 0, 0, 130), Text = "SECRET FOUND!", FontFace = F.Head, TextSize = 110, TextColor3 = C.White, Rotation = -3, ZIndex = 22, Parent = col }, { Ui.textStroke(Color3.new(0, 0, 0), 8) })
		new("TextLabel", { Position = UDim2.fromOffset(0, 140), Size = UDim2.new(1, 0, 0, 60), Text = item, FontFace = F.Head, TextSize = 54, TextColor3 = GOLD, ZIndex = 22, Parent = col }, { Ui.textStroke(Color3.new(0, 0, 0), 4) })
		new("TextLabel", { Position = UDim2.fromOffset(0, 206), Size = UDim2.new(1, 0, 0, 40), Text = string.format("%s found it! %s  %s", who, Format.money(tonumber(d.Value) or 0), where), FontFace = F.Heavy, TextSize = 30, TextColor3 = C.White, ZIndex = 22, Parent = col })
		Ui.pop(col, 0.2, 0.5)
		Audio.play("RevealSecret")
		Audio.play("Boom")
		Audio.duck(6)
		for i = 1, 6 do
			dim.BackgroundColor3 = if i % 2 == 0 then C.White else Color3.new(0, 0, 0)
			big.Position = UDim2.fromOffset(math.random(-14, 14), math.random(-6, 6))
			task.wait(0.07)
		end
		dim.BackgroundColor3 = Color3.new(0, 0, 0)
		big.Position = UDim2.new()
		task.wait(4.5)
		Ui.tween(Ui.scaler(col), 0.3, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		Ui.tween(dim, 0.3, { BackgroundTransparency = 1 })
		task.wait(0.32)
		root:Destroy()
	else
		-- Mythic: big banner sliding down from the top
		local holder, body = Ui.card({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -160), Size = UDim2.fromOffset(700, 120), Parent = gui }, 24, acc.Color)
		Ui.stroke(C.White, 0, 4).Parent = body
		new("TextLabel", { Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 56), Text = "MYTHIC FIND!", FontFace = F.Head, TextSize = 52, TextColor3 = C.White, Parent = body }, { Ui.textStroke(Ui.darken(acc.Color, 0.45), 4) })
		new("TextLabel", { Position = UDim2.fromOffset(10, 64), Size = UDim2.new(1, -20, 0, 44), RichText = true, Text = string.format("<b>%s</b> found <b>%s</b> (%s) %s", esc(who), esc(item), Format.money(tonumber(d.Value) or 0), where), FontFace = F.Heavy, TextSize = 24, TextColor3 = C.White, TextWrapped = true, Parent = body })
		Ui.tween(holder, 0.5, { Position = UDim2.new(0.5, 0, 0, 80) }, Enum.EasingStyle.Back)
		Audio.play("RevealMythic", { volume = 0.8 })
		Audio.duck(4)
		task.wait(4.5)
		Ui.tween(holder, 0.35, { Position = UDim2.new(0.5, 0, 0, -160) }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		task.wait(0.4)
		holder:Destroy()
	end
end

local function pumpBanners()
	if bannerBusy then
		return
	end
	bannerBusy = true
	task.spawn(function()
		while #bannerQueue > 0 do
			local d = table.remove(bannerQueue, 1)
			pcall(playBanner, d)
		end
		bannerBusy = false
	end)
end

local function announce(d: any)
	local rarity = tostring(d.Rarity or "")
	local acc = Ui.rarity(rarity)
	local mut = Ui.mutation(d.Mutation)
	local item = (if mut then mut.Label .. " " else "") .. tostring(d.ItemName or "?")
	if rarity == "Legendary" then
		Hud.toast(string.format("%s found %s  %s", tostring(d.Name or "Someone"), item, Format.money(tonumber(d.Value) or 0)), acc.Color, "LEGENDARY!", 4)
	elseif rarity == "Mythic" or rarity == "Secret" then
		if #bannerQueue < 4 then
			table.insert(bannerQueue, d)
		end
		pumpBanners()
	end
end

---------------------------------------------------------------- start
function Retention.start()
	gui = Ui.screen("SOLD_Retention", 7)

	Menus.addRail("Daily", "📅", "DAILY", C.Tomato, 5, function()
		Audio.play("Click")
		dailyPopup()
	end, function(btn)
		local face = btn:FindFirstChild("Face") :: Frame
		dailyDot = new("Frame", { Name = "Dot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = C.Danger, Visible = dailyClaimable, ZIndex = 5, Parent = face }, { Ui.corner(), Ui.stroke(C.White, 0, 3) })
	end)
	Menus.addRail("Gift", "🎁", "GIFT", C.Pink, 6, claimGift, buildGift)

	buildFriends()

	Net.onProfile(function(p: any)
		local d = type(p) == "table" and p.Daily
		if type(d) == "table" then
			dailyClaimable = d.Claimable == true
			dailyDay = tonumber(d.Day) or 0
			if dailyDot then
				dailyDot.Visible = dailyClaimable
			end
			if dailyClaimable and not shownDailyThisSession then
				shownDailyThisSession = true
				dailyPopup()
			end
		end
	end)

	task.spawn(function()
		Net.remote("Welcome").OnClientEvent:Connect(function(d: any)
			if type(d) == "table" then
				welcome(d)
			end
		end)
	end)
	task.spawn(function()
		Net.remote("Announce").OnClientEvent:Connect(function(d: any)
			if type(d) == "table" then
				announce(d)
			end
		end)
	end)
end

return Retention
