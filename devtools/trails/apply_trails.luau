-- apply_trails.luau: idempotent 0.52.0 movement trails pass into Place1.rbxl.
-- Run from devtools/:  lune run trails/apply_trails.luau [--write]
-- Dry run is the default: it prints what would change and does not touch Place1.rbxl.
-- Writes:
--   ReplicatedStorage.TrailsLogic (new ModuleScript)
--   ReplicatedStorage.Remotes.TrailAction (RemoteFunction, created if missing)
--   ReplicatedStorage.GameConfig (0.52.0)
--   ReplicatedStorage.SaveLogic (trails save field + sanitize, hasProgress)
--   ReplicatedStorage.GameLogic (trails in sanitizeData)
--   ReplicatedStorage.NetGuard (20th remote TrailAction)
--   ServerScriptService.GameServer (remote, attribute, state, server-checked buy/equip + save)
--   StarterGui.Hud.HudClient (TRAILS button + panel + live preview)
--   StarterPlayer.StarterPlayerScripts.MovementVfx.MovementVfx (equipped trail only while moving; Slow Mode stop)
-- No new asset uploads: all textures are existing fx/ or VfxCatalog ids.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local PLACE_PATH = "../Place1.rbxl"
local WRITE = table.find(process.args, "--write") ~= nil
local game = roblox.deserializePlace(fs.readFile(PLACE_PATH))

local function find(parent, name)
	for _, child in ipairs(parent:GetChildren()) do
		if child.Name == name then
			return child
		end
	end
	return nil
end

local function mustFind(parent, name)
	local child = find(parent, name)
	if not child then
		error("Missing anchor " .. tostring(parent:GetFullName()) .. "." .. name)
	end
	return child
end

local function ensureModule(parent, name)
	local child = find(parent, name)
	if not child then
		child = roblox.Instance.new("ModuleScript")
		child.Name = name
		child.Parent = parent
		if WRITE then
			print("created " .. child:GetFullName())
		else
			print("would create " .. child:GetFullName())
		end
	end
	return child
end

local changed = 0
local function setSource(inst, path)
	local source = fs.readFile(path)
	if inst.Source ~= source then
		changed += 1
		print((if WRITE then "wrote " else "would write ") .. inst:GetFullName() .. " <- " .. path)
		if WRITE then
			inst.Source = source
		end
	end
end

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")
local StarterGui = mustFind(game, "StarterGui")
local Hud = mustFind(StarterGui, "Hud")
local StarterPlayer = mustFind(game, "StarterPlayer")
local StarterPlayerScripts = mustFind(StarterPlayer, "StarterPlayerScripts")
local MovementVfxFolder = mustFind(StarterPlayerScripts, "MovementVfx")
local MovementVfx = mustFind(MovementVfxFolder, "MovementVfx")

local Remotes = mustFind(ReplicatedStorage, "Remotes")
local trailRemote = find(Remotes, "TrailAction")
if not trailRemote then
	changed += 1
	if WRITE then
		trailRemote = roblox.Instance.new("RemoteFunction")
		trailRemote.Name = "TrailAction"
		trailRemote.Parent = Remotes
		print("created " .. Remotes:GetFullName() .. ".TrailAction")
	else
		print("would create " .. Remotes:GetFullName() .. ".TrailAction")
	end
elseif trailRemote.ClassName ~= "RemoteFunction" then
	error("Anchor ReplicatedStorage.Remotes.TrailAction exists but is not a RemoteFunction")
end

local trailsModule = ensureModule(ReplicatedStorage, "TrailsLogic")
if WRITE then
	trailsModule:SetAttribute("TrailsV52", true)
end

setSource(trailsModule, "trails/ReplicatedStorage.TrailsLogic.luau")
setSource(mustFind(ReplicatedStorage, "GameConfig"), "trails/ReplicatedStorage.GameConfig.luau")
setSource(mustFind(ReplicatedStorage, "SaveLogic"), "trails/ReplicatedStorage.SaveLogic.luau")
setSource(mustFind(ReplicatedStorage, "GameLogic"), "trails/ReplicatedStorage.GameLogic.luau")
setSource(mustFind(ReplicatedStorage, "NetGuard"), "trails/ReplicatedStorage.NetGuard.luau")
setSource(mustFind(ServerScriptService, "GameServer"), "trails/ServerScriptService.GameServer.luau")
setSource(mustFind(Hud, "HudClient"), "trails/StarterGui.Hud.HudClient.luau")
setSource(MovementVfx, "trails/StarterPlayer.StarterPlayerScripts.MovementVfx.MovementVfx.luau")

if WRITE then
	if changed > 0 then
		fs.writeFile(PLACE_PATH, roblox.serializePlace(game))
		print("APPLIED 0.52.0 trails to " .. PLACE_PATH .. " (" .. changed .. " changes)")
	else
		print("NO CHANGES: 0.52.0 trails already applied")
	end
else
	print("DRY RUN: " .. changed .. " changes would be written (add --write)")
end
