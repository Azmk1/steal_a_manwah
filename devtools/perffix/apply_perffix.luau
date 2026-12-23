-- apply_perffix.luau: idempotent place patcher for the three phone performance fixes.
-- Run from devtools/ LAST, after the other feature apply scripts:
--   lune run perffix/apply_perffix.luau
-- Adds the pure delta/panel/cache modules, the server RigCache, and writes the updated
-- HudClient, PropClient, PropServer, GameServer, HatchServer, TreadmillServer, GuiTheme and NetGuard.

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

local function ensureModule(parent, name)
	local child = parent:FindFirstChild(name)
	if not child then
		child = roblox.Instance.new("ModuleScript")
		child.Name = name
		child.Parent = parent
	end
	return child
end

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")
local StarterPlayer = mustFind(game, "StarterPlayer")
local StarterPlayerScripts = mustFind(StarterPlayer, "StarterPlayerScripts")
local StarterGui = mustFind(game, "StarterGui")

-- ===== New pure modules and server cache =====
setSource(ensureModule(ReplicatedStorage, "StateDelta"), "perffix/StateDelta.luau")
setSource(ensureModule(ReplicatedStorage, "UnitsPanelState"), "perffix/UnitsPanelState.luau")
setSource(ensureModule(ReplicatedStorage, "AssetCache"), "perffix/AssetCache.luau")
setSource(ensureModule(ServerScriptService, "RigCache"), "perffix/RigCache.luau")

-- ===== Updated shared modules and scripts =====
setSource(mustFind(ReplicatedStorage, "GuiTheme"), "gui/GuiTheme.luau")
setSource(mustFind(ReplicatedStorage, "NetGuard"), "tuning/NetGuard.luau")
setSource(mustFind(ServerScriptService, "GameServer"), "propinsert/GameServer.luau")
setSource(mustFind(ServerScriptService, "HatchServer"), "r15/sources/HatchServer.luau")
setSource(mustFind(ServerScriptService, "TreadmillServer"), "propinsert/TreadmillServer.luau")
setSource(mustFind(ServerScriptService, "PropServer"), "propinsert/PropServer.luau")
setSource(mustFind(StarterPlayerScripts, "PropClient"), "propinsert/PropClient.luau")
setSource(mustFind(mustFind(StarterGui, "Hud"), "HudClient"), "gui/HudClient.luau")

fs.writeFile(PLACE_PATH, roblox.serializePlace(game))
print("APPLIED perffix to " .. PLACE_PATH)
