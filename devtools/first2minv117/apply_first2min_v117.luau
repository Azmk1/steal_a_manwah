--!strict
-- apply_first2min_v117.luau: 0.117.0 First 30 seconds pass (stage 4 only).
-- Run from devtools/:
--   lune run first2minv117/apply_first2min_v117.luau [placePath]           dry run (default)
--   lune run first2minv117/apply_first2min_v117.luau [placePath] --apply   write Place1.rbxl
--
-- Script sources only, no instances or parts added or removed, no balance values changed.
-- Idempotent: a second run reports "no changes".
--   ReplicatedStorage.GameConfig
--   ReplicatedStorage.FirstHelpLogic
--   ReplicatedStorage.GuiTheme
--   ServerScriptService.GameServer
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
	{ path = { "ReplicatedStorage", "FirstHelpLogic" }, file = "ReplicatedStorage.FirstHelpLogic.luau" },
	{ path = { "ReplicatedStorage", "GuiTheme" }, file = "ReplicatedStorage.GuiTheme.luau" },
	{ path = { "ServerScriptService", "GameServer" }, file = "ServerScriptService.GameServer.luau" },
	{ path = { "StarterGui", "Hud", "HudClient" }, file = "StarterGui.Hud.HudClient.luau" },
}

local changes = 0
for _, target in ipairs(targets) do
	local inst = findPath(game, target.path)
	if not inst then
		error("Missing script " .. table.concat(target.path, "."))
	end
	local src = fs.readFile("first2minv117/" .. target.file)
	if inst.Source ~= src then
		changes += 1
		if apply then
			inst.Source = src
			print("wrote script: " .. table.concat(target.path, "."))
		end
	end
end

if changes == 0 then
	print("no changes: all 5 scripts already match first2minv117")
	return
end
if not apply then
	print(string.format("dry run: %d script change(s)", changes))
	return
end
fs.writeFile(placePath, roblox.serializePlace(game))
print(string.format("saved %s (%d script change(s))", placePath, changes))
