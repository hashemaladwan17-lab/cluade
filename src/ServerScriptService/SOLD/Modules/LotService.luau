--!strict
-- Rolls what a lot really contains and runs inspection during the preview.
-- Contents never leave the server before the hammer falls: players only get
-- public hints (Look) and their own private appraisals (limited uses per lot).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.SOLD.Shared
local Items = require(Shared.Items)
local Config = require(Shared.Config)
local Format = require(Shared.Format)

export type Content = { Slot: string, Id: string, Value: number, Hint: string }
export type Clue = { Slot: string, Label: string, Category: string, Low: number, High: number, Text: string }

local LotService = {}

local rng = Random.new()
local current: {
	Lot: Items.Lot,
	Serial: number,
	Contents: { [string]: Content },
	Clues: { [number]: { [string]: Clue } },
	Used: { [number]: number },
}? = nil
local prompts: { ProximityPrompt } = {}
local open = false
local onClue: ((Player, Clue, number) -> ())? = nil

local function nice(n: number): number
	local step = if n < 1000 then 10 elseif n < 10000 then 50 else 500
	return math.max(step, math.floor(n / step + 0.5) * step)
end

local function pick(pool: { string }): Items.Item
	local total = 0
	for _, id in pool do
		local it = Items.get(id) :: Items.Item
		total += Items.Rarity[it.Rarity].Weight
	end
	local r = rng:NextNumber(0, total)
	for _, id in pool do
		local it = Items.get(id) :: Items.Item
		r -= Items.Rarity[it.Rarity].Weight
		if r <= 0 then
			return it
		end
	end
	return Items.get(pool[#pool]) :: Items.Item
end

local function unitModel(lot: Items.Lot): Model?
	local units = workspace:FindFirstChild("SOLD_World") and workspace.SOLD_World:FindFirstChild("Storage")
	units = units and units:FindFirstChild("Units")
	return units and units:FindFirstChild(lot.Unit) :: Model?
end

local function slotObjects(lot: Items.Lot): { [string]: Instance }
	local found = {}
	local unit = unitModel(lot)
	if unit then
		for _, d in unit:GetDescendants() do
			local slot = d:GetAttribute("Slot")
			if typeof(slot) == "string" and CollectionService:HasTag(d, "SOLD_Inspectable") then
				found[slot] = d
			end
		end
	end
	return found
end

local function anchorPart(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	end
	local m = inst :: Model
	return m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
end

local function makePrompt(part: BasePart, name: string, action: string, object: string, key: Enum.KeyCode, pad: Enum.KeyCode, hold: number, slot: string)
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = key
	p.GamepadKeyCode = pad
	p.HoldDuration = hold
	p.MaxActivationDistance = 9
	p.RequiresLineOfSight = false
	p.Style = Enum.ProximityPromptStyle.Custom
	p.Enabled = open
	p:SetAttribute("Slot", slot)
	p.Parent = part
	table.insert(prompts, p)
	return p
end

-- Roll a fresh lot. Returns the public title/blurb chosen for this round.
function LotService.roll(lot: Items.Lot, serial: number): { Title: string, Blurb: string }
	local contents: { [string]: Content } = {}
	local objects = slotObjects(lot)
	for _, slot in lot.Slots do
		local it = pick(slot.Pool)
		local value = nice(rng:NextInteger(it.Min, it.Max))
		local hint = it.Hints[rng:NextInteger(1, #it.Hints)]
		contents[slot.Id] = { Slot = slot.Id, Id = it.Id, Value = value, Hint = hint }
		local obj = objects[slot.Id]
		if obj then
			obj:SetAttribute("Hint", hint) -- public, vague on purpose
		end
	end
	current = { Lot = lot, Serial = serial, Contents = contents, Clues = {}, Used = {} }

	-- (re)build the prompts on this lot's objects
	for _, p in prompts do
		p:Destroy()
	end
	table.clear(prompts)
	for _, slot in lot.Slots do
		local obj = objects[slot.Id]
		local part = obj and anchorPart(obj)
		if part then
			local look = makePrompt(part, "SOLD_Look", "Look", slot.Label, Enum.KeyCode.E, Enum.KeyCode.ButtonX, 0, slot.Id)
			look:SetAttribute("Hint", contents[slot.Id].Hint)
			makePrompt(part, "SOLD_Appraise", "Appraise", slot.Label, Enum.KeyCode.F, Enum.KeyCode.ButtonY, 1.1, slot.Id)
		else
			warn("[SOLD] lot " .. lot.Id .. ": no inspectable for slot " .. slot.Id)
		end
	end
	return lot.Titles[rng:NextInteger(1, #lot.Titles)]
end

function LotService.setOpen(isOpen: boolean)
	open = isOpen
	for _, p in prompts do
		p.Enabled = isOpen
	end
end

function LotService.appraisalsLeft(player: Player): number
	if not current then
		return 0
	end
	return Config.AppraisalsPerLot - (current.Used[player.UserId] or 0)
end

-- Server-side appraisal. Re-checking an object you already appraised is free.
function LotService.appraise(player: Player, slotId: string): (Clue?, string?)
	local cur = current
	if not cur or not open then
		return nil, "Appraisals are only possible during the preview."
	end
	local content = cur.Contents[slotId]
	if not content then
		return nil, "Nothing to appraise here."
	end
	local mine = cur.Clues[player.UserId] or {}
	cur.Clues[player.UserId] = mine
	if mine[slotId] then
		return mine[slotId], nil
	end
	local used = cur.Used[player.UserId] or 0
	if used >= Config.AppraisalsPerLot then
		return nil, "No appraisals left for this lot."
	end
	cur.Used[player.UserId] = used + 1
	local it = Items.get(content.Id) :: Items.Item
	local label = "?"
	for _, s in cur.Lot.Slots do
		if s.Id == slotId then
			label = s.Label
		end
	end
	local low = nice(content.Value * rng:NextNumber(0.55, 0.85))
	local high = nice(content.Value * rng:NextNumber(1.15, 1.6))
	local clue: Clue = {
		Slot = slotId,
		Label = label,
		Category = it.Category,
		Low = low,
		High = high,
		Text = string.format("%s  ·  est. %s – %s", it.Category, Format.money(low), Format.money(high)),
	}
	mine[slotId] = clue
	player:SetAttribute("Appraisals", LotService.appraisalsLeft(player))
	return clue, nil
end

-- Everything in the lot, cheapest first (the reveal builds up to the best find).
function LotService.manifest(): { { Slot: string, Id: string, Value: number } }
	local out = {}
	if current then
		for _, slot in current.Lot.Slots do
			local c = current.Contents[slot.Id]
			table.insert(out, { Slot = c.Slot, Id = c.Id, Value = c.Value })
		end
	end
	table.sort(out, function(a, b)
		return a.Value < b.Value
	end)
	return out
end

function LotService.total(): number
	local t = 0
	for _, c in LotService.manifest() do
		t += c.Value
	end
	return t
end

-- The phone bidder's private ceiling: what the ordinary contents look like to a sharp eye.
function LotService.absenteeLimit(): number
	local A = Config.Absentee
	local seen = 0
	for _, c in LotService.manifest() do
		seen += math.min(c.Value, A.KnowsUpTo)
	end
	return math.floor(seen * rng:NextNumber(A.MinFrac, A.MaxFrac))
end

function LotService.current()
	return current
end

function LotService.start(clueHandler: (Player, Clue, number) -> (), noticeHandler: (Player, string) -> ())
	onClue = clueHandler
	game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if prompt.Name ~= "SOLD_Appraise" then
			return -- Look is handled on the client from the public Hint
		end
		local slot = prompt:GetAttribute("Slot")
		local part = prompt.Parent
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if typeof(slot) ~= "string" or not (part and part:IsA("BasePart")) or not (hrp and hrp:IsA("BasePart")) then
			return
		end
		-- never trust the trigger alone: the player must actually be at the object
		if (hrp.Position - part.Position).Magnitude > prompt.MaxActivationDistance + 6 then
			return
		end
		local clue, err = LotService.appraise(player, slot)
		if clue and onClue then
			onClue(player, clue, LotService.appraisalsLeft(player))
		elseif err then
			noticeHandler(player, err)
		end
	end)
end

return LotService
