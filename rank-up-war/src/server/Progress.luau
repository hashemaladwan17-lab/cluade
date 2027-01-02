--!strict
-- Everything that outlives a battle: coins, career level and rank, orders, medals, daily rewards, the campaign, the contest
-- of the week, skins, Robux.
local AnalyticsService = game:GetService("AnalyticsService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)
local Rules = require(ReplicatedStorage.War.Rules)
local Models = require(ReplicatedStorage.War.Models)
local Calendar = require(script.Parent.Calendar)
local Campaign = require(script.Parent.Campaign)
local Net = require(script.Parent.Net)
local Profile = require(script.Parent.Profile)

local Progress = {}

type Session = { Passes: { [string]: boolean }, Friends: { [Player]: boolean }, Queued: boolean, Saved: boolean, New: boolean, Funnel: { [number]: boolean } }
local sessions: { [Player]: Session } = {}

local function today(): number
	return Rules.day(os.time())
end

-- Skins that can be bought with coins, and today's four on sale.
local buyable = {}
for _, id in Config.SkinOrder do
	if Config.Skins[id].Price > 0 then
		table.insert(buyable, id)
	end
end
local function price(skinId: string): number
	local p = Config.Skins[skinId].Price
	if p > 0 and table.find(Rules.dailyPick(buyable, today(), Config.DailyShopSize), skinId) then
		return Rules.salePrice(p)
	end
	return p
end

function Progress.setup(d: Profile.Data): Config.Setup
	return Rules.setup(Config, d.Primary, d.Setups[d.Primary], Rules.level(d.Xp), Models.hasGun)
end

function Progress.look(d: Profile.Data, team: string, fighter: string): { [string]: string }
	return Rules.look(Config, team, fighter, d.Looks[team], Rules.level(d.Xp), Models.hasWear)
end

function Progress.push(player: Player)
	local s, d = sessions[player], Profile.get(player)
	if not (s and d) then
		return
	end
	local level = Rules.level(d.Xp)
	player:SetAttribute("Level", level)
	local board = player:FindFirstChild("leaderstats")
	local rank = board and board:FindFirstChild("Rank")
	if rank then
		(rank :: StringValue).Value = Config.Ranks[Rules.rank(Config.Ranks, level)].Short
	end
	player:SetAttribute("Skin", d.Skin)
	player:SetAttribute("Primary", d.Primary)
	player:SetAttribute("Vip", s.Passes.Vip == true)
	if s.Queued then
		return
	end
	s.Queued = true
	task.delay(0.15, function()
		s.Queued = false
		if sessions[player] == s then
			local view: any = table.clone(d)
			view.Receipts = nil
			view.Passes = s.Passes
			view.Today = today()
			view.Saved = s.Saved
			view.Sale = Rules.dailyPick(buyable, today(), Config.DailyShopSize)
			Net.State:FireClient(player, view)
		end
	end)
end

-- Onboarding funnel (Creator Dashboard > Analytics): shows where new players quit.
function Progress.funnel(player: Player, step: number, name: string)
	local s, d = sessions[player], Profile.get(player)
	if s and d and not s.Funnel[step] and s.New then
		s.Funnel[step] = true
		pcall(function()
			AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)
		end)
	end
end

local function grant(player: Player, reward: any, source: string)
	local d = Profile.get(player)
	if not d then
		return
	end
	if reward.Coins then
		d.Coins += reward.Coins
	end
	if reward.Skin then
		if d.Owned[reward.Skin] then
			d.Coins += 500 -- already owned: never a dud reward
		end
		d.Owned[reward.Skin] = true
	end
	Net.Fx:FireClient(player, "Reward", { Source = source, Coins = reward.Coins, Skin = reward.Skin, Xp = reward.Xp })
	if reward.Xp then
		Progress.addXp(player, reward.Xp)
	end
end

