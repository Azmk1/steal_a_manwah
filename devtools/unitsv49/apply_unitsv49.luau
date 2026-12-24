-- apply_unitsv49.luau: idempotent 0.49.0 unit showcase + card art pass into Place1.rbxl.
-- Run from devtools/:  lune run unitsv49/apply_unitsv49.luau
-- Writes:
--   ReplicatedStorage.UnitPreviewLogic, UnitCardArt, UnitsPanelState, GuiTheme, GameConfig
--   ServerScriptService.HatchServer (multi live previews, drop:<id>, idle rig kept)
--   StarterGui.Hud.HudClient (3D cards, detail page, tier art, SLOW MODE still, cleanup)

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

local function ensureModule(parent, name)
	local child = parent:FindFirstChild(name)
	if not child then
		child = roblox.Instance.new("ModuleScript")
		child.Name = name
		child.Parent = parent
	end
	return child
end

local function setSource(inst, path)
	local source = fs.readFile(path)
	if inst.Source ~= source then
		inst.Source = source
		print("wrote " .. inst:GetFullName() .. " <- " .. path)
	end
end

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")
local StarterGui = mustFind(game, "StarterGui")
local Hud = mustFind(StarterGui, "Hud")

setSource(ensureModule(ReplicatedStorage, "UnitPreviewLogic"), "unitsv49/ReplicatedStorage.UnitPreviewLogic.luau")
setSource(ensureModule(ReplicatedStorage, "UnitCardArt"), "unitsv49/ReplicatedStorage.UnitCardArt.luau")
setSource(mustFind(ReplicatedStorage, "UnitsPanelState"), "unitsv49/ReplicatedStorage.UnitsPanelState.luau")
setSource(mustFind(ReplicatedStorage, "GuiTheme"), "unitsv49/ReplicatedStorage.GuiTheme.luau")
setSource(mustFind(ReplicatedStorage, "GameConfig"), "tuning/GameConfig.luau")
setSource(mustFind(ServerScriptService, "HatchServer"), "unitsv49/ServerScriptService.HatchServer.luau")
setSource(mustFind(Hud, "HudClient"), "unitsv49/StarterGui.Hud.HudClient.luau")

fs.writeFile(PLACE_PATH, roblox.serializePlace(game))
print("APPLIED 0.49.0 units showcase to " .. PLACE_PATH)
