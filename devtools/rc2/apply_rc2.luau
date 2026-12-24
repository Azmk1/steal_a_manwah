-- apply_rc2.luau: idempotent 0.54.0 "Release Candidate Two" pass into Place1.rbxl.
-- Run from devtools/: lune run rc2/apply_rc2.luau [--write]
-- Dry run is the default. It copies the reviewed rc2/ sources into these scripts:
--   ReplicatedStorage.GameConfig, GameLogic, SaveLogic, GuiLayout
--   ServerScriptService.GameServer, HatchServer, TreadmillServer
--   StarterPlayer.StarterPlayerScripts.FirstHelpClient, TreadmillClient
--   StarterGui.Hud.HudClient

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local PLACE_PATH = "../Place1.rbxl"
local WRITE = table.find(process.args, "--write") ~= nil
local game = roblox.deserializePlace(fs.readFile(PLACE_PATH))

local function find(parent, name)
	for _, child in ipairs(parent:GetChildren()) do
		if child.Name == name then
			return child
		end
	end
	return nil
end

local function mustFind(parent, name)
	local child = find(parent, name)
	if not child then
		error("Missing anchor " .. tostring(parent:GetFullName()) .. "." .. name)
	end
	return child
end

local changed = 0
local function setSource(inst, path)
	local source = fs.readFile(path)
	if inst.Source ~= source then
		changed += 1
		print((if WRITE then "wrote " else "would write ") .. inst:GetFullName() .. " <- " .. path)
		if WRITE then
			inst.Source = source
			inst:SetAttribute("Rc2V54", true)
		end
	end
end

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")
local StarterPlayer = mustFind(game, "StarterPlayer")
local StarterPlayerScripts = mustFind(StarterPlayer, "StarterPlayerScripts")
local StarterGui = mustFind(game, "StarterGui")
local Hud = mustFind(StarterGui, "Hud")

for _, name in ipairs({ "GameConfig", "GameLogic", "SaveLogic", "GuiLayout" }) do
	local inst = mustFind(ReplicatedStorage, name)
	if inst.ClassName ~= "ModuleScript" then
		error("Anchor ReplicatedStorage." .. name .. " is not a ModuleScript")
	end
	setSource(inst, "rc2/ReplicatedStorage." .. name .. ".luau")
end
for _, name in ipairs({ "GameServer", "HatchServer", "TreadmillServer" }) do
	local inst = mustFind(ServerScriptService, name)
	if inst.ClassName ~= "Script" and inst.ClassName ~= "ModuleScript" then
		error("Anchor ServerScriptService." .. name .. " is not a Script or ModuleScript")
	end
	setSource(inst, "rc2/ServerScriptService." .. name .. ".luau")
end
for _, name in ipairs({ "FirstHelpClient", "TreadmillClient" }) do
	local inst = mustFind(StarterPlayerScripts, name)
	if inst.ClassName ~= "LocalScript" and inst.ClassName ~= "ModuleScript" then
		error("Anchor StarterPlayer.StarterPlayerScripts." .. name .. " is not a LocalScript or ModuleScript")
	end
	setSource(inst, "rc2/StarterPlayer.StarterPlayerScripts." .. name .. ".luau")
end
local hudClient = mustFind(Hud, "HudClient")
if hudClient.ClassName ~= "LocalScript" then
	error("Anchor StarterGui.Hud.HudClient is not a LocalScript")
end
setSource(hudClient, "rc2/StarterGui.Hud.HudClient.luau")

if WRITE then
	if changed > 0 then
		fs.writeFile(PLACE_PATH, roblox.serializePlace(game))
		print("APPLIED 0.54.0 rc2 to " .. PLACE_PATH .. " (" .. changed .. " changes)")
	else
		print("NO CHANGES: 0.54.0 rc2 already applied")
	end
else
	print("DRY RUN: " .. changed .. " changes would be written (add --write)")
end
