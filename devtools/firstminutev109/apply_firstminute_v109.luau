--!strict
-- apply_firstminute_v109.luau: 0.109.0 First Minute pass (stages 3, 4 and 5, docs/FIRST_MINUTE_V108.md).
-- Run from devtools/:
--   lune run firstminutev109/apply_firstminute_v109.luau [placePath]           dry run (default)
--   lune run firstminutev109/apply_firstminute_v109.luau [placePath] --apply   write Place1.rbxl
--
-- Script sources only, no instances or parts added or removed. Idempotent: a second run reports
-- "no changes".
--   ReplicatedStorage.GameConfig / GameLogic
--   ServerScriptService.HatchServer
--   StarterPlayer.StarterPlayerScripts.HatchClient
--   StarterGui.Hud.HudClient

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
	{ path = { "ReplicatedStorage", "GameLogic" }, file = "ReplicatedStorage.GameLogic.luau" },
	{ path = { "ServerScriptService", "HatchServer" }, file = "ServerScriptService.HatchServer.luau" },
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "HatchClient" },
		file = "StarterPlayer.StarterPlayerScripts.HatchClient.luau",
	},
	{ path = { "StarterGui", "Hud", "HudClient" }, file = "StarterGui.Hud.HudClient.luau" },
}

local changes = 0
for _, target in ipairs(targets) do
	local inst = findPath(game, target.path)
	if not inst then
		error("Missing script " .. table.concat(target.path, "."))
	end
	local src = fs.readFile("firstminutev109/" .. target.file)
	if inst.Source ~= src then
		changes += 1
		if apply then
			inst.Source = src
			print("wrote script: " .. table.concat(target.path, "."))
		end
	end
end

if changes == 0 then
	print("no changes: all 5 scripts already match firstminutev109")
	return
end
if not apply then
	print(string.format("dry run: %d script change(s)", changes))
	return
end
fs.writeFile(placePath, roblox.serializePlace(game))
print(string.format("saved %s (%d script change(s))", placePath, changes))
