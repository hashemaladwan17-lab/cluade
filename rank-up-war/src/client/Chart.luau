--!strict
-- Maps: the small one in the corner, the field map (M) and the one you deploy from. All three show the
-- server's photograph of the ground with the sectors, your army and you drawn over it. North is up.
local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.War.Config)
local Ui = require(script.Parent.Ui)
local World = require(script.Parent.World)

local me = Players.LocalPlayer
local net = ReplicatedStorage:WaitForChild("WarNet")
local battle = net:WaitForChild("Battle")
local C, V2 = Ui.C, Vector2.new
local HX, HZ = Config.World.HalfX, Config.World.HalfZ

local Chart = {}
export type Map = { Frame: Frame, Sheet: ImageLabel, Scale: number, Small: boolean, Signs: { { Sign: Ui.Sign, Note: TextLabel } }, Dots: { Frame }, Me: Frame, Mark: Frame }

local photo: Content? = nil
local sheets: { ImageLabel } = {}
function Chart.photo(data: buffer)
	local wide, tall = 2 * HX // Config.World.Pixel, 2 * HZ // Config.World.Pixel
	-- published games need "Allow Mesh / Image APIs" switched on; without it the maps are plain green
	local ok, image = pcall(function()
		return (AssetService :: any):CreateEditableImage({ Size = V2(wide, tall) })
	end)
	if not (ok and image) then
		warn("No map picture: " .. tostring(image))
		return
	end
	local rgba = buffer.create(wide * tall * 4)
	for i = 0, wide * tall - 1 do
		local p = buffer.readu16(data, i * 2)
		local r, g, b = bit32.rshift(p, 11) * 255 // 31, bit32.band(bit32.rshift(p, 5), 63) * 255 // 63, bit32.band(p, 31) * 255 // 31
		buffer.writeu32(rgba, i * 4, r + g * 256 + b * 65536 + 0xFF000000)
	end
	image:WritePixelsBuffer(Vector2.zero, V2(wide, tall), rgba)
	local content = (Content :: any).fromObject(image)
	photo = content
	for _, sheet in sheets do
		sheet.ImageContent = content
	end
end

local mates: { Vector3 } = {} -- x, z, squad
local marked: Vector3? = nil
local markedUntil = 0
function Chart.mark(at: Vector3)
	marked, markedUntil = at, os.clock() + Config.Mark.Lasts
end
;(net:WaitForChild("Mates") :: UnreliableRemoteEvent).OnClientEvent:Connect(function(packed: buffer)
	table.clear(mates)
	for i = 0, buffer.len(packed) - 6, 6 do
		table.insert(mates, Vector3.new(buffer.readi16(packed, i), buffer.readi16(packed, i + 2), buffer.readi16(packed, i + 4)))
	end
end)

-- scale: pixels to a stud. A small map follows you; a large one shows everything.
function Chart.new(parent: Instance, size: Vector2, scale: number, small: boolean): Map
	local frame = Ui.new("Frame", { Size = UDim2.fromOffset(size.X, size.Y), BackgroundColor3 = C.Ink, ClipsDescendants = true, Parent = parent }, { Ui.stroke(C.Line) })
	local sheet = Ui.new("ImageLabel", { Size = UDim2.fromOffset(2 * HX * scale, 2 * HZ * scale), BackgroundColor3 = Color3.fromRGB(58, 62, 44), Parent = frame })
	if photo then
		sheet.ImageContent = photo
	end
	table.insert(sheets, sheet)
	local map: Map = { Frame = frame, Sheet = sheet, Scale = scale, Small = small, Signs = {}, Dots = {}, Me = nil :: any, Mark = nil :: any }
	map.Mark = Ui.new("Frame", { Size = UDim2.fromOffset(12, 12), AnchorPoint = V2(0.5, 0.5), BackgroundTransparency = 1, Visible = false, ZIndex = 5, Parent = frame }, { Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }), Ui.stroke(C.Good, 2) })
	for i in Config.Sectors do
		-- the ground that counts
		Ui.new("Frame", { Name = "Zone" .. i, AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(2 * Config.Match.CaptureRadius * scale, 2 * Config.Match.CaptureRadius * scale), Position = UDim2.fromOffset((Config.Sectors[i].X + HX) * scale, (Config.Sectors[i].Z + HZ) * scale), BackgroundTransparency = 0.75, Parent = sheet }, { Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }), Ui.stroke(C.Text, 1) })
		local sign = Ui.sign(frame, Ui.letter(i), if small then 17 else 24)
		sign.Frame.ZIndex = 4
		map.Signs[i] = { Sign = sign, Note = Ui.text(sign.Frame, "", if small then 10 else 13, { AnchorPoint = V2(0.5, 0), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(140, 14), TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.3 }) }
	end
	map.Me = Ui.new("Frame", { Size = UDim2.fromOffset(9, 9), AnchorPoint = V2(0.5, 0.5), BackgroundColor3 = C.Text, ZIndex = 5, Parent = frame }, {
		Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		Ui.stroke(C.Ink, 1),
		Ui.new("Frame", { Size = UDim2.new(0, 2, 1.2, 0), AnchorPoint = V2(0.5, 1), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = C.Text }), -- where you look
	})
	return map
