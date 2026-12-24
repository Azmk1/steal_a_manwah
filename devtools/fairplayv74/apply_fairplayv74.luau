--!strict
-- apply_fairplayv74.luau: 0.74.0 (Roblox v66) Fair Play Follow-up place patch.
-- Run from devtools/: lune run fairplayv74/apply_fairplayv74.luau [placePath] [--apply]
-- Dry run by default; --apply writes Place1.rbxl. Safe to run again: a
-- source that already matches is skipped and reports "no changes".
--
-- What it does:
--   ReplicatedStorage.GameConfig    (Version 0.74.0)
--   ReplicatedStorage.MovementMath  (server anti-teleport track + budget helpers)
--   ReplicatedStorage.DailyLogic    (monotonic day index: cross-server clock skew guard)
--   ReplicatedStorage.SocialLogic   (UpdateAsync max-merge helper for the ordered store)
--   ServerScriptService.GameServer  (anti-teleport check in the shared Heartbeat, UpdateAsync
--                                    leaderboard writes)
-- No price, income, Speed, odds, look or save field is changed.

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
writeSource(mustFind(replicatedStorage, "GameConfig"), "fairplayv74/ReplicatedStorage.GameConfig.luau")
writeSource(mustFind(replicatedStorage, "MovementMath"), "fairplayv74/ReplicatedStorage.MovementMath.luau")
writeSource(mustFind(replicatedStorage, "DailyLogic"), "fairplayv74/ReplicatedStorage.DailyLogic.luau")
writeSource(mustFind(replicatedStorage, "SocialLogic"), "fairplayv74/ReplicatedStorage.SocialLogic.luau")
writeSource(mustFind(serverScriptService, "GameServer"), "fairplayv74/ServerScriptService.GameServer.luau")

if apply and changes > 0 then
	fs.writeFile(placePath, roblox.serializePlace(game))
end
print(
	if changes == 0
		then "no changes"
		else string.format("%d change(s) %s", changes, if apply then "applied" else "pending (run with --apply)")
)