-- A new day, a new week, a new campaign.
local function roll(d: Profile.Data)
	local day, week = today(), Rules.week(os.time())
	local function give(kind: string, n: number): { Profile.Order }
		local list = {}
		for _, o in Rules.orders(Config.Orders[kind], n, Config.OrdersGiven) do
			table.insert(list, { Id = o.Id, N = 0, Claimed = false })
		end
		return list
	end
	if d.Quests.Day ~= day then
		d.Quests = { Day = day, List = give("Quests", day) }
	end
	if d.Weekly.Week ~= week then
		d.Weekly = { Week = week, List = give("Weekly", week) }
	end
	if d.Gifts.Day ~= day then
		d.Gifts = { Day = day, Seconds = 0, Claimed = 0 }
	end
	local event, first = Calendar.Event, d.Special.List[1]
	if event ~= "" and not (first and first.Id == event and week - d.Special.Week < 2) then -- the same one is back after weeks
		d.Special = { Week = week, List = { { Id = event, N = 0, Claimed = false } } }
	end
	if d.Served.Week ~= week then
		if d.Served.Red + d.Served.Blue > 0 then
			d.Due = d.Served
		end
		d.Served = { Week = week, Red = 0, Blue = 0 }
	end
	local campaign = Rules.campaign(Config.Season, week)
	if d.Season.N ~= campaign then
		-- saves from before campaigns had numbers keep what they have: that was the first one
		d.Season = if d.Season.N then { N = campaign, Xp = 0, Free = 0, Gold = 0 } else { N = campaign, Xp = d.Season.Xp, Free = d.Season.Free, Gold = d.Season.Gold }
	end
end

-- The contest of a week that is over, once its result is known: see Config.Contest.
local function settle(player: Player, d: Profile.Data)
	local due: any = d.Due
	local final = if due.Week > 0 then Campaign.final(due.Week) else nil
	if not final or d.Due ~= due or Profile.get(player) ~= d then
		return
	end
	d.Due = { Week = 0, Red = 0, Blue = 0 }
	local army = if due.Red >= due.Blue then "Red" else "Blue"
	local other = if army == "Red" then "Blue" else "Red"
	if due[army] >= Config.Contest.Need then
		local won = final[army] >= final[other]
		grant(player, { Coins = if won then Config.Contest.Won else Config.Contest.Lost }, ("%s %s LAST WEEK'S CONTEST"):format(Config.Teams[army].Name, if won then "WON" else "LOST"))
	end
end

-- Medals whose next grade is reached. id: what was counted, or nil for all of them.
local function medals(player: Player, d: Profile.Data, id: string?)
	for _, m in Config.Medals do
		if id == nil or m.Id == id then
			while (d.Medals[m.Id] or 0) < Rules.grade(m.Goals, d.Stats[m.Id] or 0) do
				local grade = (d.Medals[m.Id] or 0) + 1
				d.Medals[m.Id] = grade
				grant(player, Config.MedalPay[grade], ("%s, %s"):format(string.upper(m.Name), Config.Grades[grade]))
			end
		end
	end
end

-- Only for the record: no order asks for it and nobody is told.
function Progress.note(player: Player, id: string, n: number)
	local d = Profile.get(player)
	if d then
		d.Stats[id] = (d.Stats[id] or 0) + n
	end
end

-- The best he has ever done.
function Progress.best(player: Player, id: string, n: number)
	local d = Profile.get(player)
	if d and n > (d.Stats[id] or 0) then
		d.Stats[id] = n
		medals(player, d, id)
	end
end

function Progress.count(player: Player, id: string, n: number?)
	local d = Profile.get(player)
	if not d then
		return
	end
	d.Stats[id] = (d.Stats[id] or 0) + (n or 1)
	for kind, list in { Quests = d.Quests.List, Weekly = d.Weekly.List, Special = if Calendar.Event ~= "" then d.Special.List else {} } :: { [string]: { Profile.Order } } do
		for _, q in list do
			local def = Rules.order(Config, kind, q.Id)
			if def and (def.Stat or def.Id) == id and q.N < def.Goal then
				if kind == "Special" and q.N == 0 then
					Progress.count(player, "Special")
				end
				q.N = math.min(def.Goal, q.N + (n or 1))
				if q.N == def.Goal then
					Net.Fx:FireClient(player, "Toast", { Text = "Orders carried out. Collect your pay under MISSIONS", Good = true })
				end
			end
		end
	end
	medals(player, d, id)
	Progress.push(player)
