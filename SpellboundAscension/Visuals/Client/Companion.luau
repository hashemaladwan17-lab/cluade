--!strict
-- Every player's floating spellbook. It hovers by the shoulder and spells leave from it.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Elements = require(script.Parent.Elements)

local Companion = {}

type Book = { model: Model, glow: PointLight, pages: { BasePart }, cf: CFrame, flare: number }
local books: { [Player]: Book } = {}
local started = false

local function build(): Book
	local model = Instance.new("Model")
	model.Name = "SpellbookCompanion"
	local function part(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Size, p.CFrame, p.Color, p.Material = size, cf, color, material
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Parent = model
		return p
	end
	local spine = part(Vector3.new(0.16, 0.14, 1.5), CFrame.new(), Color3.fromRGB(222, 176, 84), Enum.Material.Metal)
	local pages: { BasePart } = {}
	for _, s in { -1, 1 } do
		local wing = CFrame.Angles(0, 0, s * 0.35)
		part(Vector3.new(1.05, 0.08, 1.5), wing * CFrame.new(s * 0.55, 0, 0), Color3.fromRGB(66, 30, 98), Enum.Material.SmoothPlastic)
		part(Vector3.new(0.95, 0.12, 1.35), wing * CFrame.new(s * 0.52, 0.07, 0), Color3.fromRGB(244, 233, 208), Enum.Material.SmoothPlastic)
		table.insert(pages, part(Vector3.new(0.5, 0.03, 0.5), wing * CFrame.new(s * 0.52, 0.14, 0) * CFrame.Angles(0, math.pi / 4, 0), Color3.fromRGB(178, 96, 255), Enum.Material.Neon))
	end
	local glow = Instance.new("PointLight")
	glow.Range, glow.Brightness = 7, 1
	glow.Parent = spine
	model.PrimaryPart = spine
	return { model = model, glow = glow, pages = pages, cf = CFrame.new(0, 1000, 0), flare = 0 }
end

-- Lights the book up in the spell's colours and returns where the spell should start.
function Companion.flare(player: Player, element: string, element2: string?): Vector3?
	local book = books[player]
	if not book or not book.model.Parent then
		return nil
	end
	book.flare = 1
	book.pages[1].Color = Elements.get(element).main
	book.pages[2].Color = Elements.get(element2 or element).main
	book.glow.Color = Elements.get(element).main
	return book.cf.Position
end

function Companion.start()
	if started then
		return
	end
	started = true
	Players.PlayerRemoving:Connect(function(player)
		if books[player] then
			books[player].model:Destroy()
			books[player] = nil
		end
	end)
	RunService.Heartbeat:Connect(function(dt)
		local camera = workspace.CurrentCamera
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local book = books[player]
			if not book then
				book = build()
				books[player] = book
			end
			if root and root:IsA("BasePart") and camera and (root.Position - camera.CFrame.Position).Magnitude < 160 then
				local lift = math.sin(os.clock() * 2 + player.UserId % 7) * 0.18
				-- Tilted so the pages face the reader.
				local goal = root.CFrame * CFrame.new(2.4, 1.6 + lift, 0.2) * CFrame.Angles(0.7, 0, 0)
				if (book.cf.Position - goal.Position).Magnitude > 40 then
					book.cf = goal -- respawned or travelled
				end
				book.cf = book.cf:Lerp(goal, 1 - math.exp(-10 * dt))
				book.flare = math.max(0, book.flare - dt * 2.5)
				book.glow.Brightness = 1 + book.flare * 6
				book.model:PivotTo(book.cf * CFrame.Angles(0, 0, math.sin(book.flare * 12) * 0.2 * book.flare))
				if not book.model.Parent then
					book.model.Parent = workspace
				end
			elseif book.model.Parent then
				book.model.Parent = nil
			end
		end
	end)
end

return Companion
