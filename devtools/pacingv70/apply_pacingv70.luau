--!strict
-- apply_pacingv70.luau: 0.70.0 (Late Game Pacing and Content Ceiling) place patch.
-- Run from devtools/: lune run pacingv70/apply_pacingv70.luau [placePath] [--apply]
-- Dry run by default; --apply writes Place1.rbxl. Safe to run again: a
-- source that already matches is skipped and reports "no changes".
-- Changes: GameConfig (Version 0.70.0, Treadmill.MaxLevel 35, Producer 280,000), CardData (pack
-- odds p1..p5), TrailsLogic and SummonsLogic (prices), PropManifest (Producer price). See
-- docs/PACING_V70.md.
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
	{ name = "GameConfig", path = "pacingv70/ReplicatedStorage.GameConfig.luau" },
	{ name = "CardData", path = "pacingv70/ReplicatedStorage.CardData.luau" },
	{ name = "TrailsLogic", path = "pacingv70/ReplicatedStorage.TrailsLogic.luau" },
	{ name = "SummonsLogic", path = "pacingv70/ReplicatedStorage.SummonsLogic.luau" },
	{ name = "PropManifest", path = "pacingv70/ServerStorage.PropManifest.luau" },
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
