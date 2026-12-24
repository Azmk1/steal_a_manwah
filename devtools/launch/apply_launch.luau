--!strict
-- apply_launch.luau: 0.47.0 (Roblox v47) launch audit fixes.
-- Run from devtools/: lune run launch/apply_launch.luau [placePath] [--apply]
-- Dry run by default; --apply writes Place1.rbxl. Safe to run again: a second run changes nothing.
-- Writes only the 4 changed scripts from extracted/:
--   ReplicatedStorage.GameLogic (save limits + addCoins + sanitize clamps)
--   ReplicatedStorage.GameConfig (Version 0.47.0)
--   ServerScriptService.GameServer (addCoins payouts, caught card saved as cleared)
--   ServerScriptService.HatchServer (leave cancels hatch with no unit, sell uses addCoins)
-- No instances are added or removed; no Workspace, GUI, model or economy number changes.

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

writeSource(mustFind(replicatedStorage, "GameLogic"), "extracted/ReplicatedStorage.GameLogic.luau")
writeSource(mustFind(replicatedStorage, "GameConfig"), "extracted/ReplicatedStorage.GameConfig.luau")
writeSource(mustFind(serverScriptService, "GameServer"), "extracted/ServerScriptService.GameServer.luau")
writeSource(mustFind(serverScriptService, "HatchServer"), "extracted/ServerScriptService.HatchServer.luau")

if changes == 0 then
	print("launch: place is already up to date, 0 changes")
elseif apply then
	fs.writeFile(placePath, roblox.serializePlace(game))
	print("launch: applied " .. tostring(changes) .. " changes to " .. placePath)
else
	print("launch: dry run, " .. tostring(changes) .. " changes (add --apply to write " .. placePath .. ")")
end
