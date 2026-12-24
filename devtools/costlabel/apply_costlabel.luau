--!strict
-- apply_costlabel.luau: 0.63.0 (Cost Label Layout Check) HUD layout fixes.
-- Run from devtools/: lune run costlabel/apply_costlabel.luau [placePath] [--apply]
-- Dry run by default; --apply writes Place1.rbxl. Safe to run again: a second run changes nothing.
--
-- What it does:
--   StarterGui.Hud.HudClient: panel children use a raw-pixel 44 px touch floor (panelTouch),
--     trail BUY/EQUIP and treadmill upgrade labels use the body bold font, trail/summon row
--     names wrap to two lines, DAILY progress and CLAIM no longer share the same box, and the
--     pack results grid is sized from the live raw panel width.
--   ReplicatedStorage.GameConfig: Version 0.63.0.
-- No economy numbers, no GUI style, no Workspace changes.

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
	local label = if inst.GetFullName then inst:GetFullName() else path
	print((if apply then "wrote " else "would write ") .. label .. " <- " .. path)
	if apply then
		inst.Source = source
	end
end

local replicatedStorage = mustFind(game, "ReplicatedStorage")
local starterGui = mustFind(game, "StarterGui")
writeSource(mustFind(replicatedStorage, "GameConfig"), "costlabel/ReplicatedStorage.GameConfig.luau")
writeSource(mustFind(mustFind(starterGui, "Hud"), "HudClient"), "costlabel/StarterGui.Hud.HudClient.luau")

if apply and changes > 0 then
	fs.writeFile(placePath, roblox.serializePlace(game))
end
print(
	if changes == 0
		then "no changes"
		else string.format("%d change(s) %s", changes, if apply then "applied" else "pending (run with --apply)")
)
