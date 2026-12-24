--!strict
-- apply_perfv67.luau: 0.67.0 "Phone Performance Recheck v59" (Roblox v60).
-- Run from devtools/: lune run perfv67/apply_perfv67.luau [placePath] [--apply]
-- Dry run by default; --apply writes Place1.rbxl. Safe to run again: a
-- source that already matches is skipped and reports "no changes".
-- Writes:
--   ServerScriptService.TreadmillServer  <- perfv67/ServerScriptService.TreadmillServer.luau
--     (20 Hz timer instead of a Heartbeat, training attributes at 10 Hz, 6 -> 2 per sync)
--   ServerScriptService.GameServer       <- perfv67/ServerScriptService.GameServer.luau
--     (helper bob on a 20 Hz timer instead of a Heartbeat, ring check still 10 Hz)
--   ReplicatedStorage.PerfLogic          <- perfv44/PerfLogic.luau
--     (perFrameScripts budget 7 -> 5)
--   ReplicatedStorage.GameConfig         <- perfv67/ReplicatedStorage.GameConfig.luau
--     (Version 0.67.0; gameplay numbers unchanged)
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = "../Place1.rbxl"
local apply = false
for _, arg in ipairs(process.args) do
	if arg == "--apply" then
		apply = true
	elseif not string.find(arg, "^-") then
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
writeSource(mustFind(serverScriptService, "TreadmillServer"), "perfv67/ServerScriptService.TreadmillServer.luau")
writeSource(mustFind(serverScriptService, "GameServer"), "perfv67/ServerScriptService.GameServer.luau")
writeSource(mustFind(replicatedStorage, "PerfLogic"), "perfv44/PerfLogic.luau")
writeSource(mustFind(replicatedStorage, "GameConfig"), "perfv67/ReplicatedStorage.GameConfig.luau")

if apply and changes > 0 then
	serverScriptService:SetAttribute("PerfV67Applied", "0.67.0")
	fs.writeFile(placePath, roblox.serializePlace(game))
end
print(
	if changes == 0
		then "no changes"
		else string.format("%d change(s) %s", changes, if apply then "applied" else "pending (run with --apply)")
)
