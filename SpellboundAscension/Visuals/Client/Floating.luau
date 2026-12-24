--!strict
-- Client-side bob and spin for scenery tagged "SpellboundFloat", so the server never moves decoration.
-- Attributes: Spin (radians per second), Bob (studs), Phase (radians).

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local TAG = "SpellboundFloat"
local Floating = {}

type Entry = { home: CFrame, spin: number, bob: number, phase: number }
local entries: { [PVInstance]: Entry } = {}
local started = false

local function number(inst: Instance, name: string, default: number): number
	local v = inst:GetAttribute(name)
	return if typeof(v) == "number" then v else default
end

local function add(inst: Instance)
	if inst:IsA("PVInstance") then
		entries[inst] = {
			home = inst:GetPivot(),
			spin = number(inst, "Spin", 0),
			bob = number(inst, "Bob", 0),
			phase = number(inst, "Phase", 0),
		}
	end
end

function Floating.start()
	if started then
		return
	end
	started = true
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(inst)
		entries[inst :: PVInstance] = nil
	end)
	for _, inst in CollectionService:GetTagged(TAG) do
		add(inst)
	end
	RunService.Heartbeat:Connect(function()
		local t = os.clock()
		for inst, e in entries do
			local lift = Vector3.new(0, math.sin(t * 1.4 + e.phase) * e.bob, 0)
			inst:PivotTo((e.home + lift) * CFrame.Angles(0, t * e.spin, 0))
		end
	end)
end

return Floating