end

function Chart.update(map: Map)
	local size, scale = map.Frame.Size, map.Scale
	local wide, tall = size.X.Offset, size.Y.Offset
	local cam, root = workspace.CurrentCamera, me.Character and me.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local at = if root then root.Position else Vector3.zero
	local corner = if map.Small then V2(wide / 2 - (at.X + HX) * scale, tall / 2 - (at.Z + HZ) * scale) else V2((wide - 2 * HX * scale) / 2, (tall - 2 * HZ * scale) / 2)
	map.Sheet.Position = UDim2.fromOffset(corner.X, corner.Y)
	local function on(x: number, z: number): Vector2
		return corner + V2((x + HX) * scale, (z + HZ) * scale)
	end
	local placed: { Vector2 } = {}
	for i, s in Config.Sectors do
		local p, mark = on(s.X, s.Z), map.Signs[i]
		local owner, live = battle:GetAttribute("Owner" .. i), battle:GetAttribute("Live" .. i) == true
		local zone = map.Sheet:FindFirstChild("Zone" .. i) :: Frame
		zone.Visible = live
		zone.BackgroundColor3 = Ui.team(owner)
		local edge = V2(math.clamp(p.X, 11, wide - 11), math.clamp(p.Y, 11, tall - 22))
		if map.Small then -- along the edge, toward its middle
			local step = if edge.X ~= p.X then V2(0, if edge.Y > tall / 2 then -30 else 30) else V2(if edge.X > wide / 2 then -34 else 34, 0)
			local free = Ui.apart(placed, edge, V2(34, 30), step)
			mark.Sign.Frame.Position = UDim2.fromOffset(free.X, free.Y)
		else
			mark.Sign.Frame.Position = UDim2.fromOffset(edge.X, edge.Y)
		end
		mark.Sign.Back.BackgroundTransparency = if live or not map.Small then 0 else 0.5
		Ui.paint(mark.Sign, owner, battle:GetAttribute("Hot" .. i) == true)
		if map.Small then
			mark.Note.Text = if edge ~= p then math.floor(V2(s.X - at.X, s.Z - at.Z).Magnitude * 0.28) .. " M" else ""
		else
			mark.Note.Text = s.Name
		end
	end
	for i = 1, math.max(#mates, #map.Dots) do
		local spot = mates[i]
		local dot = map.Dots[i]
		if spot and not dot then
			dot = Ui.new("Frame", { Size = UDim2.fromOffset(6, 6), AnchorPoint = V2(0.5, 0.5), ZIndex = 3, Parent = map.Frame }, { Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }), Ui.stroke(C.Ink, 1) })
			map.Dots[i] = dot
		end
		if dot then
			-- your own dot is the white one
			dot.Visible = spot ~= nil and not (root and V2(spot.X - at.X, spot.Y - at.Z).Magnitude < 9)
			if spot then
				local p = on(spot.X, spot.Y)
				dot.Position = UDim2.fromOffset(p.X, p.Y)
				dot.BackgroundColor3 = if spot.Z == (me:GetAttribute("Squad") or 1) then C.Good else Ui.team(World.side())
			end
		end
	end
	local order = if os.clock() < markedUntil then marked else nil
	map.Mark.Visible = order ~= nil
	if order then
		local p = on(order.X, order.Z)
		map.Mark.Position = UDim2.fromOffset(p.X, p.Y)
	end
	map.Me.Visible = root ~= nil
	if root and cam then
		local p, look = on(at.X, at.Z), cam.CFrame.LookVector
		map.Me.Position = UDim2.fromOffset(p.X, p.Y)
		map.Me.Rotation = math.deg(math.atan2(look.X, -look.Z))
	end
end

return Chart
