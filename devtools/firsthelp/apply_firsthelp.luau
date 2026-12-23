-- apply_firsthelp.luau: applies the 0.35.0 first-session help, goal card, empty states and
-- funnel events to Place1.rbxl (headless, no Studio).
-- Run from devtools/:  lune run firsthelp/apply_firsthelp.luau            (dry run)
--                      lune run firsthelp/apply_firsthelp.luau --apply    (write the place)
-- Idempotent: a second --apply run changes nothing and does not rewrite the place.
--
-- Writes:
--   ReplicatedStorage.FirstHelpLogic  (ModuleScript, new)
--   ReplicatedStorage.Funnel          (ModuleScript, new)
--   ReplicatedStorage.GameConfig      (tuning/GameConfig.luau, Version 0.35.0)
--   ReplicatedStorage.GuiTheme        (gui/GuiTheme.luau, FirstHelp layout numbers)
--   ReplicatedStorage.SaveLogic       (savedata/SaveLogic.luau, Guided field)
--   ReplicatedStorage.NetGuard        (tuning/NetGuard.luau, GuideAction remote)
--   ReplicatedStorage.Remotes.GuideAction (RemoteEvent, new)
--   ServerScriptService.GameServer    (propinsert/GameServer.luau)
--   ServerScriptService.HatchServer   (firsthelp/HatchServer.luau)
--   StarterGui.Hud.HudClient          (gui/HudClient.luau)
--   StarterPlayer.StarterPlayerScripts.FirstHelpClient (LocalScript, new)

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

local function ensureInstance(className, parent, name)
	local existing = parent:FindFirstChild(name)
	if existing and existing.ClassName ~= className then
		error(parent:GetFullName() .. "." .. name .. " exists but is a " .. existing.ClassName)
	end
	return existing
end

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")
local StarterGui = mustFind(game, "StarterGui")
local StarterPlayer = mustFind(game, "StarterPlayer")
local StarterPlayerScripts = mustFind(StarterPlayer, "StarterPlayerScripts")
local Remotes = mustFind(ReplicatedStorage, "Remotes")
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

local function writeNewScript(className, parent, name, path)
	local source = fs.readFile(path)
	local existing = ensureInstance(className, parent, name)
	if existing and existing.Source == source then
		return
	end
	changes += 1
	print((if apply then "wrote " else "would create/write ") .. parent:GetFullName() .. "." .. name .. " <- " .. path)
	if apply then
		local inst = existing
		if not inst then
			inst = roblox.Instance.new(className)
			inst.Name = name
			inst.Parent = parent
		end
		inst.Source = source
	end
end

-- New modules and remote.
writeNewScript("ModuleScript", ReplicatedStorage, "FirstHelpLogic", "firsthelp/FirstHelpLogic.luau")
writeNewScript("ModuleScript", ReplicatedStorage, "Funnel", "firsthelp/Funnel.luau")
do
	local existing = ensureInstance("RemoteEvent", Remotes, "GuideAction")
	if not existing then
		changes += 1
		print((if apply then "created " else "would create ") .. "ReplicatedStorage.Remotes.GuideAction")
		if apply then
			local remote = roblox.Instance.new("RemoteEvent")
			remote.Name = "GuideAction"
			remote.Parent = Remotes
		end
	end
end

-- Updated modules and scripts.
writeSource(mustFind(ReplicatedStorage, "GameConfig"), "tuning/GameConfig.luau")
writeSource(mustFind(ReplicatedStorage, "GuiTheme"), "gui/GuiTheme.luau")
writeSource(mustFind(ReplicatedStorage, "SaveLogic"), "savedata/SaveLogic.luau")
writeSource(mustFind(ReplicatedStorage, "NetGuard"), "tuning/NetGuard.luau")
writeSource(mustFind(ServerScriptService, "GameServer"), "propinsert/GameServer.luau")
writeSource(mustFind(ServerScriptService, "HatchServer"), "firsthelp/HatchServer.luau")
writeSource(mustFind(Hud, "HudClient"), "gui/HudClient.luau")
writeNewScript("LocalScript", StarterPlayerScripts, "FirstHelpClient", "firsthelp/FirstHelpClient.luau")

local marker = ReplicatedStorage:GetAttribute("FirstHelpVersion")
if marker ~= "0.35.0" then
	changes += 1
	print((if apply then "set " else "would set ") .. "ReplicatedStorage FirstHelpVersion = 0.35.0")
	if apply then
		ReplicatedStorage:SetAttribute("FirstHelpVersion", "0.35.0")
	end
end

if changes == 0 then
	print("already applied: firsthelp 0.35.0 is in " .. placePath)
	return
end

if not apply then
	print("dry run: " .. tostring(changes) .. " change(s). Re-run with --apply to write " .. placePath)
	return
end

fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath .. " (" .. tostring(changes) .. " change(s))")
