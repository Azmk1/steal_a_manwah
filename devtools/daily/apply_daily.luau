--!strict
-- apply_daily.luau: 0.46.0 (Roblox v46) daily goals and comeback gift.
-- Run from devtools/: lune run daily/apply_daily.luau [placePath] [--apply]
-- Dry run by default; --apply writes Place1.rbxl. Safe to run again: a second run changes nothing.
--
-- What it does: adds ReplicatedStorage.DailyLogic (new ModuleScript) and writes the 0.46.0 scripts:
--   ReplicatedStorage.SaveLogic (daily field), NetGuard (ClaimDaily), StateDelta (dailyEarn),
--   GameConfig (Version 0.46.0), GuiLayout / GuiTheme (7 action buttons: 4 x 2 portrait, 7 x 1 landscape)
--   ServerScriptService.GameServer (ClaimDaily remote at runtime, join/leave hooks, income tick, events)
--   ServerScriptService.HatchServer / TreadmillServer (daily event hooks)
--   StarterGui.Hud.HudClient (DAILY button + dot, DAILY GOALS panel, claim feel, comeback card)
-- No Workspace changes at all. Economy numbers, gate speeds, movement, zone look, models and
-- SLOW MODE are not changed.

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
	local label = if inst.GetFullName then inst:GetFullName() else "ReplicatedStorage.DailyLogic"
	print((if apply then "wrote " else "would write ") .. label .. " <- " .. path)
	if apply then
		inst.Source = source
	end
end

local replicatedStorage = mustFind(game, "ReplicatedStorage")
local serverScriptService = mustFind(game, "ServerScriptService")
local starterGui = mustFind(game, "StarterGui")

local dailyLogic = replicatedStorage:FindFirstChild("DailyLogic")
if not dailyLogic then
	if apply then
		dailyLogic = roblox.Instance.new("ModuleScript")
		dailyLogic.Name = "DailyLogic"
		dailyLogic.Parent = replicatedStorage
	else
		print("would add ReplicatedStorage.DailyLogic (ModuleScript)")
		changes += 1
		dailyLogic = { Source = "" }
	end
end
writeSource(dailyLogic, "daily/ReplicatedStorage.DailyLogic.luau")
writeSource(mustFind(replicatedStorage, "SaveLogic"), "daily/ReplicatedStorage.SaveLogic.luau")
writeSource(mustFind(replicatedStorage, "NetGuard"), "daily/ReplicatedStorage.NetGuard.luau")
writeSource(mustFind(replicatedStorage, "StateDelta"), "daily/ReplicatedStorage.StateDelta.luau")
writeSource(mustFind(replicatedStorage, "GameConfig"), "daily/ReplicatedStorage.GameConfig.luau")
writeSource(mustFind(replicatedStorage, "GuiLayout"), "daily/ReplicatedStorage.GuiLayout.luau")
writeSource(mustFind(replicatedStorage, "GuiTheme"), "daily/ReplicatedStorage.GuiTheme.luau")
writeSource(mustFind(serverScriptService, "GameServer"), "daily/ServerScriptService.GameServer.luau")
writeSource(mustFind(serverScriptService, "HatchServer"), "daily/ServerScriptService.HatchServer.luau")
writeSource(mustFind(serverScriptService, "TreadmillServer"), "daily/ServerScriptService.TreadmillServer.luau")
local hud = mustFind(starterGui, "Hud")
writeSource(mustFind(hud, "HudClient"), "daily/StarterGui.Hud.HudClient.luau")

if changes == 0 then
	print("daily: place is already up to date, 0 changes")
elseif apply then
	fs.writeFile(placePath, roblox.serializePlace(game))
	print("daily: applied " .. tostring(changes) .. " changes to " .. placePath)
else
	print("daily: dry run, " .. tostring(changes) .. " changes (add --apply to write " .. placePath .. ")")
end
