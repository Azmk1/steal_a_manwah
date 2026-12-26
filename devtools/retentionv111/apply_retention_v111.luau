--!strict
-- apply_retention_v111.luau: 0.111.0 Retention stages 1 to 5 (docs/RETENTION_V111.md).
-- Run from devtools/:
--   lune run retentionv111/apply_retention_v111.luau [placePath]           dry run (default)
--   lune run retentionv111/apply_retention_v111.luau [placePath] --apply   write Place1.rbxl
--
-- Script sources only, no instances or parts added or removed. Idempotent: a second run reports
-- "no changes".
--   ReplicatedStorage.GameConfig
--   ReplicatedStorage.GameLogic
--   ReplicatedStorage.SaveLogic
--   ServerScriptService.GameServer
--   ServerScriptService.HatchServer
--   ServerScriptService.TreadmillServer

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
	{ path = { "ReplicatedStorage", "SaveLogic" }, file = "ReplicatedStorage.SaveLogic.luau" },
	{ path = { "ServerScriptService", "GameServer" }, file = "ServerScriptService.GameServer.luau" },
	{ path = { "ServerScriptService", "HatchServer" }, file = "ServerScriptService.HatchServer.luau" },
	{ path = { "ServerScriptService", "TreadmillServer" }, file = "ServerScriptService.TreadmillServer.luau" },
}

local changes = 0
for _, target in ipairs(targets) do
	local inst = findPath(game, target.path)
	if not inst then
		error("Missing script " .. table.concat(target.path, "."))
	end
	local src = fs.readFile("retentionv111/" .. target.file)
	if inst.Source ~= src then
		changes += 1
		if apply then
			inst.Source = src
			print("wrote script: " .. table.concat(target.path, "."))
		end
	end
end

if changes == 0 then
	print("no changes: all 6 scripts already match retentionv111")
	return
end
if not apply then
	print(string.format("dry run: %d script change(s)", changes))
	return
end
fs.writeFile(placePath, roblox.serializePlace(game))
print(string.format("saved %s (%d script change(s))", placePath, changes))
