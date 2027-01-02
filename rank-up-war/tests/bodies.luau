--!strict
-- Watches that a body used for a second life is whole again. Not part of the game: put it in a TEST COPY of the
-- place twice, as a Script in ServerScriptService and as a LocalScript in StarterPlayerScripts, and let the bots
-- fight. Every 30 seconds it prints a BODY line; a fault is printed the first time a soldier has it.
local RunService = game:GetService("RunService")

local field = workspace:WaitForChild("Soldiers")
local side = if RunService:IsServer() then "server" else "client"
local again, faults = 0, 0
local since: { [Model]: number } = {} -- when this life began
local still: { [Model]: number } = {} -- since when it has wanted to walk and has not moved
local had: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any -- what a gun is made of
local told: { [string]: boolean } = {}

local function follow(m: Instance)
	if not m:IsA("Model") or not m:FindFirstChildOfClass("Humanoid") then
		return
	end
	since[m] = os.clock()
	m:GetAttributeChangedSignal("SafeUntil"):Connect(function()
		if since[m] and os.clock() - since[m] > 3 then
			again += 1
		end
		since[m] = os.clock()
	end)
end
field.ChildAdded:Connect(function(m)
	task.delay(1, follow, m)
end)
field.ChildRemoved:Connect(function(m)
	(since :: any)[m], (still :: any)[m] = nil, nil
end)
for _, m in field:GetChildren() do
	follow(m)
end

local function fault(m: Model, what: string)
	local key = m:GetFullName() .. (m:GetAttribute("Team") :: string) .. what
	faults += 1
	if not told[key] then
		told[key] = true
		warn("BODY", side, m:GetAttribute("Team"), m.Name, what)
	end
end

local function check(m: Model): boolean -- is it up?
	local h, root = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (h and root) then
		return false
	end
	if h.Health <= 0 then
		still[m] = nil
		return false
	end
	if os.clock() - since[m] < 2 or h.Sit then
		return true
	end
	for _, d in m:GetDescendants() do
		local a, b = if d:IsA("Motor6D") then d.Part0 else nil, if d:IsA("Motor6D") then d.Part1 else nil
		if d:IsA("Motor6D") and a and b then
			local gap = ((a.CFrame * d.C0 * d.Transform).Position - (b.CFrame * d.C1).Position).Magnitude
			if not d.Enabled then
				fault(m, d.Name .. " is still loose")
			elseif d.Name ~= "Root" and gap > 0.4 then
				fault(m, ("%s is %.1f studs out of place"):format(d.Name, gap))
			end
		elseif d:IsA("Constraint") and d.Name == "Limp" and d.Enabled then
			fault(m, "is still limp")
		end
	end
	if m:GetAttribute("Down") or m:FindFirstChild("Revive", true) then
		fault(m, "still offers a revive")
	end
	if h:GetState() == Enum.HumanoidStateType.Dead then
		fault(m, "is in the Dead state")
	end
	if root.CFrame.UpVector.Y < 0.8 then
		fault(m, "is not upright")
	end
	local gun = m:FindFirstChild("Gun")
	if not gun then
		fault(m, "has no gun")
	elseif side == "server" then
		had[gun] = had[gun] or #gun:GetDescendants()
		if #gun:GetDescendants() < had[gun] then
			fault(m, "has lost a part of his gun")
		end
	end
	if side == "server" then
		local flat = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z)
		if h.MoveDirection.Magnitude < 0.1 or flat.Magnitude > 0.5 then
			still[m] = nil
		else
			still[m] = still[m] or os.clock()
			if os.clock() - still[m] > 8 then
				fault(m, "wants to walk but does not move")
			end
		end
	end
	return true
end

local n = 0
while task.wait(1) do
	local up, down = 0, 0
	for m in since :: { [Model]: number } do
		if check(m) then
			up += 1
		else
			down += 1
		end
	end
	n += 1
	if n % 30 == 0 then
		print(("BODY %s: %d up, %d down, %d got up in an old body, %d faults so far"):format(side, up, down, again, faults))
	end
end
