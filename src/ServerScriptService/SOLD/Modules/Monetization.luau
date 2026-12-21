--!strict
-- Robux: developer products (ProcessReceipt, idempotent via Profile.Receipts) and game passes
-- (UserOwnsGamePassAsync on load + PromptGamePassPurchaseFinished). Ids live in Config.Products /
-- Config.Passes; an id of 0 means "not created on Roblox yet": in Studio the request is granted directly
-- so the whole flow can be tested, elsewhere it is refused.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local RunService = game:GetService("RunService")
local Config = require(game:GetService("ReplicatedStorage").SOLD.Shared.Config)

local Collection = require(script.Parent.Collection)
local Profile = require(script.Parent.Profile)

local IS_STUDIO = RunService:IsStudio()

local Monetization = {}

local notify: (Player, string, string) -> () = function() end

local productKey: { [number]: string } = {}
for key, p in Config.Products do
	if p.Id ~= 0 then
		productKey[p.Id] = key
	end
end
local passKey: { [number]: string } = {}
for key, p in Config.Passes do
	if p.Id ~= 0 then
		passKey[p.Id] = key
	end
end

-- Gold "VIP" tag over the head.
local function vipTag(player: Player)
	local d = Profile.get(player)
	local head = player.Character and player.Character:FindFirstChild("Head")
	if not (d and d.Passes.VIP and head) or head:FindFirstChild("SOLD_VIP") then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "SOLD_VIP"
	gui.Size = UDim2.fromOffset(90, 26)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 80
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = "VIP"
	t.TextColor3 = Color3.fromRGB(255, 200, 40)
	t.TextStrokeTransparency = 0.2
	t.Parent = gui
	gui.Parent = head
end

function Monetization.grantPass(player: Player, key: string): boolean
	local d = Profile.get(player)
	if not (d and Config.Passes[key]) then
		return false
	end
	d.Passes[key] = true
	Profile.changed(player)
	vipTag(player)
	return true
end

-- Grants a product once per purchase id. Returns true when granted now or earlier.
function Monetization.grantProduct(player: Player, key: string, purchaseId: string): boolean
	local d = Profile.get(player)
	if not (d and Config.Products[key]) then
		return false
	end
	if Collection.grantProduct(d, purchaseId, key) then
		Profile.changed(player)
		notify(player, "Info", "Thanks! " .. Config.Products[key].Name .. " added.")
	end
	return true
end

local function processReceipt(info: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local key = productKey[info.ProductId]
	local d = player and Profile.get(player)
	if not (player and key and d) then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- Roblox retries when they're back
	end
	-- a session-only profile would lose the grant on leave; wait for a server that can save
	if not Profile.canSave(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local pid = tostring(info.PurchaseId)
	if d.Receipts[pid] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	Monetization.grantProduct(player, key, pid)
	-- only confirm once the receipt is on disk; on failure the retry finds it in memory and confirms
	if not Profile.save(player, false) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- `Robux {Id}` action.
function Monetization.request(player: Player, key: string): (boolean, string?)
	local product, pass = Config.Products[key], Config.Passes[key]
	if not (product or pass) then
		return false, "Unknown purchase."
	end
	local d = Profile.get(player)
	if not d then
		return false, "Still loading."
	end
	if pass and d.Passes[key] then
		return false, "You already own that."
	end
	-- Vault Keys buy random items: never sold where that's restricted (unknown yet = restricted)
	if product and product.VaultKey > 0 and player:GetAttribute("PaidRandomRestricted") ~= false then
		return false, "Vault Keys can't be bought in your region."
	end
	local id = (product or pass).Id
	if id == 0 then
		if not IS_STUDIO then
			return false, "Coming soon!"
		end
		if product then
			Monetization.grantProduct(player, key, "studio-" .. os.time() .. "-" .. math.random(1, 1e9))
		else
			Monetization.grantPass(player, key)
			notify(player, "Info", "Studio: granted " .. pass.Name .. ".")
		end
		return true, nil
	end
	local ok, err = pcall(function()
		if product then
			MarketplaceService:PromptProductPurchase(player, id)
		else
			MarketplaceService:PromptGamePassPurchase(player, id)
		end
	end)
	return ok, if ok then nil else tostring(err)
end

function Monetization.start(notifyFn: (Player, string, string) -> ())
	notify = notifyFn
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		local key = passKey[passId]
		if purchased and key then
			Monetization.grantPass(player, key)
		end
	end)
	Profile.onLoaded(function(player)
		for id, key in passKey do
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
			end)
			if ok and owns then
				Monetization.grantPass(player, key)
			end
		end
		vipTag(player)
	end)
	local function watch(player: Player)
		task.spawn(function()
			local ok, info = pcall(function()
				return PolicyService:GetPolicyInfoForPlayerAsync(player)
			end)
			-- fail closed: if the policy can't be read, keys stay unpurchasable this session
			player:SetAttribute("PaidRandomRestricted", not ok or (info :: any).ArePaidRandomItemsRestricted == true)
		end)
		player.CharacterAdded:Connect(function()
			task.wait(0.5) -- Head is created with the character, but give the rig a beat to assemble
			vipTag(player)
		end)
	end
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
end

return Monetization
