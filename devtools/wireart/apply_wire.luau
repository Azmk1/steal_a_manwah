-- apply_wire.luau: master wiring pass for the audio + HUD + phone layout work.
-- Run from devtools/: lune run wireart/apply_wire.luau [placePath]
--
-- Writes the canonical devtools sources into the place:
--   ReplicatedStorage.GameConfig (Version 0.32.0)
--   ReplicatedStorage.AudioLogic, ReplicatedStorage.AudioController (v2 zone loops + stingers)
--   ReplicatedStorage.GuiLayout (phone layout helpers)
--   ServerScriptService.HatchServer, GameServer, TreadmillServer (cues + clips + legacy chain)
--   StarterGui.Hud.HudClient (phone layout, 44 px touch targets, SETTINGS version label)
-- World positions are untouched. Safe to run again.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = process.args[1] or "../Place1.rbxl"
local game = roblox.deserializePlace(fs.readFile(placePath))

local function mustFind(parent, name)
	local child = parent:FindFirstChild(name)
	if not child then
		error("Missing " .. parent:GetFullName() .. "." .. name)
	end
	return child
end

local function replaceScript(parent, name, className, source)
	local old = parent:FindFirstChild(name)
	if old and not old:IsA(className) then
		error(parent:GetFullName() .. "." .. name .. " exists but is a " .. old.ClassName)
	end
	local inst = old or roblox.Instance.new(className)
	inst.Name = name
	inst.Source = source
	inst.Parent = parent
	return inst
end

local Workspace = mustFind(game, "Workspace")
local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")
local StarterPlayer = mustFind(game, "StarterPlayer")
local StarterPlayerScripts = mustFind(StarterPlayer, "StarterPlayerScripts")
local StarterGui = mustFind(game, "StarterGui")
local Hud = mustFind(StarterGui, "Hud")

local beforeCount = 0
for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("BasePart") then
		beforeCount += 1
	end
end

replaceScript(ReplicatedStorage, "GameConfig", "ModuleScript", fs.readFile("tuning/GameConfig.luau"))
replaceScript(ReplicatedStorage, "AudioLogic", "ModuleScript", fs.readFile("audio/AudioLogic.luau"))
replaceScript(ReplicatedStorage, "AudioController", "ModuleScript", fs.readFile("audio/AudioController.luau"))
replaceScript(ReplicatedStorage, "GuiLayout", "ModuleScript", fs.readFile("layout/ReplicatedStorage.GuiLayout.luau"))
replaceScript(ServerScriptService, "HatchServer", "ModuleScript", fs.readFile("r15/sources/HatchServer.luau"))
replaceScript(ServerScriptService, "GameServer", "Script", fs.readFile("propinsert/GameServer.luau"))
replaceScript(ServerScriptService, "TreadmillServer", "ModuleScript", fs.readFile("propinsert/TreadmillServer.luau"))
replaceScript(Hud, "HudClient", "LocalScript", fs.readFile("gui/HudClient.luau"))
print(
	"applied GameConfig (Version 0.32.0), AudioLogic, AudioController, GuiLayout, HatchServer, GameServer, TreadmillServer, HudClient"
)

-- Phone layout: the raw hatch and treadmill prompt layers draw above the HUD (HUD DisplayOrder = 20).
for _, guiName in ipairs({ "HatchGui", "TreadmillGui" }) do
	local gui = StarterGui:FindFirstChild(guiName)
	if not gui or not gui:IsA("ScreenGui") then
		error("Missing StarterGui." .. guiName .. " (ScreenGui)")
	end
	gui.DisplayOrder = 24
end
print("set HatchGui and TreadmillGui DisplayOrder = 24 (above the HUD at 20)")

local afterCount = 0
for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("BasePart") then
		afterCount += 1
	end
end
print(string.format("WORLD CHECK: %d workspace BaseParts before, %d after", beforeCount, afterCount))
if afterCount ~= beforeCount then
	error("World check failed: Workspace BaseParts changed")
end

fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath)
