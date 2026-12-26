--!strict
-- apply_min2to12_v120.luau: 0.120.0 Helper Stand truth + Grip warning once-per-session fix.
-- Run from devtools/:
--   lune run min2to12v120/apply_min2to12_v120.luau [placePath]           dry run (default)
--   lune run min2to12v120/apply_min2to12_v120.luau [placePath] --apply   write Place1.rbxl
--
-- Script sources plus existing sign/prompt text only. No parts added or removed, no balance values changed.
-- Idempotent: a second run reports "no changes".
--   ReplicatedStorage.FirstHelpLogic
--   ReplicatedStorage.GameConfig
--   ReplicatedStorage.GameLogic
--   ReplicatedStorage.GuiTheme
--   ReplicatedStorage.PropCatalog
--   ServerScriptService.GameServer
--   ServerScriptService.HatchServer
--   StarterGui.Hud.HudClient
--   Workspace.MapAdditions.HelperStand static board Footer + HelperStandPrompt ActionText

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

local function findPath(root: any, path: { string }): any
	local node = root
	for _, name in ipairs(path) do
		if node == nil then
			return nil
		end
		node = node:FindFirstChild(name)
	end
	return node
end

local targets = {
	{ path = { "ReplicatedStorage", "FirstHelpLogic" }, file = "ReplicatedStorage.FirstHelpLogic.luau" },
	{ path = { "ReplicatedStorage", "GameConfig" }, file = "ReplicatedStorage.GameConfig.luau" },
	{ path = { "ReplicatedStorage", "GameLogic" }, file = "ReplicatedStorage.GameLogic.luau" },
	{ path = { "ReplicatedStorage", "GuiTheme" }, file = "ReplicatedStorage.GuiTheme.luau" },
	{ path = { "ReplicatedStorage", "PropCatalog" }, file = "ReplicatedStorage.PropCatalog.luau" },
	{ path = { "ServerScriptService", "GameServer" }, file = "ServerScriptService.GameServer.luau" },
	{ path = { "ServerScriptService", "HatchServer" }, file = "ServerScriptService.HatchServer.luau" },
	{ path = { "StarterGui", "Hud", "HudClient" }, file = "StarterGui.Hud.HudClient.luau" },
}

local HELPER_BOARD_LINE = "BUY AT YOUR PLOT ➤"
local HELPER_PROMPT_ACTION = "View Helpers"

local changes = 0
for _, target in ipairs(targets) do
	local inst = findPath(game, target.path)
	if not inst then
		error("Missing script " .. table.concat(target.path, "."))
	end
	local src = fs.readFile("min2to12v120/" .. target.file)
	if inst.Source ~= src then
		changes += 1
		if apply then
			inst.Source = src
			print("wrote script: " .. table.concat(target.path, "."))
		end
	end
end

local stand = findPath(game, { "Workspace", "MapAdditions", "HelperStand" })
if not stand then
	error("Missing Workspace.MapAdditions.HelperStand")
end
local promptCount = 0
local footerCount = 0
for _, d in ipairs(stand:GetDescendants()) do
	if d:IsA("ProximityPrompt") and d.Name == "HelperStandPrompt" then
		promptCount += 1
		if d.ActionText ~= HELPER_PROMPT_ACTION then
			changes += 1
			if apply then
				d.ActionText = HELPER_PROMPT_ACTION
				print("wrote prompt ActionText: " .. d:GetFullName())
			end
		end
	elseif d:IsA("TextLabel") and d.Name == "Footer" then
		footerCount += 1
		if d.Text ~= HELPER_BOARD_LINE then
			changes += 1
			if apply then
				d.Text = HELPER_BOARD_LINE
				print("wrote board Footer: " .. d:GetFullName())
			end
		end
	end
end
if promptCount < 1 then
	error("Missing HelperStandPrompt under Workspace.MapAdditions.HelperStand")
end
if footerCount < 1 then
	error("Missing board Footer under Workspace.MapAdditions.HelperStand")
end

if changes == 0 then
	print("no changes: all 8 scripts and helper stand labels already match min2to12v120")
	return
end
if not apply then
	print(string.format("dry run: %d change(s) (%d scripts, %d helper labels)", changes, #targets, changes - #targets))
	return
end
fs.writeFile(placePath, roblox.serializePlace(game))
print(string.format("saved %s (%d change(s))", placePath, changes))