end

-- One of Config.Papers, read. Paid for the first time; says whether this was it.
function Progress.paper(player: Player, id: string): boolean
	local d = Profile.get(player)
	if not d or d.Papers[id] then
		return false
	end
	d.Papers[id] = true
	Progress.count(player, "Papers")
	Progress.pay(player, Config.Paper.Coins)
	Progress.addXp(player, Config.Paper.Xp)
	return true
end

local function claimSeason(player: Player, d: Profile.Data, gold: boolean)
	local tier = math.min(20, math.floor(d.Season.Xp / Config.Season.XpPerTier))
	while d.Season.Free < tier do
		d.Season.Free += 1
		grant(player, Config.Season.Free[d.Season.Free], "CAMPAIGN TIER " .. d.Season.Free)
		if d.Season.Free == 20 then
			Progress.count(player, "Campaigns")
		end
	end
	while gold and d.Season.Gold < tier do
		d.Season.Gold += 1
		grant(player, Config.Season.Gold[d.Season.Gold], "PASS TIER " .. d.Season.Gold)
	end
end

-- Experience also feeds the campaign and the contest of the week. More of it while a special operation runs.
function Progress.addXp(player: Player, amount: number)
	local d, s = Profile.get(player), sessions[player]
	if not (d and s) then
		return
	end
	amount = math.floor(amount * (if Calendar.Event ~= "" then Config.EventXp else 1) + 0.5)
	local before = Rules.level(d.Xp)
	d.Xp += amount
	d.Season.Xp += amount
	if d.Army ~= "" then
		(d.Served :: any)[d.Army] += amount
	end
	local after = Rules.level(d.Xp)
	if after > before then
		local gun = nil
		for _, id in Config.PrimaryOrder do
			local w = Config.Weapons[id]
			if w.Level > before and w.Level <= after then
				gun = id
			end
		end
		local rank = Rules.rank(Config.Ranks, after)
		local up = rank - Rules.rank(Config.Ranks, before)
		local coins = 50 * (after - before) + Config.RankPay * up
		d.Coins += coins
		Net.Fx:FireClient(player, "LevelUp", { Level = after, Rank = if up > 0 then rank else nil, Gun = gun, Coins = coins })
	end
	claimSeason(player, d, s.Passes.Season == true)
	Progress.push(player)
end

-- Returns what was actually paid after bonuses.
function Progress.pay(player: Player, base: number): number
	local d, s = Profile.get(player), sessions[player]
	if not (d and s) then
		return 0
	end
	local paid = Rules.coins(base, s.Passes.Vip == true, s.Passes.DoubleCoins == true, if next(s.Friends) then Config.FriendBonus else 0)
	d.Coins += paid
	Progress.push(player)
	return paid
end

----------------------------------------------------------------------------------------------------
-- Menu requests. The client only names a thing; prices, levels and limits are looked up here.
----------------------------------------------------------------------------------------------------
local actions: { [string]: (Player, Profile.Data, any) -> () } = {}

function actions.Buy(player, d, id)
	local skin = type(id) == "string" and Config.Skins[id]
	if not skin or skin.Price <= 0 or d.Owned[id] then
		return
	end
	local cost = price(id)
	if d.Coins < cost then
		Net.Fx:FireClient(player, "Toast", { Text = "Not enough pay: " .. (cost - d.Coins) .. " short" })
		return
	end
	d.Coins -= cost
	d.Owned[id] = true
	d.Skin = id
	Net.Fx:FireClient(player, "Reward", { Source = "NEW FINISH", Skin = id })
end
function actions.Equip(_, d, id)
	if type(id) == "string" and Config.Skins[id] and d.Owned[id] then
		d.Skin = id
	end
