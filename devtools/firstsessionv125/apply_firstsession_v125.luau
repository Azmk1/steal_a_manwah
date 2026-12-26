--!strict
-- apply_firstsession_v125.luau: 0.125.0 Fresh session stage 3 (offer popup button hiding, slow-mode
-- hint goal card hiding) and the two leftover Safe Zone strings.
-- Run from devtools/:
--   lune run firstsessionv125/apply_firstsession_v125.luau [placePath]           dry run (default)
--   lune run firstsessionv125/apply_firstsession_v125.luau [placePath] --apply   write Place1.rbxl
--
-- Script sources only, no instances or parts added or removed, no assets or sounds added, no
-- save field added, no balance numbers changed. Idempotent: a second run reports "no changes".
--   ReplicatedStorage.GameConfig                         (version bump only)
--   ReplicatedStorage.FirstHelpLogic                     (stealOfferShowing helper)
--   StarterGui.Hud.HudClient                             (slot cut + slow hint hides goal card)
--   StarterPlayer.StarterPlayerScripts.HatchClient       (offer hides touch PULL)
--   StarterPlayer.StarterPlayerScripts.TreadmillClient   (offer hides touch TRAIN)
--   ServerScriptService.HatchServer                      (pull toast points at the plot pad)
--   ServerScriptService.GameServer                       (open-pack error lines say plot pad)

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
	{ path = { "ReplicatedStorage", "GameConfig" }, file = "ReplicatedStorage.GameConfig.luau" },
	{ path = { "ReplicatedStorage", "FirstHelpLogic" }, file = "ReplicatedStorage.FirstHelpLogic.luau" },
	{ path = { "StarterGui", "Hud", "HudClient" }, file = "StarterGui.Hud.HudClient.luau" },
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "HatchClient" },
		file = "StarterPlayer.StarterPlayerScripts.HatchClient.luau",
	},
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "TreadmillClient" },
		file = "StarterPlayer.StarterPlayerScripts.TreadmillClient.luau",
	},
	{ path = { "ServerScriptService", "HatchServer" }, file = "ServerScriptService.HatchServer.luau" },
	{ path = { "ServerScriptService", "GameServer" }, file = "ServerScriptService.GameServer.luau" },
}

local changes = 0
for _, target in ipairs(targets) do
	local inst = findPath(game, target.path)
	if not inst then
		error("Missing script " .. table.concat(target.path, "."))
	end
	local src = fs.readFile("firstsessionv125/" .. target.file)
	if inst.Source ~= src then
		changes += 1
		if apply then
			inst.Source = src
			print("wrote script: " .. table.concat(target.path, "."))
		end
	end
end

if changes == 0 then
	print("no changes: all 7 scripts already match firstsessionv125")
	return
end
if not apply then
	print(string.format("dry run: %d script change(s)", changes))
	return
end
fs.writeFile(placePath, roblox.serializePlace(game))
print(string.format("saved %s (%d script change(s))", placePath, changes))
