-- apply_guardians.luau: puts the real guardian and buried card pack models into Place1.rbxl (headless, no Studio).
-- Run from devtools/: lune run guardians/apply_guardians.luau [placePath] [assetDir] [srcDir]
--
-- Safe to run again: it replaces
--   ServerStorage.GuardianManifest + 6 ServerStorage.Guardian_<modelAssetId> + 6 ServerStorage.Pack_<modelAssetId>
--     (ModuleScripts from blender/guardians/ServerStorage; Unit_* modules are left alone)
--   ReplicatedStorage.GuardianCatalog (pure mapping / fallback helpers)
--   ServerScriptService.GameServer (real guardian rigs + clips, part-built stand-in fallback)
--   ServerScriptService.HatchServer (real buried pack models on the BuriedCard_pN anchors, part-built card fallback)
-- World positions are not changed: GameServer still uses the PackPedestals + nest offsets, and HatchServer
-- still uses the BuriedCard_pN anchor Parts exactly as the map revamp placed them.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = process.args[1] or "../Place1.rbxl"
local assetDir = process.args[2] or "../blender/guardians/ServerStorage"
local srcDir = process.args[3] or "guardians"

local game = roblox.deserializePlace(fs.readFile(placePath))

local function mustFind(parent, name)
	local child = parent:FindFirstChild(name)
	if not child then
		error("Missing " .. parent:GetFullName() .. "." .. name)
	end
	return child
end

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")
local ServerStorage = mustFind(game, "ServerStorage")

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

-- ===== 1. ServerStorage: GuardianManifest + 6 Guardian_<id> + 6 Pack_<id> ModuleScripts =====
local files = {}
for _, entry in ipairs(fs.readDir(assetDir)) do
	if string.sub(entry, -4) == ".lua" then
		table.insert(files, entry)
	end
end
table.sort(files)
local manifestCount = 0
local guardianCount = 0
local packCount = 0
for _, entry in ipairs(files) do
	local scriptName = string.sub(entry, 1, -5)
	if scriptName == "GuardianManifest" then
		manifestCount += 1
	elseif string.match(scriptName, "^Guardian_%d+$") then
		guardianCount += 1
	elseif string.match(scriptName, "^Pack_%d+$") then
		packCount += 1
	else
		error("Unexpected file in " .. assetDir .. ": " .. entry)
	end
end
if manifestCount ~= 1 or guardianCount < 6 or packCount ~= 6 then
	error(string.format(
		"Expected GuardianManifest + 6+ Guardian_<id> (6 legacy, plus 6 R15 when applied) + 6 Pack_<id> in %s, found manifest=%d guardians=%d packs=%d",
		assetDir, manifestCount, guardianCount, packCount
	))
end

local removed = 0
for _, child in ipairs(ServerStorage:GetChildren()) do
	if child.Name == "GuardianManifest" or string.match(child.Name, "^Guardian_%d+$") or string.match(child.Name, "^Pack_%d+$") then
		child:Destroy()
		removed += 1
	end
end

for _, entry in ipairs(files) do
	local scriptName = string.sub(entry, 1, -5)
	local inst = roblox.Instance.new("ModuleScript")
	inst.Name = scriptName
	inst.Source = fs.readFile(assetDir .. "/" .. entry)
	inst.Parent = ServerStorage
end
print(string.format(
	"inserted ServerStorage.GuardianManifest + %d Guardian_<id> + %d Pack_<id> ModuleScripts (removed %d old)",
	guardianCount, packCount, removed
))

-- ===== 2. ReplicatedStorage.GuardianCatalog =====
replaceScript(ReplicatedStorage, "GuardianCatalog", "ModuleScript", fs.readFile(srcDir .. "/GuardianCatalog.luau"))
print("applied ReplicatedStorage.GuardianCatalog")

-- ===== 3. ServerScriptService.GameServer (guardian rigs + clips) =====
replaceScript(ServerScriptService, "GameServer", "Script", fs.readFile(srcDir .. "/GameServer.luau"))
print("applied ServerScriptService.GameServer (real guardian rigs, idle/walk/run clips, part-built fallback)")

-- ===== 4. ServerScriptService.HatchServer (buried pack models) =====
replaceScript(ServerScriptService, "HatchServer", "ModuleScript", fs.readFile(srcDir .. "/HatchServer.luau"))
print("applied ServerScriptService.HatchServer (real buried pack models, part-built card fallback)")

fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath)
