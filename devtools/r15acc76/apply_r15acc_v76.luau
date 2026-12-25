-- apply_r15acc_v76.luau: 0.76.0 R15 Base Plus Accessories place patch.
-- Minimal, idempotent patch: swaps ServerStorage.UnitManifest, inserts the 9 new
-- Unit_<id> accessory modules for p1-01..p1-09, and sets GameConfig.Version to 0.76.0.
-- Every other script, saved instance, id, price, income, odd and save field stays untouched.
-- Run from devtools/: lune run r15acc76/apply_r15acc_v76.luau [placePath]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local placePath = process.args[1] or "../Place1.rbxl"
local unitDir = "../blender/ServerStorage"
local game = roblox.deserializePlace(fs.readFile(placePath))

local function mustFind(parent, name)
	local child = parent:FindFirstChild(name)
	if not child then
		error("missing " .. parent:GetFullName() .. "." .. name)
	end
	return child
end

local newIds = {
	"121916668186891", "116449915798201", "70905612238920", "125466329419903",
	"115986248193661", "81932629057960", "109554570255716", "76272814723898", "81805790050883",
}
-- Interim uploads from this same build stage (pre-final accessory shell) are not part of 0.76.0.
local interimIds = {
	"139507369658149", "104335061955963", "93315498222645", "85238404044802",
	"79391847034158", "115125215617764", "124370651766974", "71443415120903", "97639341181897",
	"112769261808749", "133335721199924", "96611609659067", "101993139268108",
}

local ServerStorage = mustFind(game, "ServerStorage")
local manifest = mustFind(ServerStorage, "UnitManifest")
manifest.Source = fs.readFile(unitDir .. "/UnitManifest.lua")
print("applied ServerStorage.UnitManifest (p1-01..p1-09 active 0.76.0 accessory modules)")

local removed = 0
for _, id in ipairs(interimIds) do
	local old = ServerStorage:FindFirstChild("Unit_" .. id)
	if old then
		old:Destroy()
		removed += 1
	end
end
if removed > 0 then
	print(string.format("removed %d interim Unit_<id> modules", removed))
end

local inserted = 0
for _, id in ipairs(newIds) do
	local name = "Unit_" .. id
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
print(string.format("inserted %d ServerStorage.Unit_<id> R15 Base Plus Accessories modules", inserted))

local rep = mustFind(game, "ReplicatedStorage")
local config = mustFind(rep, "GameConfig")
local src = config.Source
local newSrc, n = string.gsub(src, 'GameConfig%.Version = "0%.75%.0"', 'GameConfig.Version = "0.76.0"', 1)
if n == 0 then
	if string.find(src, 'GameConfig.Version = "0.76.0"', 1, true) then
		newSrc = src
	else
		error("GameConfig.Version = 0.75.0 not found")
	end
end
config.Source = newSrc
print("set ReplicatedStorage.GameConfig.Version = 0.76.0")

fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath)
