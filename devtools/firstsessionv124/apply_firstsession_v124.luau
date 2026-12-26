--!strict
-- apply_firstsession_v124.luau: 0.124.0 Fresh session stages 1 and 2 (UI/copy and countdown only).
-- Run from devtools/:
--   lune run firstsessionv124/apply_firstsession_v124.luau [placePath]           dry run (default)
--   lune run firstsessionv124/apply_firstsession_v124.luau [placePath] --apply   write Place1.rbxl
--
-- Script sources only, no instances or parts added or removed, no assets or sounds added, no
-- save field added, no balance numbers changed. Idempotent: a second run reports "no changes".
--   ReplicatedStorage.GameConfig                         (version bump only)
--   ReplicatedStorage.FirstHelpLogic                     (copy, plot-stage countdown, base helper)
--   StarterGui.Hud.HudClient                             (passes base entry to the goal logic)
--   ServerScriptService.GameServer                       (take pack toast points at the plot pad)
--   ServerScriptService.HatchServer                      (place card error line says plot pad)
--   StarterPlayer.StarterPlayerScripts.HatchClient       (place card hint says plot pad)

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
	{ path = { "StarterGui", "Hud", "HudClient" }, file = "StarterGui.Hud.HudClient.luau" },
	{ path = { "ServerScriptService", "GameServer" }, file = "ServerScriptService.GameServer.luau" },
	{ path = { "ServerScriptService", "HatchServer" }, file = "ServerScriptService.HatchServer.luau" },
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "HatchClient" },
		file = "StarterPlayer.StarterPlayerScripts.HatchClient.luau",
	},
}

local changes = 0
for _, target in ipairs(targets) do
	local inst = findPath(game, target.path)
	if not inst then
		error("Missing script " .. table.concat(target.path, "."))
	end
	local src = fs.readFile("firstsessionv124/" .. target.file)
	if inst.Source ~= src then
		changes += 1
		if apply then
			inst.Source = src
			print("wrote script: " .. table.concat(target.path, "."))
		end
	end
end

if changes == 0 then
	print("no changes: all 6 scripts already match firstsessionv124")
	return
end
if not apply then
	print(string.format("dry run: %d script change(s)", changes))
	return
end
fs.writeFile(placePath, roblox.serializePlace(game))
print(string.format("saved %s (%d script change(s))", placePath, changes))
