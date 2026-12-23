-- apply_models.luau: swaps in the 29 rebuilt R15 unit models and 3 rebuilt R15 guardian models.
-- Run from devtools/: lune run wireart/apply_models.luau [placePath]
--
-- What it does:
--   1. ServerStorage: copies every Unit_*.lua from blender/ServerStorage, Guardian_*.lua and
--      Pack_*.lua from blender/guardians/ServerStorage (55 new R15 units, 29 legacy R15 units,
--      55 custom fallback units; 6 new R15 guardians, 3 legacy R15 guardians, 6 custom fallbacks;
--      6 pack models), and removes stale Unit_/Guardian_/Pack_ modules that are in none of them.
--   2. ServerStorage.UnitManifest / GuardianManifest from wireart/sources (new ids + legacy ids).
--   3. ReplicatedStorage.UnitCatalog / GuardianCatalog / AssetCache, ServerScriptService.HatchServer
--      and GameServer from their canonical devtools sources (legacy R15 step in the fallback chain).
--   4. World check: Workspace BaseParts are untouched.
-- Safe to run again.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = process.args[1] or "../Place1.rbxl"
local game = roblox.deserializePlace(fs.readFile(placePath))

local function mustFind(parent, name)
	local child = parent:FindFirstChild(name)
	if not child then
		error("Missing " .. parent:GetFullName() .. "." .. name)
	end
	return child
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

local function listDir(path)
	local ok, items = pcall(fs.readDir, path)
	if not ok then
		error("Missing directory " .. path .. ": " .. tostring(items))
	end
	return items
end

local Workspace = mustFind(game, "Workspace")
local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerStorage = mustFind(game, "ServerStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")

-- ===== 0. World snapshot (before) =====
local beforeCount, beforeHash = 0, 0
for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("BasePart") then
		beforeCount += 1
		local p, s = d.CFrame.Position, d.Size
		beforeHash += p.X * 3.1 + p.Y * 5.3 + p.Z * 7.7 + s.X * 1.9 + s.Y * 2.3 + s.Z * 0.7
	end
end

-- ===== 1. ServerStorage modules =====
local wanted = {}
local moduleSources = {}
local function collect(dir, prefix)
	for _, item in ipairs(listDir(dir)) do
		if item:sub(-4) == ".lua" and string.match(item, "^" .. prefix .. "_%d+%.lua$") then
			local moduleName = item:sub(1, -5)
			wanted[moduleName] = true
			moduleSources[moduleName] = fs.readFile(dir .. "/" .. item)
		end
	end
end
collect("../blender/ServerStorage", "Unit")
collect("../blender/guardians/ServerStorage", "Guardian")
collect("../blender/guardians/ServerStorage", "Pack")
-- propkit owns the helper Unit_ modules and the prop Pack_ modules; keep them in the place too.
collect("../propkit/ServerStorage", "Unit")
collect("../propkit/ServerStorage", "Pack")

local added, updated, removed = 0, 0, 0
for _, child in ipairs(ServerStorage:GetChildren()) do
	if string.match(child.Name, "^Unit_%d+$") or string.match(child.Name, "^Guardian_%d+$") or string.match(child.Name, "^Pack_%d+$") then
		if not wanted[child.Name] then
			child:Destroy()
			removed += 1
		end
	end
end
for moduleName, source in pairs(moduleSources) do
	local old = ServerStorage:FindFirstChild(moduleName)
	if old and not old:IsA("ModuleScript") then
		error("ServerStorage." .. moduleName .. " exists but is a " .. old.ClassName)
	end
	local mod = old or roblox.Instance.new("ModuleScript")
	if not old then
		added += 1
	elseif mod.Source ~= source then
		updated += 1
	end
	mod.Name = moduleName
	mod.Source = source
	mod.Parent = ServerStorage
end
local unitCount, guardianCount, packCount = 0, 0, 0
for _, child in ipairs(ServerStorage:GetChildren()) do
	if string.match(child.Name, "^Unit_%d+$") then
		unitCount += 1
	elseif string.match(child.Name, "^Guardian_%d+$") then
		guardianCount += 1
	elseif string.match(child.Name, "^Pack_%d+$") then
		packCount += 1
	end
end
print(string.format("ServerStorage modules: %d Unit_, %d Guardian_, %d Pack_ (%d added, %d updated, %d stale removed)", unitCount, guardianCount, packCount, added, updated, removed))
if unitCount ~= 142 or guardianCount ~= 15 or packCount ~= 11 then
	error(string.format("Expected 142 Unit_, 15 Guardian_, 11 Pack_ modules, found %d / %d / %d", unitCount, guardianCount, packCount))
end

-- ===== 2. Manifests =====
replaceScript(ServerStorage, "UnitManifest", "ModuleScript", fs.readFile("wireart/sources/UnitManifest.luau"))
replaceScript(ServerStorage, "GuardianManifest", "ModuleScript", fs.readFile("wireart/sources/GuardianManifest.luau"))
print("applied ServerStorage.UnitManifest and ServerStorage.GuardianManifest")

-- ===== 3. Catalogs and server scripts =====
replaceScript(ReplicatedStorage, "UnitCatalog", "ModuleScript", fs.readFile("r15/sources/UnitCatalog.luau"))
replaceScript(ReplicatedStorage, "GuardianCatalog", "ModuleScript", fs.readFile("r15/sources/GuardianCatalog.luau"))
replaceScript(ReplicatedStorage, "AssetCache", "ModuleScript", fs.readFile("perffix/AssetCache.luau"))
replaceScript(ServerScriptService, "HatchServer", "ModuleScript", fs.readFile("r15/sources/HatchServer.luau"))
replaceScript(ServerScriptService, "GameServer", "Script", fs.readFile("propinsert/GameServer.luau"))
print("applied UnitCatalog, GuardianCatalog, AssetCache, HatchServer, GameServer")

-- ===== 4. World check: Workspace BaseParts untouched =====
local afterCount, afterHash = 0, 0
for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("BasePart") then
		afterCount += 1
		local p, s = d.CFrame.Position, d.Size
		afterHash += p.X * 3.1 + p.Y * 5.3 + p.Z * 7.7 + s.X * 1.9 + s.Y * 2.3 + s.Z * 0.7
	end
end
print(string.format("WORLD CHECK: %d workspace BaseParts before, %d after, hash delta %.6f", beforeCount, afterCount, math.abs(afterHash - beforeHash)))
if afterCount ~= beforeCount or math.abs(afterHash - beforeHash) > 1e-6 then
	error("World check failed: Workspace BaseParts changed")
end

fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath)
