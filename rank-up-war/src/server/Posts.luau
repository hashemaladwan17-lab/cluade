--!strict
-- Command posts, one in every sector. While it works its owner can deploy there and gets the sector's supplies.
-- An enemy who gets close enough can blow it up, also far behind the front, and its owner has to repair it.
-- The map holds the posts themselves (WorldBuilder: "Post1".."Post5") and each army's defences ("Works1Red").
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)
local Rules = require(ReplicatedStorage.War.Rules)
local Campaign = require(script.Parent.Campaign)
local Combat = require(script.Parent.Combat)
local Net = require(script.Parent.Net)
local Progress = require(script.Parent.Progress)
local Soldiers = require(script.Parent.Soldiers)

type Unit = Soldiers.Unit
type Post = { Model: Model, Radio: BasePart, Shelter: Model, Stands: CFrame, Smoke: { Instance }, Parts: { [BasePart]: { At: CFrame, Color: Color3 } }, Mend: number, Charged: boolean, Held: number, Bot: number, Worker: Unit? }

-- Nests: where machine guns and flak guns stand in the defences, for whom, and the defences they belong to
local Posts = { Up = {} :: { boolean }, Nests = {} :: { { Kind: string, At: CFrame, Team: string, Works: Instance } } }
local posts: { Post } = {}
local works: { [string]: Instance } = {}
local field: Instance -- the map

-- say: the same over the radio, without a name in it, see client Radio; rank: how much it matters there, 1 to 3.
function Posts.tell(team: string, text: string, good: boolean, say: string?, rank: number?)
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("Side") == team then
			Net.Fx:FireClient(p, "Toast", { Text = text, Good = good, Say = say, Rank = rank })
		end
	end
end

function Posts.reward(p: Player, text: string)
	Progress.count(p, "Posts")
	local paid = Progress.pay(p, Config.Coins.Post)
	Progress.addXp(p, Config.Xp.Post)
	Net.Fx:FireClient(p, "Pay", { Text = text, Coins = paid })
end

local function show(i: number)
	local post, up = posts[i], Posts.Up[i]
	Net.Battle:SetAttribute("Post" .. i, up)
	for _, e in post.Smoke do
		(e :: any).Enabled = not up
	end
	post.Shelter:PivotTo(if up then post.Stands else post.Stands * CFrame.new(0, -1.3, 0) * CFrame.Angles(0.2, 0.1, 0.27)) -- wrecked: half down
	for p, was in post.Parts do -- and burnt, with the crates knocked over
		p.Color = if up then was.Color else was.Color:Lerp(Color3.fromRGB(18, 16, 14), 0.78)
		if p.Name == "Crate" then
			p.CFrame = if up then was.At else was.At * CFrame.new(1.2, -0.4, -1.6) * CFrame.Angles(0.5, 0.9, 1.3)
		end
	end
end

local function repaired(i: number, by: Unit?)
	Posts.Up[i] = true
	show(i)
	local owner = Campaign.Owner[i]
	if owner ~= "" then
		Posts.tell(owner, (if by then by.Name .. " repaired" else "Engineers have repaired") .. " the command post at " .. Config.Sectors[i].Name, true, ("The command post at %s is working again."):format(Config.Sectors[i].Say), 1)
	end
	if by and by.Player then
		Posts.reward(by.Player, "COMMAND POST REPAIRED")
	end
end

local function blow(i: number, by: Unit)
	local post, owner, name = posts[i], Campaign.Owner[i], Config.Sectors[i].Name
	post.Charged = true
	if by.Player then
		Net.Fx:FireClient(by.Player, "Toast", { Text = ("Charge set. Get away, %d seconds"):format(Config.Post.Fuse), Good = true })
	end
	task.wait(Config.Post.Fuse)
	post.Charged = false
	if not Posts.Up[i] or Campaign.Owner[i] ~= owner then
		return
	end
	Posts.Up[i], post.Mend = false, os.clock() + Config.Post.Mend
	show(i)
	Combat.blast(post.Radio.Position, Config.Post.Radius, Config.Post.Damage, by, "Charge", 1.6)
	Campaign.Stock[owner] = math.max(0, Campaign.Stock[owner] - Config.Post.Burns)
	Posts.tell(owner, "The command post at " .. name .. " was blown up. Repair it, or nobody can deploy there", false, ("We have lost the command post at %s. Engineers, get it working."):format(Config.Sectors[i].Say), 3)
	Posts.tell(by.Team, by.Name .. " blew up the command post at " .. name, true, ("Their command post at %s is down. Good work."):format(Config.Sectors[i].Say), 2)
	if by.Player and by.Player.Parent then
		Posts.reward(by.Player, "COMMAND POST DESTROYED")
	end
end

-- How long the work takes that this soldier could do at a post; nil when there is none for him.
function Posts.work(i: number, unit: Unit): number?
	local owner, post = Campaign.Owner[i], posts[i]
	if not (unit.Alive and Combat.Live) or (unit.Root.Position - post.Radio.Position).Magnitude > Config.Post.Reach + 6 then
		return nil
	end
	if owner == unit.Team and not Posts.Up[i] then
		return Rules.work(Config, unit.Fighter, "Repair", Config.Post.Repair)
	end
	return if owner ~= unit.Team and owner ~= "" and Posts.Up[i] and not post.Charged then Rules.work(Config, unit.Fighter, "Blow", Config.Post.Blow) else nil
