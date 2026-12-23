-- apply_anim.luau: wires the nine custom R15 clips from AnimCatalog.
-- Run from devtools/: lune run wireart/apply_anim.luau [placePath]
--
-- What it does:
--   1. ServerStorage.AnimCatalog      (clip data + clip choice per state)
--   2. ReplicatedStorage.R15AnimClips (one-time loader + play helper)
--   3. ServerScriptService.HatchServer (unit clips + player pull/carry clips) from r15/sources
--   4. ServerScriptService.GameServer  (guardian clips) from propinsert
-- World positions are untouched. Safe to run again.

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

local Workspace = mustFind(game, "Workspace")
local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerStorage = mustFind(game, "ServerStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")

local beforeCount = 0
for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("BasePart") then
		beforeCount += 1
	end
end

replaceScript(ServerStorage, "AnimCatalog", "ModuleScript", fs.readFile("../ServerStorage/AnimCatalog.lua"))
replaceScript(ReplicatedStorage, "R15AnimClips", "ModuleScript", fs.readFile("wireart/sources/R15AnimClips.luau"))
replaceScript(ServerScriptService, "HatchServer", "ModuleScript", fs.readFile("r15/sources/HatchServer.luau"))
replaceScript(ServerScriptService, "GameServer", "Script", fs.readFile("propinsert/GameServer.luau"))
print("applied ServerStorage.AnimCatalog, ReplicatedStorage.R15AnimClips, HatchServer, GameServer")

local afterCount = 0
for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("BasePart") then
		afterCount += 1
	end
end
print(string.format("WORLD CHECK: %d workspace BaseParts before, %d after", beforeCount, afterCount))
if afterCount ~= beforeCount then
	error("World check failed: Workspace BaseParts changed")
end

fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath)
