--!strict
-- apply_pricesweep71.luau: 0.71.0 (Price Consistency Sweep) place patch.
-- Run from devtools/: lune run pricesweep71/apply_pricesweep71.luau [placePath] [--apply]
-- Dry run by default; --apply writes Place1.rbxl. Safe to run again: a
-- source that already matches is skipped and reports "no changes".
-- Changes: GameConfig (Version 0.71.0, stale helper payback comment), TrailsLogic and SummonsLogic
-- (stale header and commaNumber example comments). No price, odds or look changes.
-- See docs/PRICE_SWEEP_V71.md.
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

local function findNamed(parent: any, name: string): any
	for _, d in parent:GetDescendants() do
		if d.Name == name and d:IsA("ModuleScript") then
			return d
		end
	end
	return nil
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

local targets = {
	{ name = "GameConfig", path = "pricesweep71/ReplicatedStorage.GameConfig.luau" },
	{ name = "TrailsLogic", path = "pricesweep71/ReplicatedStorage.TrailsLogic.luau" },
	{ name = "SummonsLogic", path = "pricesweep71/ReplicatedStorage.SummonsLogic.luau" },
}
for _, target in ipairs(targets) do
	local inst = findNamed(game, target.name)
	if not inst then
		error("Missing ModuleScript " .. target.name .. " in " .. placePath)
	end
	writeSource(inst, target.path)
end

if apply and changes > 0 then
	fs.writeFile(placePath, roblox.serializePlace(game))
end
print(
	if changes == 0
		then "no changes"
		else string.format("%d change(s) %s", changes, if apply then "applied" else "pending (run with --apply)")
)
