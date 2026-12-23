-- apply_r15.luau: puts the standard-R15 unit and guardian rigs into Place1.rbxl (headless, no Studio).
-- Run from devtools/: lune run r15/apply_r15.luau [placePath]
--
-- Safe to run again. Replaces:
--   ServerStorage.UnitManifest + 110 Unit_<id> (55 R15 modules + the 55 old custom-rig fallback modules)
--   ServerStorage.GuardianManifest + 12 Guardian_<id> (6 R15 + 6 old fallback) + 6 Pack_<id>
--   ReplicatedStorage.R15Catalog, UnitCatalog, GuardianCatalog
--   ServerScriptService.GameServer, ServerScriptService.HatchServer
--   StarterGui.Hud.HudClient preview clone cleanup (strips joints / weld constraints / animator; R15 previews)
-- World positions are not changed: GameServer still uses the PackPedestals + nest offsets and HatchServer
-- still uses the BuriedCard_pN anchor Parts exactly as the map revamp placed them.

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

local function replaceScript(parent, name, className, source)
	local old = parent:FindFirstChild(name)
	if old and not old:IsA(className) then
		error(parent:GetFullName() .. "." .. name .. " exists but is a " .. old.ClassName)
	end
	local inst = old or roblox.Instance.new(className)
	inst.Name = name
	inst.Source = source
	inst.Parent = parent
	return inst
end

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")
local ServerStorage = mustFind(game, "ServerStorage")
local StarterGui = mustFind(game, "StarterGui")

-- ===== 1. ServerStorage: manifests + R15 modules + legacy fallback modules =====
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
if unitManifestCount ~= 1 or unitModuleCount < 110 then
	error(string.format("Expected UnitManifest + 110 Unit_<id> modules (55 R15 + 55 legacy) in %s, found manifest=%d modules=%d", unitDir, unitManifestCount, unitModuleCount))
end
if gManifestCount ~= 1 or gGuardianCount < 12 or gPackCount ~= 6 then
	error(string.format("Expected GuardianManifest + 12 Guardian_<id> (6 R15 + 6 legacy) + 6 Pack_<id> in %s, found manifest=%d guardians=%d packs=%d", guardianDir, gManifestCount, gGuardianCount, gPackCount))
end

local removed = 0
for _, child in ipairs(ServerStorage:GetChildren()) do
	if child.Name == "UnitManifest"
		or string.match(child.Name, "^Unit_%d+$")
		or child.Name == "GuardianManifest"
		or string.match(child.Name, "^Guardian_%d+$")
		or string.match(child.Name, "^Pack_%d+$")
	then
		child:Destroy()
		removed += 1
	end
end
for _, entry in ipairs(unitFiles) do
	local inst = roblox.Instance.new("ModuleScript")
	inst.Name = string.sub(entry, 1, -5)
	inst.Source = fs.readFile(unitDir .. "/" .. entry)
	inst.Parent = ServerStorage
end
for _, entry in ipairs(guardianFiles) do
	local inst = roblox.Instance.new("ModuleScript")
	inst.Name = string.sub(entry, 1, -5)
	inst.Source = fs.readFile(guardianDir .. "/" .. entry)
	inst.Parent = ServerStorage
end
print(string.format(
	"inserted ServerStorage: UnitManifest + %d Unit_<id>, GuardianManifest + %d Guardian_<id> + %d Pack_<id> (removed %d old)",
	unitModuleCount, gGuardianCount, gPackCount, removed
))

local oldPreviews = ReplicatedStorage:FindFirstChild("UnitPreviews")
if oldPreviews then
	oldPreviews:Destroy()
	print("removed old ReplicatedStorage.UnitPreviews")
end

-- ===== 2. ReplicatedStorage: R15Catalog, HatchMath, UnitCatalog, GuardianCatalog =====
-- Sources live in devtools/r15/sources/ and are the version-26 place scripts plus the R15 changes, so the
-- save-data hardening (SaveLogic), audio, wind VFX and map revamp patches stay in place.
replaceScript(ReplicatedStorage, "R15Catalog", "ModuleScript", fs.readFile("r15/R15Catalog.luau"))
replaceScript(ReplicatedStorage, "HatchMath", "ModuleScript", fs.readFile("r15/sources/HatchMath.luau"))
replaceScript(ReplicatedStorage, "UnitCatalog", "ModuleScript", fs.readFile("r15/sources/UnitCatalog.luau"))
replaceScript(ReplicatedStorage, "GuardianCatalog", "ModuleScript", fs.readFile("r15/sources/GuardianCatalog.luau"))
print("applied ReplicatedStorage.R15Catalog, HatchMath, UnitCatalog, GuardianCatalog")

-- ===== 3. ServerScriptService: GameServer + HatchServer =====
replaceScript(ServerScriptService, "GameServer", "Script", fs.readFile("r15/sources/GameServer.luau"))
replaceScript(ServerScriptService, "HatchServer", "ModuleScript", fs.readFile("r15/sources/HatchServer.luau"))
print("applied ServerScriptService.GameServer and HatchServer (R15 units + guardians, legacy and part-built fallback)")

-- ===== 4. StarterGui.Hud.HudClient: preview clones drop R15 joints, weld constraints and animator =====
local hudGui = mustFind(StarterGui, "Hud")
local hudClient = mustFind(hudGui, "HudClient")
local hcSrc = fs.readFile("r15/sources/HudClient.luau")
if hudClient.Source ~= hcSrc then
	hudClient.Source = hcSrc
	print("applied StarterGui.Hud.HudClient (UNITS panel preview clones strip R15 joints, weld constraints and animator)")
else
	print("StarterGui.Hud.HudClient already up to date")
end

fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath)
