--!strict
-- apply_steal_v113.luau: 0.113.0 Steal a Manhwa Pack stages 1 and 2 (docs/STEAL_V113.md).
-- Run from devtools/:
--   lune run stealv113/apply_steal_v113.luau [placePath]           dry run (default)
--   lune run stealv113/apply_steal_v113.luau [placePath] --apply   write Place1.rbxl
--
-- Script sources only, no instances or parts added or removed. Idempotent: a second run reports
-- "no changes".
--   ReplicatedStorage.GameConfig
--   ReplicatedStorage.FirstHelpLogic
--   ReplicatedStorage.HatchMath
--   ReplicatedStorage.FeelLogic
--   StarterPlayer.StarterPlayerScripts.FirstHelpClient
--   StarterPlayer.StarterPlayerScripts.HatchClient
--   ServerScriptService.GameServer
--   ServerScriptService.HatchServer

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = "../Place1.rbxl"
local apply = false
for _, arg in ipairs(process.args) do
	if arg == "--apply" then
		apply = true
	elseif not string.find(arg, "^%-") then
		placePath = arg
	end
end

local game = roblox.deserializePlace(fs.readFile(placePath))

local function findPath(root: any, path: { string }): any
	local node = root
	for _, name in ipairs(path) do
		if node == nil then
			return nil
		end
		node = node:FindFirstChild(name)
	end
	return node
end

local targets = {
	{ path = { "ReplicatedStorage", "GameConfig" }, file = "ReplicatedStorage.GameConfig.luau" },
	{ path = { "ReplicatedStorage", "FirstHelpLogic" }, file = "ReplicatedStorage.FirstHelpLogic.luau" },
	{ path = { "ReplicatedStorage", "HatchMath" }, file = "ReplicatedStorage.HatchMath.luau" },
	{ path = { "ReplicatedStorage", "FeelLogic" }, file = "ReplicatedStorage.FeelLogic.luau" },
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "FirstHelpClient" },
		file = "StarterPlayer.StarterPlayerScripts.FirstHelpClient.luau",
	},
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "HatchClient" },
		file = "StarterPlayer.StarterPlayerScripts.HatchClient.luau",
	},
	{ path = { "ServerScriptService", "GameServer" }, file = "ServerScriptService.GameServer.luau" },
	{ path = { "ServerScriptService", "HatchServer" }, file = "ServerScriptService.HatchServer.luau" },
}

local changes = 0
for _, target in ipairs(targets) do
	local inst = findPath(game, target.path)
	if not inst then
		error("Missing script " .. table.concat(target.path, "."))
	end
	local src = fs.readFile("stealv113/" .. target.file)
	if inst.Source ~= src then
		changes += 1
		if apply then
			inst.Source = src
			print("wrote script: " .. table.concat(target.path, "."))
		end
	end
end

if changes == 0 then
	print("no changes: all 8 scripts already match stealv113")
	return
end
if not apply then
	print(string.format("dry run: %d script change(s)", changes))
	return
end
fs.writeFile(placePath, roblox.serializePlace(game))
print(string.format("saved %s (%d script change(s))", placePath, changes))