end
function actions.Primary(_, d, id)
	local w = type(id) == "string" and Config.Weapons[id]
	if w and Config.Fighters[id] and Rules.level(d.Xp) >= w.Level then
		d.Primary = id
	end
end
-- One change to the chosen fighter's kit: { Gun = id }, { Side = id }, { Gadget = id }, { Vest = id }, or a part for
-- one of his guns: { Fit = { Gun = id, Slot = "Muzzle", Part = "Brake" } }. Part "Bare" takes everything off again.
function actions.Setup(_, d, change)
	if type(change) ~= "table" then
		return
	end
	local want: any = table.clone(Progress.setup(d))
	for _, part in { "Gun", "Side", "Gadget", "Vest" } do
		if type(change[part]) == "string" then
			want[part] = change[part]
		end
	end
	local fit = change.Fit
	if type(fit) == "table" and type(fit.Gun) == "string" and Config.Fit[fit.Gun] then
		local build = if fit.Part ~= "Bare" and want.Builds[fit.Gun] then table.clone(want.Builds[fit.Gun]) else {}
		if type(fit.Slot) == "string" and Config.SlotNames[fit.Slot] and type(fit.Part) == "string" then
			build[fit.Slot] = fit.Part
		end
		want.Builds = table.clone(want.Builds)
		want.Builds[fit.Gun] = build
	end
	d.Setups[d.Primary] = Rules.setup(Config, d.Primary, want, Rules.level(d.Xp), Models.hasGun)
end
-- What to wear in the army you are in: { Slot = "Head", Item = "Boonie" }; any other item is "as issued". { Bare = true }
-- takes everything back to that.
function actions.Look(_, d, change)
	if type(change) ~= "table" or not Config.Teams[d.Army] then
		return
	end
	local want = if change.Bare == true then {} else Progress.look(d, d.Army, "Rifle") -- who has no rule of his own
	if type(change.Slot) == "string" and Config.WearOrder[change.Slot] then
		want[change.Slot] = if type(change.Item) == "string" then change.Item else nil
	end
	d.Looks[d.Army] = Rules.look(Config, d.Army, "Rifle", want, Rules.level(d.Xp), Models.hasWear)
end
function actions.Settings(_, d, all)
	d.Settings = Rules.settings(Config, all)
end
function actions.Daily(player, d)
	local day = today()
	if d.Daily.Day >= day then
		return
	end
	d.Daily.Day = day
	d.Daily.Streak += 1
	local n = (d.Daily.Streak - 1) % #Config.Daily + 1
	grant(player, Config.Daily[n], "DAILY PAY, DAY " .. n)
end
function actions.Gift(player, d)
	local nextGift = Config.Playtime[d.Gifts.Claimed + 1]
	if nextGift and d.Gifts.Seconds >= nextGift.Minutes * 60 then
		d.Gifts.Claimed += 1
		grant(player, nextGift, "SERVICE PAY")
	end
end
-- Pay for orders that are carried out: { "Weekly", 2 } is the second of the week.
function actions.Order(player, d, which)
	local kind, index = nil, nil
	if type(which) == "table" then
		kind, index = which[1], which[2]
	end
	local lists: { [string]: { Profile.Order } } = { Quests = d.Quests.List, Weekly = d.Weekly.List, Special = d.Special.List }
	local q = if type(kind) == "string" and lists[kind] and type(index) == "number" then lists[kind][index] else nil
	local def = q and Rules.order(Config, kind, q.Id)
	if q and def and not q.Claimed and q.N >= def.Goal then
		q.Claimed = true
		grant(player, { Coins = def.Coins, Xp = def.Xp }, "ORDERS CARRIED OUT")
	end
end

