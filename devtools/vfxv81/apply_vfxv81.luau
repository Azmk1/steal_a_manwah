--!strict
-- apply_vfxv81.luau: installs the VFX V81 stage 1, stage 2 and stage 3 modules into Place1.rbxl.
-- Run from devtools/:
--   lune run vfxv81/apply_vfxv81.luau            dry run (default, reads the place only)
--   lune run vfxv81/apply_vfxv81.luau --apply    write ../Place1.rbxl (PLACE OWNER ONLY)
--
-- Adds ReplicatedStorage.VfxV81 (Folder):
--   VfxV81Catalog (ModuleScript)
--   VfxV81Player  (ModuleScript)
--   effects (Folder): one ModuleScript per effect id (12 modules)
-- Idempotent: a second run changes nothing. It does not wire triggers; the step-by-step
-- wiring is in docs/VFX_V81.md section 5. No ownership of Place1.rbxl is taken by this file.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = "../Place1.rbxl"
local apply = false
for _, arg in ipairs(process.args) do
	if arg == "--apply" then
		apply = true
	elseif not string.find(arg, "^%%-") then
		placePath = arg
	end
end

local EFFECT_IDS = {
	"hatch_burst_v81",
	"hatch_land_ring_v81",
	"rare_flare_v81",
	"rare_sheen_v81",
	"guardian_wake_smoke_v81",
	"guardian_wake_ring_v81",
	"guardian_catch_snatch_v81",
	"dash_whip_v81",
	"sale_coin_spray_v81",
	"rebirth_pillar_v81",
	"rebirth_ring_v81",
	"station_train_spark_v81",
}

local game = roblox.deserializePlace(fs.readFile(placePath))
local function mustFind(parent: any, name: string): any
	local child = parent:FindFirstChild(name)
	if not child then
		error("Missing " .. tostring(parent:GetFullName()) .. "." .. name)
	end
	return child
end

local replicated = mustFind(game, "ReplicatedStorage")
local changes = 0

local function ensureFolder(parent: any, name: string, label: string): any
	local existing = parent:FindFirstChild(name)
	if existing then
		if not existing:IsA("Folder") then
			error(label .. " exists but is not a Folder")
		end
		return existing
	end
	changes += 1
	print((if apply then "added " else "would add ") .. label)
	local folder = roblox.Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function ensureModule(parent: any, name: string, source: string, label: string)
	local existing = parent:FindFirstChild(name)
	if existing then
		if not existing:IsA("ModuleScript") then
			error(label .. " exists but is not a ModuleScript")
		end
		if existing.Source ~= source then
			changes += 1
			print((if apply then "updated " else "would update ") .. label)
			if apply then
				existing.Source = source
			end
		end
		return
	end
	changes += 1
	print((if apply then "added " else "would add ") .. label)
	local module = roblox.Instance.new("ModuleScript")
	module.Name = name
	module.Source = source
	module.Parent = parent
end

local root = ensureFolder(replicated, "VfxV81", "ReplicatedStorage.VfxV81")
ensureModule(root, "VfxV81Catalog", fs.readFile("vfxv81/VfxV81Catalog.luau"), "ReplicatedStorage.VfxV81.VfxV81Catalog")
ensureModule(root, "VfxV81Player", fs.readFile("vfxv81/VfxV81Player.luau"), "ReplicatedStorage.VfxV81.VfxV81Player")
local effectsFolder = ensureFolder(root, "effects", "ReplicatedStorage.VfxV81.effects")
for _, id in ipairs(EFFECT_IDS) do
	ensureModule(
		effectsFolder,
		id,
		fs.readFile("vfxv81/effects/" .. id .. ".luau"),
		"ReplicatedStorage.VfxV81.effects." .. id
	)
end

if apply and changes > 0 then
	fs.writeFile(placePath, roblox.serializePlace(game))
end

print(
	if changes == 0
		then "no changes"
		else string.format("%d change(s) %s", changes, if apply then "applied" else "pending (run with --apply)")
)
