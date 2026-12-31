-- `lune run tests/wear <Assets.rbxmx>`: dresses every fighter of both armies in every piece of clothing, on the real
-- bodies (they are not in this repository), and checks that what is shot at stays the same body.
local fs, luau, process = require("@lune/fs"), require("@lune/luau"), require("@lune/process")
local rbx = require("@lune/roblox")
local assets = rbx.deserializeModel(fs.readFile(process.args[1]))[1]
local store = { FindFirstChild = function(_, name) return if name == "Assets" then assets else nil end }
local modules = {}
local function load(name: string)
	local env = { Color3 = rbx.Color3, UDim2 = rbx.UDim2, Vector2 = rbx.Vector2, NumberRange = rbx.NumberRange, NumberSequence = rbx.NumberSequence, NumberSequenceKeypoint = rbx.NumberSequenceKeypoint, ColorSequence = rbx.ColorSequence, Enum = rbx.Enum, Vector3 = rbx.Vector3, CFrame = rbx.CFrame, Instance = rbx.Instance, typeof = typeof, game = { GetService = function() return store end }, script = { Parent = { Config = "Config", Rules = "Rules", Models = "Models" } }, require = function(what) return modules[what] end }
	modules[name] = luau.load(fs.readFile("src/shared/" .. name .. ".luau"), { debugName = name, environment = env })()
	return modules[name]
end
local Config, Rules, Models, Dress = load("Config"), load("Rules"), load("Models"), load("Dress")

local bad, built, missing = 0, 0, {}
local function complain(text: string)
	bad += 1
	print("  " .. text)
end
-- the parts bullets hit: name, size, mesh and place
local function body(model): { [string]: string }
	local out, root = {}, model:FindFirstChild("HumanoidRootPart")
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			local at, s = root.CFrame:ToObjectSpace(p.CFrame).Position, p.Size
			out[p.Name] = ("%.2f %.2f %.2f, %.2f %.2f %.2f"):format(s.X, s.Y, s.Z, at.X, at.Y, at.Z)
		end
	end
	return out
end
local function count(model): number
	local n = 0
	for _, d in model:GetDescendants() do
		n += if d:IsA("BasePart") then 1 else 0
	end
	return n
end
local PIECE = { Head = { "Helmet", "Boonie", "Ghillie" }, Face = { "Balaclava" }, Back = { "Backpack", "MedicPack" } }
for _, team in { "Red", "Blue" } do
	for _, fighter in Config.PrimaryOrder do
		local plain = Dress.figure(team, fighter, {}, "Standard")
		local bare = Dress.figure(team, "Dmr", { Head = "NoHat" }, "Standard")
		local issued, open = body(plain), body(bare)
		if count(plain) ~= count(Models.soldier(team, fighter)) then
			complain(`{team} {fighter}: as issued is not as issued`)
		end
		local function check(look, vest, text: string)
			built += 1
			local model = Dress.figure(team, fighter, look, vest)
			local now = body(model)
			for name, was in if look.Head and Dress.base(team, fighter, look) ~= fighter then open else issued do
				if now[name] ~= was then
					complain(`{text}: {name} is {now[name]}, was {was}`)
				end
			end
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") and d.Parent ~= model then
					if d.CanCollide or d.CanQuery or not d.Massless then
						complain(`{text}: {d.Name} gets in the way`)
					end
					local far = (d.CFrame.Position - model.HumanoidRootPart.CFrame.Position).Magnitude
					if far > 4.5 then
						complain(`{text}: {d.Name} is {far} away`)
					end
				elseif d:IsA("Weld") or d:IsA("WeldConstraint") then
					if not (d.Part0 and d.Part1 and d.Part0:IsDescendantOf(model) and d.Part1:IsDescendantOf(model)) then
						complain(`{text}: a weld holds on to something else`)
					end
				end
			end
			return model
		end
		for slot, list in Config.WearOrder do
			for _, id in list do
				local item = Config.Wear[id]
				if (item.Army or team) == team and not Models.hasWear(team, item) then
					missing[`{item.Gear or item.Like}_{Config.Teams[team].Gear}`] = true
				end
				local look = Rules.look(Config, team, fighter, { [slot] = id }, 99, Models.hasWear)
				if look[slot] then
					local text = `{team} {fighter} {id}`
					local model = check(look, "Standard", text)
					local left = 0
					for _, name in PIECE[slot] or {} do
						left += if model:FindFirstChild(name) then 1 else 0
					end
					if left > (if item.Like then 1 else 0) then
						complain(`{text}: still has what it was issued`)
					end
					if (item.Gear or item.Like) and #model:GetChildren() < #plain:GetChildren() then
						complain(`{text}: nothing was put on`)
					end
					for other, names in PIECE do -- the rest stays
						for _, name in names do
							if other ~= slot and plain:FindFirstChild(name) and not model:FindFirstChild(name) then
								complain(`{text}: lost the {name}`)
							end
						end
					end
				end
			end
		end
		for _, vest in Config.VestOrder do
			check({}, vest, `{team} {fighter} vest {vest}`)
		end
		for _ = 1, 40 do
			check(Dress.any(team, fighter), "Standard", `{team} {fighter} at random`)
		end
	end
end
local list = {}
for name in missing do
	table.insert(list, name)
end
table.sort(list)
print(built .. " soldiers dressed" .. (if #list > 0 then "; not in the asset file, so not offered: " .. table.concat(list, ", ") else ""))
assert(bad == 0, bad .. " faults")
