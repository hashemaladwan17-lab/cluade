--!strict
-- Maps: the small one in the corner, the field map (M) and the one you deploy from. All three show the
-- server's photograph of the ground with the front, the sectors and their command posts, your army, its vehicles
-- and you drawn over it. North is up.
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
export type Map = { Frame: Frame, Sheet: ImageLabel, Scale: number, Small: boolean, Signs: { { Sign: Ui.Sign, Note: TextLabel, Post: TextLabel, Land: Frame, Edge: Frame } }, Radars: { [string]: TextLabel }, Vehicles: { Frame }, Dots: { Frame }, Me: Frame, Mark: Frame }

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

local vehicles = workspace:WaitForChild("Vehicles") :: Instance
local mates: { Vector3 } = {} -- x, z, squad: see Net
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
	local map: Map = { Frame = frame, Sheet = sheet, Scale = scale, Small = small, Signs = {}, Radars = {}, Vehicles = {}, Dots = {}, Me = nil :: any, Mark = nil :: any }
	map.Mark = Ui.new("Frame", { Size = UDim2.fromOffset(12, 12), AnchorPoint = V2(0.5, 0.5), BackgroundTransparency = 1, Visible = false, ZIndex = 5, Parent = frame }, { Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }), Ui.stroke(C.Good, 2) })
	for _, side in { -1, 1 } do -- headquarters
		local hq = Ui.text(sheet, "HQ", if small then 11 else 14, { AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(if small then 18 else 24, if small then 13 else 16), Position = UDim2.fromOffset((-side * Config.Base.X + HX) * scale, (-side * Config.Base.Z + HZ) * scale), TextXAlignment = Enum.TextXAlignment.Center, FontFace = Ui.Head, BackgroundTransparency = 0.15, BackgroundColor3 = C.Ink, ZIndex = 3 })
		Ui.stroke(Ui.team(if side == -1 then "Red" else "Blue")).Parent = hq
		local radar = Ui.text(sheet, "", if small then 10 else 12, { AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(if small then 10 else 13, if small then 10 else 13), TextXAlignment = Enum.TextXAlignment.Center, FontFace = Ui.Head, BackgroundTransparency = 0, Visible = false, ZIndex = 2 })
		Ui.stroke(C.Ink, 1).Parent = radar
		map.Radars[if side == -1 then "Red" else "Blue"] = radar
	end
	for i, s in Config.Sectors do
		-- the land that goes with it, up to halfway to the next, and the edge of it where the front runs
		local west = if i == 1 then -HX else (s.X + Config.Sectors[i - 1].X) / 2
		local east = if i == #Config.Sectors then HX else (s.X + Config.Sectors[i + 1].X) / 2
		local land = Ui.new("Frame", { Size = UDim2.new(0, (east - west) * scale, 1, 0), Position = UDim2.fromOffset((west + HX) * scale, 0), BackgroundTransparency = 0.86, Parent = sheet })
		local edge = Ui.new("Frame", { Size = UDim2.new(0, if small then 2 else 3, 1, 0), AnchorPoint = V2(0.5, 0), Position = UDim2.fromScale(1, 0), BackgroundColor3 = C.Text, BackgroundTransparency = 0.35, Parent = land })
		-- the ground that counts
		Ui.new("Frame", { Name = "Zone" .. i, AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(2 * Config.Match.CaptureRadius * scale, 2 * Config.Match.CaptureRadius * scale), Position = UDim2.fromOffset((Config.Sectors[i].X + HX) * scale, (Config.Sectors[i].Z + HZ) * scale), BackgroundTransparency = 0.75, Parent = sheet }, { Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }), Ui.stroke(C.Text, 1) })
		local sign = Ui.sign(frame, Ui.letter(i), if small then 17 else 24)
		sign.Frame.ZIndex = 4
		local post = Ui.text(sheet, "", if small then 10 else 12, { AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(if small then 10 else 13, if small then 10 else 13), TextXAlignment = Enum.TextXAlignment.Center, FontFace = Ui.Head, BackgroundTransparency = 0, Visible = false, ZIndex = 2 })
		Ui.stroke(C.Ink, 1).Parent = post
		map.Signs[i] = { Post = post, Land = land, Edge = edge, Sign = sign, Note = Ui.text(sign.Frame, "", if small then 10 else 13, { AnchorPoint = V2(0.5, 0), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(140, 14), TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.3 }) }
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
		mark.Land.BackgroundColor3, mark.Land.Visible = Ui.team(owner), owner ~= nil and owner ~= ""
		mark.Edge.Visible = i < #Config.Sectors and owner ~= battle:GetAttribute("Owner" .. i + 1)
		local up, stands = battle:GetAttribute("Post" .. i) ~= false, battle:GetAttribute("PostAt" .. i) :: Vector3?
		mark.Post.Visible = stands ~= nil
		if stands then
			mark.Post.Position = UDim2.fromOffset((stands.X + HX) * scale, (stands.Z + HZ) * scale)
			mark.Post.Text = if up then "P" else "X"
			mark.Post.TextColor3 = if up then C.Text else C.Bad
			mark.Post.BackgroundColor3 = if up then Ui.team(owner):Lerp(C.Ink, 0.35) else C.Ink
		end
		if map.Small then
			mark.Note.Text = if edge ~= p then math.floor(V2(s.X - at.X, s.Z - at.Z).Magnitude * 0.28) .. " M" else ""
		else
			mark.Note.Text = s.Name .. (if up then "" else ", POST DOWN")
		end
	end
	for team, radar in map.Radars do
		local stands, up = battle:GetAttribute("RadarAt" .. team) :: Vector3?, battle:GetAttribute("Radar" .. team) == true
		radar.Visible = stands ~= nil
		if stands then
			radar.Position = UDim2.fromOffset((stands.X + HX) * scale, (stands.Z + HZ) * scale)
			radar.Text = if up then "R" else "X"
			radar.TextColor3 = if up then C.Text else C.Bad
			radar.BackgroundColor3 = if up then Ui.team(team):Lerp(C.Ink, 0.35) else C.Ink
		end
	end
	local n = 0
	for _, v in vehicles:GetChildren() do -- your army's vehicles, and those of the enemy that somebody has in sight
		local own = v:GetAttribute("Side") == World.side()
		if v:IsA("Model") and (own or ((v:GetAttribute("Seen") or 0) :: number) > workspace:GetServerTimeNow()) then
			n += 1
			local icon = map.Vehicles[n]
			if not icon then
				icon = Ui.new("Frame", { AnchorPoint = V2(0.5, 0.5), ZIndex = 3, Parent = map.Frame }, { Ui.stroke(C.Ink, 1) })
				map.Vehicles[n] = icon
			end
			local pivot = v:GetPivot()
			local p = on(pivot.Position.X, pivot.Position.Z)
			icon.Position, icon.Rotation = UDim2.fromOffset(p.X, p.Y), math.deg(math.atan2(pivot.LookVector.X, -pivot.LookVector.Z))
			local spec = Config.Vehicles[(v:GetAttribute("Kind") or "") :: string]
			icon.Size = if spec then UDim2.fromOffset(math.min(spec.Body.X * 0.7, 9), math.min(spec.Body.Z * 0.6, 18)) else icon.Size
			icon.BackgroundColor3 = if own then C.Accent else C.Bad
		end
	end
	for i, icon in map.Vehicles do
		icon.Visible = i <= n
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
			dot.Visible = spot ~= nil and not (root and spot.Z ~= 0 and V2(spot.X - at.X, spot.Y - at.Z).Magnitude < 9)
			if spot then
				local p = on(spot.X, spot.Y)
				dot.Position = UDim2.fromOffset(p.X, p.Y)
				dot.BackgroundColor3 = if spot.Z == 0 then C.Bad elseif spot.Z == (me:GetAttribute("Squad") or 1) then C.Good else Ui.team(World.side()) -- 0: an enemy in sight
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
