-- apply_guardsacc_v78.luau: 0.78.0 Guardian Accessories Pass place patch.
-- Idempotent patch: swaps ServerStorage.GuardianManifest, inserts the 6 new R15 Base Plus
-- Accessories guardian modules (g1..g6), and sets ReplicatedStorage.GameConfig.Version to 0.78.0.
-- Every other script, saved instance, id, price, income, odd and save field stays untouched.
-- Run from devtools/: lune run guardsacc78/apply_guardsacc_v78.luau [placePath]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local placePath = process.args[1] or "../Place1.rbxl"
local unitDir = "../blender/guardians/ServerStorage"
local game = roblox.deserializePlace(fs.readFile(placePath))

local function mustFind(parent, name)
	local child = parent:FindFirstChild(name)
	if not child then
		error("missing " .. parent:GetFullName() .. "." .. name)
	end
	return child
end

local newIds = {
	"117765987939311",
	"102799194777393",
	"132874713197033",
	"75975589685832",
	"96801249064799",
	"80318034597438",
}

local ServerStorage = mustFind(game, "ServerStorage")
local manifest = mustFind(ServerStorage, "GuardianManifest")
manifest.Source = fs.readFile(unitDir .. "/GuardianManifest.lua")
print("applied ServerStorage.GuardianManifest (g1..g6 active 0.78.0 accessory modules)")

local inserted = 0
for _, id in ipairs(newIds) do
	local name = "Guardian_" .. id
	local old = ServerStorage:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local inst = roblox.Instance.new("ModuleScript")
	inst.Name = name
	inst.Source = fs.readFile(unitDir .. "/" .. name .. ".lua")
	inst.Parent = ServerStorage
	inserted += 1
end
print(string.format("inserted %d ServerStorage.Guardian_<id> R15 Base Plus Accessories modules", inserted))

local rep = mustFind(game, "ReplicatedStorage")
local config = mustFind(rep, "GameConfig")
local src = config.Source
local newSrc, n = string.gsub(src, 'GameConfig%.Version = "0%.77%.0"', 'GameConfig.Version = "0.78.0"', 1)
if n == 0 then
	if string.find(src, 'GameConfig.Version = "0.78.0"', 1, true) then
		newSrc = src
	else
		error("GameConfig.Version = 0.77.0 not found")
	end
end
config.Source = newSrc
print("set ReplicatedStorage.GameConfig.Version = 0.78.0")

fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath)
