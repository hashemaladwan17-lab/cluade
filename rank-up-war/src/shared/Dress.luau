--!strict
-- Dresses a body: what its owner chose to wear (Config.Wear) in place of what his fighter is issued. Everything put on
-- hangs on the body without weight, collision or a hit of its own, so looks never decide a fight.
local Config = require(script.Parent.Config)
local Models = require(script.Parent.Models)
local Rules = require(script.Parent.Rules)

export type Look = { [string]: string } -- place -> Config.Wear id; what is missing is as issued

local Dress = {}

-- What the bodies in Assets.Soldiers come with, by place, and the part it sits on.
local ISSUED = {
	Head = { On = "Head", "Helmet", "Boonie", "Ghillie" },
	Face = { On = "Head", "Balaclava" },
	Back = { On = "UpperTorso", "Backpack", "MedicPack" },
} :: { [string]: any }
local TOP = { "UpperTorso", "LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm" }
local LEGS = { "LowerTorso", "LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg" }

local function issued(body: Instance, slot: string): Instance?
	for _, name in ISSUED[slot] do
		local piece = body:FindFirstChild(name)
		if piece and piece:IsA("Model") then
			return piece
		end
	end
	return nil
end

local function hang(on: BasePart, part: BasePart, at: CFrame, into: Instance)
	local p = part:Clone()
	for _, d in p:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, false, true
	p.CFrame = on.CFrame * at
	local w = Instance.new("Weld")
	w.Part0, w.Part1, w.C0, w.Parent = on, p, at, p
	p.Parent = into
end

-- A piece of another body, put where it sits there.
local function lend(model: Model, from: Model, piece: Instance, on: string)
	local there, here = from:FindFirstChild(on), model:FindFirstChild(on)
	if there and there:IsA("BasePart") and here and here:IsA("BasePart") then
		local m = Instance.new("Model")
		m.Name = piece.Name
		for _, p in piece:GetDescendants() do
			if p:IsA("BasePart") then
				hang(here, p, there.CFrame:ToObjectSpace(p.CFrame), m)
			end
		end
		m.Parent = model
	end
end

-- A model from Assets.Gear, each part of which says what it belongs on and where.
local function gear(model: Model, team: string, name: string)
	local source = Models.gear(team, name)
	if source then
		local m = Instance.new("Model")
		m.Name = name
		for _, p in source:GetDescendants() do
			local on = p:IsA("BasePart") and model:FindFirstChild((p:GetAttribute("Limb") :: string?) or "")
			if p:IsA("BasePart") and on and on:IsA("BasePart") then
				hang(on, p, (p:GetAttribute("At") :: CFrame?) or CFrame.identity, m)
			end
		end
		m.Parent = model
	end
end

-- Whose body to start from: some have their helmet as part of the head, so for another one it has to be a bare head.
function Dress.base(team: string, fighter: string, look: Look): string
	local body = Models.soldier(team, fighter)
	return if look.Head and body and not issued(body, "Head") then "Dmr" else fighter
end

-- `model` is a copy of the body Dress.base names.
function Dress.put(model: Model, team: string, fighter: string, look: Look, vest: string?)
	local own = Models.soldier(team, fighter)
	for slot, names in ISSUED do
		local worn = issued(model, slot)
		if look[slot] then
			if worn then
				worn:Destroy()
			end
		elseif own and not worn then
			local piece = issued(own, slot)
			if piece then
				lend(model, own, piece, names.On)
			end
		end
	end
	for slot, id in look do
		local item = Config.Wear[id]
		if item.Gear then
			gear(model, team, item.Gear)
		elseif item.Like then
			local name, piece = item.Like:match("(%w+)%.(%w+)")
			local from = Models.soldier(team, name :: string)
			local thing = from and from:FindFirstChild(piece :: string)
			if from and thing then
				lend(model, from, thing, ISSUED[slot].On)
			end
		end
		for _, dye in { { TOP, item.Top }, { LEGS, item.Legs } } do
			for _, name in dye[1] :: { string } do
				local p, tint = model:FindFirstChild(name), dye[2] :: Color3?
				if p and p:IsA("BasePart") and tint then
					local cloth = p:FindFirstChildOfClass("SurfaceAppearance")
					if cloth then
						cloth.Color = tint
					else
						p.Color = Color3.new(p.Color.R * tint.R, p.Color.G * tint.G, p.Color.B * tint.B)
					end
				end
			end
		end
		if item.Glove then
			model:SetAttribute("Gloves", item.Glove) -- the same pair in his own view, see client Gun
			for _, name in { "LeftHand", "RightHand" } do
				local p = model:FindFirstChild(name)
				if p and p:IsA("BasePart") then
					local skin = p:FindFirstChildOfClass("SurfaceAppearance")
					if skin then
						skin:Destroy()
					end
					p.Color, p.Material = item.Glove, Enum.Material.SmoothPlastic -- as in his own view; Fabric turned light ones dark
				end
			end
		end
	end
	local carrier = Config.Vests[vest or "Standard"].Gear
	if carrier then
		gear(model, team, carrier)
	end
end

function Dress.figure(team: string, fighter: string, look: Look, vest: string?): Model?
	local body = Models.soldier(team, Dress.base(team, fighter, look))
	local model = body and body:Clone()
	if model then
		Dress.put(model, team, fighter, look, vest)
	end
	return model
end

-- What a bot turns up in.
function Dress.any(team: string, fighter: string): Look
	local want: Look = {}
	for slot, list in Config.WearOrder do
		if math.random() < 0.4 and not (slot == "Head" and fighter == "Sniper") then
			want[slot] = list[math.random(#list)]
		end
	end
	return Rules.look(Config, team, fighter, want, math.huge, Models.hasWear)
end

return Dress
