--!strict
-- apply_version_v88.luau: 0.88.0 UI Art Upload publisher version bump.
-- Run from devtools/:
--   lune run uiv81/apply_version_v88.luau            dry run (default)
--   lune run uiv81/apply_version_v88.luau --apply    write ../Place1.rbxl
-- Sets ReplicatedStorage.GameConfig.Version from 0.87.0 to 0.88.0. Idempotent.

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
if string.find(src, 'GameConfig.Version = "0.88.0"', 1, true) then
	print("no changes: GameConfig.Version is already 0.88.0")
	return
end
local old = 'GameConfig.Version = "0.87.0"'
local at = string.find(src, old, 1, true)
if not at then
	error('GameConfig.Version = "0.87.0" not found')
end
if string.find(src, old, at + 1, true) then
	error('GameConfig.Version = "0.87.0" found twice')
end
local newSrc = string.sub(src, 1, at - 1) .. 'GameConfig.Version = "0.88.0"' .. string.sub(src, at + #old)
if not apply then
	print("dry run: 1 change (GameConfig.Version 0.87.0 -> 0.88.0)")
	return
end
gc.Source = newSrc
fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath .. " (GameConfig.Version 0.87.0 -> 0.88.0)")
