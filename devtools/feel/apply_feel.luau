-- apply_feel.luau: applies the 0.42.0 feel pass to Place1.rbxl (headless, no Studio).
-- Run from devtools/:  lune run feel/apply_feel.luau            (dry run)
--                      lune run feel/apply_feel.luau --apply    (write the place)
-- Idempotent: a second --apply run changes nothing and does not rewrite the place.
--
-- Adds:
--   ReplicatedStorage.FeelLogic                  (feel/FeelLogic.luau, pure)
--   ReplicatedStorage.FeelController             (feel/FeelController.luau, client ModuleScript)
--   StarterPlayer.StarterPlayerScripts.FeelRunner (feel/FeelRunner.luau, LocalScript)
-- Writes:
--   ReplicatedStorage.GameConfig                 (tuning/GameConfig.luau, Version 0.42.0)
--   ServerScriptService.GameServer               (guardians41/GameServer.luau, feel cues)
--   ServerScriptService.HatchServer              (rc/HatchServer.luau, feel cues)
--   StarterGui.Hud.HudClient                     (launchkit/HudClient.luau, pack_open trigger)
-- Sets:
--   ReplicatedStorage FeelVersion = "0.42.0"
-- No economy, timing, map, rig, model or animation change. No new paid item.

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

local function ensureScript(parent, className, name)
	local existing = parent:FindFirstChild(name)
	if existing then
		if not existing:IsA(className) then
			error(tostring(parent:GetFullName()) .. "." .. name .. " is not a " .. className)
		end
		return existing, false
	end
	if not apply then
		return nil, true
	end
	local inst = roblox.Instance.new(className)
	inst.Name = name
	inst.Parent = parent
	return inst, true
end

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")
local StarterPlayer = mustFind(game, "StarterPlayer")
local StarterPlayerScripts = mustFind(StarterPlayer, "StarterPlayerScripts")
local StarterGui = mustFind(game, "StarterGui")
local Hud = mustFind(StarterGui, "Hud")

local changes = 0

local function writeSource(inst, path)
	local source = fs.readFile(path)
	if inst == nil then
		changes += 1
		print((if apply then "created " else "would create ") .. path .. " (" .. tostring(#source) .. " bytes)")
		return
	end
	if inst.Source == source then
		return
	end
	changes += 1
	print((if apply then "wrote " else "would write ") .. inst:GetFullName() .. " <- " .. path)
	if apply then
		inst.Source = source
	end
end

local feelLogic, newLogic = ensureScript(ReplicatedStorage, "ModuleScript", "FeelLogic")
if newLogic then
	if apply then
		changes += 1
		print("created ReplicatedStorage.FeelLogic")
	end
end
if feelLogic then
	writeSource(feelLogic, "feel/FeelLogic.luau")
end

local feelController, newController = ensureScript(ReplicatedStorage, "ModuleScript", "FeelController")
if newController then
	if apply then
		changes += 1
		print("created ReplicatedStorage.FeelController")
	end
end
if feelController then
	writeSource(feelController, "feel/FeelController.luau")
end

local feelRunner, newRunner = ensureScript(StarterPlayerScripts, "LocalScript", "FeelRunner")
if newRunner then
	if apply then
		changes += 1
		print("created StarterPlayer.StarterPlayerScripts.FeelRunner")
	end
end
if feelRunner then
	writeSource(feelRunner, "feel/FeelRunner.luau")
end

writeSource(mustFind(ReplicatedStorage, "GameConfig"), "tuning/GameConfig.luau")
writeSource(mustFind(ServerScriptService, "GameServer"), "guardians41/GameServer.luau")
writeSource(mustFind(ServerScriptService, "HatchServer"), "rc/HatchServer.luau")
writeSource(mustFind(Hud, "HudClient"), "launchkit/HudClient.luau")

local marker = ReplicatedStorage:GetAttribute("FeelVersion")
if marker ~= "0.42.0" then
	changes += 1
	print((if apply then "set " else "would set ") .. "ReplicatedStorage FeelVersion = 0.42.0")
	if apply then
		ReplicatedStorage:SetAttribute("FeelVersion", "0.42.0")
	end
end

if changes == 0 then
	print("already applied: feel pass 0.42.0 is in " .. placePath)
	return
end

if not apply then
	print("dry run: " .. tostring(changes) .. " change(s). Re-run with --apply to write " .. placePath)
	return
end

fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath .. " (" .. tostring(changes) .. " change(s))")
