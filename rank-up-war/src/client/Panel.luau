--!strict
-- What the crew of a vehicle sees over the picture: the edge of the glass they look through, where the gun points, and a
-- panel with the state of the vehicle, its ammunition, who sits where and the keys that do something in this seat.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)
local Ui = require(script.Parent.Ui)

local C, V2, X = Ui.C, Vector2.new, Enum.TextXAlignment
local Panel = { Note = "" } -- Note: what a pilot has to know, beside the seats

local gui = Ui.new("ScreenGui", { Name = "WarTank", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.None, DisplayOrder = 4, Enabled = false, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })

-- the glass: a hole in a black sheet, under the map, the score and the messages
local sheet = Ui.new("ScreenGui", { Name = "WarGlass", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.None, DisplayOrder = 1, Enabled = false, Parent = gui.Parent })
local masks: { [string]: Frame } = {}
for name, m in ({
	Slit = { Size = UDim2.fromScale(0.8, 0.4), Constraint = Enum.SizeConstraint.RelativeXY, Corner = UDim.new(0, 26) },
	Scope = { Size = UDim2.fromScale(0.86, 0.7), Constraint = Enum.SizeConstraint.RelativeXY, Corner = UDim.new(0, 60) },
	Sight = { Size = UDim2.fromScale(0.94, 0.94), Constraint = Enum.SizeConstraint.RelativeYY, Corner = UDim.new(0.5, 0) },
} :: { [string]: { Size: UDim2, Constraint: Enum.SizeConstraint, Corner: UDim } }) do
	masks[name] = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.47), Size = m.Size, SizeConstraint = m.Constraint, BackgroundTransparency = 1, Visible = false, Parent = sheet }, { Ui.new("UICorner", { CornerRadius = m.Corner }), Ui.new("UIStroke", { Color = Color3.fromRGB(6, 7, 7), Thickness = 1400 }) })
end
Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = C.Text, Parent = gui })

-- where a round lands that is fired now
local mark = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(28, 28), BackgroundTransparency = 1, Parent = gui })
local markLines: { Frame } = {}
for _, l in { { 0.5, 0, 1.5, 9 }, { 0.5, 1, 1.5, 9 }, { 0, 0.5, 9, 1.5 }, { 1, 0.5, 9, 1.5 } } do
	table.insert(markLines, Ui.new("Frame", { AnchorPoint = V2(l[1], l[2]), Position = UDim2.fromScale(l[1], l[2]), Size = UDim2.fromOffset(l[3], l[4]), BackgroundColor3 = C.Accent, Parent = mark }))
end

local drop = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 1, Visible = false, Parent = gui }, { Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }), Ui.stroke(C.Bad, 2) })
Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = C.Bad, Parent = drop })

local box = Ui.cluster(gui, V2(0.5, 1), UDim2.new(0.5, 0, 1, -14), V2(640, 104), 0.68)
local back = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Ink, BackgroundTransparency = 0.35, Parent = box }, { Ui.stroke(C.Line) })

-- the vehicle from above: what is broken is red, and the turret stands as it really does
local plan = Ui.new("Frame", { Position = UDim2.fromOffset(16, 8), Size = UDim2.fromOffset(64, 88), BackgroundTransparency = 1, Parent = box })
local function block(name: string, pos: Vector2, size: Vector2, z: number): Frame
	return Ui.new("Frame", { Name = name, AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromOffset(pos.X, pos.Y), Size = UDim2.fromOffset(size.X, size.Y), ZIndex = z, Parent = plan }, { Ui.new("UICorner", { CornerRadius = UDim.new(0, 2) }) })
end
local shapes: { [string]: Frame } = {
	TrackL = block("TrackL", V2(16, 50), V2(8, 64), 2),
	TrackR = block("TrackR", V2(48, 50), V2(8, 64), 2),
	Hull = block("Hull", V2(32, 50), V2(23, 60), 2),
	Engine = block("Engine", V2(32, 72), V2(19, 12), 3),
	Wings = block("Wings", V2(32, 48), V2(64, 11), 1),
}
local ring = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromOffset(32, 48), Size = UDim2.fromOffset(2, 88), BackgroundTransparency = 1, ZIndex = 4, Parent = plan })
shapes.Gun = Ui.new("Frame", { AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 2), Size = UDim2.fromOffset(4, 40), ZIndex = 4, Parent = ring })
shapes.Turret = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(19, 22), ZIndex = 5, Parent = ring }, { Ui.new("UICorner", { CornerRadius = UDim.new(0, 5) }), Ui.stroke(C.Ink, 1) })

local function row(y: number, size: number, props: { [string]: any }): TextLabel
	props.Position, props.Size = UDim2.fromOffset(98, y), UDim2.fromOffset(530, size + 6)
	return Ui.text(box, "", size, props)
end
local state = row(8, 18, { FontFace = Ui.Head })
local load = row(8, 18, { FontFace = Ui.Head, TextXAlignment = X.Right })
local seats = row(36, 15, { RichText = true })
local trouble = row(36, 15, { TextXAlignment = X.Right, TextColor3 = C.Bad })
local keys = row(60, 13, { TextColor3 = C.Sub, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
keys.Size = UDim2.fromOffset(530, 36)
local bar = Ui.new("Frame", { Position = UDim2.fromOffset(98, 32), Size = UDim2.fromOffset(530, 2), BackgroundColor3 = C.Line, Parent = box })
local fill = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Accent, Parent = bar })

local function hex(c: Color3): string
	return "#" .. c:ToHex()
end

