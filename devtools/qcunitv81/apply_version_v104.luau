--!strict
-- apply_version_v104.luau: 0.104.0 Station Sign Text and Part Merges publisher version bump.
-- Run from devtools/:
--   lune run qcunitv81/apply_version_v104.luau            dry run (default)
--   lune run qcunitv81/apply_version_v104.luau --apply    write ../Place1.rbxl
-- Sets ReplicatedStorage.GameConfig.Version from 0.103.0 to 0.104.0. Idempotent.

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
local gc = game:GetService("ReplicatedStorage"):FindFirstChild("GameConfig")
if gc == nil or not gc:IsA("ModuleScript") then
	error("ReplicatedStorage.GameConfig ModuleScript missing")
end
local src = gc.Source
if string.find(src, 'GameConfig.Version = "0.104.0"', 1, true) then
	print("no changes: GameConfig.Version is already 0.104.0")
	return
end
local old = 'GameConfig.Version = "0.103.0"'
local at = string.find(src, old, 1, true)
if not at then
	error('GameConfig.Version = "0.103.0" not found')
end
if string.find(src, old, at + 1, true) then
	error('GameConfig.Version = "0.103.0" found twice')
end
local newSrc = string.sub(src, 1, at - 1) .. 'GameConfig.Version = "0.104.0"' .. string.sub(src, at + #old)
if not apply then
	print("dry run: 1 change (GameConfig.Version 0.103.0 -> 0.104.0)")
	return
end
gc.Source = newSrc
fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath .. " (GameConfig.Version 0.103.0 -> 0.104.0)")
