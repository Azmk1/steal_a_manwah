-- apply_polish.luau: applies the 0.38.0 phone polish and save-data fixes to Place1.rbxl
-- (headless, no Studio).
-- Run from devtools/:  lune run polish/apply_polish.luau            (dry run)
--                      lune run polish/apply_polish.luau --apply    (write the place)
-- Idempotent: a second --apply run changes nothing and does not rewrite the place.
--
-- Writes:
--   ReplicatedStorage.GameConfig            (tuning/GameConfig.luau, Version 0.38.0)
--   ReplicatedStorage.GuiLayout             (layout/ReplicatedStorage.GuiLayout.luau)
--   ReplicatedStorage.SaveLogic             (savedata/SaveLogic.luau)
--   StarterGui.Hud.HudClient                (launchkit/HudClient.luau)
--   StarterPlayer.StarterPlayerScripts.HatchClient     (rc/HatchClient.luau)
--   StarterPlayer.StarterPlayerScripts.MovementClient  (rc/MovementClient.luau)
--   ServerScriptService.GameServer          (rc/GameServer.luau)
--   ServerScriptService.HatchServer         (rc/HatchServer.luau)
-- Sets:
--   StarterGui.MovementGui / HatchGui / TreadmillGui DisplayOrder = 18 (prompts stay behind the HUD at 20)
--   ReplicatedStorage PolishVersion = "0.38.0"

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = "../Place1.rbxl"
local apply = false
for _, arg in ipairs(process.args) do
	if arg == "--apply" then
		apply = true
	end
end

local game = roblox.deserializePlace(fs.readFile(placePath))

local function mustFind(parent, name)
	local child = parent:FindFirstChild(name)
	if not child then
		error("Missing " .. tostring(parent:GetFullName()) .. "." .. name)
	end
	return child
end

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local StarterGui = mustFind(game, "StarterGui")
local StarterPlayer = mustFind(game, "StarterPlayer")
local StarterPlayerScripts = mustFind(StarterPlayer, "StarterPlayerScripts")
local ServerScriptService = mustFind(game, "ServerScriptService")
local Hud = mustFind(StarterGui, "Hud")

local changes = 0

local function writeSource(inst, path)
	local source = fs.readFile(path)
	if inst.Source == source then
		return
	end
	changes += 1
	print((if apply then "wrote " else "would write ") .. inst:GetFullName() .. " <- " .. path)
	if apply then
		inst.Source = source
	end
end

writeSource(mustFind(ReplicatedStorage, "GameConfig"), "tuning/GameConfig.luau")
writeSource(mustFind(ReplicatedStorage, "GuiLayout"), "layout/ReplicatedStorage.GuiLayout.luau")
writeSource(mustFind(ReplicatedStorage, "SaveLogic"), "savedata/SaveLogic.luau")
writeSource(mustFind(Hud, "HudClient"), "launchkit/HudClient.luau")
writeSource(mustFind(StarterPlayerScripts, "HatchClient"), "rc/HatchClient.luau")
writeSource(mustFind(StarterPlayerScripts, "MovementClient"), "rc/MovementClient.luau")
writeSource(mustFind(ServerScriptService, "GameServer"), "rc/GameServer.luau")
writeSource(mustFind(ServerScriptService, "HatchServer"), "rc/HatchServer.luau")

for _, guiName in ipairs({ "HatchGui", "TreadmillGui", "MovementGui" }) do
	local gui = mustFind(StarterGui, guiName)
	if gui.DisplayOrder ~= 18 then
		changes += 1
		print((if apply then "set " else "would set ") .. "StarterGui." .. guiName .. " DisplayOrder = 18")
		if apply then
			gui.DisplayOrder = 18
		end
	end
end

local marker = ReplicatedStorage:GetAttribute("PolishVersion")
if marker ~= "0.38.0" then
	changes += 1
	print((if apply then "set " else "would set ") .. "ReplicatedStorage PolishVersion = 0.38.0")
	if apply then
		ReplicatedStorage:SetAttribute("PolishVersion", "0.38.0")
	end
end

if changes == 0 then
	print("already applied: phone polish 0.38.0 is in " .. placePath)
	return
end

if not apply then
	print("dry run: " .. tostring(changes) .. " change(s). Re-run with --apply to write " .. placePath)
	return
end

fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath .. " (" .. tostring(changes) .. " change(s))")