local tokens: { [Player]: { N: number, T: number } } = {}
Net.Action.OnServerEvent:Connect(function(player: Player, name: unknown, arg: unknown)
	local t = tokens[player] or { N = 8, T = os.clock() }
	tokens[player] = t
	local now = os.clock()
	local ok
	ok, t.N = Rules.spend(t.N, now - t.T, 4, 8, 1)
	t.T = now
	local d = Profile.get(player)
	local fn = type(name) == "string" and actions[name]
	if not (ok and d and fn) then
		return
	end
	roll(d)
	fn(player, d, arg)
	Progress.push(player)
end)

----------------------------------------------------------------------------------------------------
-- Robux
----------------------------------------------------------------------------------------------------
local function checkPasses(player: Player)
	for name, pass in Config.Passes do
		if pass.Id > 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.Id)
			end)
			if ok and owns then
				Progress.setPass(player, name)
			end
		end
	end
end

function Progress.setPass(player: Player, name: string)
	local s, d = sessions[player], Profile.get(player)
	if not (s and d) or s.Passes[name] then
		return
	end
	s.Passes[name] = true
	if name == "Vip" and not d.Owned[Config.VipSkin] then
		grant(player, { Skin = Config.VipSkin }, "SUPPORTER")
	elseif name == "Season" then
		claimSeason(player, d, true)
	end
	Progress.push(player)
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, bought)
	if bought then
		for name, pass in Config.Passes do
			if pass.Id == passId then
				Progress.setPass(player, name)
			end
		end
	end
end)

-- Granted only once the save that contains the receipt has been written, so a crash can neither
-- lose a purchase nor pay it out twice.
MarketplaceService.ProcessReceipt = function(info)
	local wait = Enum.ProductPurchaseDecision.NotProcessedYet
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local d = player and Profile.get(player)
	if not (player and d) then
		return wait
	end
	if not table.find(d.Receipts, info.PurchaseId) then
		local product
		for name, p in Config.Products do
			if p.Id == info.ProductId and p.Id > 0 then
				product = p
				if p.Once then
					d.Once[name] = true
				end
			end
		end
		if not product then
			return wait
		end
		table.insert(d.Receipts, info.PurchaseId)
		if #d.Receipts > 100 then
			table.remove(d.Receipts, 1)
		end
		grant(player, product, string.upper(product.Name))
		Progress.push(player)
	end
	return if Profile.save(player, false) then Enum.ProductPurchaseDecision.PurchaseGranted else wait
end

----------------------------------------------------------------------------------------------------
function Progress.join(player: Player)
	local s: Session = { Passes = {}, Friends = {}, Queued = false, Saved = false, New = false, Funnel = {} }
	sessions[player] = s
	s.Saved = Profile.load(player)
	local d = Profile.get(player)
	if not d then
		return
	end
	s.New = d.Xp == 0
	roll(d)
	medals(player, d, nil) -- for what was done before there were any
	Progress.push(player)
	Progress.funnel(player, 1, "Joined")
	task.spawn(checkPasses, player)
	task.spawn(function()
		for _, other in Players:GetPlayers() do
			local ok, friends = pcall(function()
				return other ~= player and player:IsFriendsWithAsync(other.UserId)
			end)
			local theirs = sessions[other]
			if ok and friends and theirs and sessions[player] == s then
				s.Friends[other] = true
				theirs.Friends[player] = true
			end
		end
	end)
end

function Progress.leave(player: Player)
	sessions[player], tokens[player] = nil, nil
	for _, s in sessions do
		s.Friends[player] = nil
	end
	Profile.unload(player)
end

task.spawn(function()
	while true do
		task.wait(10)
		for player in sessions do
			local d = Profile.get(player)
			if d then
				roll(d)
				task.spawn(settle, player, d)
				d.Gifts.Seconds += 10
				local gift = Config.Playtime[d.Gifts.Claimed + 1]
				if gift and d.Gifts.Seconds >= gift.Minutes * 60 and d.Gifts.Seconds - 10 < gift.Minutes * 60 then
					Net.Fx:FireClient(player, "Toast", { Text = "Service pay is ready to collect", Good = true })
				end
				Progress.push(player)
			end
		end
	end
end)

return Progress
