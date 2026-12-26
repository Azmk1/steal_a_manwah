--!strict
-- FeelRunner: maps server AudioCue events to FeelController moments (docs/FEEL.md).
-- Personal cues arrive as ("feel", { moment, position, rarity, name, ... }). Existing world cues
-- zone_gate_open and rebirth also drive their moments.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local FeelController = require(ReplicatedStorage:WaitForChild("FeelController"))
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local VfxV81 = ReplicatedStorage:WaitForChild("VfxV81")
local VfxV81Player = require(VfxV81:WaitForChild("VfxV81Player"))

local player = Players.LocalPlayer
local vfxFolder = Instance.new("Folder")
vfxFolder.Name = "VfxV81CueLocal"
vfxFolder.Parent = Workspace
local vfx = VfxV81Player.new(vfxFolder, player)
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
	elseif name == "chase_end" then
		-- 0.110.0 stage 3: the guardian stopped, so the sticky chase banner comes down.
		FeelController.clearBanner()
	elseif name == "vfx81" and type(payload) == "table" then
		if type(payload.effect) == "string" and typeof(payload.position) == "Vector3" then
			vfx.play(payload.effect, payload.position)
		end
		if type(payload.second) == "string" and typeof(payload.secondPosition) == "Vector3" then
			vfx.play(payload.second, payload.secondPosition)
		end
	end
end)
