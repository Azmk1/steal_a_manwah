--!strict
-- FeelRunner: maps server AudioCue events to FeelController moments (docs/FEEL.md).
-- Personal cues arrive as ("feel", { moment, position, rarity, name, ... }). Existing world cues
-- zone_gate_open and rebirth also drive their moments.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FeelController = require(ReplicatedStorage:WaitForChild("FeelController"))
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local AudioCue = Remotes:WaitForChild("AudioCue") :: RemoteEvent

local function zoneNameForPosition(position: any): string?
	if typeof(position) ~= "Vector3" then
		return nil
	end
	local bestZone = nil
	local bestGap = math.huge
	for z = 1, #GameConfig.GateZ do
		local gap = math.abs(position.Z - GameConfig.GateZ[z])
		if gap < bestGap then
			bestGap = gap
			bestZone = z
		end
	end
	if bestZone and bestGap <= 12 then
		return GameConfig.ZoneNames[bestZone]
	end
	return nil
end

local function rebirthMultiplier(): number
	local ls = player:FindFirstChild("leaderstats")
	local rebirths = ls and ls:FindFirstChild("Rebirths")
	local count = if rebirths and rebirths:IsA("IntValue") then rebirths.Value else 0
	return 1 + GameConfig.RebirthIncomeBonus * count
end

AudioCue.OnClientEvent:Connect(function(name: any, payload: any)
	if name == "feel" and type(payload) == "table" then
		local moment = payload.moment
		if type(moment) == "string" then
			FeelController.trigger(moment, payload)
		end
	elseif name == "zone_gate_open" then
		FeelController.trigger("gate_open", {
			position = payload,
			zone = zoneNameForPosition(payload),
		})
	elseif name == "rebirth" then
		FeelController.trigger("rebirth", { multiplier = rebirthMultiplier() })
	end
end)
