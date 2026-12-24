--!strict
-- apply_audiov45.luau: 0.45.0 (Roblox v45) audio pass.
-- Run from devtools/: lune run audiov45/apply_audiov45.luau [placePath] [--apply]
-- Dry run by default; --apply writes Place1.rbxl. Safe to run again: a second run changes nothing.
--
-- What it does: writes the 0.45.0 scripts from devtools/audiov45/ into the place:
--   ReplicatedStorage.AudioLogic (new v45 ids, loudness gains, 3 balance settings, crossfade state machine)
--   ReplicatedStorage.AudioController (Ambience group, gains, 4-group balance, pause/resume crossfade)
--   ReplicatedStorage.GameLogic, SaveLogic (saved Music / Effects / Ambience volumes with migration)
--   ReplicatedStorage.NetGuard (SetAudioSettings accepts 5 arguments)
--   ReplicatedStorage.GameConfig (Version 0.45.0, RebirthSound = "")
--   ServerScriptService.GameServer (saves the 3 balance volumes, pushes them in state)
--   StarterPlayer.StarterPlayerScripts.HatchClient (new hatch sound ids, gains, sound groups)
--   StarterGui.Hud.HudClient (3 volume sliders in SETTINGS)
-- Economy, timings, layout, HUD look, models, movement, SLOW MODE and 0.44.0 performance
-- budgets are not changed. No Workspace changes at all.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = "../Place1.rbxl"
local apply = false
for _, arg in ipairs(process.args) do
	if arg == "--apply" then
		apply = true
	elseif not string.find(arg, "^-") then
		placePath = arg
	end
end

local game = roblox.deserializePlace(fs.readFile(placePath))

local function mustFind(parent: any, name: string): any
	local child = parent:FindFirstChild(name)
	if not child then
		error("Missing " .. tostring(parent:GetFullName()) .. "." .. name)
	end
	return child
end

local changes = 0
local function writeSource(inst: any, path: string)
	local source = fs.readFile(path)
	if inst.Source == source then
		return
	end
	changes += 1
	print((if apply then "wrote " else "would write ") .. inst:GetFullName() .. " <- " .. path)
	if apply then
		inst.Source = source
	end
end

local replicatedStorage = mustFind(game, "ReplicatedStorage")
local serverScriptService = mustFind(game, "ServerScriptService")
local starterPlayer = mustFind(game, "StarterPlayer")
local starterPlayerScripts = mustFind(starterPlayer, "StarterPlayerScripts")
local starterGui = mustFind(game, "StarterGui")

writeSource(mustFind(replicatedStorage, "AudioLogic"), "audiov45/ReplicatedStorage.AudioLogic.luau")
writeSource(mustFind(replicatedStorage, "AudioController"), "audiov45/ReplicatedStorage.AudioController.luau")
writeSource(mustFind(replicatedStorage, "GameLogic"), "audiov45/ReplicatedStorage.GameLogic.luau")
writeSource(mustFind(replicatedStorage, "SaveLogic"), "audiov45/ReplicatedStorage.SaveLogic.luau")
writeSource(mustFind(replicatedStorage, "NetGuard"), "audiov45/ReplicatedStorage.NetGuard.luau")
writeSource(mustFind(replicatedStorage, "GameConfig"), "audiov45/ReplicatedStorage.GameConfig.luau")
writeSource(mustFind(serverScriptService, "GameServer"), "audiov45/ServerScriptService.GameServer.luau")
writeSource(mustFind(starterPlayerScripts, "HatchClient"), "audiov45/StarterPlayer.StarterPlayerScripts.HatchClient.luau")
local hud = mustFind(starterGui, "Hud")
writeSource(mustFind(hud, "HudClient"), "audiov45/StarterGui.Hud.HudClient.luau")

if changes == 0 then
	print("audiov45: place is already up to date, 0 changes")
elseif apply then
	fs.writeFile(placePath, roblox.serializePlace(game))
	print("audiov45: applied " .. tostring(changes) .. " changes to " .. placePath)
else
	print("audiov45: dry run, " .. tostring(changes) .. " changes (add --apply to write " .. placePath .. ")")
end
