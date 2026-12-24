--!strict
-- apply_units_v40.luau: swap all 55 unit cards to the silhouette pack (0.40.0 / Roblox v40) and
-- set GameConfig.Version. Idempotent. Reads ONE mapping file: units/unit_map.json.
-- Run from devtools/: lune run units/apply_units_v40.luau [placePath] [--dry-run]
--
-- For every card in units/unit_map.json it:
--   - inserts/updates ServerStorage.Unit_<modelAssetId> from blender/ServerStorage (new R15 model)
--   - inserts/updates ServerStorage.Unit_<legacy.modelAssetId> from blender/ServerStorage (0.39.0 R15 model)
--   - checks ServerStorage.Unit_<fallback.modelAssetId> is already in the place (old custom rig)
--   - writes ServerStorage.UnitManifest from blender/ServerStorage/UnitManifest.lua
--   - sets ReplicatedStorage.GameConfig.Version = unit_map.version
-- Rigs, animations, sounds, positions, gameplay and GUI are not changed. No hand edits per unit.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local placePath = "../Place1.rbxl"
local dryRun = false
for _, arg in ipairs(process.args) do
	if arg == "--dry-run" then
		dryRun = true
	else
		placePath = arg
	end
end

local mapPath = "../units/unit_map.json"
local unitDir = "../blender/ServerStorage"
local map = serde.decode("json", fs.readFile(mapPath))
local version: string = map.version
if version == nil or string.match(version, "^%d+%.%d+%.%d+$") == nil then
	error("unit_map.json has no valid version")
end

local game = roblox.deserializePlace(fs.readFile(placePath))
local function mustFind(parent: any, name: string): any
	local child = parent:FindFirstChild(name)
	if not child then
		error("Missing " .. parent:GetFullName() .. "." .. name)
	end
	return child
end
local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerStorage = mustFind(game, "ServerStorage")

local cards: { string } = {}
for card in pairs(map.units) do
		table.insert(cards, card)
end
table.sort(cards)
if #cards ~= 55 then
	error(string.format("unit_map.json lists %d cards, expected 55", #cards))
end

local function luaFile(id: string): string
	local path = unitDir .. "/Unit_" .. id .. ".lua"
	if not fs.isFile(path) then
		error("Missing module source " .. path)
	end
	return fs.readFile(path)
end

local function putModule(name: string, source: string)
	local old = ServerStorage:FindFirstChild(name)
	if old then
		if not old:IsA("ModuleScript") then
			error("ServerStorage." .. name .. " exists but is a " .. old.ClassName)
		end
		old.Source = source
		return false
	end
	local inst = roblox.Instance.new("ModuleScript")
	inst.Name = name
	inst.Source = source
	inst.Parent = ServerStorage
	return true
end

local added, updated, seen = 0, 0, {}
local function swap(card: string, id: string)
	if seen[id] then
		return
	end
	seen[id] = true
	local source = luaFile(id)
	if dryRun then
		return
	end
	if putModule("Unit_" .. id, source) then
		added += 1
	else
		updated += 1
	end
end

for _, card in ipairs(cards) do
	local u = map.units[card]
	swap(card, u.modelAssetId)
	swap(card, u.legacy.modelAssetId)
	local fallbackName = "Unit_" .. u.fallback.modelAssetId
	if not ServerStorage:FindFirstChild(fallbackName) then
		error(card .. ": fallback module " .. fallbackName .. " is missing from the place")
	end
end

local manifestPath = unitDir .. "/UnitManifest.lua"
if not fs.isFile(manifestPath) then
	error("Missing " .. manifestPath)
end
local manifestSource = fs.readFile(manifestPath)
if dryRun then
	local current = mustFind(ServerStorage, "UnitManifest").Source
	print((if current == manifestSource then "would keep" else "would replace") .. " ServerStorage.UnitManifest")
	local config = mustFind(ReplicatedStorage, "GameConfig")
	print((if string.find(config.Source, 'GameConfig.Version = "' .. version .. '"', 1, true) then "would keep" else "would set")
		.. " GameConfig.Version = "
		.. version)
	print(string.format("dry run: %d new R15 modules + %d legacy R15 modules from %s", #cards, #cards, mapPath))
	return
end

putModule("UnitManifest", manifestSource)
print(string.format("ServerStorage: UnitManifest + %d new/legacy Unit_<id> modules (added %d, replaced %d)", #seen, added, updated))

local gameConfig = mustFind(ReplicatedStorage, "GameConfig")
local src: string = gameConfig.Source
if string.find(src, 'GameConfig.Version = "' .. version .. '"', 1, true) then
	print("GameConfig.Version already " .. version)
else
	local replaced, n = string.gsub(src, 'GameConfig%.Version = "%d+%.%d+%.%d+"', 'GameConfig.Version = "' .. version .. '"', 1)
	if n ~= 1 then
		error("GameConfig.Version assignment not found (matched " .. tostring(n) .. ")")
	end
	gameConfig.Source = replaced
	print("set GameConfig.Version = " .. version)
end

fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath)
