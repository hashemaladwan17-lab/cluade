--!strict
-- Collection Book menu: every catalog item, silhouettes for the ones not found yet,
-- % complete and the income bonus discovering them gives (+2% each).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SOLD = ReplicatedStorage:WaitForChild("SOLD")
local Client = SOLD:WaitForChild("Client")
local Items = require(SOLD:WaitForChild("Shared"):WaitForChild("Items"))
local Ui = require(Client:WaitForChild("Ui"))
local Audio = require(Client:WaitForChild("Audio"))

local C, F = Ui.C, Ui.F
local new = Ui.new

local CollectionBook = {}

type Tile = { btn: TextButton, vpf: ViewportFrame, name: TextLabel, shown: boolean?, found: boolean }

function CollectionBook.register(Menus: any)
	Menus.register("Collection", {
		Title = "COLLECTION BOOK",
		Color = C.Grape,
		Build = function(body: Frame)
			local list = table.clone(Items.List)
			table.sort(list, function(a: Items.Item, b: Items.Item)
				local ra, rb = (Ui.RarityOrder :: any)[a.Rarity] or 0, (Ui.RarityOrder :: any)[b.Rarity] or 0
				if ra ~= rb then
					return ra < rb
				end
				return a.Name < b.Name
			end)

			local head = new("TextLabel", { Position = UDim2.fromOffset(4, 0), Size = UDim2.new(0.5, 0, 0, 40), Text = "", FontFace = F.Head, TextSize = 26, TextXAlignment = Enum.TextXAlignment.Left, Parent = body })
			local bonus = new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 0), Size = UDim2.new(0.5, 0, 0, 40), Text = "", FontFace = F.Head, TextSize = 22, TextColor3 = C.Cash, TextXAlignment = Enum.TextXAlignment.Right, Parent = body })
			local barBg = new("Frame", { Position = UDim2.fromOffset(4, 40), Size = UDim2.new(1, -8, 0, 10), BackgroundColor3 = C.Line, Parent = body }, { Ui.corner() })
			local bar = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.Grape, Parent = barBg }, { Ui.corner() })

			local scroll: ScrollingFrame = new("ScrollingFrame", {
				Position = UDim2.fromOffset(0, 58),
				Size = UDim2.new(1, 0, 1, -58),
				BackgroundColor3 = C.Cream,
				ScrollBarThickness = 8,
				ScrollBarImageColor3 = C.Sub,
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				CanvasSize = UDim2.new(),
				ScrollingDirection = Enum.ScrollingDirection.Y,
				Selectable = false,
				Parent = body,
			}, {
				Ui.corner(16),
				Ui.pad(10),
				new("UIGridLayout", { CellSize = UDim2.fromOffset(110, 118), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
			})

			local tiles: { [string]: Tile } = {}
			for i, it in list do
				local acc = Ui.rarity(it.Rarity)
				local btn: TextButton = new("TextButton", { Name = it.Id, Text = "", LayoutOrder = i, BackgroundColor3 = C.White, Selectable = true, Parent = scroll }, { Ui.corner(14), Ui.stroke(acc.Color, 0.3, 3) })
				local vpf: ViewportFrame = new("ViewportFrame", { Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, 70), BackgroundTransparency = 1, Parent = btn })
				local name = new("TextLabel", { Position = UDim2.fromOffset(4, 78), Size = UDim2.new(1, -8, 0, 34), Text = "???", FontFace = F.Heavy, TextSize = 14, TextWrapped = true, TextColor3 = C.Sub, Parent = btn })
				btn.Activated:Connect(function()
					Audio.play("Click")
					Ui.bounce(btn, 0.06)
				end)
				tiles[it.Id] = { btn = btn, vpf = vpf, name = name, found = false }
			end

			local function buildVisible()
				local top = scroll.AbsolutePosition.Y - 140
				local bottom = scroll.AbsolutePosition.Y + scroll.AbsoluteSize.Y + 140
				for id, t in tiles do
					local y = t.btn.AbsolutePosition.Y
					if t.shown ~= t.found and y > top and y < bottom then
						t.vpf:ClearAllChildren()
						t.vpf.Ambient, t.vpf.LightColor = Color3.fromRGB(200, 200, 200), Color3.fromRGB(140, 140, 140)
						Menus.art(t.vpf, id, nil, not t.found)
						t.shown = t.found
					end
				end
			end
			scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(buildVisible)
			scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(buildVisible)

			return function(p: any)
				local index = if p and type(p.Index) == "table" then p.Index else {}
				local n = 0
				for id, t in tiles do
					t.found = index[id] == true
					if t.found then
						n += 1
						local it = Items.get(id)
						t.name.Text = if it then it.Name else id
						t.name.TextColor3 = Ui.rarity(it and it.Rarity).Color
					else
						t.name.Text = "???"
						t.name.TextColor3 = C.Sub
					end
				end
				local total = #list
				local disc = tonumber(p and p.Discovered) or n
				head.Text = string.format("%d / %d found · %d%%", n, total, math.floor(n / math.max(total, 1) * 100))
				bonus.Text = string.format("Showroom income bonus +%d%%", math.floor(disc * 2 + 0.5))
				Ui.tween(bar, 0.4, { Size = UDim2.fromScale(n / math.max(total, 1), 1) })
				task.defer(buildVisible)
			end
		end,
	})
end

return CollectionBook
