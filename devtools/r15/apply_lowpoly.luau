-- apply_lowpoly.luau: swap the 55 unit + 6 guardian character model ids in Place1.rbxl to the
-- low-poly R15 models (0.34.0 / Roblox v34) and set GameConfig.Version. Idempotent.
-- Run from devtools/: lune run r15/apply_lowpoly.luau [placePath]
--
-- Only touches:
--   ServerStorage.UnitManifest + every Unit_<id> module (from blender/ServerStorage)
--   ServerStorage.GuardianManifest + every Guardian_<id> and Pack_<id> module (from blender/guardians/ServerStorage)
--   ReplicatedStorage.GameConfig.Version
-- Rigs, animations, sounds, positions and GUI are not changed.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = process.args[1] or "../Place1.rbxl"
local unitDir = "../blender/ServerStorage"
local guardianDir = "../blender/guardians/ServerStorage"

local game = roblox.deserializePlace(fs.readFile(placePath))

local function mustFind(parent, name)
	local child = parent:FindFirstChild(name)
	if not child then
		error("Missing " .. parent:GetFullName() .. "." .. name)
	end
	return child
end

local function luaFiles(dir)
	local list = {}
	for _, entry in ipairs(fs.readDir(dir)) do
		if string.sub(entry, -4) == ".lua" then
			table.insert(list, entry)
		end
	end
	table.sort(list)
	return list
end

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerStorage = mustFind(game, "ServerStorage")

-- ===== 1. ServerStorage: manifests + R15 modules + legacy full-detail fallback modules =====
local unitFiles = luaFiles(unitDir)
local guardianFiles = luaFiles(guardianDir)
local unitManifestCount, unitModuleCount = 0, 0
for _, entry in ipairs(unitFiles) do
	local scriptName = string.sub(entry, 1, -5)
	if scriptName == "UnitManifest" then
		unitManifestCount += 1
	elseif string.match(scriptName, "^Unit_%d+$") then
		unitModuleCount += 1
	else
		error("Unexpected file in " .. unitDir .. ": " .. entry)
	end
end
local gManifestCount, gGuardianCount, gPackCount = 0, 0, 0
for _, entry in ipairs(guardianFiles) do
	local scriptName = string.sub(entry, 1, -5)
	if scriptName == "GuardianManifest" then
		gManifestCount += 1
	elseif string.match(scriptName, "^Guardian_%d+$") then
		gGuardianCount += 1
	elseif string.match(scriptName, "^Pack_%d+$") then
		gPackCount += 1
	else
		error("Unexpected file in " .. guardianDir .. ": " .. entry)
	end
end
if unitManifestCount ~= 1 or unitModuleCount < 164 then
	error(string.format("Expected UnitManifest + 164+ Unit_<id> modules in %s, found manifest=%d modules=%d", unitDir, unitManifestCount, unitModuleCount))
end
if gManifestCount ~= 1 or gGuardianCount < 18 or gPackCount ~= 6 then
	error(string.format("Expected GuardianManifest + 18+ Guardian_<id> + 6 Pack_<id> in %s, found manifest=%d guardians=%d packs=%d", guardianDir, gManifestCount, gGuardianCount, gPackCount))
end

-- Replace or add only the modules in our two folders; prop-kit Unit_/Pack_ modules are left alone.
local added, replaced = 0, 0
local function putModule(name, source)
	local old = ServerStorage:FindFirstChild(name)
	if old then
		if not old:IsA("ModuleScript") then
			error("ServerStorage." .. name .. " exists but is a " .. old.ClassName)
		end
		old.Source = source
		replaced += 1
	else
		local inst = roblox.Instance.new("ModuleScript")
		inst.Name = name
		inst.Source = source
		inst.Parent = ServerStorage
		added += 1
	end
end
for _, entry in ipairs(unitFiles) do
	putModule(string.sub(entry, 1, -5), fs.readFile(unitDir .. "/" .. entry))
end
for _, entry in ipairs(guardianFiles) do
	putModule(string.sub(entry, 1, -5), fs.readFile(guardianDir .. "/" .. entry))
end
print(string.format(
	"updated ServerStorage: UnitManifest + %d Unit_<id>, GuardianManifest + %d Guardian_<id> + %d Pack_<id> (added %d, replaced %d)",
	unitModuleCount, gGuardianCount, gPackCount, added, replaced
))

-- ===== 2. GameConfig.Version =====
local gameConfig = mustFind(ReplicatedStorage, "GameConfig")
local src = gameConfig.Source
if string.find(src, 'GameConfig.Version = "0.34.0"', 1, true) then
	print("GameConfig.Version already 0.34.0")
else
	local replaced, n = string.gsub(src, 'GameConfig%.Version = "%d+%.%d+%.%d+"', 'GameConfig.Version = "0.34.0"', 1)
	if n ~= 1 then
		error("GameConfig.Version assignment not found (matched " .. tostring(n) .. ")")
	end
	gameConfig.Source = replaced
	print("set GameConfig.Version = 0.34.0")
end

fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath)