-- On a phone it is the words alone, at the top under the score: below are the thumbs.
Ui.fit(function(phone)
	box.AnchorPoint, box.Position = V2(0.5, if phone then 0 else 1), if phone then UDim2.new(0.5, 0, 0, 78) else UDim2.new(0.5, 0, 1, -14)
	back.Position, back.Size = UDim2.fromOffset(if phone then 86 else 0, 0), if phone then UDim2.new(1, -86, 0, 62) else UDim2.fromScale(1, 1)
	plan.Visible = not phone
end)

function Panel.open(text: string)
	keys.Text = text
	gui.Enabled, sheet.Enabled = true, true
end
function Panel.close()
	gui.Enabled, sheet.Enabled = false, false
end
function Panel.glass(view: string)
	for name, m in masks do
		m.Visible = name == view
	end
end

-- at: on the screen, or nil when it can't be seen; able: whether pulling the trigger would do anything
function Panel.aim(at: Vector2?, able: boolean)
	mark.Visible = at ~= nil
	if at then
		mark.Position = UDim2.fromOffset(at.X, at.Y)
	end
	for _, l in markLines do
		l.BackgroundColor3 = if able then C.Accent else C.Sub
	end
end

-- Where a bomb dropped now would hit.
function Panel.bomb(at: Vector2?)
	drop.Visible = at ~= nil
	if at then
		drop.Position = UDim2.fromOffset(at.X, at.Y)
	end
end

-- high: over the ground, for what flies. guns: what this man has to shoot with, in words. ready: 0 to 1, how far it is loaded.
function Panel.show(model: Model, role: string, speed: number, high: number?, range: number?, guns: string, ready: number)
	local spec = Config.Vehicles[model:GetAttribute("Kind") :: string]
	local function num(name: string): number
		local n = model:GetAttribute(name)
		return if type(n) == "number" then n else 1
	end
	local health = num("Health")
	local broken = ""
	for name, shape in shapes do
		local part = if name == "Hull" then health else num(name)
		shape.BackgroundColor3 = if part <= (if name == "Hull" then 0.25 else 0) then C.Bad elseif part < (if name == "Hull" then 0.6 else 1) then C.Accent else (if name == "Turret" or name == "Gun" then C.Text else C.Sub)
		if part <= 0 and Config.Breaks[name] then
			broken = string.upper(Config.Breaks[name]) .. (if name:match("^Track") then " OFF" else " BROKEN") .. Ui.keys(", <Fix> TO REPAIR")
		end
	end
	shapes.TrackL.Visible, shapes.TrackR.Visible, shapes.Wings.Visible = spec.Tracks, spec.Tracks, spec.Wing ~= nil
	ring.Visible = model:GetAttribute("TurretReach") ~= nil
	ring.Rotation = -math.deg((model:GetAttribute("TurretYaw") or 0) :: number)
	state.Text = ("%s %d%%"):format(string.upper(spec.Name), math.ceil(health * 100)) .. (if spec.Fixed then "" else ("    %d KM/H"):format(speed * 0.28 * 3.6)) .. (if high then ("    %d M UP"):format(high * 0.28) else "") .. (if range then ("    %d M"):format(range * 0.28) else "")
	state.TextColor3 = if health <= 0.25 then C.Bad else C.Text
	load.Text = guns
	load.TextColor3 = if ready < 1 then C.Sub else C.Text
	bar.Visible = guns ~= ""
	fill.Size = UDim2.fromScale(math.clamp(ready, 0, 1), 1)
	local who, places, taken, first = {}, 0, 0, 0
	for i, r in spec.Crew do
		if Config.Crew[r].Rides then -- all passengers in one word
			local is = model:GetAttribute(r .. "Is")
			places += 1
			taken += if is ~= nil and is ~= "" then 1 else 0
			first = if first == 0 then i else first
			continue
		end
		local name = (model:GetAttribute(r .. "Is") or "") :: string
		local shown = if r == role then "YOU" elseif name == "" then "free" elseif name == "Bot" then "bot" else (name:gsub("[<>&]", ""))
		table.insert(who, ('<font color="%s">%d %s  %s</font>'):format(hex(if r == role then C.Good elseif name == "" or name == "Bot" then C.Sub else C.Text), i, string.upper(if r == "Driver" and spec.Pilot then spec.Pilot else Config.Crew[r].Name), shown))
	end
	if places > 0 then
		table.insert(who, ('<font color="%s">%d+ PASSENGERS  %d of %d</font>'):format(hex(if Config.Crew[role].Rides then C.Good else C.Sub), first, taken, places))
	end
	seats.Text = table.concat(who, "     ")
	local fixing, work = model:GetAttribute("Fix"), model:GetAttribute("Work")
	if type(fixing) == "string" then
		trouble.Text = ("REPAIRING %s, %d S"):format(string.upper(Config.Breaks[fixing]), math.max(0, math.ceil((model:GetAttribute("FixAt") or 0) :: number - workspace:GetServerTimeNow())))
		trouble.TextColor3 = C.Accent
	elseif type(work) == "string" then -- see server Base
		trouble.Text = ("%s, STAND STILL, %d S"):format(work, math.max(0, math.ceil((model:GetAttribute("WorkAt") or 0) :: number - workspace:GetServerTimeNow())))
		trouble.TextColor3 = C.Accent
	else
		trouble.Text = if broken ~= "" then broken elseif model:GetAttribute("Cargo") then "SUPPLIES ABOARD: STOP AT A COMMAND POST" else Panel.Note
		trouble.TextColor3 = if broken ~= "" then C.Bad else C.Text
	end
end

return Panel
