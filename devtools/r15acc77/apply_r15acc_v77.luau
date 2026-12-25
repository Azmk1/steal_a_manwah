-- apply_r15acc_v77.luau: 0.77.0 R15 Accessories Packs 2 to 6 place patch.
-- Idempotent patch: swaps ServerStorage.UnitManifest, inserts the 46 new R15 Base Plus
-- Accessories unit modules (p2..p6), and sets ReplicatedStorage.GameConfig.Version to 0.77.0.
-- Every other script, saved instance, id, price, income, odd and save field stays untouched.
-- Run from devtools/: lune run r15acc77/apply_r15acc_v77.luau [placePath]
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
	"108870293142955",
	"109007422940691",
	"81152088098329",
	"129415247991367",
	"83524511891389",
	"80884412035164",
	"70423702548039",
	"110332759449068",
	"139120417620931",
	"76387461989619",
	"117014388611389",
	"130103943793007",
	"91467359607951",
	"77966417218007",
	"131425412379315",
	"86606419875628",
	"128515481362838",
	"126935336284655",
	"83905237757095",
	"105537654171421",
	"73902902285285",
	"72559651835466",
	"100344643027189",
	"101638745058099",
	"102399006661425",
	"129069038549144",
	"112960100667780",
	"139367658651905",
	"110809001108875",
	"138492450451335",
	"71942690459924",
	"137184632084856",
	"95399225700041",
	"82369101607462",
	"79250602826474",
	"78321558765924",
	"112371394871290",
	"96647550889056",
	"127839183359839",
	"77104590641996",
	"135215801864149",
	"91390363175561",
	"74235947588799",
	"71547037672578",
	"79456700387353",
	"85654813617180",
}

local ServerStorage = mustFind(game, "ServerStorage")
local manifest = mustFind(ServerStorage, "UnitManifest")
manifest.Source = fs.readFile(unitDir .. "/UnitManifest.lua")
print("applied ServerStorage.UnitManifest (p1..p6 active 0.77.0 accessory modules)")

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
print(string.format("inserted %d ServerStorage.Unit_<id> R15 Accessories Packs 2 to 6 modules", inserted))

local rep = mustFind(game, "ReplicatedStorage")
local config = mustFind(rep, "GameConfig")
local src = config.Source
local newSrc, n = string.gsub(src, 'GameConfig%.Version = "0%.76%.0"', 'GameConfig.Version = "0.77.0"', 1)
if n == 0 then
	if string.find(src, 'GameConfig.Version = "0.77.0"', 1, true) then
		newSrc = src
	else
		error("GameConfig.Version = 0.76.0 not found")
	end
end
config.Source = newSrc
print("set ReplicatedStorage.GameConfig.Version = 0.77.0")

fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath)
