--!strict
-- apply_afterrebirth_v123.luau: 0.123.0 After Rebirth stages 4 and 5 (UI and copy only).
-- Run from devtools/:
--   lune run afterrebirthv123/apply_afterrebirth_v123.luau [placePath]           dry run (default)
--   lune run afterrebirthv123/apply_afterrebirth_v123.luau [placePath] --apply   write Place1.rbxl
--
-- Script sources only, no instances or parts added or removed, no assets or sounds added, no
-- save field added, no balance numbers changed. Idempotent: a second run reports "no changes".
--   ReplicatedStorage.GameConfig      (version bump only)
--   ReplicatedStorage.FirstHelpLogic  (new copy templates and pure coin reset text helpers)
--   StarterGui.Hud.HudClient          (rebirth panel coin reset line, helper panel flat line)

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
}

local changes = 0
for _, target in ipairs(targets) do
	local inst = findPath(game, target.path)
	if not inst then
		error("Missing script " .. table.concat(target.path, "."))
	end
	local src = fs.readFile("afterrebirthv123/" .. target.file)
	if inst.Source ~= src then
		changes += 1
		if apply then
			inst.Source = src
			print("wrote script: " .. table.concat(target.path, "."))
		end
	end
end

if changes == 0 then
	print("no changes: all 3 scripts already match afterrebirthv123")
	return
end
if not apply then
	print(string.format("dry run: %d script change(s)", changes))
	return
end
fs.writeFile(placePath, roblox.serializePlace(game))
print(string.format("saved %s (%d script change(s))", placePath, changes))
