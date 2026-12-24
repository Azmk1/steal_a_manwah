--!strict
-- apply_guardians_v41.luau: swap the six zone guardians to the R15 silhouette pack (0.41.0 / Roblox v41)
-- and set GameConfig.Version. Idempotent. Reads ONE mapping file: guardians/guardian_map.json.
-- Run from devtools/: lune run guardians/apply_guardians_v41.luau [placePath] [--dry-run]
--
-- For every guardian in guardians/guardian_map.json it:
--   - inserts/updates ServerStorage.Guardian_<modelAssetId> from blender/guardians/ServerStorage (new model)
--   - checks ServerStorage.Guardian_<legacy.modelAssetId> (0.40.0 R15 model) is already in the place
--   - checks ServerStorage.Guardian_<fallback.modelAssetId> (old custom rig) is already in the place
--   - writes ServerStorage.GuardianManifest from blender/guardians/ServerStorage/GuardianManifest.lua
--   - applies ReplicatedStorage.GuardianCatalog and ServerScriptService.GameServer from devtools/guardians41
--   - sets ReplicatedStorage.GameConfig.Version = map.version
-- Joint names, rig proportions, collision boxes, roam paths, packs, audio and GUI are not changed.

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

local map = serde.decode("json", fs.readFile("../guardians/guardian_map.json"))
local version: string = map.version
if version == nil or string.match(version, "^%d+%.%d+%.%d+$") == nil then
	error("guardian_map.json has no valid version")
end
if map.schema ~= 1 then
	error("guardian_map.json schema " .. tostring(map.schema) .. " is not supported")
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
local ServerScriptService = mustFind(game, "ServerScriptService")
local ServerStorage = mustFind(game, "ServerStorage")

local ids: { string } = {}
for id in pairs(map.guardians) do
	table.insert(ids, id)
end
table.sort(ids)
if #ids ~= 6 then
	error(string.format("guardian_map.json lists %d guardians, expected 6", #ids))
end

local moduleDir = tostring(map.sources.moduleDir)
local function readSource(path: string): string
	local full = "../" .. path
	if not fs.isFile(full) then
		error("Missing source " .. full)
	end
	return fs.readFile(full)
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
local function swap(gid: string, id: string)
	if seen[id] then
		return
	end
	seen[id] = true
	local source = readSource(moduleDir .. "/Guardian_" .. id .. ".lua")
	if dryRun then
		return
	end
	if putModule("Guardian_" .. id, source) then
		added += 1
	else
		updated += 1
	end
end

for _, gid in ipairs(ids) do
	local g = map.guardians[gid]
	if g.zone == nil or g.anim == nil then
		error(gid .. ": guardian_map.json entry is incomplete")
	end
	swap(gid, g.modelAssetId)
	swap(gid, g.legacy.modelAssetId)
	local legacyName = "Guardian_" .. g.legacy.modelAssetId
	if not ServerStorage:FindFirstChild(legacyName) and not dryRun then
		error(gid .. ": legacy R15 module " .. legacyName .. " is missing from the place")
	end
	local fbName = "Guardian_" .. g.fallback.modelAssetId
	if not ServerStorage:FindFirstChild(fbName) then
		error(gid .. ": fallback module " .. fbName .. " is missing from the place")
	end
end

local manifestSource = readSource(map.sources.manifest)
local scriptSources: { [string]: string } = {}
for scriptName, path in pairs(map.sources.scripts) do
	scriptSources[scriptName] = readSource(path)
end
local scriptTargets: { [string]: any } = {
	GuardianCatalog = ReplicatedStorage,
	GameServer = ServerScriptService,
}

if dryRun then
	local currentManifest = mustFind(ServerStorage, "GuardianManifest").Source
	print(
		(if currentManifest == manifestSource then "would keep" else "would replace")
			.. " ServerStorage.GuardianManifest"
	)
	for scriptName, source in pairs(scriptSources) do
		local target = scriptTargets[scriptName]
		local inst = mustFind(target, scriptName)
		print((if inst.Source == source then "would keep" else "would replace") .. " " .. inst:GetFullName())
	end
	local config = mustFind(ReplicatedStorage, "GameConfig")
	print(
		(
			if string.find(config.Source, 'GameConfig.Version = "' .. version .. '"', 1, true)
				then "would keep"
				else "would set"
		)
			.. " GameConfig.Version = "
			.. version
	)
	print(string.format("dry run: %d new R15 guardian modules + %d legacy R15 modules (6 guardians)", #ids, #ids))
	return
end

putModule("GuardianManifest", manifestSource)
print(
	string.format(
		"ServerStorage: GuardianManifest + %d new/legacy Guardian_<id> modules (added %d, replaced %d)",
		#seen,
		added,
		updated
	)
)

for _, scriptName in ipairs({ "GuardianCatalog", "GameServer" }) do
	local target = scriptTargets[scriptName]
	local inst = mustFind(target, scriptName)
	local expectedClass = if scriptName == "GameServer" then "Script" else "ModuleScript"
	if not inst:IsA(expectedClass) then
		error(inst:GetFullName() .. " is a " .. inst.ClassName .. ", expected " .. expectedClass)
	end
	inst.Source = scriptSources[scriptName]
	print("applied " .. inst:GetFullName())
end

local gameConfig = mustFind(ReplicatedStorage, "GameConfig")
local src: string = gameConfig.Source
if string.find(src, 'GameConfig.Version = "' .. version .. '"', 1, true) then
	print("GameConfig.Version already " .. version)
else
	local replaced, n =
		string.gsub(src, 'GameConfig%.Version = "%d+%.%d+%.%d+"', 'GameConfig.Version = "' .. version .. '"', 1)
	if n ~= 1 then
		error("GameConfig.Version assignment not found (matched " .. tostring(n) .. ")")
	end
	gameConfig.Source = replaced
	print("set GameConfig.Version = " .. version)
end

fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath)
