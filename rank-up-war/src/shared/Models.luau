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

-- A piece of equipment, in the copy fitted to that army's body.
function Models.gear(team: string, name: string): Instance?
	local assets = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Gear")
	return folder and folder:FindFirstChild(name .. "_" .. Config.Teams[team].Gear)
end
-- Clothes are only offered once their model is in the place.
function Models.hasWear(team: string, item: Config.Item): boolean
	if item.Gear then
		return Models.gear(team, item.Gear) ~= nil
	elseif item.Like then
		local fighter, piece = item.Like:match("(%w+)%.(%w+)")
		local body = Models.soldier(team, fighter :: string)
		return body ~= nil and body:FindFirstChild(piece :: string) ~= nil
	end
	return true
end

-- Vehicles only drive once their model is in the place; the tank, the gun truck and the surveillance aircraft have a stand-in.
function Models.hasVehicle(team: string, kind: string): boolean
	local assets = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	local vehicles = assets and assets:FindFirstChild("Vehicles")
	return Config.Vehicles[kind].Fixed or kind == "Tank" or kind == "Truck" or kind == "Uav" or (vehicles ~= nil and vehicles:FindFirstChild(kind .. "_" .. Config.Teams[team].Gear) ~= nil)
end

-- Second guns are only offered once their model is in the place.
function Models.hasGun(id: string): boolean
	local assets = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	local guns = assets and assets:FindFirstChild("Guns")
	return guns ~= nil and guns:FindFirstChild(id) ~= nil
end

return Models