end

function Posts.use(i: number, unit: Unit)
	if not Posts.work(i, unit) then
		return
	elseif Campaign.Owner[i] == unit.Team then
		repaired(i, unit)
	else
		blow(i, unit)
	end
end

-- Something for a bot to do near him: repair one of his army's posts, or blow up the one in the sector being
-- fought over. One bot at a time goes; when he is not done after a while, the next one tries. sent: the post that his
-- squad's leader wants something done about, wherever it is.
function Posts.job(unit: Unit, sent: number?): (number?, CFrame)
	local best: number?, bestAt, spot = nil, Config.Post.Far, CFrame.identity
	for i, post in posts do
		local owner = Campaign.Owner[i]
		if if owner == unit.Team then not Posts.Up[i] else (i == Campaign.Active or i == sent) and owner ~= "" and Posts.Up[i] and not post.Charged then
			local at = post.Radio.CFrame * CFrame.new(0, -3.9, -4.5) -- in front of the table, back to the set
			local d = if i == sent then 0 else (at.Position - unit.Root.Position).Magnitude
			local taken = post.Worker ~= nil and post.Worker.Alive and os.clock() < post.Bot
			if d < bestAt and not taken then
				best, bestAt, spot = i, d, at
			end
		end
	end
	if best then
		posts[best].Worker, posts[best].Bot = unit, os.clock() + 45
	end
	return best, spot
end

-- Repair and Blow are both on every post; each player's own machine shows him the one that is his to use.
local function prompt(parent: Instance, name: string, text: string, hold: number, i: number)
	local p = Instance.new("ProximityPrompt")
	p.Name, p.ActionText, p.ObjectText, p.HoldDuration = name, text, "Command post", hold
	p.MaxActivationDistance, p.RequiresLineOfSight, p.Enabled = Config.Post.Reach, false, false
	p.KeyboardKeyCode, p.GamepadKeyCode = Enum.KeyCode.F, Enum.KeyCode.DPadDown
	p.Triggered:Connect(function(player: Player)
		local unit = Soldiers.forPlayer(player)
		if unit then
			Posts.use(i, unit)
		end
	end)
	p.Parent = parent
end

-- The sector has a new owner: his flag, and the old defences start to go.
function Posts.taken(i: number)
	local post, owner = posts[i], Campaign.Owner[i]
	post.Held = os.clock()
	for _, d in post.Model:GetDescendants() do
		if d.Name == "Cloth" and d:IsA("BasePart") then
			d.Color = if owner == "" then Color3.fromRGB(176, 172, 160) else Config.Teams[owner].Color:Lerp(Color3.new(), 0.25)
		end
	end
end

function Posts.start(map: Instance)
	field = map
	for i in Config.Sectors do
		local model = map:WaitForChild("Post" .. i) :: Model
		local radio, shelter = model:WaitForChild("Radio") :: BasePart, model:WaitForChild("Shelter") :: Model
		local smoke, parts = {}, {}
		for _, d in model:GetDescendants() do
			if d:IsA("ParticleEmitter") or d:IsA("Light") then
				table.insert(smoke, d)
			elseif d:IsA("BasePart") and d.Transparency < 1 and d.Name ~= "Cloth" then
				parts[d] = { At = d.CFrame, Color = d.Color }
			end
		end
		posts[i] = { Model = model, Radio = radio, Shelter = shelter, Stands = shelter:GetPivot(), Smoke = smoke, Parts = parts, Mend = 0, Charged = false, Held = 0, Bot = 0 }
		Posts.Up[i] = true
		Net.Battle:SetAttribute("PostAt" .. i, radio.Position)
		prompt(radio, "Blow", "Blow up", Config.Post.Blow, i)
		prompt(radio, "Repair", "Repair", Config.Post.Repair, i)
		show(i)
		Posts.taken(i)
		posts[i].Held = -Config.War.DugIn -- what an army already holds when the server starts is dug in
		for _, team in { "Red", "Blue" } do
			local w = map:WaitForChild("Works" .. i .. team)
			works["Works" .. i .. team] = w
			for _, d in w:GetDescendants() do
				if (d.Name == "Nest" or d.Name == "Flak") and d:IsA("BasePart") then
					table.insert(Posts.Nests, { Kind = d.Name, At = d.CFrame, Team = team, Works = w })
				end
			end
		end
	end
	for _, d in map:GetChildren() do -- those at headquarters and at the airfields are there for good
		if d.Name == "Flak" and d:IsA("BasePart") then
			table.insert(Posts.Nests, { Kind = "Flak", At = d.CFrame, Team = if d.Position.X < 0 then "Red" else "Blue", Works = map })
		end
	end
	for _, w in works do
		w.Parent = nil
	end
	Posts.step()
end

-- About once a second: engineers, and the defences of an army that has held a sector long enough.
function Posts.step()
	local now = os.clock()
	for i, post in posts do
		local owner = Campaign.Owner[i]
		if not Posts.Up[i] and now > post.Mend and Net.Battle:GetAttribute("Hot" .. i) ~= true then
			repaired(i, nil)
		end
		if owner ~= "" and now - post.Held > Config.War.DugIn then
			for _, team in { "Red", "Blue" } do
				local w = works["Works" .. i .. team]
				local there = if team == owner then field else nil
				if w.Parent ~= there then
					w.Parent = there
				end
			end
		end
	end
end

return Posts
