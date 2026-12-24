-- apply_v55.luau: idempotent 0.55.0 "First Five Minutes and Comeback Hook" pass into Place1.rbxl.
-- Run from devtools/: lune run v55/apply_v55.luau [--write]
-- Dry run is the default. It copies the reviewed v55/ sources into these scripts:
--   ReplicatedStorage.GameConfig, FirstHelpLogic, GuiLayout, and new ReturnLogic
--   ServerScriptService.GameServer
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
	if inst.Source ~= source or not inst:GetAttribute("V55") then
		changed += 1
		print((if WRITE then "wrote " else "would write ") .. inst:GetFullName() .. " <- " .. path)
		if WRITE then
			inst.Source = source
			inst:SetAttribute("V55", true)
		end
	end
end

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")
local StarterGui = mustFind(game, "StarterGui")
local Hud = mustFind(StarterGui, "Hud")

for _, name in ipairs({ "GameConfig", "FirstHelpLogic", "GuiLayout" }) do
	local inst = mustFind(ReplicatedStorage, name)
	if inst.ClassName ~= "ModuleScript" then
		error("Anchor ReplicatedStorage." .. name .. " is not a ModuleScript")
	end
	setSource(inst, "v55/ReplicatedStorage." .. name .. ".luau")
end

local returnLogic = find(ReplicatedStorage, "ReturnLogic")
if not returnLogic then
	changed += 1
	print((if WRITE then "created " else "would create ") .. "ReplicatedStorage.ReturnLogic")
	if WRITE then
		returnLogic = roblox.Instance.new("ModuleScript")
		returnLogic.Name = "ReturnLogic"
		returnLogic.Parent = ReplicatedStorage
	end
end
if returnLogic then
	if returnLogic.ClassName ~= "ModuleScript" then
		error("Anchor ReplicatedStorage.ReturnLogic is not a ModuleScript")
	end
	setSource(returnLogic, "v55/ReplicatedStorage.ReturnLogic.luau")
end

local gameServer = mustFind(ServerScriptService, "GameServer")
if gameServer.ClassName ~= "Script" and gameServer.ClassName ~= "ModuleScript" then
	error("Anchor ServerScriptService.GameServer is not a Script or ModuleScript")
end
setSource(gameServer, "v55/ServerScriptService.GameServer.luau")

local hudClient = mustFind(Hud, "HudClient")
if hudClient.ClassName ~= "LocalScript" then
	error("Anchor StarterGui.Hud.HudClient is not a LocalScript")
end
setSource(hudClient, "v55/StarterGui.Hud.HudClient.luau")

if WRITE then
	if changed > 0 then
		fs.writeFile(PLACE_PATH, roblox.serializePlace(game))
		print("APPLIED 0.55.0 to " .. PLACE_PATH .. " (" .. changed .. " changes)")
	else
		print("NO CHANGES: 0.55.0 already applied")
	end
else
	print("DRY RUN: " .. changed .. " changes would be written (add --write)")
end
