-- apply_tuning.luau: idempotent place patcher for the balance tuning pass.
-- Run from devtools/:  lune run tuning/apply_tuning.luau
-- Writes updated scripts (balance config, upgrade caps, slow mode, NetGuard, HUD flags) and fixes the
-- zone title banners, signs and gate models so each zone shows its own manhwa title.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local PLACE_PATH = "../Place1.rbxl"
local game = roblox.deserializePlace(fs.readFile(PLACE_PATH))

local function mustFind(parent, name)
	local child = parent:FindFirstChild(name)
	if not child then
		error("Missing " .. tostring(parent:GetFullName()) .. "." .. name)
	end
	return child
end

local function setSource(inst, path)
	inst.Source = fs.readFile(path)
	print("wrote " .. inst:GetFullName() .. " <- " .. path)
end

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")
local ServerStorage = mustFind(game, "ServerStorage")
local StarterPlayer = mustFind(game, "StarterPlayer")
local StarterPlayerScripts = mustFind(StarterPlayer, "StarterPlayerScripts")
local StarterGui = mustFind(game, "StarterGui")
local Workspace = mustFind(game, "Workspace")

-- ===== Scripts =====
setSource(mustFind(ReplicatedStorage, "GameConfig"), "tuning/GameConfig.luau")
setSource(mustFind(ReplicatedStorage, "CardData"), "tuning/CardData.luau")
setSource(mustFind(ReplicatedStorage, "GameLogic"), "tuning/GameLogic.luau")
setSource(mustFind(ReplicatedStorage, "MovementMath"), "movement/MovementMath.luau")
setSource(mustFind(ReplicatedStorage, "SaveLogic"), "savedata/SaveLogic.luau")
setSource(mustFind(ReplicatedStorage, "PropCatalog"), "propinsert/PropCatalog.luau")

local netGuard = ReplicatedStorage:FindFirstChild("NetGuard")
if not netGuard then
	netGuard = roblox.Instance.new("ModuleScript")
	netGuard.Name = "NetGuard"
	netGuard.Parent = ReplicatedStorage
end
setSource(netGuard, "tuning/NetGuard.luau")

setSource(mustFind(ServerScriptService, "GameServer"), "propinsert/GameServer.luau")
setSource(mustFind(ServerScriptService, "TreadmillServer"), "propinsert/TreadmillServer.luau")
setSource(mustFind(ServerScriptService, "HatchServer"), "r15/sources/HatchServer.luau")
setSource(mustFind(ServerScriptService, "MovementGuard"), "movement/MovementGuard.luau")
setSource(mustFind(StarterPlayerScripts, "MovementClient"), "tuning/MovementClient.luau")
setSource(mustFind(mustFind(StarterGui, "Hud"), "HudClient"), "gui/HudClient.luau")
setSource(mustFind(ServerStorage, "PropManifest"), "../propkit/ServerStorage/PropManifest.lua")

-- ===== Zone titles: banners, signs, gates =====
local ZONE_TITLES = {
	"The Sound of Your Heart",
	"Lookism",
	"Wind Breaker",
	"Noblesse",
	"Tower of God",
	"Solo Leveling",
}
local OLD_GATE_NAMES = {
	"ZoneGate_1_Solo_Leveling",
	"ZoneGate_2_Tower_of_God",
	"ZoneGate_3_Omniscient_Reader",
	"ZoneGate_4_Lookism",
	"ZoneGate_5_True_Beauty",
	"ZoneGate_6_Finale_Spire",
}
local NEW_GATE_NAMES = {
	"ZoneGate_1_The_Sound_of_Your_Heart",
	"ZoneGate_2_Lookism",
	"ZoneGate_3_Wind_Breaker",
	"ZoneGate_4_Noblesse",
	"ZoneGate_5_Tower_of_God",
	"ZoneGate_6_Solo_Leveling",
}

local mapAdditions = mustFind(Workspace, "MapAdditions")
local yard = mustFind(mapAdditions, "Yard")
local titleBanners = mustFind(yard, "TitleBanners")
local signs = mustFind(mapAdditions, "Signs")
local gates = mustFind(mapAdditions, "Gates")

for i = 1, 6 do
	local title = string.upper(ZONE_TITLES[i])
	local banner = mustFind(titleBanners, "TitleBanner_" .. i)
	local bannerTitle = mustFind(mustFind(mustFind(banner, "WindowGui"), "Window"), "Title")
	bannerTitle.Text = title

	local sign = mustFind(signs, "Label_ZoneLabel_p" .. i)
	local signTitle = mustFind(mustFind(sign, "Window"), "Title")
	signTitle.Text = title

	local gate = gates:FindFirstChild(NEW_GATE_NAMES[i])
	if not gate then
		gate = gates:FindFirstChild(OLD_GATE_NAMES[i])
	end
	if not gate then
		error("Missing gate model for zone " .. i .. " (" .. NEW_GATE_NAMES[i] .. " or " .. OLD_GATE_NAMES[i] .. ")")
	end
	gate.Name = NEW_GATE_NAMES[i]
	local gateBanner = mustFind(gate, "Banner")
	local updated = 0
	for _, d in ipairs(gateBanner:GetDescendants()) do
		if d:IsA("TextLabel") and d.Name == "Title" then
			d.Text = title
			updated += 1
		end
	end
	if updated < 2 then
		error("Gate " .. NEW_GATE_NAMES[i] .. " should have 2 Title labels, found " .. updated)
	end
	print("zone " .. i .. " -> " .. ZONE_TITLES[i])
end

fs.writeFile(PLACE_PATH, roblox.serializePlace(game))
print("APPLIED tuning to " .. PLACE_PATH)
