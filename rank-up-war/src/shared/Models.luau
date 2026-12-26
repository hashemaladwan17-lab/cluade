--!strict
-- Finds a uniformed body: the fighter's own look (A_Sniper), or that army's rifleman (A).
local Config = require(script.Parent.Config)

local Models = {}

function Models.soldier(team: string, weapon: string): Model?
	local assets = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Soldiers")
	local gear = Config.Teams[team].Gear
	local model = folder and (folder:FindFirstChild(gear .. "_" .. weapon) or folder:FindFirstChild(gear))
	return if model and model:IsA("Model") then model else nil
end

-- Second guns are only offered once their model is in the place.
function Models.hasGun(id: string): boolean
	local assets = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	local guns = assets and assets:FindFirstChild("Guns")
	return guns ~= nil and guns:FindFirstChild(id) ~= nil
end

return Models
