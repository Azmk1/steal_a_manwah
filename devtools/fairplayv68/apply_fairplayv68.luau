--!strict
-- apply_fairplayv68.luau: 0.68.0 (Exploit and Fair Play Audit) server-authority fixes.
-- Run from devtools/: lune run fairplayv68/apply_fairplayv68.luau [placePath] [--apply]
-- Dry run by default; --apply writes Place1.rbxl. Safe to run again: a
-- source that already matches is skipped and reports "no changes".
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = "../Place1.rbxl"
local apply = false
for _, arg in ipairs(process.args) do
	if arg == "--apply" then
		apply = true
	elseif not string.find(arg, "^%-") then
		placePath = arg
	end
end

local game = roblox.deserializePlace(fs.readFile(placePath))

local function mustFind(parent: any, name: string): any
	local child = parent:FindFirstChild(name)
	if not child then
		error("Missing " .. tostring(parent:GetFullName()) .. "." .. name)
	end
	return child
end

local changes = 0
local function writeSource(inst: any, path: string)
	local source = fs.readFile(path)
	if inst.Source == source then
		return
	end
	changes += 1
	local label = if inst.GetFullName then inst:GetFullName() else path
	print((if apply then "wrote " else "would write ") .. label .. " <- " .. path)
	if apply then
		inst.Source = source
	end
end

local replicatedStorage = mustFind(game, "ReplicatedStorage")
local serverScriptService = mustFind(game, "ServerScriptService")
writeSource(mustFind(replicatedStorage, "GameConfig"), "fairplayv68/ReplicatedStorage.GameConfig.luau")
writeSource(mustFind(replicatedStorage, "GameLogic"), "fairplayv68/ReplicatedStorage.GameLogic.luau")
writeSource(mustFind(replicatedStorage, "SummonsLogic"), "fairplayv68/ReplicatedStorage.SummonsLogic.luau")
writeSource(mustFind(serverScriptService, "GameServer"), "fairplayv68/ServerScriptService.GameServer.luau")
writeSource(
	mustFind(serverScriptService, "TreadmillServer"),
	"fairplayv68/ServerScriptService.TreadmillServer.luau"
)

if apply and changes > 0 then
	fs.writeFile(placePath, roblox.serializePlace(game))
end
print(
	if changes == 0
		then "no changes"
		else string.format("%d change(s) %s", changes, if apply then "applied" else "pending (run with --apply)")
)
